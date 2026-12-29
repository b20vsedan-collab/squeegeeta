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
const POLL: Duration = Duration::from_millis(50);
const EASE_SECONDS: f32 = 0.07;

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
    let target = fresh(inbox.try_lock().ok().and_then(|v| *v), now);
    EASED.try_lock().map_or(ZERO, |mut eased| {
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
        for bad in [
            "{}",
            r#"{"sq_wheelie_view":"NaN,0,0"}"#,
            r#"{"sq_wheelie_view":"0.5,0.5,0"}"#,
            r#"{"sq_wheelie_view":"0.1,0,0,1"}"#,
            r#"{"sq_wheelie_view":null}"#,
        ] {
            assert_eq!(parse(bad), None);
        }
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
