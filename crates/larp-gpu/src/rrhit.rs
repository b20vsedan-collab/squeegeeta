//! The reflections' hit distance for DLSS Ray Reconstruction (`DLSSD.SpecularHitDistance`), and for FSR's
//! Ray Regeneration later: how far each reflected ray went, which lets the denoiser move a reflection with
//! its own depth instead of the surface's (less smear) and keep mirror-like ones sharp.
//!
//! The game keeps it for a moment only: when its reflection temporal resolve
//! (`CS_TemporalResolve2_Opaque_FrameStatistics`, `71883e40620a567a`) runs, the view 16 dwords into its
//! second root table is an RGBA16F texture whose active reflection region holds the signed world-space hit
//! distance in red, written by `CS_SpatialFilter(_Std)` and aliased later in the frame. At half resolution
//! (console / GI-High) the active region is the top-left quarter (half the size each way); at full resolution
//! (GI-Ultra) it is the entire texture. [`snapshot`] reads the active reflection dimensions from the
//! resolve's constant buffer (suppressing the optional guide when ambiguous rather than stretching a
//! quarter-frame), copies that exact active region into one of a ring of textures of ours, invalidates any
//! obsolete ring before reallocating on dimension change, and stamps every snapshot with the current frame
//! and a monotonic sequence number so failed captures, missing resolves, or out-of-order recordings never
//! expose a stale guide to `crate::rrdecode`.
//!
//! Ported from larp-more-better v0.6.3 (GPL-3.0-or-later, `crates/larp-gpu/src/rrhit.rs`), itself after
//! rickestrickster/larp v1.3.0-rr-release (GPL-3.0-or-later, `dlssrr.rs` `snapshot_hit_distance`).
//!
//! Tequila: the ring is also keyed by the source's format, so the single-channel hit-distance texture
//! `crate::rr` notes (`R16F` / `R32F`, the whole texture active) is snapshotted the same way as the
//! resolve's `RGBA16F` one; [`crate::rrdecode`] filters either, reading red. Where the resolve's dispatch is
//! not hooked, [`crate::rr::gather`] takes the snapshot of the noted texture on the evaluation's list.

use std::sync::atomic::{AtomicBool, AtomicU32, Ordering::Relaxed};
use std::sync::{Arc, Mutex};

use windows::Win32::Graphics::Direct3D12::*;
use windows::Win32::Graphics::Dxgi::Common::*;

use crate::host::HostList;

/// The program whose dispatch the snapshot is taken at.
pub(crate) const RESOLVE: &str = "71883e40620a567a";
/// Its hit-distance texture view: the second root table, 16 dwords (+64 bytes) in.
pub(crate) const VIEW: (usize, u64) = (1, 16);
/// Its reflection-dimensions constant buffer view: the first root table, 1032 dwords (+4128 bytes) in.
/// Bytes `0..8` hold `[reflection_width, reflection_height]` as little-endian `f32`.
pub(crate) const REFL_CBV: (usize, u64) = (0, 1032);
/// Size in bytes of one console view descriptor record (`crate::descriptor` view slot stride; >= 12 B read by `read_record::<3>`).
pub(crate) const VIEW_DESCRIPTOR_BYTES: u64 = 32;
/// Snapshots in turn, none written while an earlier frame's decode may read it.
const RING: usize = 4;
/// Presented frames a ring set aside is kept without a use (minutes).
const KEPT_FRAMES: u64 = 7200;
/// The snapshots' state between their copies: compute shader read only (legal on both Direct and Compute lists).
pub(crate) const REST: D3D12_RESOURCE_STATES = D3D12_RESOURCE_STATE_NON_PIXEL_SHADER_RESOURCE;

/// The frame a snapshot is taken for: the one being recorded (`crate::rr`'s count).
pub(crate) fn current_frame() -> u64 {
    crate::queue::presented() + 1
}

/// The source formats a snapshot is taken of: the resolve's `RGBA16F` texture, and a single-channel
/// hit distance (`R16F`, `R32F`) whose whole texture is the guide.
pub(crate) fn snapshot_format(format: DXGI_FORMAT) -> Option<bool> {
    match format {
        DXGI_FORMAT_R16G16B16A16_FLOAT => Some(true),
        DXGI_FORMAT_R16_FLOAT | DXGI_FORMAT_R32_FLOAT => Some(false),
        _ => None,
    }
}

/// A captured hit-distance snapshot paired atomically with its active guide dimensions and
/// a per-slot in-flight lease that prevents ring wrap from overwriting the texture until
/// every producer and consumer command list referencing it has reset.
pub(crate) struct Snapshot {
    pub(crate) texture: ID3D12Resource,
    pub(crate) size: [u32; 2],
    pub(crate) lease: Arc<()>,
}

impl Snapshot {
    /// The snapshot's format (that of the texture it was taken of).
    pub(crate) fn format(&self) -> DXGI_FORMAT {
        // SAFETY: a live texture of ours.
        unsafe { self.texture.GetDesc() }.Format
    }
}

struct Published {
    index: usize,
    seq: u64,
    frame: u64,
}

struct RingSlot<T> {
    texture: T,
    lease: Arc<()>,
}

struct Ring<T> {
    size: [u32; 2],
    /// The DXGI format of the textures (a snapshot copies its source's).
    format: u32,
    generation: u64,
    next: usize,
    newest: Option<Published>,
    /// Monotonic `(frame, seq)` high-water mark for this ring generation, retained even when
    /// `newest` is cleared on slot reclamation so a stalled older producer cannot publish later.
    last_published: Option<(u64, u64)>,
    slots: Vec<RingSlot<T>>,
}

impl<T> Ring<T> {
    fn into_textures(self) -> Vec<T> {
        self.slots.into_iter().map(|s| s.texture).collect()
    }
}

struct Acquired<T> {
    generation: u64,
    seq: u64,
    index: usize,
    texture: T,
    lease: Arc<()>,
    retired: Vec<T>,
}

enum AcquireStep<T> {
    Ready(Acquired<T>),
    NeedAlloc { generation: u64 },
    BusyOrStale,
}

struct RingState<T> {
    generation: u64,
    seq: u64,
    latest_frame: u64,
    ring: Option<Ring<T>>,
    /// The ring used before this one and the frame it was set aside. The
    /// resolve and the evaluation's fallback (`crate::rr`) name textures of
    /// different sizes or formats; with one ring, each change between them
    /// made four large textures mid-recording and let four go, and every
    /// recording thread waited for the kernel meanwhile (40 to 60 ms).
    kept: Option<(Ring<T>, u64)>,
    /// Changes between the two rings, each four creations not made.
    swaps: u64,
}

impl<T: Clone> RingState<T> {
    const fn new() -> Self {
        Self { generation: 0, seq: 0, latest_frame: 0, ring: None, kept: None, swaps: 0 }
    }

    /// Invalidates any published snapshot for `frame` or earlier (ignoring stale older-frame calls)
    /// and bumps the generation so in-flight pre-invalidation recordings cannot publish a stale guide.
    fn invalidate_for_frame(&mut self, frame: u64) {
        if frame < self.latest_frame {
            return;
        }
        self.latest_frame = frame;
        self.generation = self.generation.wrapping_add(1).max(1);
        if let Some(ring) = self.ring.as_mut() {
            ring.newest = None;
            ring.last_published = None;
            ring.generation = self.generation;
        }
    }

    /// Picks the next idle slot (`Arc::strong_count(&slot.lease) == 1`) in the existing ring.
    /// If every slot is still held by an in-flight producer/consumer list, invalidates `frame`
    /// and returns `None` so an active texture is never overwritten.
    fn take_free_slot(&mut self, frame: u64, retired: Vec<T>) -> Option<Acquired<T>> {
        let ring = self.ring.as_mut()?;
        let len = ring.slots.len();
        if len == 0 {
            self.invalidate_for_frame(frame);
            return None;
        }
        for offset in 0..len {
            let index = (ring.next.wrapping_add(offset)) % len;
            if Arc::strong_count(&ring.slots[index].lease) == 1 {
                // Clear publication if reclaiming the currently published slot so a concurrent
                // `rrdecode` cannot lease a texture the new producer is about to overwrite (P1-2).
                if ring.newest.as_ref().is_some_and(|p| p.index == index) {
                    ring.newest = None;
                }
                ring.next = index.wrapping_add(1) % len;
                self.latest_frame = frame;
                self.seq = self.seq.wrapping_add(1).max(1);
                let slot = &ring.slots[index];
                return Some(Acquired {
                    generation: ring.generation,
                    seq: self.seq,
                    index,
                    texture: slot.texture.clone(),
                    lease: Arc::clone(&slot.lease),
                    retired,
                });
            }
        }
        self.invalidate_for_frame(frame);
        None
    }

    /// Fast path under `RINGS`: acquires an idle slot if the current ring already matches `active`,
    /// or invalidates `frame` and requests an out-of-lock allocation when a resize is needed.
    fn try_acquire_existing(&mut self, active: [u32; 2], format: u32, frame: u64) -> AcquireStep<T> {
        if frame < self.latest_frame {
            return AcquireStep::BusyOrStale;
        }
        if active[0] == 0 || active[1] == 0 {
            self.invalidate_for_frame(frame);
            return AcquireStep::BusyOrStale;
        }
        if self.ring.as_ref().is_none_or(|r| r.size != active || r.format != format) {
            self.invalidate_for_frame(frame);
            let Some((mut ring, _)) = self.kept.take_if(|(r, _)| r.size == active && r.format == format) else {
                return AcquireStep::NeedAlloc { generation: self.generation };
            };
            // As a new ring's: nothing recorded before this may publish in it.
            (ring.generation, ring.newest, ring.last_published) = (self.generation, None, None);
            self.kept = self.ring.replace(ring).map(|old| (old, frame));
            self.swaps += 1;
        }
        match self.take_free_slot(frame, Vec::new()) {
            Some(mut acq) => {
                // Only with an acquisition: its list holds what is retired.
                if let Some((old, _)) = self.kept.take_if(|(_, at)| frame.saturating_sub(*at) > KEPT_FRAMES) {
                    acq.retired = old.into_textures();
                }
                AcquireStep::Ready(acq)
            }
            None => AcquireStep::BusyOrStale,
        }
    }

    /// Installs a freshly allocated candidate ring (built outside `RINGS`), returning
    /// `(Option<Acquired<T>>, unused_to_drop_outside_lock)` so neither replaced nor discarded
    /// textures are ever dropped while holding the mutex.
    fn install_and_acquire(
        &mut self,
        active: [u32; 2],
        format: u32,
        frame: u64,
        expected_generation: u64,
        candidate: Vec<T>,
    ) -> (Option<Acquired<T>>, Vec<T>) {
        // Reject stale out-of-lock resize attempts if ANY same-frame invalidation or newer resize
        // bumped `self.generation` while we allocated outside `RINGS.lock()` (P2-new).
        if self.generation != expected_generation
            || frame < self.latest_frame
            || active[0] == 0
            || active[1] == 0
            || candidate.len() != RING
        {
            return (None, candidate);
        }
        self.generation = self.generation.wrapping_add(1).max(1);
        let slots = candidate
            .into_iter()
            .map(|texture| RingSlot { texture, lease: Arc::new(()) })
            .collect();
        let old = self
            .ring
            .replace(Ring {
                size: active,
                format,
                generation: self.generation,
                next: 0,
                newest: None,
                last_published: None,
                slots,
            });
        // The ring replaced is set aside; the one set aside before it goes.
        let retired = std::mem::replace(&mut self.kept, old.map(|old| (old, frame)))
            .map_or_else(Vec::new, |(old, _)| old.into_textures());
        (self.take_free_slot(frame, retired), Vec::new())
    }

    /// Publishes slot `index` as newest only if it belongs to the current ring generation,
    /// does not regress the frame epoch, and is strictly newer than any published sequence.
    fn publish(&mut self, generation: u64, seq: u64, index: usize, frame: u64) -> bool {
        if frame < self.latest_frame {
            return false;
        }
        let Some(ring) = self.ring.as_mut() else {
            return false;
        };
        if ring.generation != generation || index >= ring.slots.len() {
            return false;
        }
        if ring.last_published.is_some_and(|(pf, ps)| frame < pf || seq <= ps) {
            return false;
        }
        if ring.newest.as_ref().is_some_and(|p| frame < p.frame || seq <= p.seq) {
            return false;
        }
        self.latest_frame = frame;
        ring.last_published = Some((frame, seq));
        ring.newest = Some(Published { index, seq, frame });
        true
    }

    /// Returns the newest snapshot paired with a live slot lease only when captured for `current_frame`.
    fn newest_for_frame(&self, current_frame: u64) -> Option<(T, [u32; 2], Arc<()>)> {
        let ring = self.ring.as_ref()?;
        let pub_rec = ring.newest.as_ref()?;
        if pub_rec.frame != current_frame {
            return None;
        }
        ring.slots
            .get(pub_rec.index)
            .map(|s| (s.texture.clone(), ring.size, Arc::clone(&s.lease)))
    }
}

// SAFETY: D3D12 objects are free-threaded.
unsafe impl Send for RingState<ID3D12Resource> {}

static RINGS: Mutex<RingState<ID3D12Resource>> = Mutex::new(RingState::new());
static FULL_RES_REFL: AtomicBool = AtomicBool::new(false);

/// Updates whether the title's stochastic reflections run at full render resolution
/// (`true` for GI-Ultra / tier 3; `false` for GI-High and below, where reflections
/// populate the top-left quarter of the hit-distance texture).
pub fn set_full_res_reflections(full: bool) {
    FULL_RES_REFL.store(full, Relaxed);
}

/// What [`set_full_res_reflections`] was last told.
pub(crate) fn full_res_reflections() -> bool {
    FULL_RES_REFL.load(Relaxed)
}

/// `LARP_RR_HIT_DISTANCE=0` turns the guide off (on by default while ray reconstruction runs).
pub(crate) fn wanted() -> bool {
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| std::env::var("LARP_RR_HIT_DISTANCE").map_or(true, |v| !matches!(v.trim(), "0" | "off")))
}

/// Reads the `[reflection_width, reflection_height]` little-endian `f32` pair from the resolve
/// pass's reflection-dimensions CBV (`REFL_CBV`) via [`crate::host::read_into`]. Returns `None`
/// when the CBV address is null, smaller than 8 bytes, or unreadable (e.g. crosses a guard page).
/// Computes `base + dwords * 4` and verifies that BOTH the root-table base and the full
/// [`VIEW_DESCRIPTOR_BYTES`] descriptor record (`>= 12` bytes read by `descriptor::view` /
/// `read_record::<3>`) lie within the bound view heap `[heap_start, heap_end)` (P1-RR3).
pub(crate) fn checked_descriptor_handle(
    base: u64,
    dwords: u64,
    heap_start: u64,
    heap_end: u64,
) -> Option<u64> {
    if heap_start == 0 || heap_end <= heap_start {
        return None;
    }
    if base < heap_start || base >= heap_end {
        return None;
    }
    if !(base - heap_start).is_multiple_of(VIEW_DESCRIPTOR_BYTES) {
        return None;
    }
    let offset = dwords.checked_mul(4)?;
    if !offset.is_multiple_of(VIEW_DESCRIPTOR_BYTES) {
        return None;
    }
    let handle = base.checked_add(offset)?;
    let record_end = handle.checked_add(VIEW_DESCRIPTOR_BYTES)?;
    (handle >= heap_start && record_end <= heap_end).then_some(handle)
}

pub(crate) fn read_cbv_refl_size(addr: u64, size: u32) -> Option<[f32; 2]> {
    if addr == 0 || size < 8 {
        return None;
    }
    // Never read title CPU memory inside a GPU-owned (`wcheap` / taken) buffer:
    // the GPU holds the live bytes, and `host::read_into` logs a stale-read error every frame.
    if crate::regions::touches_taken(addr as usize, 8) {
        return None;
    }
    let mut bytes = [0u8; 8];
    if !crate::host::read_into(addr as *const u8, &mut bytes) {
        return None;
    }
    Some([
        f32::from_le_bytes(bytes[0..4].try_into().ok()?),
        f32::from_le_bytes(bytes[4..8].try_into().ok()?),
    ])
}

/// Resolves the active guide dimensions inside `source_size` from the resolve's
/// reflection-size CBV (`cbv_refl_size`). If the CBV is unavailable:
/// - when `source_size` is already unambiguously half-res (or smaller) relative to `render_size`,
///   uses `source_size`;
/// - otherwise suppresses the optional guide (`None`) rather than silently cropping a full-res
///   GI-Ultra guide to its top-left quarter.
pub(crate) fn resolve_active_size(
    source_size: [u32; 2],
    cbv_refl_size: Option<[f32; 2]>,
    render_size: Option<[u32; 2]>,
) -> Option<[u32; 2]> {
    if source_size[0] == 0 || source_size[1] == 0 {
        return None;
    }
    if let Some([rw, rh]) = cbv_refl_size
        && rw.is_finite()
        && rh.is_finite()
        && rw >= 1.0
        && rh >= 1.0
        && rw <= source_size[0] as f32 + 0.5
        && rh <= source_size[1] as f32 + 0.5
    {
        let w = (rw.round() as u32).clamp(1, source_size[0]);
        let h = (rh.round() as u32).clamp(1, source_size[1]);
        return Some([w, h]);
    }
    if let Some([rw, rh]) = render_size
        && rw > 0
        && rh > 0
        && source_size[0] <= rw.div_ceil(2)
        && source_size[1] <= rh.div_ceil(2)
    {
        return Some(source_size);
    }
    None
}

/// Resolves active hit-distance guide dimensions, falling back to the GI tier's
/// reflection resolution (`full_res_refl`) when `cbv_refl_size` is unavailable (`None`)
/// on a full-res source texture (e.g. when `REFL_CBV` resides in a GPU-owned buffer).
/// Invalid/out-of-range CBV values remain suppressed (`None`).
pub(crate) fn resolve_active_size_for_tier(
    source_size: [u32; 2],
    cbv_refl_size: Option<[f32; 2]>,
    render_size: Option<[u32; 2]>,
    full_res_refl: bool,
) -> Option<[u32; 2]> {
    if source_size[0] == 0 || source_size[1] == 0 {
        return None;
    }
    if let Some(active) = resolve_active_size(source_size, cbv_refl_size, render_size) {
        return Some(active);
    }
    if cbv_refl_size.is_none() {
        if full_res_refl {
            Some(source_size)
        } else {
            Some([source_size[0].div_ceil(2), source_size[1].div_ceil(2)])
        }
    } else {
        None
    }
}

/// The D3D12 source copy box covering `[0..active[0], 0..active[1]]`.
pub(crate) fn copy_box(active: [u32; 2]) -> D3D12_BOX {
    D3D12_BOX {
        left: 0,
        top: 0,
        front: 0,
        right: active[0],
        bottom: active[1],
        back: 1,
    }
}

pub(crate) fn invalidate_for_frame(frame: u64) {
    let mut rings = RINGS.lock().unwrap_or_else(|e| e.into_inner());
    rings.invalidate_for_frame(frame);
}

pub(crate) fn invalidate() {
    invalidate_for_frame(current_frame());
}

/// Ray Reconstruction went: no frame comes back to the ring set aside.
pub(crate) fn release_kept() {
    let kept = RINGS.lock().unwrap_or_else(|e| e.into_inner()).kept.take();
    if let Some((ring, _)) = kept {
        crate::host::retire(ring.into_textures());
    }
}

fn snapshot_texture(device: &ID3D12Device, size: [u32; 2], format: DXGI_FORMAT) -> Option<ID3D12Resource> {
    let desc = D3D12_RESOURCE_DESC {
        Dimension: D3D12_RESOURCE_DIMENSION_TEXTURE2D,
        Width: u64::from(size[0]),
        Height: size[1],
        DepthOrArraySize: 1,
        MipLevels: 1,
        Format: format,
        SampleDesc: DXGI_SAMPLE_DESC { Count: 1, Quality: 0 },
        ..Default::default()
    };
    let heap = D3D12_HEAP_PROPERTIES { Type: D3D12_HEAP_TYPE_DEFAULT, ..Default::default() };
    let mut made: Option<ID3D12Resource> = None;
    // SAFETY: plain creation into our own out value.
    unsafe { device.CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &desc, REST, None, &mut made) }.ok()?;
    let made = made?;
    crate::hostmem::committed(crate::hostmem::Pool::Sharpen, &heap, &made);
    Some(made)
}

/// At the resolve's dispatch on `list`: copies the active guide region of its hit-distance
/// texture (`source`, a title texture) into the next ring snapshot.
pub(crate) fn snapshot(list: &HostList, source: usize, cbv_refl_size: Option<[f32; 2]>, frame: u64) {
    if !wanted() || !crate::rr::ready() {
        return;
    }
    if source == 0 {
        invalidate_for_frame(frame);
        return;
    }
    let Some(copy) = crate::resource::host_copy(source as crate::object::This) else {
        invalidate_for_frame(frame);
        return;
    };
    let texture = &copy.texture;
    // SAFETY: a live texture's description.
    let desc = unsafe { texture.GetDesc() };
    let resolve_texture = snapshot_format(desc.Format);
    if desc.Dimension != D3D12_RESOURCE_DIMENSION_TEXTURE2D
        || resolve_texture.is_none()
        || desc.MipLevels != 1
        || desc.DepthOrArraySize != 1
        || desc.SampleDesc.Count != 1
        || desc.Width < 1
        || desc.Width > u64::from(u32::MAX)
        || desc.Height < 1
    {
        invalidate_for_frame(frame);
        static SAID: AtomicBool = AtomicBool::new(false);
        if !SAID.swap(true, Relaxed) {
            tracing::info!(format = desc.Format.0, width = desc.Width, height = desc.Height,
                "DLSS Ray Reconstruction: the reflections' hit distance is not where it was looked for (no guide)");
        }
        return;
    }
    let source_size = [desc.Width as u32, desc.Height];
    let render_size = crate::dlss::dispatch_sizes().map(|[w, h, _, _]| [w, h]);
    // A single-channel hit distance is a guide of its own: all of it is active.
    let active = if resolve_texture == Some(true) {
        resolve_active_size_for_tier(source_size, cbv_refl_size, render_size, FULL_RES_REFL.load(Relaxed))
    } else {
        Some(source_size)
    };
    let Some(active) = active else {
        invalidate_for_frame(frame);
        static AMBIG: AtomicBool = AtomicBool::new(false);
        if !AMBIG.swap(true, Relaxed) {
            tracing::info!(
                source = format_args!("{}x{}", source_size[0], source_size[1]),
                "DLSS Ray Reconstruction: active reflection guide dimensions unavailable from resolve CBV (suppressing guide)"
            );
        }
        return;
    };
    let Some(host) = crate::host::host() else {
        invalidate_for_frame(frame);
        return;
    };
    let (step, swaps) = {
        let mut rings = RINGS.lock().unwrap_or_else(|e| e.into_inner());
        let before = rings.swaps;
        let step = rings.try_acquire_existing(active, desc.Format.0 as u32, frame);
        (step, (rings.swaps != before).then_some(rings.swaps))
    };
    if let Some(swaps) = swaps.filter(|n| *n == 1 || n.is_multiple_of(50)) {
        tracing::info!(swaps, active = format_args!("{}x{}", active[0], active[1]), format = desc.Format.0,
            "DLSS Ray Reconstruction: hit distance rings changed over without a creation");
    }
    let (acquired, unused) = match step {
        AcquireStep::Ready(acq) => (Some(acq), Vec::new()),
        AcquireStep::BusyOrStale => (None, Vec::new()),
        AcquireStep::NeedAlloc { generation } => {
            let _zone = larp_tracy::zone!("hit distance: a ring made");
            static MADE: AtomicU32 = AtomicU32::new(0);
            let made = MADE.fetch_add(1, Relaxed) + 1;
            if made <= 20 || made.is_multiple_of(100) {
                tracing::info!(made, active = format_args!("{}x{}", active[0], active[1]), format = desc.Format.0,
                    sized_by_the_title = cbv_refl_size.is_some(), "DLSS Ray Reconstruction: a hit distance ring made");
            }
            // Allocate candidate ring completely outside `RINGS.lock()` so neither
            // `CreateCommittedResource` nor partial-failure drops run under the mutex (P3-1).
            let Some(candidate): Option<Vec<ID3D12Resource>> =
                (0..RING).map(|_| snapshot_texture(&host.device, active, desc.Format)).collect()
            else {
                return;
            };
            let mut rings = RINGS.lock().unwrap_or_else(|e| e.into_inner());
            rings.install_and_acquire(active, desc.Format.0 as u32, frame, generation, candidate)
        }
    };
    drop(unused);
    let Some(Acquired { generation, seq, index: i, texture: snap, lease, retired }) = acquired else {
        return;
    };
    // Retire any replaced ring resources via the command list outside RINGS.lock()
    // so they cannot be released before this flight completes on the GPU (C-10).
    for old in &retired {
        list.keep(old);
    }
    // Hold the per-slot busy lease on this command list so ring wrap never overwrites `snap`
    // while this recording or GPU submission is still active (P1-RR2).
    list.hold(Box::new(lease));
    record_copy(list, copy, &snap, active);
    {
        let mut rings = RINGS.lock().unwrap_or_else(|e| e.into_inner());
        rings.publish(generation, seq, i, frame);
    }
    static SAID: AtomicBool = AtomicBool::new(false);
    if !SAID.swap(true, Relaxed) {
        tracing::info!(
            active = format_args!("{}x{}", active[0], active[1]),
            source = format_args!("{}x{}", source_size[0], source_size[1]),
            format = desc.Format.0,
            "DLSS Ray Reconstruction: the reflections' hit distance is snapshotted for the guide (LARP_RR_HIT_DISTANCE)"
        );
    }
}

/// Records the copy of the `active` region of the title's texture `copy` into `snap` (in [`REST`]). The title's pass
/// has just read the texture through a shader's view, and the layouts the host gives those hold a copy's read
/// (`crate::barriers`, `side`): the texture stays as it is, as frame generation's inputs do.
fn record_copy(list: &HostList, copy: Arc<crate::resource::HostTexture>, snap: &ID3D12Resource, active: [u32; 2]) {
    let texture = &copy.texture;
    let region = copy_box(active);
    // SAFETY: an open list; both textures live (held by the list below); ours goes from its rest state to copy destination and back.
    unsafe {
        let dst = D3D12_TEXTURE_COPY_LOCATION {
            pResource: std::mem::transmute_copy(snap),
            Type: D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX,
            Anonymous: D3D12_TEXTURE_COPY_LOCATION_0 { SubresourceIndex: 0 },
        };
        let src = D3D12_TEXTURE_COPY_LOCATION {
            pResource: std::mem::transmute_copy(texture),
            Type: D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX,
            Anonymous: D3D12_TEXTURE_COPY_LOCATION_0 { SubresourceIndex: 0 },
        };
        list.list.ResourceBarrier(&[crate::host::transition(snap, REST, D3D12_RESOURCE_STATE_COPY_DEST)]);
        list.list.CopyTextureRegion(&dst, 0, 0, 0, &src, Some(&region));
        list.list.ResourceBarrier(&[crate::host::transition(snap, D3D12_RESOURCE_STATE_COPY_DEST, REST)]);
    }
    list.keep(snap);
    list.hold(Box::new(copy));
}

/// The newest snapshot with its active size, if it was captured in the current frame.
pub(crate) fn newest() -> Option<Snapshot> {
    let rings = RINGS.lock().unwrap_or_else(|e| e.into_inner());
    rings.newest_for_frame(current_frame()).map(|(texture, size, lease)| Snapshot { texture, size, lease })
}

/// A camera view converted from GTA VI's right-handed camera basis (`-Z`
/// forward) into left-handed row-vector view space (`+Z` forward, matching
/// `dlssfg::View`). Used by the raw reflection guides (`crate::rrraw`).
/// Adapted from larp-more-better v0.8.1 (Beer, GPL-3.0-or-later).
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct GpuCamera {
    pub(crate) world_to_view_lh: [[f32; 4]; 4],
    pub(crate) scale: [f32; 2],
}

impl GpuCamera {
    pub(crate) fn from_rh_pose(rotation: [[f32; 4]; 4], position: [f32; 3], scale: [f32; 2]) -> Option<Self> {
        // RH (`-Z` forward, column 2 = back) -> LH (`+Z` forward), then row 3
        // (`-pos * R_lh`) so `[pos, 1] * WTV_lh == [0, 0, 0, 1]`.
        let mut world_to_view_lh = rotation;
        for row in world_to_view_lh.iter_mut().take(3) {
            row[2] = -row[2];
        }
        for j in 0..3 {
            world_to_view_lh[3][j] = -(0..3)
                .map(|i| f64::from(position[i]) * f64::from(world_to_view_lh[i][j]))
                .sum::<f64>() as f32;
        }
        world_to_view_lh[3][3] = 1.0;
        if !world_to_view_lh.iter().flatten().all(|v| v.is_finite()) {
            return None;
        }
        Some(Self { world_to_view_lh, scale })
    }
}
