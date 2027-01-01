//! The gameplay camera's field of view, build 1.0.2.1 only: the settings'
//! four `fov_*` rows (third and first person, on foot and in a vehicle).
//!
//! The title keeps the frame of the camera it renders (matrix, then at
//! `+0x50` the vertical field of view in degrees, near and far), copies it
//! each tick and makes the main viewport from the copy. The one call that
//! does that is redirected and the copy's field of view widened: the
//! projection, culling, the upscaler's and frame generation's camera all
//! follow from the viewport, and the title's own frame does not get it, so
//! nothing compounds. Cutscenes and cinematic cameras are left alone.
//! The wheelie view ([`crate::wheelie_view`]) is the exception: [`Master`].
//!
//! A value chosen is the horizontal field of view at 16:9 that the title's
//! normal view ([`TITLE_VERTICAL`]) becomes; other views are widened by the
//! same factor on the tangent of the half angle, less the more the title
//! has zoomed in (none from [`ZOOM_VERTICAL`] down, a weapon's scope). A
//! choice never narrows the title's view.

use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};
use std::sync::{Mutex, PoisonError};
use std::time::Instant;

use larp_game::settings::FovView;
use larp_loader::callhook::{self, Regs};

use crate::vehicle::{self, Seat};

/// The first 16 hex digits of build 1.0.2.1's BLAKE3 hash.
const BUILD_1_0_2_1: &str = "b99f876b74d4a77f";

/// `0x144a24896: call 0x140874e80`, the viewport made from a camera frame
/// (`rcx` the viewport, `rdx` the frame).
const VIEWPORT_CALL_SITE: usize = 0x04a2_4896;
const VIEWPORT_FROM_FRAME: usize = 0x0087_4e80;
/// The vertical field of view in a camera frame, degrees (`f32`).
const FRAME_FOV: usize = 0x50;
/// The title's own camera frame, which the viewport's is a copy of. About fifty of its
/// functions read it directly, the strand hair among them: with only the copy moved, the
/// hair on the rider's arms was drawn where the title's camera would have had it, a
/// speckled haze across the view. So a wheelie's view goes into both.
const MASTER_FRAME: usize = 0x0a02_cf40;
/// The translation column of the local viewport camera matrix.
const FRAME_POSITION: usize = 0x30;

/// The title's normal gameplay field of view, vertical degrees: third person
/// on foot (49.6 read in play). First person reads about 54 on foot and 43 in
/// a vehicle, so a value chosen comes out wider or narrower there.
const TITLE_VERTICAL: f32 = 50.0;
/// At and below this the title is zoomed in: not widened.
const ZOOM_VERTICAL: f32 = 20.0;
/// No view is made wider than this, vertical degrees.
const WIDEST_VERTICAL: f32 = 130.0;
/// The time constant of the change from one view's factor to another's.
const EASE_SECONDS: f32 = 0.15;

/// The horizontal degrees chosen for each view, `f32` bits; 0 the title's.
static CHOSEN: [AtomicU32; 4] = [const { AtomicU32::new(0) }; 4];

/// RealStuntz's own choice for first person in a vehicle (its settings page), `f32` bits; 0 none.
/// While there is one it goes before the F10 row's.
static MOD_FIRST_VEHICLE: AtomicU32 = AtomicU32::new(0);

/// The width in the mod's saved file: VISE writes the key and its text value into one JSON object.
fn mod_width(text: &str) -> Option<f32> {
    let (_, rest) = text.split_once("\"realstuntz_fov\"")?;
    let rest = rest.trim_start().strip_prefix(':')?.trim_start().strip_prefix('"')?;
    let width = rest.split_once('"')?.0.parse::<f32>().ok()?;
    (60.0..=130.0).contains(&width).then_some(width)
}

/// Follows the mod's file, off the title's threads. Only when the launcher names it (RealStuntz is on).
fn follow_mod() {
    let Some(path) = std::env::var_os("LARP_REALSTUNTZ_FILE").map(std::path::PathBuf::from) else {
        return;
    };
    let _ = std::thread::Builder::new().name("realstuntz-fov".into()).spawn(move || {
        let mut previous = None;
        loop {
            if let Ok(info) = std::fs::metadata(&path)
                && let Ok(modified) = info.modified()
                && Some(modified) != previous
                && info.len() <= 65536
                && let Ok(text) = std::fs::read_to_string(&path)
            {
                previous = Some(modified);
                let bits = mod_width(&text).map_or(0, f32::to_bits);
                if MOD_FIRST_VEHICLE.swap(bits, Ordering::AcqRel) != bits {
                    tracing::info!(width = f32::from_bits(bits), "field of view: RealStuntz's width for first person in a vehicle (0: none)");
                }
            }
            std::thread::sleep(std::time::Duration::from_millis(250));
        }
    });
}

/// The degrees chosen for `view`, as bits; 0 the title's. `own` is the mod's.
fn chosen(view: FovView, own: u32) -> u32 {
    if view == FovView::FirstVehicle && own != 0 { own } else { CHOSEN[slot(view)].load(Ordering::Acquire) }
}

fn slot(view: FovView) -> usize {
    match view {
        FovView::ThirdOnFoot => 0,
        FovView::ThirdVehicle => 1,
        FovView::FirstOnFoot => 2,
        FovView::FirstVehicle => 3,
    }
}

/// The option's value for `view` (`crate::settings`); `None` the title's.
pub fn set(view: FovView, horizontal: Option<f32>) {
    CHOSEN[slot(view)].store(horizontal.map_or(0, f32::to_bits), Ordering::Release);
}

/// The factor on the tangent of the half angle that makes the title's
/// normal view `horizontal` degrees wide at 16:9; at least 1.
fn factor_of(horizontal: f32) -> f32 {
    if horizontal <= 0.0 {
        return 1.0;
    }
    let wanted = (horizontal.to_radians() / 2.0).tan() * 9.0 / 16.0;
    (wanted / (TITLE_VERTICAL.to_radians() / 2.0).tan()).max(1.0)
}

/// The title's vertical `fov` widened by `factor`.
fn widened(fov: f32, factor: f32) -> f32 {
    if factor <= 1.0 || !(1.0..WIDEST_VERTICAL).contains(&fov) {
        return fov;
    }
    let weight = ((fov - ZOOM_VERTICAL) / (TITLE_VERTICAL - ZOOM_VERTICAL)).clamp(0.0, 1.0);
    if weight == 0.0 {
        return fov;
    }
    let factor = 1.0 + (factor - 1.0) * weight;
    let wide = 2.0 * ((fov.to_radians() / 2.0).tan() * factor).atan();
    wide.to_degrees().min(WIDEST_VERTICAL)
}

fn view_of(first_person: bool, seat: Seat) -> FovView {
    match (first_person, seat != Seat::None) {
        (false, false) => FovView::ThirdOnFoot,
        (false, true) => FovView::ThirdVehicle,
        (true, false) => FovView::FirstOnFoot,
        (true, true) => FovView::FirstVehicle,
    }
}

struct Eased {
    /// The view in play last seen, held while a menu or pause is up.
    view: Option<FovView>,
    factor: f32,
    at: Option<Instant>,
}

impl Eased {
    /// The factor for this tick: eased from one view to another, at once
    /// into and out of a camera that is not ours (a cut).
    fn step(&mut self, view: Option<FovView>, wanted: f32, seconds: f32) -> f32 {
        let cut = self.view.is_none() || view.is_none();
        self.view = view;
        let part = if cut { 1.0 } else { 1.0 - (-seconds / EASE_SECONDS).exp() };
        self.factor += (wanted - self.factor) * part;
        if (self.factor - wanted).abs() < 0.001 {
            self.factor = wanted;
        }
        self.factor
    }
}

static EASED: Mutex<Eased> = Mutex::new(Eased { view: None, factor: 1.0, at: None });

/// The view the title renders now; `None` for a cutscene or cinematic
/// camera, or before the first tick in play.
fn current_view(held: Option<FovView>) -> Option<FovView> {
    if !vehicle::playing() {
        return held;
    }
    if vehicle::is_cinematic_camera_active() {
        return None;
    }
    Some(view_of(crate::firstperson::on(), vehicle::seat()))
}

fn adjusted(fov: f32) -> f32 {
    let mut eased = EASED.lock().unwrap_or_else(PoisonError::into_inner);
    let view = current_view(eased.view);
    let wanted = view.map_or(1.0, |v| factor_of(f32::from_bits(chosen(v, MOD_FIRST_VEHICLE.load(Ordering::Acquire)))));
    let now = Instant::now();
    let seconds = eased.at.replace(now).map_or(0.0, |was| now.duration_since(was).as_secs_f32());
    let factor = eased.step(view, wanted, seconds);
    widened(fov, factor)
}

/// In a wheelie, first person only: the lean mostly taken out, the look on the road.
fn hold_horizon(frame: usize, share: f32, road: [f32; 2], down: f32) {
    use crate::wheelie_view::{Layout, along, levelled};
    static LAYOUT: Mutex<Layout> = Mutex::new(Layout::new());
    static KNOWN: AtomicBool = AtomicBool::new(false);
    let known = KNOWN.load(Ordering::Relaxed);
    if known && share <= 0.0 {
        return;
    }
    // Three rows of four floats before the position (`FRAME_POSITION`).
    let rows = [0usize, 0x10, 0x20].map(|at| (frame + at) as *mut [f32; 3]);
    // SAFETY: the verified title build's local camera frame.
    let axes = rows.map(|row| unsafe { row.read_unaligned() });
    if !known {
        let mut layout = LAYOUT.lock().unwrap_or_else(PoisonError::into_inner);
        layout.look(axes);
        if layout.known() {
            KNOWN.store(true, Ordering::Relaxed);
            tracing::info!("wheelie view: the camera's axes are as expected, the horizon can be held");
        }
        return;
    }
    if let Some(made) = levelled(axes, share, down) {
        let made = along(made, road).unwrap_or(made);
        for (row, axis) in rows.into_iter().zip(made) {
            // SAFETY: as above.
            unsafe { row.write_unaligned(axis) };
        }
        static REPORTED: AtomicBool = AtomicBool::new(false);
        if !REPORTED.swap(true, Ordering::Relaxed) {
            tracing::info!(share, "wheelie view: horizon held in first person");
        }
    }
}

/// A camera frame's three axes and position, without the fourth lanes (not ours).
type Pose = [[f32; 3]; 4];

/// # Safety
/// `frame` is a camera frame of the verified title build.
unsafe fn read_pose(frame: usize) -> Pose {
    std::array::from_fn(|row| {
        // SAFETY: the caller's promise.
        unsafe { ((frame + row * 0x10) as *const [f32; 3]).read_unaligned() }
    })
}

/// # Safety
/// As [`read_pose`].
unsafe fn write_pose(frame: usize, pose: &Pose) {
    for (row, value) in pose.iter().enumerate() {
        // SAFETY: the caller's promise.
        unsafe { ((frame + row * 0x10) as *mut [f32; 3]).write_unaligned(*value) };
    }
}

/// The title's own camera frame, kept in step with the viewport's in a wheelie.
struct Master {
    /// Where it is in memory; 0 before the hook.
    at: usize,
    /// Ticks on which it was the viewport's frame exactly; relied on from [`Master::SURE`].
    same: u32,
    /// What was written into it last, and what the title had there.
    ours: Option<(Pose, Pose)>,
}

static MASTER: Mutex<Master> = Mutex::new(Master { at: 0, same: 0, ours: None });

impl Master {
    const SURE: u32 = 60;

    /// Before the view is changed: the title's own values for this tick. A title that has
    /// not written its frame since (a pause) still holds ours: taken back, or the change
    /// would be added again every tick. `None` if there is nothing to take back.
    fn before(&mut self, master: Pose, copy: Pose) -> Option<Pose> {
        if let Some((made, was)) = self.ours.take()
            && master == made
        {
            return Some(was);
        }
        self.same = if master == copy { self.same.saturating_add(1) } else if self.same < Self::SURE { 0 } else { self.same };
        None
    }

    /// After it: what the title's frame is to hold, if anything was changed.
    fn after(&mut self, was: Pose, made: Pose) -> Option<Pose> {
        if self.same < Self::SURE || made == was || !made.iter().flatten().all(|v| v.is_finite()) {
            return None;
        }
        self.ours = Some((made, was));
        Some(made)
    }
}

/// Before the viewport is made: the camera frame's field of view widened.
unsafe extern "C" fn making_viewport(regs: *mut Regs) {
    // SAFETY: `callhook`'s saved registers.
    let frame = unsafe { (*regs).rdx } as usize;
    if frame == 0 {
        return;
    }
    let at = (frame + FRAME_FOV) as *mut f32;
    // SAFETY: the call's second argument, the title's local copy of the camera frame.
    let fov = unsafe { at.read_unaligned() };
    if let Ok(made) = std::panic::catch_unwind(|| adjusted(fov))
        && made != fov
    {
        // SAFETY: as above.
        unsafe { at.write_unaligned(made) };
    }
    // The pose exports the solved head displacement, not a camera angle.
    // Preserve the native camera and existing horizon correction.
    if crate::wheelie_view::enabled() {
        let _ = std::panic::catch_unwind(|| {
            crate::clothes::note_player();
            let (delta, level, road, down) = crate::wheelie_view::offset(|| {
                crate::firstperson::on()
                    && vehicle::playing()
                    && !vehicle::is_cinematic_camera_active()
                    && vehicle::seat() == Seat::Driver
            });
            let mut master = MASTER.lock().unwrap_or_else(PoisonError::into_inner);
            // SAFETY: the title's local copy and, once hooked, its own frame.
            let mut was = unsafe { read_pose(frame) };
            if master.at != 0 {
                let own = unsafe { read_pose(master.at) };
                let back = master.before(own, was);
                static TICKS: AtomicU32 = AtomicU32::new(0);
                if TICKS.fetch_add(1, Ordering::Relaxed) == 3000 && master.same < Master::SURE {
                    tracing::warn!(?own, copy = ?was, "wheelie view: the title's own camera frame is not where it was, hair on the arms stays behind");
                }
                if let Some(back) = back {
                    static KEPT: AtomicBool = AtomicBool::new(false);
                    if !KEPT.swap(true, Ordering::Relaxed) {
                        tracing::info!("wheelie view: the title does not write its camera frame every tick; ours taken back first");
                    }
                    // SAFETY: as above.
                    unsafe {
                        write_pose(master.at, &back);
                        write_pose(frame, &back);
                    }
                    was = back;
                }
            }
            hold_horizon(frame, level, road, down);
            if delta != [0.0; 3] {
                // SAFETY: the verified title build's local camera frame.
                let pos = (frame + FRAME_POSITION) as *mut [f32; 3];
                let before = unsafe { pos.read_unaligned() };
                if before.iter().all(|v| v.is_finite()) {
                    unsafe { pos.write_unaligned(std::array::from_fn(|i| before[i] + delta[i])) };
                    // One per run, not per frame. Distinguishes a script
                    // publication from actual consumption by the viewport.
                    static REPORTED: AtomicBool = AtomicBool::new(false);
                    if !REPORTED.swap(true, Ordering::Relaxed) {
                        tracing::info!(?delta, "wheelie view: rider eye offset applied to first-person viewport");
                    }
                }
            }
            if master.at != 0 {
                // SAFETY: as above.
                let made = unsafe { read_pose(frame) };
                if let Some(made) = master.after(was, made) {
                    // SAFETY: as above; seen to be the frame the copy is made from.
                    unsafe { write_pose(master.at, &made) };
                    static SHARED: AtomicBool = AtomicBool::new(false);
                    if !SHARED.swap(true, Ordering::Relaxed) {
                        tracing::info!("wheelie view: shared with the title's own camera frame (hair on the arms follows)");
                    }
                }
            }
        });
    }
}

/// Redirects the call that makes the main viewport, if the image is build
/// 1.0.2.1 (`blake3_hex`).
///
/// # Safety
/// `base` is the mapped title image and no title thread runs yet.
pub unsafe fn install(blake3_hex: &str, base: usize) {
    if !blake3_hex.to_ascii_lowercase().starts_with(BUILD_1_0_2_1) {
        tracing::warn!("field of view: not for this build, the FOV options do nothing");
        return;
    }
    // SAFETY: the caller's promise; the bytes are checked to be that call first.
    match unsafe { callhook::redirect_call(base + VIEWPORT_CALL_SITE, base + VIEWPORT_FROM_FRAME, making_viewport) } {
        Ok(()) => {
            // SAFETY: the caller's image, of the build checked above.
            unsafe { vehicle::know_image(base) };
            MASTER.lock().unwrap_or_else(PoisonError::into_inner).at = base + MASTER_FRAME;
            follow_mod();
            crate::wheelie_view::start();
            if crate::wheelie_view::enabled() {
                // SAFETY: as above, before any title thread.
                unsafe {
                    crate::clothes::install(base);
                    crate::clutch::install(base);
                }
            }
            tracing::info!("field of view: hook installed (F10, the four FOV rows)");
        }
        Err(e) => tracing::warn!(error = %e, "field of view: not hooked, the FOV options do nothing"),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn horizontal_at_16_by_9(vertical: f32) -> f32 {
        (2.0 * ((vertical.to_radians() / 2.0).tan() * 16.0 / 9.0).atan()).to_degrees()
    }

    #[test]
    fn the_titles_normal_view_becomes_the_width_chosen() {
        for chosen in [80.0, 100.0, 120.0] {
            let made = widened(TITLE_VERTICAL, factor_of(chosen));
            assert!((horizontal_at_16_by_9(made) - chosen).abs() < 0.01, "{chosen}: {made}");
        }
    }

    #[test]
    fn the_titles_view_is_untouched_by_default_and_never_narrowed() {
        assert_eq!(widened(TITLE_VERTICAL, factor_of(0.0)), TITLE_VERTICAL);
        assert_eq!(widened(TITLE_VERTICAL, factor_of(60.0)), TITLE_VERTICAL);
    }

    #[test]
    fn a_zoomed_view_is_widened_less_and_a_scope_not_at_all() {
        let factor = factor_of(120.0);
        assert_eq!(widened(ZOOM_VERTICAL, factor), ZOOM_VERTICAL);
        assert_eq!(widened(8.0, factor), 8.0);
        let aiming = widened(35.0, factor);
        assert!(aiming > 35.0 && aiming < widened(TITLE_VERTICAL, factor), "{aiming}");
        assert!(widened(100.0, factor) <= WIDEST_VERTICAL);
    }

    #[test]
    fn the_factor_eases_between_views_and_cuts_to_a_cutscene() {
        let mut eased = Eased { view: None, factor: 1.0, at: None };
        assert_eq!(eased.step(Some(FovView::ThirdOnFoot), 1.5, 0.0), 1.5);
        let next = eased.step(Some(FovView::ThirdVehicle), 2.0, 0.016);
        assert!(next > 1.5 && next < 2.0, "{next}");
        assert_eq!(eased.step(None, 1.0, 0.016), 1.0);
    }

    #[test]
    fn the_titles_own_frame_gets_the_view_once_and_never_twice() {
        let pose = |z: f32| [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0], [10.0, 20.0, z]];
        let mut master = Master { at: 1, same: 0, ours: None };
        // Not before it was seen to be the frame the copy is made from.
        assert_eq!(master.before(pose(1.0), pose(1.0)), None);
        assert_eq!(master.after(pose(1.0), pose(1.5)), None);
        for _ in 0..Master::SURE {
            assert_eq!(master.before(pose(1.0), pose(1.0)), None);
        }
        assert_eq!(master.after(pose(1.0), pose(1.0)), None, "nothing changed, nothing written");
        assert_eq!(master.after(pose(1.0), pose(1.5)), Some(pose(1.5)));
        // The title wrote a new one: that is the base.
        assert_eq!(master.before(pose(2.0), pose(2.0)), None);
        assert_eq!(master.after(pose(2.0), pose(2.5)), Some(pose(2.5)));
        // It did not: ours is taken back, however often.
        for _ in 0..5 {
            assert_eq!(master.before(pose(2.5), pose(2.5)), Some(pose(2.0)));
            assert_eq!(master.after(pose(2.0), pose(2.5)), Some(pose(2.5)));
        }
        assert_eq!(master.after(pose(2.0), pose(f32::NAN)), None);
        // Another frame altogether is never written.
        let mut other = Master { at: 1, same: 0, ours: None };
        for _ in 0..500 {
            assert_eq!(other.before(pose(7.0), pose(1.0)), None);
        }
        assert_eq!(other.after(pose(1.0), pose(1.5)), None);
    }

    #[test]
    fn the_mods_width_is_read_and_is_for_first_person_in_a_vehicle_only() {
        assert_eq!(mod_width(r#"{"feel4":{"turn":55},"realstuntz_fov":"105","settings":{"fov":105}}"#), Some(105.0));
        assert_eq!(mod_width("{\n  \"realstuntz_fov\": \"80\"\n}"), Some(80.0));
        for none in ["{}", r#"{"realstuntz_fov":"0"}"#, r#"{"realstuntz_fov":"NaN"}"#, r#"{"realstuntz_fov":"500"}"#, r#"{"realstuntz_fov":"10"#] {
            assert_eq!(mod_width(none), None, "{none}");
        }
        let own = 105f32.to_bits();
        assert_eq!(chosen(FovView::FirstVehicle, own), own);
        assert_eq!(chosen(FovView::FirstOnFoot, own), 0);
        assert_eq!(chosen(FovView::ThirdVehicle, own), 0);
        assert_eq!(chosen(FovView::FirstVehicle, 0), 0);
    }

    #[test]
    fn each_view_has_its_own_slot() {
        assert_eq!(view_of(false, Seat::None), FovView::ThirdOnFoot);
        assert_eq!(view_of(false, Seat::Passenger), FovView::ThirdVehicle);
        assert_eq!(view_of(true, Seat::None), FovView::FirstOnFoot);
        assert_eq!(view_of(true, Seat::AircraftPilot), FovView::FirstVehicle);
        let slots = [FovView::ThirdOnFoot, FovView::ThirdVehicle, FovView::FirstOnFoot, FovView::FirstVehicle].map(slot);
        assert_eq!(slots, [0, 1, 2, 3]);
    }
}
