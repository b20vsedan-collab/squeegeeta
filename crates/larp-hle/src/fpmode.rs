//! The console's floating point mode on the title's threads (Squeegeeta
//! 12-16, after Darner's `DARNER_DENORMALS`, git.gtahub.st/TrustNo1/Darner
//! 1b498fa8). MXCSR's flush-to-zero (results) and denormals-are-zero
//! (inputs) bits, which the console runs title code with: a Windows thread
//! starts with both off, and title code whose values decay towards zero
//! (audio tails and filters, physics and animation blends) then works on
//! denormal floats, which the processor handles 10 to 100 times slower.
//! Set on every thread a title image creates (`placement`'s
//! `CreateThread`) and on the title's main thread (`larp_loader`).
//! `LARP_DENORMALS=0` leaves the host's mode.

/// MXCSR's flush-to-zero and denormals-are-zero bits.
pub const FTZ_DAZ: u32 = 0x8000 | 0x0040;

/// Whether title threads get [`FTZ_DAZ`] (off unless `LARP_DENORMALS=1`).
pub fn on() -> bool {
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| {
        // Off by default since run 164209 (12-17): the title's own code took ~20 % more of its threads' time
        // per frame in every run with it on; `LARP_DENORMALS=1` turns it on.
        let on = std::env::var("LARP_DENORMALS").is_ok_and(|v| v.trim() == "1");
        tracing::info!(on, "title threads: denormal floats flushed to zero as on the console (LARP_DENORMALS=1 turns it on)");
        on
    })
}

/// [`FTZ_DAZ`] on for the calling thread, if [`on`].
pub fn console() {
    if on() {
        set_ftz_daz();
    }
}

/// [`FTZ_DAZ`] on for the calling thread.
pub fn set_ftz_daz() {
    #[cfg(target_arch = "x86_64")]
    {
        let mut csr = 0u32;
        // SAFETY: reads and writes this thread's SSE control word; only the
        // two denormal bits change.
        unsafe {
            std::arch::asm!("stmxcsr [{}]", in(reg) &raw mut csr, options(nostack));
            csr |= FTZ_DAZ;
            std::arch::asm!("ldmxcsr [{}]", in(reg) &raw const csr, options(nostack));
        }
    }
}
