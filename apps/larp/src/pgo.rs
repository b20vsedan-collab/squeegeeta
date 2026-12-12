//! Squeegeeta: the profile-guided optimisation's training build (feature
//! `pgo-gen`, built with `-Cprofile-generate`). The process ends by
//! `TerminateProcess`, so the profiler runtime's write at exit never runs:
//! its counts are written out every 30 s and set back to zero, into a file
//! named with `%m` (`LLVM_PROFILE_FILE`, set by the launcher), which the
//! runtime merges into what the file already holds.

unsafe extern "C" {
    fn __llvm_profile_write_file() -> i32;
    fn __llvm_profile_reset_counters();
}

/// Starts the thread that writes the counts.
pub fn start() {
    let _ = std::thread::Builder::new().name("larp-pgo".into()).spawn(|| {
        tracing::info!("profile-guided optimisation: a training build; its counts are written every 30 s");
        loop {
            std::thread::sleep(std::time::Duration::from_secs(30));
            // SAFETY: the profiler runtime's own entry points, linked into
            // a `-Cprofile-generate` build (which this feature asks for).
            let written = unsafe { __llvm_profile_write_file() };
            if written == 0 {
                // SAFETY: as above; counts written are merged into the file.
                unsafe { __llvm_profile_reset_counters() };
            } else {
                tracing::warn!(written, "profile-guided optimisation: the counts could not be written");
            }
        }
    });
}
