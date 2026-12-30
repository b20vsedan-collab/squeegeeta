//! Opt-in mailbox from the local Twelve O'Clock pose script. Never read a
//! file on the viewport thread or change the title's own camera frame.
use std::fs;
use std::path::PathBuf;
use std::sync::{Mutex, OnceLock};
use std::thread;
use std::time::{Duration, Instant, SystemTime};

type Vec3 = [f32; 3];
const ZERO: Vec3 = [0.0; 3];
const EXPIRES: Duration = Duration::from_millis(700);
const POLL: Duration = Duration::from_millis(25);
/// Each of two stages. One stage alone follows the script's 15 steps a second with
/// a kink at every step, which reads as a shaking view.
const EASE_SECONDS: f32 = 0.06;
/// The lean of the view that is left when it is levelled fully, degrees.
const LEAN_LEFT: f32 = 10.0;

#[derive(Clone, Copy)]
struct Sample {
    value: Vec3,
    /// How much of the camera's lean to take out, 0 to 1.
    level: f32,
    at: Instant,
}

static INBOX: OnceLock<Mutex<Option<Sample>>> = OnceLock::new();
static EASED: Mutex<Eased> = Mutex::new(Eased {
    first: [0.0; 4],
    value: [0.0; 4],
    at: None,
});

// VISE writes this exact string key into its own JSON object. The rest of
// that object's user settings are irrelevant and must never be modified here.
fn parse(text: &str) -> Option<(Vec3, f32)> {
    let (_, rest) = text.split_once("\"sq_wheelie_view\"")?;
    let rest = rest
        .trim_start()
        .strip_prefix(':')?
        .trim_start()
        .strip_prefix('"')?;
    let (values, _) = rest.split_once('"')?;
    let mut items = values.split(',');
    let v = [
        items.next()?.parse::<f32>().ok()?,
        items.next()?.parse::<f32>().ok()?,
        items.next()?.parse::<f32>().ok()?,
    ];
    // A heartbeat marker forces the producer's storage API to write even
    // if a perfectly balanced pose has not moved. Keep old triples valid.
    if let Some(heartbeat) = items.next() {
        heartbeat.strip_prefix('@')?.parse::<u64>().ok()?;
    }
    let level = match items.next() {
        Some(item) => item.strip_prefix('r')?.parse::<f32>().ok()?,
        None => 0.0,
    };
    if items.next().is_some()
        || !(0.0..=1.0).contains(&level)
        || !v.iter().all(|x| x.is_finite())
        || v.iter().map(|x| x * x).sum::<f32>() > 1.101_f32.powi(2)
    {
        return None;
    }
    Some((v, level))
}

fn fresh(sample: Option<Sample>, now: Instant) -> [f32; 4] {
    sample
        .filter(|s| now.saturating_duration_since(s.at) <= EXPIRES)
        .map_or([0.0; 4], |s| [s.value[0], s.value[1], s.value[2], s.level])
}

struct Eased {
    first: [f32; 4],
    value: [f32; 4],
    at: Option<Instant>,
}
impl Eased {
    fn step(&mut self, active: bool, target: [f32; 4], now: Instant) -> [f32; 4] {
        if !active {
            self.at = None;
            self.first = [0.0; 4];
            self.value = [0.0; 4];
        } else {
            let dt = self
                .at
                .replace(now)
                .map_or(0.016, |at| now.saturating_duration_since(at).as_secs_f32())
                .min(0.25);
            let part = 1.0 - (-dt / EASE_SECONDS).exp();
            let ease = |from: f32, to: f32| {
                let next = from + (to - from) * part;
                if (next - to).abs() < 0.0001 { to } else { next }
            };
            self.first = std::array::from_fn(|i| ease(self.first[i], target[i]));
            self.value = std::array::from_fn(|i| ease(self.value[i], self.first[i]));
        }
        self.value
    }
}

pub(crate) fn enabled() -> bool {
    INBOX.get().is_some()
}

/// The script has the rider up in a wheelie now, or had a moment ago.
pub(crate) fn posing() -> bool {
    INBOX
        .get()
        .and_then(|inbox| *inbox.lock().unwrap_or_else(|e| e.into_inner()))
        .is_some_and(|s| s.at.elapsed() <= EXPIRES)
}

/// The way to the rider's eyes, metres, and how much of the lean to take out.
pub(crate) fn offset(active: impl FnOnce() -> bool) -> (Vec3, f32) {
    const NOTHING: [f32; 4] = [0.0; 4];
    let Some(inbox) = INBOX.get() else {
        return (ZERO, 0.0);
    };
    let now = Instant::now();
    let sample = inbox.try_lock().ok().map(|v| *v);
    let v = EASED.try_lock().map_or(NOTHING, |mut eased| {
        // A rare concurrent file-poll lock must not be interpreted as
        // a vanished pose (and make the view twitch toward zero).
        let target = sample.map_or(eased.first, |v| fresh(v, now));
        // No extra seat or camera-state lookups outside an active stance.
        if target == NOTHING && eased.value == NOTHING {
            eased.at = None;
            return NOTHING;
        }
        eased.step(active(), target, now)
    });
    ([v[0], v[1], v[2]], v[3])
}

fn dot(a: Vec3, b: Vec3) -> f32 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}
fn cross(a: Vec3, b: Vec3) -> Vec3 {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}

/// The camera frame's three axes are taken to be right, forward and up. Before that
/// is relied on, the title's own level cameras have to show it: their right axis is
/// horizontal while they look a little up or down.
#[derive(Default)]
pub(crate) struct Layout {
    seen: u32,
    against: u32,
}
impl Layout {
    pub(crate) const fn new() -> Self {
        Self { seen: 0, against: 0 }
    }
    pub(crate) fn known(&self) -> bool {
        self.seen >= 90 && self.against * 20 < self.seen
    }
    pub(crate) fn look(&mut self, [right, forward, up]: [Vec3; 3]) {
        if self.known() {
            return;
        }
        if right[2].abs() < 0.01 && forward[2].abs() > 0.03 && up[2] > 0.3 {
            self.seen += 1;
        } else if right[2].abs() > 0.03 && (forward[2].abs() < 0.004 || up[2].abs() < 0.004) {
            self.against += 1;
        }
    }
}

/// Where the look is held, degrees over and under the horizon.
const LOOK_UP: f32 = 4.0;
const LOOK_DOWN: f32 = -25.0;

/// How high a rider keeps looking when the bike would have the view at `angle`: free
/// within the road ahead, a little past it at most (a hand's breadth up, half as far down).
fn held(angle: f32) -> f32 {
    let (up, down) = (LOOK_UP.to_radians(), LOOK_DOWN.to_radians());
    if angle > up {
        up + 0.1 * (1.0 - (-(angle - up) / 0.5).exp())
    } else if angle < down {
        down + (angle - down) * 0.5
    } else {
        angle
    }
}

/// The camera's axes with its lean over the road taken out and its look held on the
/// road ahead, both by `share`. The title hangs its first-person camera on the bike: up
/// on the back wheel a slight lean threw the horizon 40 degrees and more over and back
/// within a second, and the view went up with the front wheel and came down with it.
pub(crate) fn levelled([right, forward, up]: [Vec3; 3], share: f32) -> Option<[Vec3; 3]> {
    let near = |a: f32, b: f32| (a - b).abs() < 0.01;
    let made = cross(right, forward);
    if share <= 0.0
        || !(near(dot(right, right), 1.0) && near(dot(forward, forward), 1.0) && near(dot(right, forward), 0.0))
        || !(0..3).all(|i| near(made[i], up[i]))
    {
        return None;
    }
    let share = share.min(1.0);
    // The way it looks over the ground. Looking steeply up that says little, and past
    // straight up it is backwards: then it is the way the top of the view leans from.
    let flat = forward[0].hypot(forward[1]);
    let over = [forward[0] * up[2] - up[0] * forward[2], forward[1] * up[2] - up[1] * forward[2]];
    let across = over[0].hypot(over[1]);
    let steep = if up[2] < 0.0 && forward[2] > 0.5 { 1.0 } else { ((0.5 - flat) / 0.2).clamp(0.0, 1.0) };
    let steep = if across < 0.2 { 0.0 } else { steep * steep * (3.0 - 2.0 * steep) * share };
    let mut way = [0.0f32; 2];
    for i in 0..2 {
        way[i] = if flat > 1e-4 { forward[i] / flat * (1.0 - steep) } else { 0.0 }
            + if steep > 0.0 { over[i] / across * steep } else { 0.0 };
    }
    let size = way[0].hypot(way[1]);
    if size < 0.1 {
        return None; // straight up or down with nothing to tell the way by
    }
    let way = [way[0] / size, way[1] / size, 0.0];
    let level = [way[1], -way[0], 0.0];
    let angle = forward[2].atan2(forward[0] * way[0] + forward[1] * way[1]);
    let above = |angle: f32| [-way[0] * angle.sin(), -way[1] * angle.sin(), angle.cos()];
    let lean = dot(right, above(angle)).atan2(dot(right, level));
    let limit = LEAN_LEFT.to_radians();
    let left = lean + ((lean * 0.25).clamp(-limit, limit) - lean) * share;
    let angle = angle + (held(angle) - angle) * share;
    let above = above(angle);
    let (sin, cos) = left.sin_cos();
    Some([
        std::array::from_fn(|i| level[i] * cos + above[i] * sin),
        [way[0] * angle.cos(), way[1] * angle.cos(), angle.sin()],
        std::array::from_fn(|i| above[i] * cos - level[i] * sin),
    ])
}

pub(crate) fn start() {
    let Some(path) = std::env::var_os("LARP_WHEELIE_VIEW_FILE").map(PathBuf::from) else {
        return;
    };
    start_path(path);
}

fn start_path(path: PathBuf) {
    if INBOX.set(Mutex::new(None)).is_err() {
        return;
    }
    // Ignore any value left by a crash or by an earlier game session.
    let started = SystemTime::now();
    let _ = thread::Builder::new()
        .name("wheelie-view".into())
        .spawn(move || {
            let mut previous = None;
            loop {
                if let Ok(info) = fs::metadata(&path)
                    && let Ok(modified) = info.modified()
                    && modified >= started
                    && Some(modified) != previous
                    && info.len() <= 65536
                    && let Ok(text) = fs::read_to_string(&path)
                {
                    previous = Some(modified);
                    let value = parse(&text).map(|(value, level)| Sample {
                        value,
                        level,
                        at: Instant::now(),
                    });
                    if let Some(inbox) = INBOX.get()
                        && let Ok(mut slot) = inbox.lock()
                    {
                        *slot = value;
                    }
                }
                thread::sleep(POLL);
            }
        });
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn accepts_only_bounded_finite_triples() {
        assert_eq!(
            parse(r#"{"settings":{"on":true},"sq_wheelie_view":"-0.2,0.05,0.14"}"#),
            Some(([-0.2, 0.05, 0.14], 0.0))
        );
        assert_eq!(
            parse(r#"{"sq_wheelie_view":"-0.2,0.05,0.14,@12345"}"#),
            Some(([-0.2, 0.05, 0.14], 0.0))
        );
        assert_eq!(
            parse(r#"{"sq_wheelie_view":"-0.2,0.05,0.14,@12345,r0.80"}"#),
            Some(([-0.2, 0.05, 0.14], 0.8))
        );
        for bad in [
            r#"{"sq_wheelie_view":"0.1,0,0,@123,r1.5"}"#,
            r#"{"sq_wheelie_view":"0.1,0,0,@123,rNaN"}"#,
            "{}",
            r#"{"sq_wheelie_view":"NaN,0,0"}"#,
            r#"{"sq_wheelie_view":"0.8,0.8,0"}"#,
            r#"{"sq_wheelie_view":"0.1,0,0,1"}"#,
            r#"{"sq_wheelie_view":null}"#,
            r#"{"sq_wheelie_view":"0.1,0,0,@bad"}"#,
            r#"{"sq_wheelie_view":"0.1,0,0,@123,0"}"#,
        ] {
            assert_eq!(parse(bad), None);
        }
    }
    #[test]
    fn an_interrupted_script_expires() {
        let now = Instant::now();
        let s = Some(Sample {
            value: [0.2, 0.0, 0.0],
            level: 0.5,
            at: now,
        });
        assert_eq!(fresh(s, now + Duration::from_millis(500)), [0.2, 0.0, 0.0, 0.5]);
        assert_eq!(fresh(s, now + Duration::from_millis(701)), [0.0; 4]);
    }
    #[test]
    fn actual_file_mailbox_updates_only_the_eligible_camera() {
        let path = std::env::temp_dir().join(format!(
            "squeegeeta-wheelie-view-{}-{}.json",
            std::process::id(),
            SystemTime::now().duration_since(SystemTime::UNIX_EPOCH).unwrap().as_nanos()
        ));
        start_path(path.clone());
        thread::sleep(Duration::from_millis(25));
        fs::write(&path, r#"{"settings":{"on":true},"sq_wheelie_view":"-0.1,0,0.3,@100"}"#).unwrap();
        let deadline = Instant::now() + Duration::from_secs(2);
        while Instant::now() < deadline {
            if let Some(sample) = INBOX.get().unwrap().lock().unwrap().as_ref()
                && sample.value == [-0.1, 0.0, 0.3]
            {
                break;
            }
            thread::sleep(Duration::from_millis(10));
        }
        assert_eq!(offset(|| false).0, ZERO);
        let first = offset(|| true).0;
        assert!(first[0] < 0.0 && first[2] > 0.0);
        assert_eq!(offset(|| false).0, ZERO);
        fs::write(&path, r#"{"settings":{"on":true},"sq_wheelie_view":"0.1,0,0.2,@200"}"#).unwrap();
        let deadline = Instant::now() + Duration::from_secs(2);
        while Instant::now() < deadline {
            if let Some(sample) = INBOX.get().unwrap().lock().unwrap().as_ref()
                && sample.value == [0.1, 0.0, 0.2]
            {
                break;
            }
            thread::sleep(Duration::from_millis(10));
        }
        assert!(offset(|| true).0[0] > 0.0);
        assert_eq!(offset(|| false).0, ZERO);
        fs::remove_file(path).unwrap();
    }

    #[test]
    fn smooth_while_active_and_no_offset_on_camera_cut() {
        let now = Instant::now();
        let mut e = Eased { first: [0.0; 4], value: [0.0; 4], at: None };
        let to = [0.2, 0.0, 0.0, 0.8];
        let v = e.step(true, to, now);
        assert!(v[0] > 0.0 && v[0] < 0.2);
        assert_eq!(e.step(false, to, now + POLL), [0.0; 4]);
        assert_eq!(e.step(true, [0.0; 4], now + POLL), [0.0; 4]);
    }

    /// The script writes about every 66 ms, the picture is drawn every 16: the view's
    /// speed must not beat with the steps.
    #[test]
    fn a_steady_move_in_steps_is_shown_as_a_steady_move() {
        let start = Instant::now();
        let mut e = Eased { first: [0.0; 4], value: [0.0; 4], at: None };
        let (mut last, mut slow, mut fast) = (0.0, f32::MAX, 0.0f32);
        for frame in 0..180u32 {
            let ms = frame * 16;
            let step = (ms / 66 * 66) as f32 * 0.0005; // half a metre a second
            let v = e.step(true, [step, 0.0, 0.0, 0.0], start + Duration::from_millis(ms.into()))[0];
            if frame > 60 {
                slow = slow.min(v - last);
                fast = fast.max(v - last);
            }
            last = v;
        }
        assert!(fast / slow < 1.9, "{slow} {fast}");
    }

    fn camera(yaw: f32, pitch: f32, lean: f32) -> [Vec3; 3] {
        let f = [-yaw.sin() * pitch.cos(), yaw.cos() * pitch.cos(), pitch.sin()];
        let r = [yaw.cos(), yaw.sin(), 0.0];
        let u = cross(r, f);
        let (s, c) = lean.sin_cos();
        [std::array::from_fn(|i| r[i] * c + u[i] * s), f, std::array::from_fn(|i| u[i] * c - r[i] * s)]
    }

    #[test]
    fn the_horizon_is_held_and_the_look_kept() {
        for (yaw, lean) in [(0.3f32, 0.8f32), (-2.0, -0.7), (3.0, 0.2)] {
            let from = camera(yaw, 0.05, lean);
            let made = levelled(from, 1.0).unwrap();
            let want = (lean * 0.25).clamp(-LEAN_LEFT.to_radians(), LEAN_LEFT.to_radians());
            let right = camera(yaw, 0.05, want);
            for row in 0..3 {
                for i in 0..3 {
                    assert!((made[row][i] - right[row][i]).abs() < 1e-4);
                }
            }
            assert!(levelled(from, 0.0).is_none());
        }
        // Not three axes at right angles, or no horizon to hold: hands off.
        assert!(levelled([[1.0, 0.0, 0.0], [0.5, 0.5, 0.0], [0.0, 0.0, 1.0]], 1.0).is_none());
    }

    #[test]
    fn the_look_stays_on_the_road_while_the_bike_comes_up() {
        let mut last: Option<[Vec3; 3]> = None;
        for degrees in 0..=110 {
            let made = levelled(camera(0.6, (degrees as f32).to_radians(), 0.0), 1.0).unwrap();
            // Ahead, never up into the sky, upright, and without a jump on the way.
            assert!(made[1][2] < 10.5f32.to_radians().sin(), "{degrees}: {:?}", made[1]);
            assert!(made[2][2] > 0.97 && made[0][2].abs() < 1e-3);
            assert!((made[1][0] / made[1][1] - -0.6f32.tan()).abs() < 1e-3, "{degrees}: turned away");
            if let Some(last) = last {
                assert!((0..3).all(|r| (0..3).all(|i| (made[r][i] - last[r][i]).abs() < 0.03)));
            }
            last = Some(made);
        }
        // A look about within the road ahead is the player's.
        let free = levelled(camera(0.0, -0.3, 0.0), 1.0).unwrap();
        assert!((free[1][2] - (-0.3f32).sin()).abs() < 1e-4);
        // Fades in: a little share is a little change.
        let from = camera(0.2, 1.0, 0.3);
        let made = levelled(from, 0.02).unwrap();
        assert!((0..3).all(|r| (0..3).all(|i| (made[r][i] - from[r][i]).abs() < 0.04)));
        // Leant over and nearly straight up: still three axes at right angles.
        for (pitch, lean) in [(1.4f32, 0.5f32), (1.57, -0.8), (1.8, 0.4), (-1.5, 0.2)] {
            let m = levelled(camera(1.0, pitch, lean), 1.0).unwrap();
            assert!((dot(m[0], m[1])).abs() < 1e-4 && (dot(m[1], m[1]) - 1.0).abs() < 1e-4);
            assert!((0..3).all(|i| (cross(m[0], m[1])[i] - m[2][i]).abs() < 1e-4));
        }
    }

    #[test]
    fn the_axes_are_relied_on_only_once_seen() {
        let mut good = Layout::new();
        let [right, forward, up] = camera(0.4, 0.15, 0.0);
        for _ in 0..89 {
            good.look([right, forward, up]);
        }
        assert!(!good.known());
        good.look([right, forward, up]);
        assert!(good.known());
        let mut other = Layout::new();
        for _ in 0..500 {
            other.look([forward, right, up]);
        }
        assert!(!other.known());
    }
}
