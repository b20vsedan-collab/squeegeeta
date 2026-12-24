use std::fmt;
use std::sync::atomic::{AtomicBool, AtomicU8, AtomicU32, AtomicU64, Ordering::Relaxed};
use std::sync::{Mutex, MutexGuard, OnceLock};

pub const DWELL_PRESENTS: u64 = 120;
pub const SETTLE_TOKENS: u32 = 8;
pub const CONFIRM_FRAMES: u32 = 3;
pub const MIXED_LIMIT: u32 = 32;
pub const SHORT_FALLS: u32 = 3;
pub const DEFAULT_KEEP: u16 = 0x444;
pub const KEEP_BITS: u16 = 0xfff;
const RING: usize = 4;

pub const OPAQUE: u64 = 0xfd83_93c7_f4e0_e3da;
pub const WATER: u64 = 0x0494_59e0_c78e_0d50;
pub const WATER_SSR: u64 = 0x1127_6d0c_8bbe_180a;
pub const CULL: u64 = 0x03e3_e267_83a5_799b;
pub const MATERIAL: u64 = 0xf0c9_1b4d_2578_f5bf;
pub const PROGRAMS: [u64; 5] = [OPAQUE, WATER, WATER_SSR, CULL, MATERIAL];
const EVERY_FRAME: [u64; 2] = [OPAQUE, MATERIAL];

/// The bit of one of the five programs in the row masks: its place in `PROGRAMS`, zero for any other program.
pub const fn program_bit(program: u64) -> u8 {
    let mut index = 0;
    while index < PROGRAMS.len() {
        if PROGRAMS[index] == program {
            return 1 << index;
        }
        index += 1;
    }
    0
}

pub const RESOLVE: u64 = 0x4031_c6c0_5fa7_ec48;
pub const WATER_RESOLVE: u64 = 0x441c_0b39_40dd_fa2d;
pub const ALPHA_RESOLVE: u64 = 0x1069_ceb5_74bc_92ca;
pub const SSR_VARIANT: u64 = 0x7168_dd78_1ca7_efb9;
pub const COMPUTE_TRACE: u64 = 0x6338_1c32_50b2_87fa;
pub const SPATIAL_FILTER: u64 = 0xff6f_df23_ce0b_9048;
pub const STOCK_ONLY: [u64; 6] = [
    0x7188_3e40_620a_567a,
    0x6547_aeee_f562_cc81,
    0xac0a_990d_1e41_00f9,
    0x3499_2f2b_65a7_89a5,
    0x6fad_2980_c277_4c90,
    0xdce0_85c0_7b94_14b6,
];

/// What a compute program means to the raw chain when it dispatches.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Role {
    Prepass,
    Cull,
    Resolve,
    Water,
    Alpha,
    StockOnly,
    SsrVariant,
    ComputeTrace,
    ComputeForm,
    Sibling,
}

/// The stock-only list after `+hash` and `-hash` amendments separated by commas; a bare hash adds.
pub fn amend_stock_only(listed: &[u64], amendments: &str) -> Result<Vec<u64>, String> {
    let mut list = listed.to_vec();
    for word in amendments.split(',').map(str::trim).filter(|word| !word.is_empty()) {
        let (remove, digits) = match word.strip_prefix('-') {
            Some(digits) => (true, digits),
            None => (false, word.strip_prefix('+').unwrap_or(word)),
        };
        let hash = (digits.len() == 16)
            .then(|| u64::from_str_radix(digits, 16).ok())
            .flatten()
            .ok_or_else(|| word.chars().filter(char::is_ascii_alphanumeric).take(17).collect::<String>())?;
        list.retain(|listed| *listed != hash);
        if !remove {
            list.push(hash);
        }
    }
    Ok(list)
}

pub fn role_in(program: u64, stock_only: &[u64]) -> Option<Role> {
    if stock_only.contains(&program) {
        return Some(Role::StockOnly);
    }
    match program {
        OPAQUE => Some(Role::Prepass),
        CULL => Some(Role::Cull),
        RESOLVE => Some(Role::Resolve),
        WATER_RESOLVE => Some(Role::Water),
        ALPHA_RESOLVE => Some(Role::Alpha),
        SSR_VARIANT => Some(Role::SsrVariant),
        COMPUTE_TRACE => Some(Role::ComputeTrace),
        SPATIAL_FILTER => Some(Role::ComputeForm),
        other if PROGRAMS.contains(&other) => Some(Role::Sibling),
        _ => None,
    }
}

/// How the title drives the raw state on this boot: `Hooks` asks `issue_token` once per frame and obeys it, `Full` asks and
/// stays stock whatever the answer, `Beer` is raw on every frame and never asks.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum TitleMode {
    Hooks,
    Full,
    Beer,
}

impl TitleMode {
    const ALL: [Self; 3] = [Self::Hooks, Self::Full, Self::Beer];

    /// The hook bits a complete report of this mode carries: both where the title asks per frame, none where it never asks.
    pub const fn hooks(self) -> u8 {
        match self {
            Self::Hooks | Self::Full => ArmReport::ALL_HOOKS,
            Self::Beer => 0,
        }
    }
}

impl fmt::Display for TitleMode {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Self::Hooks => "hooks",
            Self::Full => "full",
            Self::Beer => "beer",
        })
    }
}

/// What the title-state owner checked and placed for a raw boot: one bit per matched site
/// (bit 0 is site 1), one bit per placed hook (bit 0 the frame hook, bit 1 the tracing stub) and the title mode.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct ArmReport {
    pub sites: u8,
    pub hooks: u8,
    pub title: TitleMode,
    pub reason: &'static str,
}

impl ArmReport {
    pub const ALL_SITES: u8 = 0x7f;
    pub const ALL_HOOKS: u8 = 0b11;

    /// Whether every site matched and the placed hooks are exactly those of the title mode.
    pub fn complete(&self) -> bool {
        self.sites == Self::ALL_SITES && self.hooks == self.title.hooks()
    }

    fn bits(self) -> u32 {
        u32::from(self.sites) | u32::from(self.hooks) << 8 | (self.title as u32) << 16
    }

    fn from_bits(bits: u32) -> Self {
        let title = TitleMode::ALL.into_iter().find(|title| *title as u32 == bits >> 16).unwrap_or(TitleMode::Hooks);
        Self { sites: bits as u8, hooks: (bits >> 8) as u8, title, reason: "ok" }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Mode {
    Off,
    Arm,
    Wanted,
}

pub fn parse_mode(value: Option<&str>) -> Mode {
    match value.map(str::trim) {
        Some("1") => Mode::Wanted,
        Some(text) if text.eq_ignore_ascii_case("arm") => Mode::Arm,
        _ => Mode::Off,
    }
}

/// Why a keep mask cannot be used.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum KeepError {
    NotHex12,
    AllZero,
    NeedsDiagnostics,
}

impl fmt::Display for KeepError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Self::NotHex12 => "not_12_bit_hex",
            Self::AllZero => "all_zero",
            Self::NeedsDiagnostics => "needs_diagnostics_build",
        })
    }
}

pub fn parse_keep(text: &str) -> Result<u16, KeepError> {
    let text = text.trim();
    let digits = text.strip_prefix("0x").or_else(|| text.strip_prefix("0X")).unwrap_or(text);
    if digits.is_empty() || digits.len() > 3 || !digits.bytes().all(|digit| digit.is_ascii_hexdigit()) {
        return Err(KeepError::NotHex12);
    }
    match u16::from_str_radix(digits, 16) {
        Ok(0) => Err(KeepError::AllZero),
        Ok(mask) => Ok(mask & KEEP_BITS),
        Err(_) => Err(KeepError::NotHex12),
    }
}

/// A deliberate failure for a negative control.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Fault {
    Energy,
    Tint,
    Stamp,
    Sibling { prefix: u64, digits: u32 },
}

pub fn parse_fault(text: &str) -> Option<Fault> {
    match text.trim() {
        "energy" => Some(Fault::Energy),
        "tint" => Some(Fault::Tint),
        "stamp" => Some(Fault::Stamp),
        other => {
            let hex = other.strip_prefix("sibling:")?;
            let digits = u32::try_from(hex.len()).ok().filter(|digits| (1..=16).contains(digits))?;
            let prefix = u64::from_str_radix(hex, 16).ok().filter(|_| hex.bytes().all(|b| b.is_ascii_hexdigit()))?;
            Some(Fault::Sibling { prefix, digits })
        }
    }
}

fn faulted(fault: Option<Fault>, hash: u64, result: SiblingResult) -> SiblingResult {
    match fault {
        Some(Fault::Sibling { prefix, digits }) if hash >> (64 - 4 * digits) == prefix => Err(Refusal::Fault),
        _ => result,
    }
}

pub fn parse_guides(text: &str) -> Option<bool> {
    match text.trim().to_ascii_lowercase().as_str() {
        "surfaces" => Some(true),
        "off" | "none" | "0" | "false" => Some(false),
        _ => None,
    }
}

pub fn parse_switch(text: &str) -> Option<bool> {
    match text.trim() {
        "1" => Some(true),
        "0" => Some(false),
        _ => None,
    }
}

/// The per-frame settings every raw consumer reads from the token, so one frame never mixes two.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Knobs {
    pub keep: u16,
    pub guides: bool,
    pub specmv: bool,
}

impl Knobs {
    pub const BOOT: Self = Self { keep: DEFAULT_KEEP, guides: true, specmv: false };

    pub fn from_env(diagnostics: bool, keep: Option<&str>, guides: Option<&str>, specmv: Option<&str>) -> (Self, Option<KeepError>) {
        use super::guides::surfaces::{GuidePolicy, boot_guide_policy};

        let asked = keep.map(parse_keep);
        let guides = boot_guide_policy(true, guides) == GuidePolicy::Surfaces;
        if !diagnostics {
            let refused = match asked {
                Some(Ok(mask)) if mask != Self::BOOT.keep => Some(KeepError::NeedsDiagnostics),
                Some(Err(why)) => Some(why),
                _ => None,
            };
            return (Self { guides, ..Self::BOOT }, refused);
        }
        let knobs = Self {
            keep: asked.and_then(Result::ok).unwrap_or(Self::BOOT.keep),
            guides,
            specmv: specmv.and_then(parse_switch).unwrap_or(Self::BOOT.specmv),
        };
        (knobs, asked.and_then(Result::err))
    }

    /// Without diagnostics, a live request may only repeat the boot settings.
    fn selectable(self, diagnostics: bool, request: Request) -> bool {
        diagnostics
            || (request.keep.is_none_or(|keep| keep == self.keep)
                && request.guides.is_none_or(|guides| guides == self.guides)
                && request.specmv.is_none_or(|specmv| specmv == self.specmv))
    }
}

/// One hot-swap request for the raw chain, staged whole; `None` leaves a setting as it is.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Request {
    pub wanted: Option<bool>,
    pub keep: Option<u16>,
    pub guides: Option<bool>,
    pub specmv: Option<bool>,
}

impl Request {
    fn over(self, earlier: Self) -> Self {
        Self {
            wanted: self.wanted.or(earlier.wanted),
            keep: self.keep.or(earlier.keep),
            guides: self.guides.or(earlier.guides),
            specmv: self.specmv.or(earlier.specmv),
        }
    }
}

/// Why a hot-swap request for the raw chain was refused whole.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum StageRefusal {
    NotArmed,
    Diagnostics,
    TitleFull,
    TitleBeer,
}

impl fmt::Display for StageRefusal {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Self::NotArmed => "not_armed",
            Self::Diagnostics => "diagnostics",
            Self::TitleFull => "title_full",
            Self::TitleBeer => "title_beer",
        })
    }
}

/// The stock-or-raw decision for one title frame, keyed by the title's reflection frame counter.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Token {
    pub title_frame: u32,
    pub serial: u16,
    pub raw: bool,
    pub issued: bool,
    pub knobs: Knobs,
}

impl Token {
    pub const STOCK: Self = Self { title_frame: 0, serial: 0, raw: false, issued: false, knobs: Knobs { keep: 0, guides: false, specmv: false } };

    pub fn pack(self) -> u64 {
        u64::from(self.title_frame)
            | u64::from(self.serial) << 32
            | u64::from(self.knobs.keep & KEEP_BITS) << 48
            | u64::from(self.knobs.guides) << 60
            | u64::from(self.knobs.specmv) << 61
            | u64::from(self.raw) << 62
            | u64::from(self.issued) << 63
    }

    pub fn unpack(word: u64) -> Self {
        Self {
            title_frame: word as u32,
            serial: (word >> 32) as u16,
            raw: word >> 62 & 1 == 1,
            issued: word >> 63 == 1,
            knobs: Knobs { keep: (word >> 48) as u16 & KEEP_BITS, guides: word >> 60 & 1 == 1, specmv: word >> 61 & 1 == 1 },
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum HostPass {
    Energy,
    Water,
    Alpha,
    Distance,
}

impl HostPass {
    pub const ALL: [Self; 4] = [Self::Energy, Self::Water, Self::Alpha, Self::Distance];

    pub fn name(self) -> &'static str {
        match self {
            Self::Energy => "energy",
            Self::Water => "water",
            Self::Alpha => "alpha",
            Self::Distance => "distance",
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Refusal {
    CachedOnly,
    Abi(&'static str),
    NoDxil,
    PsoRefused,
    BoundOther,
    SameAsStock,
    NoSlot,
    Fault,
}

impl fmt::Display for Refusal {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::CachedOnly => f.write_str("cached_only"),
            Self::Abi(field) => write!(f, "abi:{field}"),
            Self::NoDxil => f.write_str("no_dxil"),
            Self::PsoRefused => f.write_str("pso_refused"),
            Self::BoundOther => f.write_str("bound_other"),
            Self::SameAsStock => f.write_str("same_as_stock"),
            Self::NoSlot => f.write_str("no_slot"),
            Self::Fault => f.write_str("fault"),
        }
    }
}

pub type SiblingResult = Result<(), Refusal>;

struct Shown(SiblingResult);

impl fmt::Display for Shown {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self.0 {
            Ok(()) => f.write_str("ok"),
            Err(refusal) => refusal.fmt(f),
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Taint {
    TokenMismatch,
    TitleDisobeyed,
    Stamp,
    SsrVariant,
    Binding,
    Unverified,
    Unevaluated,
    Split,
    Refused(&'static str),
}

impl fmt::Display for Taint {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::TokenMismatch => f.write_str("token_mismatch"),
            Self::TitleDisobeyed => f.write_str("title_disobeyed"),
            Self::Stamp => f.write_str("stamp"),
            Self::SsrVariant => f.write_str("ssr_variant"),
            Self::Binding => f.write_str("binding"),
            Self::Unverified => f.write_str("unverified"),
            Self::Unevaluated => f.write_str("unevaluated"),
            Self::Split => f.write_str("split"),
            Self::Refused(why) => why
                .chars()
                .map(|c| if c.is_ascii_alphanumeric() { c } else { '_' })
                .try_for_each(|c| fmt::Write::write_char(f, c)),
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Piece {
    HostPso(HostPass),
    Sibling(u64, Refusal),
    Keep(u16, Refusal),
    OwnCompactionOff,
    Unconfirmed,
    Refusing(Taint),
}

impl fmt::Display for Piece {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::HostPso(pass) => write!(f, "host_pso:{}", pass.name()),
            Self::Sibling(hash, refusal) => write!(f, "sibling:{hash:016x}:{refusal}"),
            Self::Keep(mask, refusal) => write!(f, "keep:{mask:03x}:{refusal}"),
            Self::OwnCompactionOff => f.write_str("own_compaction_off"),
            Self::Unconfirmed => f.write_str("unconfirmed"),
            Self::Refusing(taint) => write!(f, "refusing:{taint}"),
        }
    }
}

/// Why a token is stock; `None` on a raw token.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Reason {
    None,
    NotArmed,
    NotWanted,
    SiblingPending,
    NotReady(Piece),
    RrBroken,
    RrNotDenoising,
    RrRefused,
    StampPending,
    Tainted(Taint),
    Dwell,
    Confirming,
}

impl Reason {
    fn automatic(self) -> bool {
        matches!(self, Self::NotReady(_) | Self::RrBroken | Self::RrNotDenoising | Self::RrRefused | Self::Tainted(_))
    }
}

impl fmt::Display for Reason {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::None => f.write_str("none"),
            Self::NotArmed => f.write_str("not_armed"),
            Self::NotWanted => f.write_str("not_wanted"),
            Self::SiblingPending => f.write_str("sibling_pending"),
            Self::NotReady(piece) => write!(f, "not_ready:{piece}"),
            Self::RrBroken => f.write_str("rr_broken"),
            Self::RrNotDenoising => f.write_str("rr_not_denoising"),
            Self::RrRefused => f.write_str("rr_refused"),
            Self::StampPending => f.write_str("stamp_pending"),
            Self::Tainted(taint) => write!(f, "tainted:{taint}"),
            Self::Dwell => f.write_str("dwell"),
            Self::Confirming => f.write_str("confirming"),
        }
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
struct Ledger {
    host: [Option<bool>; 4],
    siblings: [Option<SiblingResult>; 5],
    keeps: Vec<(u16, SiblingResult)>,
    refused: Option<Piece>,
}

impl Ledger {
    const fn new() -> Self {
        Self { host: [None; 4], siblings: [None; 5], keeps: Vec::new(), refused: None }
    }

    fn host(&mut self, pass: HostPass, made: bool) {
        self.host[pass as usize] = Some(made);
        if !made {
            self.refused.get_or_insert(Piece::HostPso(pass));
        }
    }

    fn unavailable(&mut self, piece: Piece) {
        self.refused = Some(piece);
    }

    fn retry(&mut self) -> bool {
        let retried = matches!(self.refused, Some(Piece::Unconfirmed | Piece::Refusing(_)));
        if retried {
            self.refused = None;
        }
        retried
    }

    fn sibling(&mut self, hash: u64, keep: u16, boot_keep: u16, result: SiblingResult) {
        if hash == CULL {
            match self.keeps.iter_mut().find(|(mask, _)| *mask == keep) {
                Some((_, kept)) => *kept = kept.and(result),
                None => self.keeps.push((keep, result)),
            }
            if let (true, Err(refusal)) = (keep == boot_keep, result) {
                self.refused.get_or_insert(Piece::Sibling(hash, refusal));
            }
            return;
        }
        let Some(index) = PROGRAMS.iter().position(|program| *program == hash) else {
            return;
        };
        let kept = &mut self.siblings[index];
        *kept = Some(kept.unwrap_or(Ok(())).and(result));
        if let Err(refusal) = result {
            self.refused.get_or_insert(Piece::Sibling(hash, refusal));
        }
    }

    fn keep(&self, keep: u16) -> Option<SiblingResult> {
        self.keeps.iter().find(|(mask, _)| *mask == keep).map(|(_, result)| *result)
    }

    fn readiness(&self, keep: u16) -> Reason {
        if let Some(piece) = self.refused {
            return Reason::NotReady(piece);
        }
        if let Some(pass) = HostPass::ALL.into_iter().find(|pass| self.host[*pass as usize] != Some(true)) {
            return Reason::NotReady(Piece::HostPso(pass));
        }
        match self.keep(keep) {
            Some(Ok(())) => {}
            Some(Err(refusal)) => return Reason::NotReady(Piece::Keep(keep, refusal)),
            None => return Reason::SiblingPending,
        }
        let made = |hash: u64| PROGRAMS.iter().position(|program| *program == hash).and_then(|index| self.siblings[index]) == Some(Ok(()));
        if EVERY_FRAME.into_iter().all(made) { Reason::None } else { Reason::SiblingPending }
    }

    fn siblings_made(&self, keep: u16) -> u32 {
        let others = self.siblings.iter().filter(|kept| **kept == Some(Ok(()))).count() as u32;
        others + u32::from(self.keep(keep) == Some(Ok(())))
    }

    fn host_made(&self) -> u32 {
        self.host.iter().filter(|made| **made == Some(true)).count() as u32
    }
}

/// What the title thread samples once per token.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Inputs {
    pub presents: u64,
    pub rr_denoising: bool,
    pub rr_broken: bool,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum TokenCheck {
    Match,
    Lagged,
    Mismatch,
}

/// What one upscaler evaluate needs from the chain and owes it back.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Eval {
    pub raw: bool,
    pub reset: bool,
}

impl Eval {
    pub const STOCK: Self = Self { raw: false, reset: false };
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Counters {
    pub raw_tokens: u64,
    pub stock_tokens: u64,
    pub transitions: u64,
    pub falls: u64,
    pub tainted_frames: u64,
    pub token_mismatches: u64,
    pub token_lags: u64,
    pub raw_frames_without_rr: u64,
    pub own_resets: u64,
    pub mixed_frames: u64,
    pub compute_form_frames: u64,
    pub dither_splits: u64,
    pub dither_transition_splits: u64,
    pub dither_value_misses: u64,
    pub dither_keyed: u64,
    pub dither_guessed: u64,
    /// Where the newest token stood at dither time against the token of the prepass that followed: one behind, same, one ahead, two ahead, anything else.
    pub dither_lead: [u64; 5],
    pub unreadable_binds: u64,
    /// Frames a boot whose title holds the raw state bound stock, each one a shown mix.
    pub held_title_stock_frames: u64,
}

impl Counters {
    pub const ZERO: Self = Self {
        raw_tokens: 0,
        stock_tokens: 0,
        transitions: 0,
        falls: 0,
        tainted_frames: 0,
        token_mismatches: 0,
        token_lags: 0,
        raw_frames_without_rr: 0,
        own_resets: 0,
        mixed_frames: 0,
        compute_form_frames: 0,
        dither_splits: 0,
        dither_transition_splits: 0,
        dither_value_misses: 0,
        dither_keyed: 0,
        dither_guessed: 0,
        dither_lead: [0; 5],
        unreadable_binds: 0,
        held_title_stock_frames: 0,
    };
}

/// What the render path saw of one title frame.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Sight {
    Prepass,
    Resolve,
    StockOnly,
    SsrVariant,
    PartialTrace,
    ComputeForm,
    Blocked,
    Sibling,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Seen {
    prepass: bool,
    resolve: bool,
    stock_only: bool,
    partial: bool,
    compute_form: bool,
    blocked: bool,
    evaluated: bool,
    judged: bool,
    programs: u8,
    siblings: u8,
    epoch: u64,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Dither {
    token: Token,
    newest: u16,
    transition: bool,
    by_value: bool,
    sibling: bool,
}

impl Seen {
    const fn new(epoch: u64) -> Self {
        Self { prepass: false, resolve: false, stock_only: false, partial: false, compute_form: false, blocked: false, evaluated: false, judged: false, programs: 0, siblings: 0, epoch }
    }

    fn any(self) -> bool {
        self.prepass || self.resolve || self.stock_only || self.partial || self.compute_form || self.blocked
    }

    fn clean(self) -> bool {
        self.prepass && self.resolve && !self.stock_only && !self.partial && !self.blocked
    }
}

/// The app-frame sequence is independent of title counters and generated presents.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) struct BootFrame {
    pub generation: u64,
    pub sequence: u64,
    pub id: u64,
    pub token: Token,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
struct BeerPasses {
    programs: u8,
    siblings: u8,
    rays: bool,
    energy: u32,
    layers: u32,
    layer_attempts: u32,
}

impl BeerPasses {
    fn ready(self) -> bool {
        self.energy == 1 && EVERY_FRAME.into_iter().all(|program| self.siblings & program_bit(program) != 0)
    }

    fn note(&mut self, note: BootNote) -> Option<Taint> {
        match note {
            BootNote::Dispatch { program, sibling } => {
                let bit = program_bit(program);
                self.programs |= bit;
                if !sibling {
                    return Some(Taint::Refused(crate::rrraw::SIBLING_ABSENT));
                }
                self.siblings |= bit;
            }
            BootNote::Producer(Producer::Rays) => self.rays = true,
            BootNote::Producer(Producer::Energy) if self.rays => self.energy += 1,
            BootNote::Producer(Producer::Energy) => {
                return Some(Taint::Refused("opaque ray words did not submit before the energy resolve"));
            }
            BootNote::Producer(Producer::Layer { recorded }) => {
                self.layer_attempts += 1;
                self.layers += u32::from(recorded);
            }
        }
        None
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct BeerWork {
    frame: BootFrame,
    recorded: BeerPasses,
    completed: BeerPasses,
    hit: bool,
    reconstructed: bool,
    stamp: Option<bool>,
    stamp_logged: Option<(bool, bool, u32, u32)>,
    pending_reports: usize,
    failure: Option<Taint>,
}

impl BeerWork {
    fn evaluated(self) -> bool {
        self.hit && self.reconstructed && self.failure.is_none()
    }

    fn raw(self) -> bool {
        self.evaluated() && self.completed.ready() && self.stamp == Some(true) && self.pending_reports == 0
    }

    fn present_row(self) -> Row {
        let engaged = self.raw();
        let ready = if self.pending_reports == 0 { self.completed.ready() } else { self.recorded.ready() };
        let reason = if let Some(failure) = self.failure {
            Reason::Tainted(failure)
        } else if engaged {
            Reason::None
        } else if self.evaluated() && ready && self.stamp != Some(false) {
            Reason::StampPending
        } else {
            Reason::RrRefused
        };
        Row {
            token: self.frame.token.raw,
            reason,
            programs_seen: self.recorded.programs,
            siblings_mask: self.recorded.siblings,
            siblings_bound: self.recorded.siblings.count_ones(),
            energy_dispatches: self.recorded.energy,
            layer_dispatches: self.recorded.layers,
            hit_bound: self.hit,
            stamp_mismatch: u32::from(self.stamp == Some(false)),
            frames_without_rr: u32::from(!self.reconstructed),
            engaged,
            tainted: u32::from(self.failure.is_some()),
            taint: self.failure,
            ..Row::UNARMED
        }
    }

    fn layer_counts(&self) -> (u32, u32) {
        (self.completed.layers, self.completed.layer_attempts)
    }

    /// Logs this frame's verdict once it is known. A session answers the same thing thirty times a second: only a verdict
    /// that is not the one `said` last is worth a line, the others are left to the debug level.
    fn log_stamp_verdict(&mut self, said: &mut Option<Verdict>) {
        if let Some(matched) = self.stamp && self.pending_reports == 0 {
            let raw = self.raw();
            let (layers_ok, layers_attempted) = self.layer_counts();
            let verdict = (matched, raw, layers_ok, layers_attempted);
            if self.stamp_logged.replace(verdict) == Some(verdict) {
                return;
            }
            macro_rules! say {
                ($level:ident) => {
                    tracing::$level!(
                        frame = self.frame.sequence, generation = self.frame.generation,
                        serial = self.frame.id, matched, raw, energy = self.completed.energy,
                        layers_ok, layers_attempted,
                        hit = self.hit, reconstructed = self.reconstructed, siblings = self.completed.siblings,
                        rays = self.completed.rays, energy_recorded = self.recorded.energy, programs = self.completed.programs,
                        failure = ?self.failure,
                        "LARP_RR_RAW_STAMP_VERDICT"
                    )
                };
            }
            let verdict = Verdict { matched, raw, failure: self.failure };
            if said.replace(verdict) == Some(verdict) { say!(debug) } else { say!(info) }
        }
    }
}

/// What a frame's stamp came to, without the counts that move from frame to frame.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Verdict {
    matched: bool,
    raw: bool,
    failure: Option<Taint>,
}

struct Beer {
    generation: u64,
    next_id: u64,
    reset_pending: bool,
    frames: std::collections::VecDeque<BeerWork>,
    reports: std::collections::VecDeque<BootReport>,
    said: Option<Verdict>,
}

struct BootReport {
    frame: BootFrame,
    note: BootNote,
    count: Option<(crate::host::QueueFence, super::indirect::Count)>,
}

#[derive(Clone, Copy)]
pub(crate) enum BootNote {
    Dispatch { program: u64, sibling: bool },
    Producer(Producer),
}

impl Beer {
    const fn new() -> Self {
        Self {
            generation: 1, next_id: 0, reset_pending: true, said: None,
            frames: std::collections::VecDeque::new(), reports: std::collections::VecDeque::new(),
        }
    }

    fn frame(&mut self, sequence: u64, knobs: Knobs) -> BootFrame {
        self.frame_in(self.generation, sequence, knobs)
    }

    fn frame_in(&mut self, generation: u64, sequence: u64, knobs: Knobs) -> BootFrame {
        if let Some(work) = self.frames.iter().rev()
            .find(|work| work.frame.sequence == sequence && work.frame.generation == generation)
        {
            return work.frame;
        }
        self.next_id += 1;
        let token = Token {
            title_frame: sequence as u32,
            serial: self.next_id as u16,
            raw: true,
            issued: true,
            knobs,
        };
        let frame = BootFrame { generation, sequence, id: self.next_id, token };
        self.frames.retain(|work| work.frame.sequence.saturating_add(64) >= sequence);
        self.frames.push_back(BeerWork {
            frame, recorded: BeerPasses::default(), completed: BeerPasses::default(),
            hit: false, reconstructed: false, stamp: None, stamp_logged: None, pending_reports: 0, failure: None,
        });
        frame
    }

    fn poll_reports(&mut self) {
        while let Some(next) = self.reports.front() {
            let ran = match &next.count {
                Some((fence, count)) => {
                    if crate::host::capture_completed(fence.queue) < fence.value {
                        break;
                    }
                    count.nonempty()
                }
                None => Some(true),
            };
            let report = self.reports.pop_front().unwrap();
            let Some(work) = self.frames.iter_mut().find(|work| work.frame == report.frame) else { continue };
            work.pending_reports -= 1;
            if ran.is_none() {
                work.failure.get_or_insert(Taint::Refused("the raw indirect count readback failed"));
            }
            if ran == Some(true) && let Some(failure) = work.completed.note(report.note) {
                work.failure.get_or_insert(failure);
            }
            work.log_stamp_verdict(&mut self.said);
        }
    }

    fn completed_stamp(&mut self, id: u64, matched: bool) -> Option<&mut BeerWork> {
        let work = self.frames.iter_mut().find(|work| work.frame.id == id)?;
        work.stamp = Some(work.stamp.unwrap_or(true) && matched);
        if !matched {
            work.failure.get_or_insert(Taint::Stamp);
        }
        Some(work)
    }

    fn work(&mut self, frame: BootFrame) -> Option<&mut BeerWork> {
        self.frames.iter_mut().find(|work| work.frame == frame)
    }
}

static BEER: Mutex<Beer> = Mutex::new(Beer::new());

fn beer() -> MutexGuard<'static, Beer> {
    BEER.lock().unwrap_or_else(|poisoned| poisoned.into_inner())
}

pub(crate) fn boot_mode() -> bool {
    BEER_BOOT.load(Relaxed)
}

pub(crate) fn boot_surfaces() -> bool {
    boot_mode() && boot_knobs().guides
}

pub(crate) fn boot_frame() -> Option<BootFrame> {
    boot_mode().then(|| beer().frame(crate::queue::presented() + 1, boot_knobs()))
}

pub(crate) fn boot_generation() -> u64 {
    beer().generation
}

pub(crate) fn reset_boot_generation() {
    if boot_mode() {
        let mut beer = beer();
        beer.generation += 1;
        beer.reset_pending = true;
        super::guides::surfaces::clear();
    }
}

pub(crate) fn boot_eval_reset() -> bool {
    std::mem::take(&mut beer().reset_pending)
}

fn submitted_boot_frame(beer: &mut Beer, frame: BootFrame) -> BootFrame {
    beer.frame_in(frame.generation, crate::queue::presented() + 1, frame.token.knobs)
}

#[derive(Clone, Copy)]
pub(crate) enum Producer {
    Rays,
    Energy,
    Layer { recorded: bool },
}

/// Credit native work in submission order. A GPU-driven count contributes only
/// after its fence completes and the exact count proves work was dispatched.
pub(crate) fn boot_note(list: &crate::host::HostList, frame: BootFrame, note: BootNote) {
    let count = super::indirect::condition();
    list.after_signal(move |fence| {
        if fence.queue != crate::queues::GRAPHICS || fence.value == u64::MAX {
            return;
        }
        let mut beer = beer();
        let frame = submitted_boot_frame(&mut beer, frame);
        if let Some(work) = beer.work(frame) {
            let _ = work.recorded.note(note);
            work.pending_reports += 1;
            beer.reports.push_back(BootReport { frame, note, count: count.map(|count| (fence, count)) });
            beer.poll_reports();
        }
    });
}

pub(crate) fn boot_producer(list: &crate::host::HostList, frame: BootFrame, producer: Producer) {
    boot_note(list, frame, BootNote::Producer(producer));
}

pub(crate) fn poll_boot_reports() {
    if boot_mode() {
        beer().poll_reports();
    }
}

pub(crate) fn boot_refused(frame: BootFrame, why: &'static str) {
    if let Some(work) = beer().work(frame) {
        work.failure.get_or_insert(Taint::Refused(why));
    }
}

pub(crate) fn boot_evaluated(frame: BootFrame, hit: bool, reconstructed: bool, submitted: bool) {
    let mut beer = beer();
    let frame = if submitted { submitted_boot_frame(&mut beer, frame) } else { frame };
    if let Some(work) = beer.work(frame) {
        work.hit = hit;
        work.reconstructed = reconstructed;
    }
    if !(hit && reconstructed) && frame.generation == beer.generation {
        beer.reset_pending = true;
    }
}

pub(crate) fn stamp_serial(serial: u16) -> u64 {
    if boot_mode()
        && let Some(work) = beer().frames.iter().rev().find(|work| work.frame.token.serial == serial)
    {
        return work.frame.id;
    }
    u64::from(serial)
}

/// The recorded evaluate may have started before the previous present. Associate
/// the stamp readback with the app frame the command list actually entered.
pub(crate) fn submitted_stamp_serial(serial: u64) -> u64 {
    if boot_mode() {
        let mut beer = beer();
        if let Some(frame) = beer.frames.iter().find(|work| work.frame.id == serial).map(|work| work.frame) {
            return submitted_boot_frame(&mut beer, frame).id;
        }
    }
    serial
}

pub(crate) fn stamped(serial: u64, matched: bool) {
    if boot_mode() {
        let mut beer = beer();
        let mut said = beer.said;
        if let Some(work) = beer.completed_stamp(serial, matched) {
            // The original present may already have logged while its fence was pending.
            work.log_stamp_verdict(&mut said);
        }
        beer.said = said;
        return;
    }
    if matched {
        return;
    }
    let serial = serial as u16;
    let mut chain = chain();
    let slot = usize::from(serial) % RING;
    if !chain.ring[slot].raw || chain.ring[slot].serial != serial {
        return;
    }
    chain.seen[slot].blocked = true;
    if chain.shown_token == Some(chain.ring[slot]) {
        chain.shown = Some((false, Reason::Tainted(Taint::Stamp)));
    }
    let tainted = chain.current.serial == serial && chain.taint(Taint::Stamp);
    drop(chain);
    count_taint(Taint::Stamp, tainted);
}

#[derive(Clone, Debug, PartialEq, Eq)]
struct Chain {
    armed: bool,
    title: TitleMode,
    diagnostics: bool,
    staged: Option<Request>,
    wanted: bool,
    knobs: Knobs,
    boot_keep: u16,
    keep_asked: Option<u16>,
    keep_refused: Option<(u16, Refusal)>,
    ledger: Ledger,
    broken: bool,
    dwell_until: Option<u64>,
    fall_pending: Option<Reason>,
    ring: [Token; RING],
    seen: [Seen; RING],
    judged: Option<Taint>,
    asked: bool,
    epoch: u64,
    clean_run: u32,
    mixed_run: u32,
    raw_run: u32,
    short_falls: u32,
    confirm: u32,
    serial: u16,
    frame: u64,
    current: Token,
    reason: Reason,
    last_reason: Reason,
    streak: u32,
    reset_pending: bool,
    reset_in_eval: bool,
    evaluating: Option<u16>,
    shown: Option<(bool, Reason)>,
    shown_token: Option<Token>,
    dither: Option<Dither>,
    dither_by_guess: bool,
    consumed: Option<Token>,
    prepass_frame: u64,
    resolved_frame: u64,
    frame_tainted: bool,
    falls: Vec<(Reason, u64)>,
    counters: Counters,
}

impl Chain {
    const fn new() -> Self {
        Self {
            armed: false,
            title: TitleMode::Hooks,
            diagnostics: cfg!(feature = "diagnostics"),
            staged: None,
            wanted: false,
            knobs: Knobs::BOOT,
            boot_keep: DEFAULT_KEEP,
            keep_asked: None,
            keep_refused: None,
            ledger: Ledger::new(),
            broken: false,
            dwell_until: None,
            fall_pending: None,
            ring: [Token::STOCK; RING],
            seen: [Seen::new(0); RING],
            judged: None,
            asked: false,
            epoch: 0,
            clean_run: 0,
            mixed_run: 0,
            raw_run: 0,
            short_falls: 0,
            confirm: CONFIRM_FRAMES,
            serial: 0,
            frame: 0,
            current: Token::STOCK,
            reason: Reason::NotArmed,
            last_reason: Reason::NotArmed,
            streak: 0,
            reset_pending: false,
            reset_in_eval: false,
            evaluating: None,
            shown: None,
            shown_token: None,
            dither: None,
            dither_by_guess: false,
            consumed: None,
            prepass_frame: 0,
            resolved_frame: 0,
            frame_tainted: false,
            falls: Vec::new(),
            counters: Counters::ZERO,
        }
    }

    fn arm(&mut self, armed: bool, wanted: bool, knobs: Knobs) {
        self.armed = armed;
        self.wanted = armed && wanted;
        self.knobs = knobs;
        self.boot_keep = knobs.keep;
        self.reason = if armed { Reason::NotWanted } else { Reason::NotArmed };
        self.last_reason = self.reason;
    }

    fn stage(&mut self, request: Request) -> Result<(), StageRefusal> {
        if let Some(refusal) = self.probe().refusal(request) {
            return Err(refusal);
        }
        if let Some(keep) = request.keep {
            self.keep_refused = None;
            self.keep_asked = (self.knobs.keep != keep).then_some(keep);
        }
        self.staged = Some(self.staged.map_or(request, |earlier| request.over(earlier)));
        Ok(())
    }

    fn publish(&mut self) {
        let Some(request) = self.staged else {
            return;
        };
        if let Some(keep) = request.keep.filter(|keep| *keep != self.knobs.keep) {
            match self.ledger.keep(keep) {
                None => return,
                Some(Err(refusal)) => {
                    self.keep_refused = Some((keep, refusal));
                    self.keep_asked = None;
                    self.staged = None;
                    return;
                }
                Some(Ok(())) => self.knobs.keep = keep,
            }
        }
        self.keep_asked = None;
        self.staged = None;
        self.knobs.guides = request.guides.unwrap_or(self.knobs.guides);
        self.knobs.specmv = request.specmv.unwrap_or(self.knobs.specmv);
        if let Some(wanted) = request.wanted {
            self.set_wanted(wanted).ok();
        }
    }

    fn standing(&mut self, inputs: Inputs) -> Reason {
        if !self.armed {
            return Reason::NotArmed;
        }
        if !self.wanted {
            return Reason::NotWanted;
        }
        let readiness = self.ledger.readiness(self.knobs.keep);
        if readiness != Reason::None {
            return readiness;
        }
        if self.broken {
            return Reason::RrBroken;
        }
        if !inputs.rr_denoising {
            return Reason::RrNotDenoising;
        }
        self.fall_pending.take().unwrap_or(Reason::None)
    }

    fn decide(&mut self, inputs: Inputs) -> Reason {
        self.broken |= inputs.rr_broken;
        let standing = self.standing(inputs);
        if standing == Reason::NotWanted || standing == Reason::NotArmed {
            self.dwell_until = None;
            self.fall_pending = None;
            return standing;
        }
        if standing.automatic() && (self.asked || self.dwell_until.is_some()) {
            self.dwell_until = Some(inputs.presents + DWELL_PRESENTS);
        }
        if standing != Reason::None {
            return standing;
        }
        match self.dwell_until {
            Some(until) if inputs.presents < until => Reason::Dwell,
            _ => {
                self.dwell_until = None;
                Reason::None
            }
        }
    }

    fn count_fall(&mut self, cause: Reason) {
        self.counters.falls += 1;
        if let Reason::Tainted(taint) = cause {
            self.short_falls = if self.raw_run < SETTLE_TOKENS { self.short_falls + 1 } else { 1 };
            if self.short_falls >= SHORT_FALLS {
                self.ledger.unavailable(Piece::Refusing(taint));
            }
        }
        match self.falls.iter_mut().find(|(reason, _)| *reason == cause) {
            Some((_, count)) => *count += 1,
            None => self.falls.push((cause, 1)),
        }
    }

    fn judge(&mut self, slot: usize) {
        let (token, seen) = (self.ring[slot], self.seen[slot]);
        if !token.issued || seen.judged {
            return;
        }
        self.seen[slot].judged = true;
        if !seen.any() {
            return;
        }
        if !seen.clean() {
            self.counters.mixed_frames += 1;
        }
        if seen.clean() && seen.compute_form {
            self.counters.compute_form_frames += 1;
        }
        if token.raw {
            let taint = match seen {
                _ if seen.clean() && seen.evaluated => return,
                _ if seen.clean() => Taint::Unevaluated,
                Seen { resolve: true, prepass: false, stock_only: false, partial: false, .. } => Taint::Unverified,
                _ => Taint::TitleDisobeyed,
            };
            if self.taint(taint) {
                self.judged = Some(taint);
            }
        } else if self.asked && seen.epoch == self.epoch {
            self.clean_run = if seen.clean() { self.clean_run.saturating_add(1) } else { 0 };
            self.mixed_run = if seen.clean() { 0 } else { self.mixed_run + 1 };
            if self.mixed_run >= MIXED_LIMIT {
                self.ledger.unavailable(Piece::Unconfirmed);
            }
        }
    }

    fn slot_of(&self, observed: u32) -> Option<usize> {
        (0..RING)
            .filter(|slot| self.ring[*slot].issued && self.ring[*slot].title_frame == observed)
            .min_by_key(|slot| self.serial.wrapping_sub(self.ring[*slot].serial))
    }

    fn token_of(&self, observed: Option<u32>) -> Token {
        observed.and_then(|observed| self.slot_of(observed)).map_or(self.current, |slot| self.ring[slot])
    }

    fn sight(&mut self, observed: Option<u32>, sight: Sight) -> Token {
        if !self.current.issued {
            return Token::STOCK;
        }
        let slot = match observed {
            Some(observed) => self.slot_of(observed),
            None => Some(usize::from(self.current.serial) % RING),
        };
        let Some(slot) = slot else {
            self.counters.token_mismatches += 1;
            self.taint(Taint::TokenMismatch);
            return Token::STOCK;
        };
        let seen = &mut self.seen[slot];
        match sight {
            Sight::Prepass => seen.prepass = true,
            Sight::Resolve => seen.resolve = true,
            Sight::StockOnly | Sight::SsrVariant => seen.stock_only = true,
            Sight::PartialTrace => seen.partial = true,
            Sight::ComputeForm => seen.compute_form = true,
            Sight::Blocked => seen.blocked = true,
            Sight::Sibling => {}
        }
        self.ring[slot]
    }

    fn frame_of(&self, token: Token) -> u64 {
        self.frame.wrapping_sub(u64::from(self.serial.wrapping_sub(token.serial)))
    }

    fn ring_values(&self) -> [Option<u32>; RING] {
        std::array::from_fn(|back| {
            let token = self.ring[usize::from(self.serial.wrapping_sub((RING - 1 - back) as u16)) % RING];
            token.issued.then_some(token.title_frame)
        })
    }

    fn issue(&mut self, title_frame: u32, inputs: Inputs) -> Token {
        let was = self.current;
        let same_entry = was.issued && was.title_frame == title_frame;
        if !same_entry {
            self.judge(usize::from(self.serial.wrapping_add(1)) % RING);
            self.publish();
        }
        let reason = self.decide(inputs);
        let asked = reason == Reason::None;
        if asked != self.asked {
            self.asked = asked;
            self.epoch = self.epoch.wrapping_add(1);
            self.clean_run = 0;
            self.mixed_run = 0;
        }
        let reason = if asked && self.clean_run < self.confirm { Reason::Confirming } else { reason };
        let raw = reason == Reason::None;
        if same_entry && was.raw == raw && was.knobs == self.knobs {
            self.reason = reason;
            if !raw {
                self.last_reason = reason;
            }
            return was;
        }
        if was.raw && !raw && reason != Reason::NotWanted {
            self.count_fall(reason);
        }
        if same_entry {
            self.judge(usize::from(self.serial.wrapping_add(1)) % RING);
            self.ring[usize::from(was.serial) % RING] = Token::STOCK;
            self.seen[usize::from(was.serial) % RING] = Seen::new(self.epoch);
        }
        self.serial = self.serial.wrapping_add(1);
        self.frame += 1;
        self.raw_run = if raw { self.raw_run.saturating_add(1) } else { 0 };
        let token = Token { title_frame, serial: self.serial, raw, issued: true, knobs: self.knobs };
        let changed = was.issued && (was.raw != raw || (raw && was.knobs != token.knobs));
        if changed {
            self.counters.transitions += 1;
            self.reset_pending = true;
            self.streak = 1;
        } else {
            self.streak = self.streak.saturating_add(1);
        }
        if raw {
            self.counters.raw_tokens += 1;
        } else {
            self.counters.stock_tokens += 1;
            self.counters.held_title_stock_frames += u64::from(self.title == TitleMode::Beer && !same_entry);
            self.last_reason = reason;
        }
        self.ring[usize::from(self.serial) % RING] = token;
        self.seen[usize::from(self.serial) % RING] = Seen::new(self.epoch);
        self.current = token;
        self.reason = reason;
        self.frame_tainted = false;
        token
    }

    #[cfg(test)]
    fn self_issue(&mut self, observed: u32, inputs: Inputs, dither: bool) -> Option<Token> {
        let unexplained = self.title == TitleMode::Beer && !(dither && self.dither_by_guess) && self.slot_of(observed).is_none();
        unexplained.then(|| self.issue(observed, inputs))
    }

    fn taint(&mut self, taint: Taint) -> bool {
        if !self.current.raw {
            return false;
        }
        self.fall_pending.get_or_insert(Reason::Tainted(taint));
        self.reset_pending = true;
        self.streak = 0;
        if !self.frame_tainted {
            self.frame_tainted = true;
            self.counters.tainted_frames += 1;
        }
        true
    }

    fn holds(&self, token: Token) -> bool {
        token.issued && self.ring[usize::from(token.serial) % RING] == token
    }

    fn bind(&mut self, program: u64, observed: u32) -> Token {
        let bit = program_bit(program);
        if bit == 0 || !self.current.issued {
            return Token::STOCK;
        }
        let token = if program == OPAQUE {
            match self.check_prepass(observed) {
                TokenCheck::Mismatch => Token::STOCK,
                TokenCheck::Match | TokenCheck::Lagged => self.slot_of(observed).map_or(Token::STOCK, |slot| self.ring[slot]),
            }
        } else {
            self.sight(Some(observed), Sight::Sibling)
        };
        if !token.issued {
            return token;
        }
        let slot = usize::from(token.serial) % RING;
        self.seen[slot].programs |= bit;
        if program == OPAQUE {
            self.prepass_frame = self.prepass_frame.max(self.frame_of(token));
            self.settle_dither(slot);
        }
        token
    }

    fn previous(&self) -> Token {
        let serial = self.serial.wrapping_sub(1);
        let token = self.ring[usize::from(serial) % RING];
        if token.issued && token.serial == serial { token } else { Token::STOCK }
    }

    fn bind_unreadable(&mut self, program: u64) -> bool {
        if program_bit(program) == 0 || !self.current.issued {
            return false;
        }
        self.seen[usize::from(self.current.serial) % RING].blocked = true;
        self.counters.unreadable_binds += 1;
        self.taint(Taint::Binding)
    }

    fn bind_dither(&mut self, observed: Option<u32>) -> Token {
        if !self.current.issued {
            return Token::STOCK;
        }
        let previous = self.previous();
        let valued =
            observed.filter(|_| !self.dither_by_guess).and_then(|observed| self.slot_of(observed)).map(|slot| self.ring[slot]);
        let token = match valued {
            Some(token) => token,
            None if self.current.raw && !previous.raw => previous,
            None => self.current,
        };
        match valued {
            Some(_) => self.counters.dither_keyed += 1,
            None => self.counters.dither_guessed += 1,
        }
        self.dither = Some(Dither {
            token,
            newest: self.serial,
            transition: valued.is_none() && self.current.raw != previous.raw,
            by_value: valued.is_some(),
            sibling: false,
        });
        token
    }

    fn settle_dither(&mut self, slot: usize) {
        let Some(dither) = self.dither.take() else {
            return;
        };
        let frame = self.ring[slot];
        let bit = program_bit(MATERIAL);
        self.seen[slot].programs |= bit;
        if dither.sibling {
            self.seen[slot].siblings |= bit;
        }
        let lead = match dither.newest.wrapping_sub(frame.serial) {
            u16::MAX => 0,
            ahead @ 0..=2 => usize::from(ahead) + 1,
            _ => 4,
        };
        self.counters.dither_lead[lead] += 1;
        if dither.by_value && dither.token != frame {
            self.counters.dither_value_misses += 1;
            self.dither_by_guess = true;
        }
        if dither.token.raw == frame.raw {
            return;
        }
        if dither.transition && frame.raw {
            self.counters.dither_transition_splits += 1;
            return;
        }
        self.seen[slot].partial = true;
        self.counters.dither_splits += 1;
        self.taint(Taint::Split);
    }

    fn bound(&mut self, program: u64, token: Token) {
        if program == MATERIAL {
            if let Some(dither) = self.dither.as_mut().filter(|dither| dither.token == token) {
                dither.sibling = true;
            }
        } else if self.holds(token) {
            self.seen[usize::from(token.serial) % RING].siblings |= program_bit(program);
        }
    }

    fn resolved(&mut self, observed: u32, readable: bool) -> Token {
        let token = self.sight(Some(observed), if readable { Sight::Resolve } else { Sight::Blocked });
        self.consumed = token.issued.then_some(token);
        if token.issued {
            self.resolved_frame = self.frame_of(token);
        }
        token
    }

    fn clock(&self) -> Option<u64> {
        next_clock(self.prepass_frame, self.resolved_frame)
    }

    fn evaluating_token(&self) -> Token {
        self.evaluating
            .map(|serial| self.ring[usize::from(serial) % RING])
            .filter(|token| token.raw && self.evaluating == Some(token.serial))
            .unwrap_or(Token::STOCK)
    }

    fn masks(&self) -> (u8, u8) {
        let token = self.shown_token.filter(|token| self.holds(*token)).unwrap_or(self.current);
        let seen = self.seen[usize::from(token.serial) % RING];
        (seen.programs, seen.siblings)
    }

    fn row(&self) -> Row {
        let (token, reason) = self.shown.unwrap_or((self.current.raw, self.reason));
        let (programs_seen, siblings_mask) = self.masks();
        Row {
            token,
            reason,
            programs_seen,
            siblings_mask,
            siblings_bound: siblings_mask.count_ones(),
            engaged: self.current.raw,
            totals: self.counters,
            ..Row::UNARMED
        }
    }

    fn check_prepass(&mut self, observed: u32) -> TokenCheck {
        let current = self.current;
        if !current.issued {
            return TokenCheck::Match;
        }
        let token = self.sight(Some(observed), Sight::Prepass);
        if token == current {
            return TokenCheck::Match;
        }
        if token.issued {
            self.counters.token_lags += 1;
            return TokenCheck::Lagged;
        }
        TokenCheck::Mismatch
    }

    fn holds_raw(&self, token: Token) -> bool {
        token.raw && self.holds(token)
    }

    fn shown_as(&self, raw: bool) -> (bool, Reason) {
        match (raw, self.current.raw) {
            (true, _) => (true, Reason::None),
            (false, true) => (false, self.last_reason),
            (false, false) => (false, self.reason),
        }
    }

    fn begin_eval(&mut self, consumed: Token) -> Eval {
        let reset = std::mem::take(&mut self.reset_pending) || self.reset_in_eval;
        self.reset_in_eval = reset;
        let raw = self.holds_raw(consumed);
        self.evaluating = raw.then_some(consumed.serial);
        self.shown = Some(self.shown_as(raw));
        self.shown_token = self.holds(consumed).then_some(consumed);
        Eval { raw, reset }
    }

    fn other_upscaler_ran(&mut self, consumed: Token) {
        let raw = self.holds_raw(consumed);
        self.shown = Some(self.shown_as(raw));
        self.shown_token = self.holds(consumed).then_some(consumed);
        if raw {
            self.seen[usize::from(consumed.serial) % RING].evaluated = true;
            self.fall_pending.get_or_insert(Reason::RrRefused);
            self.reset_pending = true;
            self.streak = 0;
            self.counters.raw_frames_without_rr += 1;
        }
    }

    fn evaluated(&mut self, reconstructed: Option<bool>) -> bool {
        if let Some(serial) = self.evaluating.take() {
            let slot = usize::from(serial) % RING;
            self.seen[slot].evaluated |= self.ring[slot].serial == serial;
        }
        let own_reset = std::mem::take(&mut self.reset_in_eval);
        if own_reset {
            match reconstructed {
                Some(_) => self.counters.own_resets += 1,
                None => self.reset_pending = true,
            }
        }
        let raw = self.shown.is_some_and(|(raw, _)| raw);
        if raw && reconstructed != Some(true) {
            self.fall_pending.get_or_insert(Reason::RrRefused);
            self.reset_pending = true;
            self.streak = 0;
            if reconstructed == Some(false) {
                self.counters.raw_frames_without_rr += 1;
            }
        }
        !own_reset
    }

    fn set_wanted(&mut self, wanted: bool) -> Result<(), &'static str> {
        if !self.armed {
            return Err("rr_raw needs a boot armed with LARP_RR_RAW=1 or LARP_RR_RAW=arm");
        }
        match (self.title, wanted) {
            (TitleMode::Full, true) => return Err("title_full"),
            (TitleMode::Beer, false) => return Err("title_beer"),
            _ => {}
        }
        if self.wanted != wanted {
            self.wanted = wanted;
            self.dwell_until = None;
            self.fall_pending = None;
        }
        if wanted && self.ledger.retry() {
            self.short_falls = 0;
            self.mixed_run = 0;
            self.dwell_until = None;
            self.fall_pending = None;
        }
        Ok(())
    }

    fn probe(&self) -> Probe {
        Probe {
            armed: self.armed,
            wanted: self.wanted,
            engaged: self.current.raw,
            streak: self.streak,
            reason: if self.current.raw { self.last_reason } else { self.reason },
            knobs: self.current_knobs(),
            keep_asked: self.keep_asked,
            keep_refused: self.keep_refused,
            diagnostics: self.diagnostics,
            title: self.title,
            staged: self.staged.is_some(),
        }
    }

    fn current_knobs(&self) -> Knobs {
        if self.current.issued { self.current.knobs } else { self.knobs }
    }
}

/// What the hot swap reads to settle and acknowledge an `rr_raw` request.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Probe {
    pub armed: bool,
    pub wanted: bool,
    pub engaged: bool,
    pub streak: u32,
    pub reason: Reason,
    pub knobs: Knobs,
    pub keep_asked: Option<u16>,
    pub keep_refused: Option<(u16, Refusal)>,
    pub diagnostics: bool,
    pub title: TitleMode,
    pub staged: bool,
}

impl Probe {
    pub const UNARMED: Self = Self {
        armed: false,
        wanted: false,
        engaged: false,
        streak: 0,
        reason: Reason::NotArmed,
        knobs: Knobs::BOOT,
        keep_asked: None,
        keep_refused: None,
        diagnostics: cfg!(feature = "diagnostics"),
        title: TitleMode::Hooks,
        staged: false,
    };

    /// Whether the chain has held the asked state for the settle count of consecutive clean tokens, with no request still staged.
    pub fn settled(&self, want_raw: bool) -> bool {
        self.armed && !self.staged && self.engaged == want_raw && self.streak >= SETTLE_TOKENS
    }

    /// Why this boot refuses the request whole, if it does.
    pub fn refusal(&self, request: Request) -> Option<StageRefusal> {
        if !self.armed {
            return Some(StageRefusal::NotArmed);
        }
        match (self.title, request.wanted) {
            (TitleMode::Full, Some(true)) => return Some(StageRefusal::TitleFull),
            (TitleMode::Beer, Some(_)) => return Some(StageRefusal::TitleBeer),
            _ => {}
        }
        (!self.knobs.selectable(self.diagnostics, request)).then_some(StageRefusal::Diagnostics)
    }
}

fn next_clock(prepass: u64, resolved: u64) -> Option<u64> {
    match (prepass, resolved) {
        (0, 0) => None,
        _ if prepass > resolved => Some(prepass),
        _ => Some(resolved + 1),
    }
}

/// One value per token still in the ring, found again only by the token that stored it.
pub struct PerToken<T> {
    slots: [Option<(u16, T)>; RING],
}

impl<T> PerToken<T> {
    pub const fn new() -> Self {
        Self { slots: [const { None }; RING] }
    }

    pub fn put(&mut self, token: Token, value: T) {
        self.slots[usize::from(token.serial) % RING] = Some((token.serial, value));
    }

    pub fn get(&self, token: Token) -> Option<&T> {
        self.slots[usize::from(token.serial) % RING]
            .as_ref()
            .filter(|(serial, _)| *serial == token.serial)
            .map(|(_, value)| value)
    }

    pub fn clear(&mut self) {
        self.slots = [const { None }; RING];
    }
}

/// The raw fields of one flicker row.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Row {
    pub token: bool,
    pub reason: Reason,
    /// One bit per program of `PROGRAMS`, in that order, that was dispatched under the token whose image the present shows.
    pub programs_seen: u8,
    /// The same bits for the programs that bound their raw sibling under that token.
    pub siblings_mask: u8,
    pub siblings_bound: u32,
    pub energy_dispatches: u32,
    pub layer_dispatches: u32,
    pub hit_bound: bool,
    pub stamp_mismatch: u32,
    pub token_mismatch: u32,
    pub title_disobeyed: u32,
    pub tainted: u32,
    pub ssr_variant: u32,
    pub frames_without_rr: u32,
    pub words: Option<Words>,
    /// Whether the newest issued token is raw, which is what a hot-swap acknowledgement reports as engaged.
    pub engaged: bool,
    /// The last taint that tainted a frame since the previous present.
    pub taint: Option<Taint>,
    /// The counters of the whole boot as they stood at this present.
    pub totals: Counters,
}

/// One late count from the opt-in word-counting host pass, tagged with the serial of the token it ran under.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Words {
    pub serial: u16,
    pub sentinel: u32,
    pub canon_nan: u32,
}

struct Measured<T>(Option<T>);

impl<T: fmt::Display> fmt::Display for Measured<T> {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match &self.0 {
            Some(value) => value.fmt(f),
            None => f.write_str("none"),
        }
    }
}

impl Row {
    pub const UNARMED: Self = Self {
        token: false,
        reason: Reason::NotArmed,
        programs_seen: 0,
        siblings_mask: 0,
        siblings_bound: 0,
        energy_dispatches: 0,
        layer_dispatches: 0,
        hit_bound: false,
        stamp_mismatch: 0,
        token_mismatch: 0,
        title_disobeyed: 0,
        tainted: 0,
        ssr_variant: 0,
        frames_without_rr: 0,
        words: None,
        engaged: false,
        taint: None,
        totals: Counters::ZERO,
    };
}

impl fmt::Display for Row {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(
            f,
            "raw_token={} raw_reason={} raw_siblings_bound={} raw_energy_dispatches={} raw_layer_dispatches={} \
             raw_hit_bound={} raw_stamp_mismatch={} raw_token_mismatch={} raw_title_disobeyed={} raw_tainted={} \
             raw_ssr_variant={} raw_frames_without_rr={} raw_sentinel_words={} raw_canon_nan_words={} \
             raw_words_serial={} raw_programs_seen={} raw_siblings_mask={} raw_engaged={} raw_taint={} \
             raw_transitions_total={} raw_tainted_total={} raw_frames_without_rr_total={} raw_dither_keyed={} \
             raw_dither_guessed={} raw_dither_behind1={} raw_dither_same={} raw_dither_ahead1={} raw_dither_ahead2={} \
             raw_dither_other={} raw_dither_splits={} raw_dither_transition_splits={} raw_dither_value_misses={} \
             raw_held_title_stock_total={}",
            u8::from(self.token),
            self.reason,
            self.siblings_bound,
            self.energy_dispatches,
            self.layer_dispatches,
            u8::from(self.hit_bound),
            self.stamp_mismatch,
            self.token_mismatch,
            self.title_disobeyed,
            self.tainted,
            self.ssr_variant,
            self.frames_without_rr,
            Measured(self.words.map(|words| words.sentinel)),
            Measured(self.words.map(|words| words.canon_nan)),
            Measured(self.words.map(|words| words.serial)),
            self.programs_seen,
            self.siblings_mask,
            u8::from(self.engaged),
            Measured(self.taint),
            self.totals.transitions,
            self.totals.tainted_frames,
            self.totals.raw_frames_without_rr,
            self.totals.dither_keyed,
            self.totals.dither_guessed,
            self.totals.dither_lead[0],
            self.totals.dither_lead[1],
            self.totals.dither_lead[2],
            self.totals.dither_lead[3],
            self.totals.dither_lead[4],
            self.totals.dither_splits,
            self.totals.dither_transition_splits,
            self.totals.dither_value_misses,
            self.totals.held_title_stock_frames,
        )
    }
}

struct Present {
    energy: AtomicU32,
    layers: AtomicU32,
    hit_bound: AtomicU32,
    stamp_mismatch: AtomicU32,
    token_mismatch: AtomicU32,
    title_disobeyed: AtomicU32,
    tainted: AtomicU32,
    ssr_variant: AtomicU32,
    without_rr: AtomicU32,
}

static PRESENT: Present = Present {
    energy: AtomicU32::new(0),
    layers: AtomicU32::new(0),
    hit_bound: AtomicU32::new(0),
    stamp_mismatch: AtomicU32::new(0),
    token_mismatch: AtomicU32::new(0),
    title_disobeyed: AtomicU32::new(0),
    tainted: AtomicU32::new(0),
    ssr_variant: AtomicU32::new(0),
    without_rr: AtomicU32::new(0),
};

static WORDS: Mutex<Option<Words>> = Mutex::new(None);

static ARMED: AtomicBool = AtomicBool::new(false);
static CURRENT: AtomicU64 = AtomicU64::new(0);
static KEEP_ASKED: AtomicU32 = AtomicU32::new(u32::MAX);
static WANTED: AtomicU8 = AtomicU8::new(WANTED_FROM_BOOT);
static CHAIN: Mutex<Chain> = Mutex::new(Chain::new());
static READINESS_SAID: Mutex<Option<Reason>> = Mutex::new(None);
static TAINT_SAID: Mutex<Option<Taint>> = Mutex::new(None);
static TAINT_SHOWN: Mutex<Option<Taint>> = Mutex::new(None);
static ARM_BITS: AtomicU32 = AtomicU32::new(0);
static ARM_DECIDED: AtomicBool = AtomicBool::new(false);
static BEER_BOOT: AtomicBool = AtomicBool::new(false);

const WANTED_FROM_BOOT: u8 = 0;
const WANTED_OFF: u8 = 1;
const WANTED_ON: u8 = 2;

fn chain() -> MutexGuard<'static, Chain> {
    CHAIN.lock().unwrap_or_else(|poisoned| poisoned.into_inner())
}

fn mode() -> Mode {
    static MODE: OnceLock<Mode> = OnceLock::new();
    *MODE.get_or_init(|| mode_from(std::env::var("LARP_RR_RAW").ok().as_deref(), title_asked().as_deref()))
}

static BEER_SETTING: AtomicBool = AtomicBool::new(false);

/// The player's `beer_rr` option. Read once, by [`requested`]'s first caller (the replacement
/// shaders' opening), so the settings file is looked at before that.
pub fn ask_beer(on: bool) {
    BEER_SETTING.store(on, Relaxed);
}

/// The title mode this boot is asked for: `LARP_RR_RAW_TITLE` where it is set, else the option.
pub fn title_asked() -> Option<String> {
    title_from(std::env::var("LARP_RR_RAW_TITLE").ok(), BEER_SETTING.load(Relaxed))
}

fn title_from(variable: Option<String>, option: bool) -> Option<String> {
    variable.filter(|v| !v.trim().is_empty()).or_else(|| option.then(|| "beer".to_owned()))
}

/// How Beer RR stands, one line for the menu.
pub fn status() -> String {
    if !requested() {
        return "Off.".to_owned();
    }
    if !ARM_DECIDED.load(Relaxed) {
        return "Waiting for the game to start.".to_owned();
    }
    if !armed() {
        return "Not active: turn on DLSS and Ray Reconstruction, then restart the game.".to_owned();
    }
    let probe = probe();
    // One picture in a hundred or so is refused while playing: the line speaks for the last few.
    let lately = beer().frames.iter().any(|work| work.raw());
    status_of(probe.engaged || lately, probe.reason)
}

fn status_of(engaged: bool, reason: Reason) -> String {
    match (engaged, reason) {
        (true, _) => "Active: Ray Reconstruction gets the raw reflection rays.".to_owned(),
        (false, Reason::RrNotDenoising | Reason::RrRefused | Reason::RrBroken) => {
            "Waiting for Ray Reconstruction: turn it on to use Max Ray Tracing.".to_owned()
        }
        (false, reason) => format!("Ready, not used in this picture ({reason})."),
    }
}

/// Tequila's switch: `LARP_RR_RAW_TITLE=beer` alone asks for a wanted raw boot; an explicit
/// `LARP_RR_RAW` still decides when it is set.
pub fn mode_from(raw: Option<&str>, title: Option<&str>) -> Mode {
    match (parse_mode(raw), title.map(str::trim)) {
        (Mode::Off, Some(t)) if raw.is_none_or(|r| r.trim().is_empty()) && t.eq_ignore_ascii_case("beer") => Mode::Wanted,
        (mode, _) => mode,
    }
}

/// Tequila's thin lists do not capture the water and glass surfaces of a frame for a deferred
/// evaluate, so its Beer boots run without the surface guide layers (`LARP_RR_RAW_GUIDES=none`):
/// the raw siblings and the raw hit distance only.
fn tequila_knobs(knobs: Knobs) -> Knobs {
    if knobs.guides && requested() {
        tracing::info!("LARP_RR_RAW_GUIDES=surfaces is not supported in Tequila; Beer runs with guides=none");
    }
    Knobs { guides: false, ..knobs }
}

fn boot_knobs() -> Knobs {
    static KNOBS: OnceLock<Knobs> = OnceLock::new();
    *KNOBS.get_or_init(|| {
        let read = |name: &str| std::env::var(name).ok();
        let keep = read("LARP_RR_RAW_KEEP");
        let (knobs, refused) = Knobs::from_env(
            cfg!(feature = "diagnostics"),
            keep.as_deref(),
            read("LARP_RR_RAW_GUIDES").as_deref(),
            read("LARP_RR_RAW_SPECMV").as_deref(),
        );
        if let Some(why) = refused {
            tracing::warn!("{}", keep_refused_line(keep.as_deref().unwrap_or_default(), why, knobs.keep));
        }
        tequila_knobs(knobs)
    })
}

/// The keep mask this boot starts with (`LARP_RR_RAW_KEEP`, else the default).
pub fn boot_keep() -> u16 {
    boot_knobs().keep
}

/// Whether raw programs and passes are to be made: the flag asked for them and arming has not failed.
pub fn preparing() -> bool {
    requested() && preparing_for(true, armed(), ARM_DECIDED.load(Relaxed))
}

fn preparing_for(requested: bool, armed: bool, arm_decided: bool) -> bool {
    requested && (armed || !arm_decided)
}

fn keep_refused_line(asked: &str, why: KeepError, used: u16) -> String {
    let asked: String = asked.chars().filter(|c| c.is_ascii_alphanumeric()).take(8).collect();
    format!("LARP_RR_RAW_KEEP_REFUSED asked={asked} reason={why} keep={used:03x}")
}

fn arm_line(ok: bool, report: ArmReport, siblings: u32, host_pso: u32, reason: &str) -> String {
    format!(
        "LARP_RR_RAW_ARM ok={} sites={:07b} hooks={:02b} title={} siblings={siblings}/5 host_pso={host_pso}/4 reason={}",
        u8::from(ok),
        report.sites & ArmReport::ALL_SITES,
        report.hooks & ArmReport::ALL_HOOKS,
        report.title,
        reason.replace(char::is_whitespace, "_"),
    )
}

fn sibling_line(hash: u64, keep: u16, result: SiblingResult) -> String {
    if hash == CULL {
        format!("LARP_RR_RAW_SIBLING hash={hash:016x} keep={keep:03x} result={}", Shown(result))
    } else {
        format!("LARP_RR_RAW_SIBLING hash={hash:016x} result={}", Shown(result))
    }
}

/// Whether `LARP_RR_RAW` asks for an armed boot (`1` or `arm`).
pub fn requested() -> bool {
    mode() != Mode::Off
}

/// Whether this boot is armed: the flag asked for it and the title-state report was complete.
#[inline]
pub fn armed() -> bool {
    ARMED.load(Relaxed)
}

/// Arms the raw chain for this boot from the title-state report; false leaves every token stock.
pub fn arm(report: ArmReport) -> bool {
    arm_when(requested(), report)
}

fn arm_when(asked: bool, report: ArmReport) -> bool {
    if !asked {
        return false;
    }
    let armed = report.complete();
    let reason = if armed { "ok" } else { report.reason };
    let wanted = wanted_at_boot(mode(), report.title);
    let (siblings, host_pso) = {
        let mut chain = chain();
        chain.title = report.title;
        chain.arm(armed, wanted, boot_knobs());
        (chain.ledger.siblings_made(chain.boot_keep), chain.ledger.host_made())
    };
    ARM_BITS.store(report.bits(), Relaxed);
    BEER_BOOT.store(armed && report.title == TitleMode::Beer && wanted, Relaxed);
    if armed {
        WANTED.store(if wanted { WANTED_ON } else { WANTED_OFF }, Relaxed);
    }
    ARMED.store(armed, Relaxed);
    ARM_DECIDED.store(true, Relaxed);
    tracing::info!("{}", arm_line(armed, report, siblings, host_pso, reason));
    if armed {
        say_readiness(&chain());
    }
    // (larp-more-better turns `LARP_RR_RT_BLEND` off here; Tequila's host never latches
    // that blend's RR gate, so there is nothing to override.)
    armed
}

/// Decides the title frame that publishes this reflection frame counter; true asks the title for the raw state, which the frame token follows only after `CONFIRM_FRAMES` frames were seen in it.
pub fn issue_token(title_frame: u32) -> bool {
    if !armed() {
        return false;
    }
    issue_with(|chain, inputs| Some(chain.issue(title_frame, inputs)))
}

fn wanted_at_boot(mode: Mode, title: TitleMode) -> bool {
    match title {
        TitleMode::Hooks => mode == Mode::Wanted,
        TitleMode::Full => false,
        TitleMode::Beer => mode != Mode::Off,
    }
}

fn issue_with(issue: impl FnOnce(&mut Chain, Inputs) -> Option<Token>) -> bool {
    let inputs = Inputs {
        presents: crate::queue::presented(),
        rr_denoising: crate::dlss::rr_denoising(),
        rr_broken: crate::dlss::rr_broken(),
    };
    let (token, judged, asked, compute_form, wanted) = {
        let mut chain = chain();
        let before = chain.counters.compute_form_frames;
        let token = issue(&mut chain, inputs);
        let counted = chain.counters.compute_form_frames;
        (token, chain.judged.take(), chain.asked, (counted != before).then_some(counted), chain.wanted)
    };
    let Some(token) = token else {
        return asked;
    };
    CURRENT.store(token.pack(), Relaxed);
    WANTED.store(if wanted { WANTED_ON } else { WANTED_OFF }, Relaxed);
    if let Some(frames) = compute_form.filter(|frames| frames.is_power_of_two()) {
        tracing::info!("LARP_RR_RAW_COMPUTE_FORM frames={frames}");
    }
    if let Some(taint) = judged {
        count_taint(taint, true);
    }
    asked
}

/// The decision the last `issue_token` returned and how many times it has changed this boot.
pub fn decision() -> (bool, u64) {
    if !armed() {
        return (false, 0);
    }
    if boot_mode() {
        return (true, boot_generation());
    }
    let chain = chain();
    (chain.asked, chain.epoch)
}

/// Whether raw is wanted right now (`LARP_RR_RAW=1` at boot, or the last `rr_raw` hot swap).
pub fn wanted() -> bool {
    match WANTED.load(Relaxed) {
        WANTED_ON => true,
        WANTED_OFF => false,
        _ => mode() == Mode::Wanted,
    }
}

/// The token of the frame being recorded; stock on an unarmed boot.
#[inline]
pub fn frame_token() -> Token {
    if !armed() {
        return Token::STOCK;
    }
    boot_frame().map_or_else(|| Token::unpack(CURRENT.load(Relaxed)), |frame| frame.token)
}

/// The keep mask a hot swap asked for whose cull program is not made yet.
#[inline]
pub fn keep_asked() -> Option<u16> {
    u16::try_from(KEEP_ASKED.load(Relaxed)).ok()
}

fn say_readiness(chain: &Chain) {
    if !armed() {
        return;
    }
    let readiness = chain.ledger.readiness(chain.knobs.keep);
    if readiness == Reason::SiblingPending || matches!(readiness, Reason::NotReady(Piece::HostPso(_)) if chain.ledger.refused.is_none()) {
        return;
    }
    let mut said = READINESS_SAID.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
    if *said == Some(readiness) {
        return;
    }
    *said = Some(readiness);
    let report = ArmReport::from_bits(ARM_BITS.load(Relaxed));
    let ready = readiness == Reason::None;
    let reason = if ready { "ok".to_owned() } else { readiness.to_string() };
    tracing::info!(
        "{}",
        arm_line(ready, report, chain.ledger.siblings_made(chain.knobs.keep), chain.ledger.host_made(), &reason)
    );
}

/// Records how making the raw program of `hash` went; one refusal keeps the boot stock.
pub fn note_sibling(hash: u64, keep: u16, result: SiblingResult) {
    if !preparing() {
        return;
    }
    let result = faulted(fault(), hash, result);
    tracing::info!("{}", sibling_line(hash, keep, result));
    let mut chain = chain();
    chain.ledger.sibling(hash, keep, boot_keep(), result);
    if hash == CULL && chain.keep_asked == Some(keep) {
        KEEP_ASKED.store(u32::MAX, Relaxed);
    }
    say_readiness(&chain);
}

/// Records whether the host pass's pipeline was made; a failure keeps the boot stock.
pub fn note_host_pso(pass: HostPass, made: bool) {
    if !preparing() {
        return;
    }
    let mut chain = chain();
    chain.ledger.host(pass, made);
    say_readiness(&chain);
}

/// Keeps the boot stock because the capture stamps need the host's own acceleration structure compaction, which is off.
pub fn note_own_compaction_off() {
    if !preparing() {
        return;
    }
    let mut chain = chain();
    chain.ledger.unavailable(Piece::OwnCompactionOff);
    say_readiness(&chain);
}

/// Records that a program bound its raw sibling under this token, for the row of the present that shows it.
pub fn note_bound(program: u64, token: Token) {
    if !armed() {
        return;
    }
    chain().bound(program, token);
}

/// The token a dispatch of one of the four programs that carry the frame counter binds under, found by that counter; the
/// program is recorded on the token. A counter that could not be read binds stock, is counted and taints a raw frame.
pub fn bind(program: u64, observed: Option<u32>) -> Token {
    if !armed() {
        return Token::STOCK;
    }
    let Some(observed) = observed else {
        let tainted = chain().bind_unreadable(program);
        count_taint(Taint::Binding, tainted);
        return Token::STOCK;
    };
    let (token, split, line) = {
        let mut chain = chain();
        let (before, was_tainted) = (chain.counters, chain.frame_tainted);
        let token = chain.bind(program, observed);
        if chain.counters.token_mismatches != before.token_mismatches {
            count_stray(&chain, Some(observed), was_tainted);
        }
        let after = chain.counters;
        (token, (after.dither_splits != before.dither_splits).then_some(chain.current.raw), dither_line(before, after))
    };
    if let Some(tainted) = split {
        count_taint(Taint::Split, tainted);
    }
    if let Some(line) = line {
        tracing::warn!("{line}");
    }
    token
}

const DITHER_LINES: u64 = 8;
const DITHER_PERIOD: u64 = 1024;

fn dither_line(before: Counters, after: Counters) -> Option<String> {
    let settled = |counters: Counters| counters.dither_lead.iter().sum::<u64>();
    let events = after.dither_splits + after.dither_transition_splits + after.dither_value_misses;
    let kind = if settled(after) == settled(before) {
        return None;
    } else if after.dither_splits != before.dither_splits {
        "split"
    } else if after.dither_transition_splits != before.dither_transition_splits {
        "transition"
    } else if after.dither_value_misses != before.dither_value_misses {
        "value_miss"
    } else if settled(after) == 1 {
        "first"
    } else if settled(after) % DITHER_PERIOD == 0 {
        "count"
    } else {
        return None;
    };
    let [behind1, same, ahead1, ahead2, other] = after.dither_lead;
    (matches!(kind, "first" | "count") || events <= DITHER_LINES).then(|| {
        format!(
            "LARP_RR_RAW_DITHER kind={kind} keyed={} guessed={} behind1={behind1} same={same} ahead1={ahead1} ahead2={ahead2} \
             other={other} splits={} transition_splits={} value_misses={}",
            after.dither_keyed,
            after.dither_guessed,
            after.dither_splits,
            after.dither_transition_splits,
            after.dither_value_misses,
        )
    })
}

/// The token the dither binds under. It carries no frame counter of its own: it takes the token of the value its table
/// holds when one explains it, else it is raw only when the newest two tokens are, and the next opaque prepass checks it.
pub fn bind_dither(observed: Option<u32>) -> Token {
    if !armed() {
        return Token::STOCK;
    }
    chain().bind_dither(observed)
}

pub(crate) fn forget_resolve() {
    chain().consumed = None;
}

/// Records the opaque resolve of the frame that published this counter; the next evaluate runs under the token returned.
pub fn resolved(observed: u32, readable: bool) -> Token {
    if !armed() {
        return Token::STOCK;
    }
    let token = {
        let mut chain = chain();
        let (strays, was_tainted) = (chain.counters.token_mismatches, chain.frame_tainted);
        let token = chain.resolved(observed, readable);
        if !readable {
            chain.consumed = None;
        }
        if chain.counters.token_mismatches != strays {
            count_stray(&chain, Some(observed), was_tainted);
        }
        token
    };
    if token.raw && !readable {
        taint(Taint::Binding);
    }
    token
}

/// The frame number the trace recorded after this present must carry: the newest prepass seen, or the frame after the last resolve.
pub fn clock() -> Option<u64> {
    if !armed() {
        return None;
    }
    chain().clock()
}

/// The raw token of the evaluate begun last; stock when that evaluate is not raw.
pub fn evaluating() -> Token {
    if !armed() {
        return Token::STOCK;
    }
    chain().evaluating_token()
}

pub fn note_energy() {
    if !armed() {
        return;
    }
    PRESENT.energy.fetch_add(1, Relaxed);
}

pub fn note_layer() {
    if !armed() {
        return;
    }
    PRESENT.layers.fetch_add(1, Relaxed);
}

/// Whether `LARP_RR_RAW_WORDS=1` asks the host passes to count sentinel and canonical-NaN words on an armed boot.
pub fn words_asked() -> bool {
    static ASKED: OnceLock<bool> = OnceLock::new();
    armed() && *ASKED.get_or_init(|| std::env::var("LARP_RR_RAW_WORDS").ok().as_deref().and_then(parse_switch) == Some(true))
}

/// Reports a count of all-ones and canonical-NaN words read back from the host pass of the token with this serial.
pub fn note_words(words: Words) {
    if armed() {
        *WORDS.lock().unwrap_or_else(|poisoned| poisoned.into_inner()) = Some(words);
    }
}

pub fn note_hit_bound(bound: bool) {
    if !armed() {
        return;
    }
    PRESENT.hit_bound.fetch_or(1 + u32::from(!bound), Relaxed);
}

/// Taints the frame being recorded: counted, RR is reset on the next evaluate and the next token is stock.
pub fn taint(taint: Taint) {
    if !armed() {
        return;
    }
    let tainted = chain().taint(taint);
    count_taint(taint, tainted);
}

fn count_taint(taint: Taint, tainted: bool) {
    let counted = match taint {
        Taint::TokenMismatch => Some(&PRESENT.token_mismatch),
        Taint::TitleDisobeyed => Some(&PRESENT.title_disobeyed),
        Taint::Stamp => Some(&PRESENT.stamp_mismatch),
        Taint::SsrVariant => Some(&PRESENT.ssr_variant),
        Taint::Binding | Taint::Unverified | Taint::Unevaluated | Taint::Split | Taint::Refused(_) => None,
    };
    if let Some(counted) = counted {
        counted.fetch_add(1, Relaxed);
    }
    if tainted {
        PRESENT.tainted.fetch_add(1, Relaxed);
        *TAINT_SHOWN.lock().unwrap_or_else(|poisoned| poisoned.into_inner()) = Some(taint);
    }
    let mut said = TAINT_SAID.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
    if *said != Some(taint) {
        *said = Some(taint);
        match taint {
            Taint::Refused(why) => tracing::warn!("LARP_RR_RAW_TAINT what=refused why=\"{why}\" tainted={tainted}"),
            other => tracing::warn!("LARP_RR_RAW_TAINT what={other} tainted={tainted}"),
        }
    }
}

/// The token of the title frame that published this reflection frame counter; the latest token when no value is given or no token in the ring has it.
pub fn token_of(observed: Option<u32>) -> Token {
    if !armed() {
        return Token::STOCK;
    }
    chain().token_of(observed)
}

/// Records what the render path saw on the frame that published this reflection frame counter, and returns that frame's token.
pub fn note_sight(observed: Option<u32>, sight: Sight) -> Token {
    if !armed() {
        return Token::STOCK;
    }
    let token = {
        let mut chain = chain();
        let (strays, was_tainted) = (chain.counters.token_mismatches, chain.frame_tainted);
        let token = chain.sight(observed, sight);
        if chain.counters.token_mismatches != strays {
            count_stray(&chain, observed, was_tainted);
        }
        token
    };
    if token.raw {
        match sight {
            Sight::StockOnly | Sight::PartialTrace => taint(Taint::TitleDisobeyed),
            Sight::SsrVariant => taint(Taint::SsrVariant),
            Sight::Blocked => taint(Taint::Binding),
            Sight::Prepass | Sight::Resolve | Sight::ComputeForm | Sight::Sibling => {}
        }
    }
    token
}

fn stray_line(n: u64, value: Option<u32>, ring: [Option<u32>; RING]) -> String {
    let shown = |value: Option<u32>| value.map_or_else(|| "-".to_owned(), |value| value.to_string());
    format!("LARP_RR_RAW_UNEXPLAINED n={n} value={} ring={}", shown(value), ring.map(shown).join(","))
}

fn count_stray(chain: &Chain, observed: Option<u32>, was_tainted: bool) {
    PRESENT.token_mismatch.fetch_add(1, Relaxed);
    if chain.frame_tainted && !was_tainted {
        PRESENT.tainted.fetch_add(1, Relaxed);
    }
    if chain.counters.token_mismatches <= 8 {
        tracing::warn!("{}", stray_line(chain.counters.token_mismatches, observed, chain.ring_values()));
    }
}

fn stock_only() -> &'static [u64] {
    static LIST: OnceLock<Vec<u64>> = OnceLock::new();
    LIST.get_or_init(|| {
        let asked = std::env::var("LARP_RR_RAW_STOCK_ONLY").ok();
        let list = amend_stock_only(&STOCK_ONLY, asked.as_deref().unwrap_or_default()).unwrap_or_else(|word| {
            tracing::warn!("LARP_RR_RAW_STOCK_ONLY_REFUSED word={word}");
            STOCK_ONLY.to_vec()
        });
        tracing::info!("{}", stock_only_line(&list));
        list
    })
}

fn stock_only_line(list: &[u64]) -> String {
    let shown: Vec<String> = list.iter().map(|hash| format!("{hash:016x}")).collect();
    format!("LARP_RR_RAW_STOCK_ONLY n={} list={}", list.len(), shown.join(","))
}

/// What the program with this hash means to the raw chain; none on an unarmed boot and for every other program.
pub fn role_of(program: u64) -> Option<Role> {
    if !armed() {
        return None;
    }
    role_in(program, stock_only())
}

/// The count of tokens issued up to this one: a frame number that never wraps, for a token still in the ring.
pub fn frame_of(token: Token) -> u64 {
    if !armed() || !token.issued {
        return 0;
    }
    chain().frame_of(token)
}

/// The fault `LARP_RR_RAW_FAULT` asks for; always none without the diagnostics feature.
pub fn fault() -> Option<Fault> {
    if !cfg!(feature = "diagnostics") {
        return None;
    }
    static FAULT: OnceLock<Option<Fault>> = OnceLock::new();
    *FAULT.get_or_init(|| std::env::var("LARP_RR_RAW_FAULT").ok().as_deref().and_then(parse_fault))
}

/// Compares the frame counter in the opaque prepass constants with the tokens in the ring.
pub fn check_prepass(observed_title_frame: u32) -> TokenCheck {
    if !armed() {
        return TokenCheck::Match;
    }
    let mut chain = chain();
    let (strays, was_tainted) = (chain.counters.token_mismatches, chain.frame_tainted);
    let check = chain.check_prepass(observed_title_frame);
    if chain.counters.token_mismatches != strays {
        count_stray(&chain, Some(observed_title_frame), was_tainted);
    }
    check
}

/// Whether the upscaler evaluate that follows the last opaque resolve reads raw colour, and whether the chain asks it to reset history.
pub fn begin_eval(reconstruction_capable: bool) -> Eval {
    if !armed() {
        return Eval::STOCK;
    }
    let mut chain = chain();
    let consumed = chain.consumed.take().unwrap_or(Token::STOCK);
    if reconstruction_capable {
        return chain.begin_eval(consumed);
    }
    let before = chain.counters.raw_frames_without_rr;
    chain.other_upscaler_ran(consumed);
    if chain.counters.raw_frames_without_rr != before {
        PRESENT.without_rr.fetch_add(1, Relaxed);
    }
    Eval::STOCK
}

/// Reports how the evaluate ended; false means the result must not count as an RR fallback.
pub fn evaluated(reconstructed: Option<bool>) -> bool {
    if !armed() {
        return true;
    }
    let mut chain = chain();
    let before = chain.counters.raw_frames_without_rr;
    let counts = chain.evaluated(reconstructed);
    if reconstructed != Some(true) {
        PRESENT.hit_bound.store(0, Relaxed);
        PRESENT.energy.store(0, Relaxed);
        if chain.shown.is_some_and(|(raw, _)| raw) {
            chain.shown = Some((false, Reason::RrRefused));
        }
    }
    if chain.counters.raw_frames_without_rr != before {
        PRESENT.without_rr.fetch_add(1, Relaxed);
    }
    counts
}

/// Validates and stages a whole hot-swap request under one lock; it takes effect, with its reset, at the next distinct title frame.
pub fn stage(request: Request) -> Result<(), StageRefusal> {
    if !armed() {
        return Err(StageRefusal::NotArmed);
    }
    let mut chain = chain();
    chain.stage(request)?;
    KEEP_ASKED.store(chain.keep_asked.map_or(u32::MAX, u32::from), Relaxed);
    Ok(())
}

pub fn probe() -> Probe {
    if !armed() {
        return Probe::UNARMED;
    }
    let mut probe = chain().probe();
    if boot_mode() {
        let beer = beer();
        let submitted = crate::queue::presented();
        if let Some(work) = beer.frames.iter().filter(|work| {
            work.frame.generation == beer.generation && work.frame.sequence <= submitted && work.stamp.is_some()
        }).max_by_key(|work| work.frame.sequence) {
            probe.engaged = work.raw();
            probe.reason = work.failure.map_or(
                if work.raw() { Reason::None } else { Reason::RrRefused },
                Reason::Tainted,
            );
            let mut sequence = work.frame.sequence;
            while beer.frames.iter().any(|previous| previous.frame.generation == beer.generation
                && previous.frame.sequence == sequence && previous.raw()) {
                probe.streak += 1;
                sequence = sequence.saturating_sub(1);
            }
        } else {
            probe.reason = Reason::Confirming;
        }
    }
    probe
}

pub fn counters() -> Counters {
    chain().counters
}

/// Takes the raw fields of the present that just ended; none on a boot that is not armed.
pub fn present_row() -> Option<Row> {
    if !armed() {
        return None;
    }
    if boot_mode() {
        crate::rrraw::poll_stamps();
        let beer = beer();
        let sequence = crate::queue::presented();
        let work = beer.frames.iter().rev().find(|work| work.frame.sequence == sequence);
        return Some(Row {
            words: WORDS.lock().unwrap_or_else(|poisoned| poisoned.into_inner()).take(),
            ..work.copied().map_or(Row::UNARMED, BeerWork::present_row)
        });
    }
    let take = |counter: &AtomicU32| counter.swap(0, Relaxed);
    let row = chain().row();
    Some(Row {
        energy_dispatches: take(&PRESENT.energy),
        layer_dispatches: take(&PRESENT.layers),
        hit_bound: take(&PRESENT.hit_bound) == 1,
        stamp_mismatch: take(&PRESENT.stamp_mismatch),
        token_mismatch: take(&PRESENT.token_mismatch),
        title_disobeyed: take(&PRESENT.title_disobeyed),
        tainted: take(&PRESENT.tainted),
        ssr_variant: take(&PRESENT.ssr_variant),
        frames_without_rr: take(&PRESENT.without_rr),
        words: WORDS.lock().unwrap_or_else(|poisoned| poisoned.into_inner()).take(),
        taint: TAINT_SHOWN.lock().unwrap_or_else(|poisoned| poisoned.into_inner()).take(),
        ..row
    })
}

