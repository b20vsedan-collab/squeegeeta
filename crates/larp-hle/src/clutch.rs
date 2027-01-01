//! Rev bomb: while the local wheelie script (StuntzMode) says L1 is held, the
//! clutch of the bike the player rides is open. The engine revs with the gas,
//! nothing of it reaches the wheel and nothing brakes, unlike the title's own
//! rev on the e-brake, which takes the bike's speed and drops the wheel.
//!
//! Each step the title works out the clutch (RVA `0x519c470`), then the torque
//! that goes through it (`0x5199b70`, its first argument the transmission).
//! Before that second call the clutch is set the way the title itself leaves it
//! with no gear in; once L1 is let go the title closes it in its own time.
//!
//! The script's word comes through [`crate::wheelie_view`]'s mailbox; nothing is
//! hooked without that, in another build, or where the bytes are not that call.
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::LazyLock;
use std::time::{Duration, Instant};

use larp_loader::callhook::{self, Regs};

/// `call 0x145199b70` in the title's step of a vehicle's engine and gears.
const SITE: usize = 0x0519_b7a7;
const TORQUE: usize = 0x0519_9b70;
/// In the transmission: whose it is, how far the clutch is closed (the pedal, the
/// plates, and where they are going), and whether it slips.
const CLOSED: [usize; 3] = [0x54, 0x58, 0x60];
const SLIPS: usize = 0x6C;
const HANDLE: usize = 0x9C;
/// The script says it again every quarter of a second while the button is held.
const EXPIRES: Duration = Duration::from_millis(700);

static START: LazyLock<Instant> = LazyLock::new(Instant::now);
/// Until when the clutch is held, ms since [`START`]; 0: it is not.
static UNTIL: AtomicU64 = AtomicU64::new(0);
static TOLD: AtomicBool = AtomicBool::new(false);

fn now() -> u64 {
    START.elapsed().as_millis() as u64
}

/// Whether the script says the clutch is held.
pub(crate) fn hold(on: bool) {
    UNTIL.store(if on { now() + EXPIRES.as_millis() as u64 } else { 0 }, Ordering::Release);
}

fn held() -> bool {
    let until = UNTIL.load(Ordering::Acquire);
    until != 0 && now() <= until
}

/// # Safety
/// `gears` is the title's transmission.
unsafe fn open(gears: *mut u8) {
    // SAFETY: the caller's promise.
    unsafe {
        for place in CLOSED {
            gears.add(place).cast::<f32>().write_unaligned(0.0);
        }
        gears.add(SLIPS).write(1);
    }
}

/// Every vehicle's step comes through here: nothing but one look while L1 is up.
unsafe extern "C" fn torque(regs: *mut Regs) {
    if !held() {
        return;
    }
    let _ = std::panic::catch_unwind(|| {
        let Some(mine) = crate::vehicle::driven() else { return };
        // SAFETY: the saved registers; the title has just used both pointers itself.
        unsafe {
            let gears = (*regs).rcx as *mut u8;
            let of = gears.cast::<*const u8>().read_unaligned();
            if gears.is_null() || of.is_null() || of.add(HANDLE).cast::<u32>().read_unaligned() != mine {
                return;
            }
            open(gears);
        }
        if !TOLD.swap(true, Ordering::Relaxed) {
            tracing::info!("rev bomb: the clutch of the player's bike is open");
        }
    });
}

/// # Safety
/// `base` is the mapped image of build 1.0.2.1 and no title thread runs yet.
pub(crate) unsafe fn install(base: usize) {
    // SAFETY: the caller's promise; the bytes are checked to be that call first.
    match unsafe { callhook::redirect_call(base + SITE, base + TORQUE, torque) } {
        Ok(()) => tracing::info!("rev bomb: ready"),
        Err(e) => tracing::warn!(error = %e, "rev bomb: not hooked, L1 does nothing in a wheelie"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn the_clutch_opens_and_nothing_else_changes() {
        let mut gears = [0x3Fu8; 0x100];
        // SAFETY: larger than every place written.
        unsafe { open(gears.as_mut_ptr()) };
        for (i, b) in gears.iter().enumerate() {
            let expected = match i {
                0x54..0x5C | 0x60..0x64 => 0,
                0x6C => 1,
                _ => 0x3F,
            };
            assert_eq!(*b, expected, "{i:#x}");
        }
        hold(true);
        assert!(held());
        hold(false);
        assert!(!held());
    }
}
