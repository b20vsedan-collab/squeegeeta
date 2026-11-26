//! Buffered present and meter samples for a single performance capture.
use std::fs::{File, OpenOptions};
use std::io::{self, BufWriter, Write};
use std::path::Path;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

pub(super) struct Present {
    title_frame: u64,
    width: u32,
    height: u32,
    result: i32,
    finished: Instant,
    call: Duration,
    unix_ms: u128,
}

impl Present {
    pub(super) fn new(
        title_frame: u64,
        width: u32,
        height: u32,
        result: i32,
        started: Instant,
    ) -> Self {
        let finished = Instant::now();
        Self {
            title_frame,
            width,
            height,
            result,
            finished,
            call: finished.duration_since(started),
            unix_ms: SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .unwrap_or_default()
                .as_millis(),
        }
    }
}

pub(super) struct Capture {
    frames: BufWriter<File>,
    windows: BufWriter<File>,
    index: u64,
    window: u64,
    last: Option<Instant>,
    draws: u64,
}

pub(super) type Boundary = (Duration, u32, Option<[[u64; 4]; 2]>);

impl Capture {
    pub(super) fn open(draws: u64) -> Option<Self> {
        let dir = std::env::var_os("VICTORY_PERF_DIR").filter(|d| !d.is_empty())?;
        match Self::create(Path::new(&dir), draws) {
            Ok(capture) => Some(capture),
            Err(e) => {
                tracing::warn!(error = %e, "performance capture could not open its CSV files");
                None
            }
        }
    }

    fn create(dir: &Path, draws: u64) -> io::Result<Self> {
        let file = |name| {
            OpenOptions::new()
                .write(true)
                .create_new(true)
                .open(dir.join(name))
                .map(BufWriter::new)
        };
        let mut frames = file("frames.csv")?;
        let mut windows = file("windows.csv")?;
        writeln!(
            frames,
            "present,window,title_frame,unix_ms,interval_us,draws,width,height,present_us,hresult"
        )?;
        writeln!(
            windows,
            "window,first_present,last_present,unix_ms,elapsed_us,frames,local_budget_bytes,local_usage_bytes,shared_budget_bytes,shared_usage_bytes,available_ram_bytes,available_commit_bytes,process_working_set_bytes,process_commit_bytes,process_user_us_total,process_kernel_us_total"
        )?;
        frames.flush()?;
        windows.flush()?;
        Ok(Self {
            frames,
            windows,
            index: 0,
            window: 1,
            last: None,
            draws,
        })
    }

    pub(super) fn record(
        &mut self,
        sample: Present,
        draws: u64,
        boundary: Option<Boundary>,
    ) -> io::Result<Option<u64>> {
        self.index += 1;
        write!(
            self.frames,
            "{},{},{},{},",
            self.index, self.window, sample.title_frame, sample.unix_ms
        )?;
        if let Some(last) = self.last.replace(sample.finished) {
            write!(
                self.frames,
                "{}",
                sample.finished.duration_since(last).as_micros()
            )?;
        }
        writeln!(
            self.frames,
            ",{},{},{},{},0x{:08X}",
            draws - self.draws,
            sample.width,
            sample.height,
            sample.call.as_micros(),
            sample.result as u32
        )?;
        self.draws = draws;

        let Some((elapsed, frames, video)) = boundary else {
            return Ok(None);
        };
        write!(
            self.windows,
            "{},{},{},{},{},{}",
            self.window,
            self.index + 1 - u64::from(frames),
            self.index,
            sample.unix_ms,
            elapsed.as_micros(),
            frames
        )?;
        if let Some(
            [
                [local_budget, local_usage, ..],
                [shared_budget, shared_usage, ..],
            ],
        ) = video
        {
            write!(
                self.windows,
                ",{local_budget},{local_usage},{shared_budget},{shared_usage}"
            )?;
        } else {
            write!(self.windows, ",,,,")?;
        }
        if let Some(status) = crate::residency::memory_status() {
            write!(
                self.windows,
                ",{},{}",
                status.ullAvailPhys, status.ullAvailPageFile
            )?;
        } else {
            write!(self.windows, ",,")?;
        }
        process_counters(&mut self.windows)?;
        self.frames.flush()?;
        self.windows.flush()?;
        let window = self.window;
        self.window += 1;
        Ok(Some(window))
    }
}

fn process_counters(out: &mut impl Write) -> io::Result<()> {
    use windows_sys::Win32::Foundation::FILETIME;
    use windows_sys::Win32::System::ProcessStatus::{
        K32GetProcessMemoryInfo, PROCESS_MEMORY_COUNTERS,
    };
    use windows_sys::Win32::System::Threading::{GetCurrentProcess, GetProcessTimes};

    let mut memory = PROCESS_MEMORY_COUNTERS {
        cb: std::mem::size_of::<PROCESS_MEMORY_COUNTERS>() as u32,
        ..Default::default()
    };
    let mut created = FILETIME::default();
    let mut exited = FILETIME::default();
    let mut kernel = FILETIME::default();
    let mut user = FILETIME::default();
    // SAFETY: the current process and correctly sized output structures.
    let (memory_ok, times_ok) = unsafe {
        let process = GetCurrentProcess();
        (
            K32GetProcessMemoryInfo(process, &mut memory, memory.cb) != 0,
            GetProcessTimes(process, &mut created, &mut exited, &mut kernel, &mut user) != 0,
        )
    };
    if memory_ok {
        write!(out, ",{},{}", memory.WorkingSetSize, memory.PagefileUsage)?;
    } else {
        write!(out, ",,")?;
    }
    if times_ok {
        let micros =
            |t: FILETIME| ((u64::from(t.dwHighDateTime) << 32) | u64::from(t.dwLowDateTime)) / 10;
        writeln!(out, ",{},{}", micros(user), micros(kernel))
    } else {
        writeln!(out, ",,")
    }
}
