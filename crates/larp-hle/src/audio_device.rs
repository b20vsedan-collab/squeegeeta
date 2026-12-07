//! Which playback device the title's sound goes to (Squeegeeta).
//!
//! The title asks the host's audio device enumerator (`ole32` and
//! `mmdevapi` pass through) for the default playback device. With
//! `LARP_AUDIO_DEVICE` set to a device id as `IMMDevice::GetId` gives it
//! (`{0.0.0.00000000}.{guid}`), that question is answered with that device
//! instead, while it is plugged in; otherwise with the Windows default.
//! Every enumerator in the process shares one table of methods in
//! `mmdevapi.dll`, so the method in that table is replaced once, before
//! the title runs. Windows' own per-app setting (Settings, Volume mixer)
//! does not reach a stream opened on a device asked for by id, which is
//! why the launcher's setting did nothing before this.
//!
//! `LARP_AUDIO_VOLUME` (0-100) sets the title's volume, as the Volume
//! mixer's slider for it, on the device it gets: the process's default
//! audio session there, set each time the title asks for its device.

use std::ffi::c_void;
use std::sync::OnceLock;
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};

use windows::Win32::Media::Audio::{IAudioSessionManager, IMMDevice, IMMDeviceEnumerator, MMDeviceEnumerator};
use windows::Win32::System::Com::{CLSCTX_ALL, COINIT_MULTITHREADED, CoCreateInstance, CoInitializeEx};
use windows::core::{HRESULT, Interface};
use windows_sys::Win32::System::LibraryLoader::LoadLibraryW;
use windows_sys::Win32::System::Memory::{PAGE_READWRITE, VirtualProtect};

/// `IMMDeviceEnumerator::GetDefaultAudioEndpoint` and `GetDevice` in its table.
const GET_DEFAULT: usize = 4;
const GET_DEVICE: usize = 5;
/// `eRender`.
const RENDER: i32 = 0;

type GetDefault = unsafe extern "system" fn(*mut c_void, i32, i32, *mut *mut c_void) -> HRESULT;
type GetDevice = unsafe extern "system" fn(*mut c_void, *const u16, *mut *mut c_void) -> HRESULT;

static ORIGINAL: AtomicUsize = AtomicUsize::new(0);
static GET_DEVICE_FN: AtomicUsize = AtomicUsize::new(0);
/// The chosen device's id, NUL-terminated UTF-16, and as text.
static TARGET: OnceLock<(Vec<u16>, String)> = OnceLock::new();
static ASKED: AtomicBool = AtomicBool::new(false);
/// `LARP_AUDIO_VOLUME` as 0.0-1.0.
static VOLUME: OnceLock<f32> = OnceLock::new();
static VOLUME_SAID: AtomicBool = AtomicBool::new(false);

/// Sets the process's default session volume on the device at `device`
/// (an `IMMDevice` the caller holds) to `LARP_AUDIO_VOLUME`.
unsafe fn apply_volume(device: *mut c_void) {
    let Some(&level) = VOLUME.get() else { return };
    if device.is_null() {
        return;
    }
    // SAFETY: a live device the caller holds a reference to; COM calls with
    // parameters built here.
    let done = unsafe {
        let Some(device) = IMMDevice::from_raw_borrowed(&device) else { return };
        device
            .Activate::<IAudioSessionManager>(CLSCTX_ALL, None)
            .and_then(|m| m.GetSimpleAudioVolume(None, 0))
            .and_then(|v| v.SetMasterVolume(level, std::ptr::null()))
    };
    match done {
        Ok(()) if !VOLUME_SAID.swap(true, Ordering::Relaxed) => {
            tracing::info!(percent = (level * 100.0).round(), "audio: the title's volume set (LARP_AUDIO_VOLUME)")
        }
        Ok(()) => {}
        Err(e) => tracing::warn!(error = %e, "audio: the title's volume could not be set (LARP_AUDIO_VOLUME)"),
    }
}
static FELL_BACK: AtomicBool = AtomicBool::new(false);

unsafe extern "system" fn get_default(this: *mut c_void, flow: i32, role: i32, out: *mut *mut c_void) -> HRESULT {
    // SAFETY: both were read from the table before it was changed.
    let original: GetDefault = unsafe { std::mem::transmute(ORIGINAL.load(Ordering::Acquire)) };
    let get_device: GetDevice = unsafe { std::mem::transmute(GET_DEVICE_FN.load(Ordering::Acquire)) };
    if flow == RENDER
        && let Some((wide, text)) = TARGET.get()
    {
        // SAFETY: the caller's enumerator and out pointer, our id.
        let hr = unsafe { get_device(this, wide.as_ptr(), out) };
        if hr.is_ok() {
            if !ASKED.swap(true, Ordering::Relaxed) {
                tracing::info!(role, device = %text, "audio: the title's sound goes to the device chosen in the launcher (LARP_AUDIO_DEVICE)");
            }
            FELL_BACK.store(false, Ordering::Relaxed);
            // SAFETY: the device just written to `out`.
            unsafe { apply_volume(*out) };
            return hr;
        }
        if !FELL_BACK.swap(true, Ordering::Relaxed) {
            tracing::warn!(error = %hr, device = %text, "audio: the chosen device is not there (unplugged?); the Windows default is used");
        }
    } else if flow == RENDER && !ASKED.swap(true, Ordering::Relaxed) {
        tracing::info!(role, "audio: the title asked for the Windows default playback device");
    }
    // SAFETY: the original method with the caller's arguments.
    let hr = unsafe { original(this, flow, role, out) };
    if flow == RENDER && hr.is_ok() {
        // SAFETY: the device just written to `out`.
        unsafe { apply_volume(*out) };
    }
    hr
}

/// Replaces the enumerator's `GetDefaultAudioEndpoint` (see the module
/// notes). Call before the title runs; a failure is logged and leaves the
/// Windows default.
pub fn install() {
    let id = std::env::var("LARP_AUDIO_DEVICE").unwrap_or_default();
    let id = id.trim();
    if !id.is_empty() {
        let wide = id.encode_utf16().chain(std::iter::once(0)).collect();
        let _ = TARGET.set((wide, id.to_string()));
    }
    if let Some(v) = std::env::var("LARP_AUDIO_VOLUME").ok().and_then(|v| v.trim().parse::<f32>().ok()) {
        let _ = VOLUME.set(v.clamp(0.0, 100.0) / 100.0);
    }
    // On a thread of ours: COM's apartment on the title's threads stays theirs to choose.
    let done = std::thread::spawn(|| {
        // SAFETY: COM on this thread of ours, never uninitialized (the enumerator is kept).
        unsafe {
            let _ = CoInitializeEx(None, COINIT_MULTITHREADED);
            // Keeps mmdevapi.dll, and the table, loaded for good.
            let name: Vec<u16> = "mmdevapi.dll\0".encode_utf16().collect();
            LoadLibraryW(name.as_ptr());
            let devices: IMMDeviceEnumerator = CoCreateInstance(&MMDeviceEnumerator, None, CLSCTX_ALL)
                .map_err(|e| format!("no device enumerator: {e}"))?;
            let table = *(devices.as_raw() as *const *mut usize);
            let slot = table.add(GET_DEFAULT);
            GET_DEVICE_FN.store(*table.add(GET_DEVICE), Ordering::Release);
            ORIGINAL.store(*slot, Ordering::Release);
            let mut was = 0;
            if VirtualProtect(slot.cast(), size_of::<usize>(), PAGE_READWRITE, &mut was) == 0 {
                return Err(format!("table not writable: {}", std::io::Error::last_os_error()));
            }
            slot.write_volatile(get_default as *const () as usize);
            VirtualProtect(slot.cast(), size_of::<usize>(), was, &mut was);
            std::mem::forget(devices);
            Ok::<(), String>(())
        }
    })
    .join();
    match done {
        Ok(Ok(())) => match TARGET.get() {
            Some((_, text)) => tracing::info!(device = %text, "audio: playback device chosen (LARP_AUDIO_DEVICE)"),
            None => tracing::debug!("audio: the Windows default playback device is used"),
        },
        Ok(Err(e)) => tracing::warn!("audio: the playback device cannot be chosen ({e}); the Windows default is used"),
        Err(_) => tracing::warn!("audio: the playback device cannot be chosen; the Windows default is used"),
    }
}
