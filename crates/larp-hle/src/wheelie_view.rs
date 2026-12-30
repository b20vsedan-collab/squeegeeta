//! Opt-in mailbox from the local Twelve O'Clock pose script. Never read a
//! file on the viewport thread or change the title's own camera frame.
//!
//! It also says when a wheelie is on (`sq_wheelie_pad`): Circle and Square then
//! pick the rider's stance, and the title, whose own Circle on a bike is a kick,
//! must not see them (`hold_buttons`, asked by the pad's reading).
use std::fs;
use std::path::PathBuf;
use std::sync::{Mutex, OnceLock};
use std::thread;
use std::time::{Duration, Instant, SystemTime};

type Vec3 = [f32; 3];
const ZERO: Vec3 = [0.0; 3];
const EXPIRES: Duration = Duration::from_millis(700);
const POLL: Duration = Duration::from_millis(50);
const EASE_SECONDS: f32 = 0.10;

#[derive(Clone, Copy)]
struct Sample {
    value: Vec3,
    at: Instant,
}

static INBOX: OnceLock<Mutex<Option<Sample>>> = OnceLock::new();
static EASED: Mutex<Eased> = Mutex::new(Eased {
    value: ZERO,
    at: None,
});

// VISE writes this exact string key into its own JSON object. The rest of
// that object's user settings are irrelevant and must never be modified here.
fn parse(text: &str) -> Option<Vec3> {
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
    if items.next().is_some()
        || !v.iter().all(|x| x.is_finite())
        || v.iter().map(|x| x * x).sum::<f32>() > 0.601_f32.powi(2)
    {
        return None;
    }
    Some(v)
}

fn fresh(sample: Option<Sample>, now: Instant) -> Vec3 {
    sample
        .filter(|s| now.saturating_duration_since(s.at) <= EXPIRES)
        .map_or(ZERO, |s| s.value)
}

// Written once a second while the wheelie is on and taken out when it ends, so
// this only matters for a script that died.
const PAD_EXPIRES: Duration = Duration::from_millis(2500);
static PAD_UNTIL: Mutex<Option<Instant>> = Mutex::new(None);
static PAD_HELD: Mutex<[u32; 8]> = Mutex::new([0; 8]);

fn pad_mark(text: &str) -> Option<u64> {
    let (_, rest) = text.split_once("\"sq_wheelie_pad\"")?;
    let rest = rest.trim_start().strip_prefix(':')?.trim_start().strip_prefix("\"@")?;
    rest.split_once('"')?.0.parse().ok()
}

/// What of `buttons` the title may see. A button still down when the wheelie ends
/// stays hidden until it is let go: it would arrive as a fresh press.
fn seen(on: bool, held: &mut u32, own: u32, buttons: u32) -> u32 {
    *held = if on { buttons & own } else { *held & buttons };
    buttons & !*held
}

/// Pad `slot`'s `buttons` without the stance's `own` buttons while a wheelie is on.
pub(crate) fn hold_buttons(slot: usize, own: u32, buttons: u32) -> u32 {
    if INBOX.get().is_none() {
        return buttons;
    }
    let on = PAD_UNTIL.lock().is_ok_and(|until| until.is_some_and(|at| Instant::now() < at));
    PAD_HELD.lock().map_or(buttons, |mut held| seen(on, &mut held[slot & 7], own, buttons))
}

struct Eased {
    value: Vec3,
    at: Option<Instant>,
}
impl Eased {
    fn step(&mut self, active: bool, target: Vec3, now: Instant) -> Vec3 {
        if !active {
            self.at = None;
            self.value = ZERO;
        } else {
            let dt = self
                .at
                .replace(now)
                .map_or(0.016, |at| now.saturating_duration_since(at).as_secs_f32())
                .min(0.25);
            let part = 1.0 - (-dt / EASE_SECONDS).exp();
            self.value = std::array::from_fn(|i| {
                let next = self.value[i] + (target[i] - self.value[i]) * part;
                if (next - target[i]).abs() < 0.0001 {
                    target[i]
                } else {
                    next
                }
            });
        }
        self.value
    }
}

pub(crate) fn enabled() -> bool {
    INBOX.get().is_some()
}

pub(crate) fn offset(active: impl FnOnce() -> bool) -> Vec3 {
    let Some(inbox) = INBOX.get() else {
        return ZERO;
    };
    let now = Instant::now();
    let sample = inbox.try_lock().ok().map(|v| *v);
    EASED.try_lock().map_or(ZERO, |mut eased| {
        // A rare concurrent file-poll lock must not be interpreted as
        // a vanished pose (and make the view twitch toward zero).
        let target = sample.map_or(eased.value, |v| fresh(v, now));
        // No extra seat or camera-state lookups outside an active stance.
        if target == ZERO && eased.value == ZERO {
            eased.at = None;
            return ZERO;
        }
        eased.step(active(), target, now)
    })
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
            let mut mark = None;
            loop {
                if let Ok(info) = fs::metadata(&path)
                    && let Ok(modified) = info.modified()
                    && modified >= started
                    && Some(modified) != previous
                    && info.len() <= 65536
                    && let Ok(text) = fs::read_to_string(&path)
                {
                    previous = Some(modified);
                    // Another key's write leaves this one as it was: only a new mark counts.
                    let now = pad_mark(&text);
                    if now != mark {
                        mark = now;
                        if let Ok(mut until) = PAD_UNTIL.lock() {
                            *until = now.map(|_| Instant::now() + PAD_EXPIRES);
                        }
                    }
                    let value = parse(&text).map(|value| Sample {
                        value,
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
            Some([-0.2, 0.05, 0.14])
        );
        assert_eq!(
            parse(r#"{"sq_wheelie_view":"-0.2,0.05,0.14,@12345"}"#),
            Some([-0.2, 0.05, 0.14])
        );
        for bad in [
            "{}",
            r#"{"sq_wheelie_view":"NaN,0,0"}"#,
            r#"{"sq_wheelie_view":"0.5,0.5,0"}"#,
            r#"{"sq_wheelie_view":"0.1,0,0,1"}"#,
            r#"{"sq_wheelie_view":null}"#,
            r#"{"sq_wheelie_view":"0.1,0,0,@bad"}"#,
            r#"{"sq_wheelie_view":"0.1,0,0,@123,0"}"#,
        ] {
            assert_eq!(parse(bad), None);
        }
    }
    #[test]
    fn the_title_never_sees_a_stance_button() {
        let (b, x, a) = (8, 16, 4);
        let mut held = 0;
        assert_eq!(seen(false, &mut held, b | x, b | a), b | a);
        assert_eq!(seen(true, &mut held, b | x, b | a), a);
        // Still down as the wheel lands: hidden until it is let go, then its own again.
        assert_eq!(seen(false, &mut held, b | x, b | x), x);
        assert_eq!(seen(false, &mut held, b | x, 0), 0);
        assert_eq!(seen(false, &mut held, b | x, b), b);
    }
    #[test]
    fn reads_the_wheelie_mark_beside_the_view() {
        assert_eq!(pad_mark(r#"{"sq_wheelie_pad":"@1200","sq_wheelie_view":"0,0,0"}"#), Some(1200));
        assert_eq!(pad_mark(r#"{"sq_wheelie_pad" : "@7"}"#), Some(7));
        assert_eq!(pad_mark(r#"{"sq_wheelie_pad":"no"}"#), None);
        assert_eq!(pad_mark("{}"), None);
    }
    #[test]
    fn an_interrupted_script_expires() {
        let now = Instant::now();
        let s = Some(Sample {
            value: [0.2, 0.0, 0.0],
            at: now,
        });
        assert_eq!(fresh(s, now + Duration::from_millis(500)), [0.2, 0.0, 0.0]);
        assert_eq!(fresh(s, now + Duration::from_millis(701)), ZERO);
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
        assert_eq!(offset(|| false), ZERO);
        let first = offset(|| true);
        assert!(first[0] < 0.0 && first[2] > 0.0);
        assert_eq!(offset(|| false), ZERO);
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
        assert!(offset(|| true)[0] > 0.0);
        assert_eq!(offset(|| false), ZERO);
        fs::remove_file(path).unwrap();
    }

    #[test]
    fn smooth_while_active_and_no_offset_on_camera_cut() {
        let now = Instant::now();
        let mut e = Eased {
            value: ZERO,
            at: None,
        };
        let v = e.step(true, [0.2, 0.0, 0.0], now);
        assert!(v[0] > 0.0 && v[0] < 0.2);
        assert_eq!(e.step(false, [0.2, 0.0, 0.0], now + POLL), ZERO);
        assert_eq!(e.step(true, ZERO, now + POLL), ZERO);
    }
}
