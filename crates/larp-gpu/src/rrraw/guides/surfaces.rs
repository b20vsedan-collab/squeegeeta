use std::cell::Cell;
use std::sync::atomic::{AtomicU64, Ordering::Relaxed};
use std::sync::{Arc, Mutex, MutexGuard};

use windows::Win32::Graphics::Direct3D12::*;
use windows::Win32::Graphics::Dxgi::Common::*;
use windows::core::Interface;

use crate::barriers;
use crate::descriptor::View;
use crate::host::HostList;
use crate::object::This;
use crate::resource::HostTexture;

use super::super::distance::depth_view;
use super::super::energy::{
    BufferSlice, Constants, WriteView, check_texture, texture_desc, validate_slice,
};
use super::super::hit::Camera;
use super::super::state;
use super::{glass, ray_views, water};

pub(crate) type Slot = (usize, u64);
pub(crate) type Lookup<'a> = &'a dyn Fn(usize, u64) -> Option<View>;

pub(crate) const FRAME: Slot = (0, 1032);
pub(crate) const WATER_SURFACE: Slot = (1, 72);
pub(crate) const WATER_DEPTH: Slot = (1, 24);
pub(crate) const WATER_HIT: Slot = (1, 120);
pub(crate) const WATER_OWNERS: Slot = (1, 40);
pub(crate) const GLASS_LAYER: Slot = (0, 936);
pub(crate) const GLASS_DISTANCE: Slot = (1, 16);
pub(crate) const GLASS_OWNERS: Slot = (1, 40);
pub(crate) const BIAS_BYTES: usize = water::BIAS_AT as usize + 4;

const FRAMES_KEPT: usize = 8;
const SURFACE_FORMATS: &[DXGI_FORMAT] =
    &[DXGI_FORMAT_R8G8B8A8_UNORM, DXGI_FORMAT_R8G8B8A8_TYPELESS];
const DEPTH_FORMATS: &[DXGI_FORMAT] = &[
    DXGI_FORMAT_R32_FLOAT,
    DXGI_FORMAT_R32_TYPELESS,
    DXGI_FORMAT_R32_FLOAT_X8X24_TYPELESS,
    DXGI_FORMAT_R32G8X24_TYPELESS,
];
const RAY_FORMATS: &[DXGI_FORMAT] = &[DXGI_FORMAT_R16G16_FLOAT];
const OWNER_FORMATS: &[DXGI_FORMAT] = &[DXGI_FORMAT_R32_UINT, DXGI_FORMAT_R32_TYPELESS];
const LAYER_FORMATS: &[DXGI_FORMAT] = &[DXGI_FORMAT_R32G32_UINT, DXGI_FORMAT_R32G32_TYPELESS];

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum GuidePolicy {
    Off,
    Surfaces,
}

pub(crate) fn boot_guide_policy(raw: bool, setting: Option<&str>) -> GuidePolicy {
    if raw
        && setting
            .and_then(state::parse_guides)
            .unwrap_or(state::Knobs::BOOT.guides)
    {
        GuidePolicy::Surfaces
    } else {
        GuidePolicy::Off
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Kind {
    Shader,
    Unordered,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Alias {
    None,
    Live,
    Stale,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Use {
    Read,
    Write,
}

#[derive(Clone)]
pub(crate) struct TitleView {
    copy: Arc<HostTexture>,
    kind: Kind,
    counter: bool,
    words: Option<[u32; 10]>,
    alias: Alias,
}

impl TitleView {
    pub(crate) fn bound(list: &HostList, view: Option<View>, used_by_title: bool) -> Option<Self> {
        let (resource, kind, counter, words) = match view? {
            View::Shader(resource, words) => (resource, Kind::Shader, false, words),
            View::Unordered(resource, counter, words) => {
                (resource, Kind::Unordered, counter != 0, words)
            }
            _ => return None,
        };
        let this = resource as This;
        let copy = crate::resource::host_copy(this)?;
        let alias = match crate::resource::alias_of(this) {
            None => Alias::None,
            Some(_) if used_by_title => Alias::Live,
            Some(source) if kind == Kind::Shader && crate::texture::alias(list, this, source) => {
                Alias::Live
            }
            Some(_) => Alias::Stale,
        };
        Some(Self {
            copy,
            kind,
            counter,
            words,
            alias,
        })
    }

    pub(crate) fn of_copy(copy: Arc<HostTexture>, kind: Kind) -> Self {
        Self {
            copy,
            kind,
            counter: false,
            words: None,
            alias: Alias::None,
        }
    }

    pub(crate) fn resource(&self) -> &ID3D12Resource {
        &self.copy.texture
    }

    pub(crate) fn kind(&self) -> Kind {
        self.kind
    }

    fn shape(&self, own: DXGI_FORMAT) -> (DXGI_FORMAT, bool, u32, u32) {
        let Some(words) = self.words.as_ref() else {
            return (own, true, 0, 0);
        };
        let mut words = *words;
        words[0] = crate::resource::pc_format(words[0]);
        let typed = |format: DXGI_FORMAT| {
            if format == DXGI_FORMAT_UNKNOWN {
                own
            } else {
                format
            }
        };
        match self.kind {
            Kind::Shader => {
                let desc = unsafe {
                    std::ptr::from_ref(&words)
                        .cast::<D3D12_SHADER_RESOURCE_VIEW_DESC>()
                        .read_unaligned()
                };
                if desc.ViewDimension != D3D12_SRV_DIMENSION_TEXTURE2D {
                    return (typed(desc.Format), false, 0, 0);
                }
                let texture = unsafe { desc.Anonymous.Texture2D };
                (
                    typed(desc.Format),
                    texture.MipLevels != 0,
                    texture.MostDetailedMip,
                    texture.PlaneSlice,
                )
            }
            Kind::Unordered => {
                let desc = unsafe {
                    std::ptr::from_ref(&words)
                        .cast::<D3D12_UNORDERED_ACCESS_VIEW_DESC>()
                        .read_unaligned()
                };
                if desc.ViewDimension != D3D12_UAV_DIMENSION_TEXTURE2D {
                    return (typed(desc.Format), false, 0, 0);
                }
                let texture = unsafe { desc.Anonymous.Texture2D };
                (
                    typed(desc.Format),
                    true,
                    texture.MipSlice,
                    texture.PlaneSlice,
                )
            }
        }
    }

    fn facts<'a>(
        &self,
        list: &HostList,
        usage: Use,
        formats: &'a [DXGI_FORMAT],
        extent: [u32; 2],
    ) -> Facts<'a> {
        let desc = unsafe { self.copy.texture.GetDesc() };
        let (format, view_plain, mip, plane) = self.shape(desc.Format);
        Facts {
            id: self.copy.texture.as_raw() as usize,
            usage,
            kind: self.kind,
            counter: self.counter,
            alias: self.alias,
            plain: view_plain
                && desc.Dimension == D3D12_RESOURCE_DIMENSION_TEXTURE2D
                && desc.DepthOrArraySize == 1
                && desc.SampleDesc.Count == 1,
            mip,
            plane,
            format,
            formats,
            size: [u32::try_from(desc.Width).unwrap_or(u32::MAX), desc.Height],
            extent,
            writable: desc
                .Flags
                .contains(D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS),
            layout: PREFIX_LAYOUTS.with(|prefix| {
                let prefix = prefix.borrow();
                if self.copy.pooled() {
                    None
                } else if let Some(prefix) = prefix.as_ref() {
                    list.layout_from(&self.copy, 0, prefix_layout0(prefix, &self.copy))
                } else {
                    list.guide_layout_of_now(&self.copy, 0)
                }
            }),
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct Facts<'a> {
    pub id: usize,
    pub usage: Use,
    pub kind: Kind,
    pub counter: bool,
    pub alias: Alias,
    pub plain: bool,
    pub mip: u32,
    pub plane: u32,
    pub format: DXGI_FORMAT,
    pub formats: &'a [DXGI_FORMAT],
    pub size: [u32; 2],
    pub extent: [u32; 2],
    pub writable: bool,
    pub layout: Option<u32>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) struct Step {
    pub subject: usize,
    pub usage: Use,
    pub before: u32,
}

fn check_view(facts: &Facts<'_>) -> Result<(), &'static str> {
    if facts.alias == Alias::Stale {
        return Err("a raw reflection surface is a placed view whose alias is not resolved");
    }
    if facts.counter {
        return Err("a raw reflection surface view carries a counter");
    }
    if facts.usage == Use::Write && facts.kind != Kind::Unordered {
        return Err("a raw reflection surface is written through a shader-resource view");
    }
    if facts.usage == Use::Write && !facts.writable {
        return Err("a raw reflection surface does not allow unordered access");
    }
    if !facts.plain || facts.mip != 0 || facts.plane != 0 {
        return Err("a raw reflection surface view is not mip zero and plane zero of a 2D texture");
    }
    if !facts.formats.contains(&facts.format) {
        return Err("a raw reflection surface view has an unexpected format");
    }
    if facts.extent.contains(&0)
        || facts.size[0] < facts.extent[0]
        || facts.size[1] < facts.extent[1]
    {
        return Err("a raw reflection surface is smaller than the active extent");
    }
    Ok(())
}

fn held(layout: u32, usage: Use) -> bool {
    match usage {
        Use::Read => barriers::holds(layout, barriers::ACCESS_SHADER_RESOURCE),
        Use::Write => barriers::holds(layout, barriers::ACCESS_UNORDERED_ACCESS),
    }
}

pub(crate) fn plan_access(subjects: &[Facts<'_>]) -> Result<Vec<Step>, &'static str> {
    let mut steps = Vec::new();
    for (subject, facts) in subjects.iter().enumerate() {
        check_view(facts)?;
        let mut earlier = subjects[..subject]
            .iter()
            .filter(|other| other.id == facts.id);
        if let Some(other) = earlier.next() {
            if other.usage != facts.usage {
                return Err("a raw reflection surface is both read and written by one pass");
            }
            if facts.usage == Use::Write {
                return Err("a raw reflection surface is written twice by one pass");
            }
            continue;
        }
        let before = match facts.layout {
            None | Some(barriers::LAYOUT_UNDEFINED) => {
                return Err("a raw reflection surface has no defined layout");
            }
            Some(layout) => layout,
        };
        if !held(before, facts.usage) {
            steps.push(Step {
                subject,
                usage: facts.usage,
                before,
            });
        }
    }
    Ok(steps)
}

pub(crate) fn bracket(texture: &ID3D12Resource, usage: Use, before: u32) -> [barriers::Texture; 2] {
    let [mut enter, mut leave] =
        barriers::around(texture, [0; 6], before, barriers::ACCESS_SHADER_RESOURCE);
    if usage == Use::Write {
        enter.layout[1] = barriers::LAYOUT_UNORDERED_ACCESS;
        enter.access[1] = barriers::ACCESS_UNORDERED_ACCESS;
        leave.layout[0] = barriers::LAYOUT_UNORDERED_ACCESS;
        leave.access[0] = barriers::ACCESS_UNORDERED_ACCESS;
    }
    [enter, leave]
}

#[derive(Clone, Copy)]
pub(crate) struct Request<'a> {
    pub view: &'a TitleView,
    pub usage: Use,
    pub formats: &'a [DXGI_FORMAT],
    pub extent: [u32; 2],
}

impl<'a> Request<'a> {
    fn read(view: &'a TitleView, formats: &'a [DXGI_FORMAT], extent: [u32; 2]) -> Self {
        Self {
            view,
            usage: Use::Read,
            formats,
            extent,
        }
    }

    fn facts(&self, list: &HostList) -> Facts<'a> {
        self.view.facts(list, self.usage, self.formats, self.extent)
    }
}

pub(crate) struct Access<'a> {
    list: &'a HostList,
    back: Vec<barriers::Texture>,
}

impl Access<'_> {
    pub(crate) fn transitions(&self) -> usize {
        self.back.len()
    }
}

impl Drop for Access<'_> {
    fn drop(&mut self) {
        barriers::record_textures7(&self.list.list7, &self.back);
    }
}

fn planned(
    list: &HostList,
    requests: &[Request<'_>],
) -> Result<Vec<[barriers::Texture; 2]>, &'static str> {
    for request in requests {
        crate::rrraw::require_own(&request.view.copy)?;
    }
    let facts: Vec<Facts<'_>> = requests.iter().map(|request| request.facts(list)).collect();
    let steps = plan_access(&facts)?;
    Ok(steps.into_iter()
        .map(|step| {
            bracket(
                requests[step.subject].view.resource(),
                step.usage,
                step.before,
            )
        })
        .collect())
}

fn entered(list: &HostList, pairs: Vec<[barriers::Texture; 2]>) -> Access<'_> {
    let (to, back): (Vec<_>, Vec<_>) = pairs
        .into_iter()
        .map(|[enter, leave]| (enter, leave))
        .unzip();
    if !to.is_empty() {
        list.mark_work();
        barriers::record_textures7(&list.list7, &to);
    }
    Access { list, back }
}

pub(crate) fn access<'a>(
    list: &'a HostList,
    requests: &[Request<'_>],
) -> Result<Access<'a>, &'static str> {
    let pairs = planned(list, requests)?;
    Ok(entered(list, pairs))
}

#[derive(Clone)]
pub(crate) enum Bias {
    Cpu(f32),
    Gpu { buffer: ID3D12Resource, offset: u64 },
}

impl Bias {
    pub(crate) fn of_bytes(bytes: &[u8]) -> Option<Self> {
        let at = water::BIAS_AT as usize;
        let word = bytes.get(at..at + 4)?;
        Some(Self::Cpu(f32::from_le_bytes([
            word[0], word[1], word[2], word[3],
        ])))
    }

    pub(crate) fn of_slice(slice: BufferSlice<'_>) -> Option<Self> {
        validate_slice(&slice, BIAS_BYTES as u32).ok()?;
        Some(Self::Gpu {
            buffer: slice.resource.clone(),
            offset: slice.offset,
        })
    }

    fn constants(&self) -> Constants<'_, f32> {
        match self {
            Self::Cpu(value) => Constants::Cpu(*value),
            Self::Gpu { buffer, offset } => Constants::Gpu(BufferSlice {
                resource: buffer,
                offset: *offset,
                size: BIAS_BYTES as u32,
            }),
        }
    }
}

#[derive(Clone)]
struct WaterPrepass {
    surface: TitleView,
    depth: TitleView,
    hit: TitleView,
    bias: Bias,
}

#[derive(Clone)]
struct GlassResolve {
    layer: TitleView,
    distance: TitleView,
    owners: Option<TitleView>,
}

#[derive(Clone, Default)]
pub(crate) struct Held {
    water: Option<WaterPrepass>,
    water_owners: Option<TitleView>,
    glass: Option<GlassResolve>,
    water_seen: bool,
    water_owners_seen: bool,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum FrameKey {
    Boot { generation: u64, sequence: u64 },
    Legacy(u64),
}

static RENDER_SEQUENCE: AtomicU64 = AtomicU64::new(1);
thread_local! {
    static TRANSLATING: Cell<Option<FrameKey>> = const { Cell::new(None) };
    static SUBMITTED: Cell<Option<FrameKey>> = const { Cell::new(None) };
    static PREFIX_LAYOUTS: std::cell::RefCell<Option<Arc<PrefixLayouts>>> = const { std::cell::RefCell::new(None) };
    static LOCAL: std::cell::RefCell<Option<Arc<Mutex<Held>>>> = const { std::cell::RefCell::new(None) };
}

pub(crate) fn render_frame_begins() {
    if state::boot_mode() {
        RENDER_SEQUENCE.fetch_add(1, Relaxed);
    }
}

pub(crate) fn render_key() -> Option<FrameKey> {
    state::boot_surfaces().then(|| FrameKey::Boot {
        generation: state::boot_generation(),
        sequence: RENDER_SEQUENCE.load(Relaxed),
    })
}

pub(crate) fn capture_key() -> Option<FrameKey> {
    SUBMITTED.get().or_else(|| TRANSLATING.get()).or_else(render_key)
}

pub(crate) type PrefixLayouts = Vec<(Arc<HostTexture>, Option<u32>)>;

fn prefix_layout0(layouts: &PrefixLayouts, copy: &Arc<HostTexture>) -> Option<u32> {
    layouts.iter().find(|(view, _)| Arc::ptr_eq(view, copy)).and_then(|(_, layout)| *layout)
}

pub(in crate::rrraw) fn ordered_layout0(list: &HostList, copy: &Arc<HostTexture>) -> Option<u32> {
    let prefix = PREFIX_LAYOUTS.with(|layouts| layouts.borrow().as_ref().and_then(|layouts| prefix_layout0(layouts, copy)));
    list.ordered_layout0(copy, prefix)
}

pub(crate) fn submitted<T>(key: FrameKey, layouts: Arc<PrefixLayouts>, run: impl FnOnce() -> T) -> T {
    let previous_key = SUBMITTED.replace(Some(key));
    let previous_layouts = PREFIX_LAYOUTS.replace(Some(layouts));
    let result = run();
    PREFIX_LAYOUTS.replace(previous_layouts);
    SUBMITTED.set(previous_key);
    result
}

pub(crate) fn prefix_views(frame: FrameKey) -> PrefixLayouts {
    let frames = frames();
    let Some((_, held)) = frames.iter().find(|(key, _)| *key == frame) else { return Vec::new() };
    held.views().into_iter().filter(|view| !view.copy.pooled()).map(|view| (view.copy.clone(), None)).collect()
}

pub(crate) fn translating<T>(
    key: Option<FrameKey>,
    captures: Option<Arc<Mutex<Held>>>,
    translate: impl FnOnce() -> T,
) -> T {
    let previous = TRANSLATING.replace(key);
    let local = LOCAL.replace(captures);
    let result = translate();
    LOCAL.replace(local);
    TRANSLATING.set(previous);
    result
}

impl FrameKey {
    pub(crate) fn submitted(self, sequence: u64) -> Self {
        match self {
            Self::Boot { generation, .. } => Self::Boot { generation, sequence },
            Self::Legacy(_) => self,
        }
    }

    fn current(self) -> bool {
        match self {
            Self::Boot { generation, .. } => generation == state::boot_generation(),
            Self::Legacy(_) => true,
        }
    }
}

static FRAMES: Mutex<Vec<(FrameKey, Held)>> = Mutex::new(Vec::new());

fn frames() -> MutexGuard<'static, Vec<(FrameKey, Held)>> {
    FRAMES
        .lock()
        .unwrap_or_else(|poisoned| poisoned.into_inner())
}

fn held_of(frames: &mut Vec<(FrameKey, Held)>, frame: FrameKey) -> &mut Held {
    let at = match frames.iter().position(|(key, _)| *key == frame) {
        Some(at) => at,
        None => {
            if frames.len() == FRAMES_KEPT {
                let (_, held) = frames.remove(0);
                held.note_unused();
            }
            frames.push((frame, Held::default()));
            frames.len() - 1
        }
    };
    &mut frames[at].1
}

fn captured(frame: FrameKey, update: impl FnOnce(&mut Held)) {
    if let Some(local) = LOCAL.with(|local| local.borrow().clone()) {
        update(&mut local.lock().unwrap_or_else(|e| e.into_inner()));
    } else {
        update(held_of(&mut frames(), frame));
    }
}

impl Held {
    fn merge(&mut self, later: Self) {
        if later.water_seen {
            WATER_SUPERSEDED.fetch_add(u64::from(self.water.is_some()), Relaxed);
            self.water = later.water;
            self.water_seen = true;
        }
        if later.water_owners_seen {
            self.water_owners = later.water_owners;
            self.water_owners_seen = true;
        }
        if later.glass.is_some() {
            GLASS_SUPERSEDED.fetch_add(u64::from(self.glass.is_some()), Relaxed);
            self.glass = later.glass;
        }
    }

    fn is_empty(&self) -> bool {
        !self.water_seen && !self.water_owners_seen && self.glass.is_none()
    }

    fn note_unused(&self) {
        WATER_UNUSED.fetch_add(u64::from(self.water.is_some()), Relaxed);
        GLASS_UNUSED.fetch_add(u64::from(self.glass.is_some()), Relaxed);
    }

    fn views(&self) -> Vec<&TitleView> {
        let mut views = Vec::new();
        if let Some(water) = &self.water {
            views.extend([&water.surface, &water.depth, &water.hit]);
        }
        views.extend(self.water_owners.as_ref());
        if let Some(glass) = &self.glass {
            views.extend([&glass.layer, &glass.distance]);
            views.extend(glass.owners.as_ref());
        }
        views
    }
}

pub(crate) fn publish(frame: FrameKey, captures: &Mutex<Held>) {
    let captures = std::mem::take(&mut *captures.lock().unwrap_or_else(|e| e.into_inner()));
    if !frame.current() {
        captures.note_unused();
    } else if !captures.is_empty() {
        held_of(&mut frames(), frame).merge(captures);
    }
}

fn view_of(list: &HostList, lookup: Lookup<'_>, slot: Slot, kind: Kind) -> Option<TitleView> {
    TitleView::bound(list, lookup(slot.0, slot.1), true).filter(|view| view.kind == kind)
}

pub(crate) fn captures(program: u64) -> bool {
    matches!(
        program,
        state::WATER | state::WATER_SSR | state::WATER_RESOLVE | state::ALPHA_RESOLVE
    )
}

pub(crate) fn note(
    list: &HostList,
    frame: FrameKey,
    program: u64,
    lookup: Lookup<'_>,
    bias: impl FnOnce() -> Option<Bias>,
) -> bool {
    note_views(
        frame,
        program,
        |slot, kind| view_of(list, lookup, slot, kind),
        bias,
    )
}

fn note_views(
    frame: FrameKey,
    program: u64,
    view: impl Fn(Slot, Kind) -> Option<TitleView>,
    bias: impl FnOnce() -> Option<Bias>,
) -> bool {
    if !frame.current() {
        return false;
    }
    match program {
        state::WATER | state::WATER_SSR => {
            let (Some(surface), Some(depth), Some(hit)) = (
                view(WATER_SURFACE, Kind::Shader),
                view(WATER_DEPTH, Kind::Shader),
                view(WATER_HIT, Kind::Unordered),
            ) else {
                return false;
            };
            let Some(bias) = bias() else {
                captured(frame, |held| {
                    held.merge(Held { water_seen: true, ..Held::default() });
                });
                dropped(&WATER_DROPPED, "water", "the roughness bias has no retained backing");
                return false;
            };
            captured(frame, |held| {
                held.merge(Held {
                    water: Some(WaterPrepass { surface, depth, hit, bias }),
                    water_seen: true,
                    ..Held::default()
                });
            });
            WATER_CAPTURED.fetch_add(1, Relaxed);
            true
        }
        state::WATER_RESOLVE => {
            let owners = view(WATER_OWNERS, Kind::Shader);
            let noted = owners.is_some();
            captured(frame, |held| {
                held.water_owners_seen = true;
                held.water_owners = owners;
            });
            noted
        }
        state::ALPHA_RESOLVE => {
            let (Some(layer), Some(distance)) = (
                view(GLASS_LAYER, Kind::Shader),
                view(GLASS_DISTANCE, Kind::Shader),
            ) else {
                return false;
            };
            let owners = view(GLASS_OWNERS, Kind::Shader);
            captured(frame, |held| {
                held.merge(Held { glass: Some(GlassResolve { layer, distance, owners }), ..Held::default() });
            });
            GLASS_CAPTURED.fetch_add(1, Relaxed);
            true
        }
        _ => false,
    }
}

fn lookup_frame(frames: &mut Vec<(FrameKey, Held)>, frame: FrameKey, consume: bool) -> Held {
    let Some(at) = frames.iter().position(|(key, _)| *key == frame) else {
        return Held::default();
    };
    if consume { frames.remove(at).1 } else { frames[at].1.clone() }
}

pub(crate) fn take(frame: FrameKey) -> Held {
    if !frame.current() {
        return Held::default();
    }
    let mut held = lookup_frame(&mut frames(), frame, false);
    LOCAL.with(|local| {
        if let Some(local) = local.borrow().as_ref() {
            held.merge(local.lock().unwrap_or_else(|e| e.into_inner()).clone());
        }
    });
    held
}

/// A Beer evaluate consumes only the submitted app frame (or earlier passes of
/// its own list). Captures after this evaluate cannot be charged to it.
pub(crate) fn take_for_eval(frame: FrameKey) -> Held {
    if matches!(frame, FrameKey::Legacy(_)) {
        return take(frame);
    }
    if !frame.current() {
        RING_MISS.fetch_add(1, Relaxed);
        return Held::default();
    }
    let mut held = lookup_frame(&mut frames(), frame, true);
    LOCAL.with(|local| {
        if let Some(local) = local.borrow().as_ref() {
            held.merge(std::mem::take(&mut *local.lock().unwrap_or_else(|e| e.into_inner())));
        }
    });
    if held.is_empty() {
        RING_MISS.fetch_add(1, Relaxed);
    }
    held
}

pub(crate) fn clear() {
    let mut frames = frames();
    for (_, held) in frames.drain(..) {
        held.note_unused();
    }
}

pub(crate) fn note_predicated_capture() {
    PREDICATED_CAPTURES.fetch_add(1, Relaxed);
}

#[cfg(test)]
pub(crate) fn test_owners_copy() -> Arc<HostTexture> {
    let texture = super::super::stable_texture([2, 2], DXGI_FORMAT_R32_UINT).unwrap();
    Arc::new(HostTexture::new_for_test(texture, barriers::LAYOUT_COMMON))
}

#[cfg(test)]
pub(crate) fn test_capture_owners(key: FrameKey) {
    captured(key, |held| {
        held.water_owners_seen = true;
        held.water_owners = Some(TitleView::of_copy(test_owners_copy(), Kind::Shader));
    });
}

#[cfg(test)]
pub(crate) fn test_has_owners(key: FrameKey) -> bool {
    take(key).water_owners.is_some()
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub(crate) struct Counts {
    pub water_captured: u64,
    pub glass_captured: u64,
    pub water_recorded: u64,
    pub glass_recorded: u64,
    pub water_dropped: u64,
    pub glass_dropped: u64,
    pub owners_dropped: u64,
    pub water_no_owners: u64,
    pub glass_no_owners: u64,
    pub water_unused: u64,
    pub glass_unused: u64,
    pub water_superseded: u64,
    pub glass_superseded: u64,
    pub ring_miss: u64,
    pub predicated_captures: u64,
}

static WATER_CAPTURED: AtomicU64 = AtomicU64::new(0);
static GLASS_CAPTURED: AtomicU64 = AtomicU64::new(0);
static WATER: AtomicU64 = AtomicU64::new(0);
static GLASS: AtomicU64 = AtomicU64::new(0);
static WATER_DROPPED: AtomicU64 = AtomicU64::new(0);
static GLASS_DROPPED: AtomicU64 = AtomicU64::new(0);
static OWNERS_DROPPED: AtomicU64 = AtomicU64::new(0);

static WATER_NO_OWNERS: AtomicU64 = AtomicU64::new(0);
static GLASS_NO_OWNERS: AtomicU64 = AtomicU64::new(0);
static WATER_UNUSED: AtomicU64 = AtomicU64::new(0);
static GLASS_UNUSED: AtomicU64 = AtomicU64::new(0);
static WATER_SUPERSEDED: AtomicU64 = AtomicU64::new(0);
static GLASS_SUPERSEDED: AtomicU64 = AtomicU64::new(0);
static RING_MISS: AtomicU64 = AtomicU64::new(0);
static PREDICATED_CAPTURES: AtomicU64 = AtomicU64::new(0);

pub(crate) fn counts() -> Counts {
    Counts {
        water_captured: WATER_CAPTURED.load(Relaxed),
        glass_captured: GLASS_CAPTURED.load(Relaxed),
        water_recorded: WATER.load(Relaxed),
        glass_recorded: GLASS.load(Relaxed),
        water_dropped: WATER_DROPPED.load(Relaxed),
        glass_dropped: GLASS_DROPPED.load(Relaxed),
        owners_dropped: OWNERS_DROPPED.load(Relaxed),
        water_no_owners: WATER_NO_OWNERS.load(Relaxed),
        glass_no_owners: GLASS_NO_OWNERS.load(Relaxed),
        water_unused: WATER_UNUSED.load(Relaxed),
        glass_unused: GLASS_UNUSED.load(Relaxed),
        water_superseded: WATER_SUPERSEDED.load(Relaxed),
        glass_superseded: GLASS_SUPERSEDED.load(Relaxed),
        ring_miss: RING_MISS.load(Relaxed),
        predicated_captures: PREDICATED_CAPTURES.load(Relaxed),
    }
}

fn said(n: u64) -> bool {
    n <= 8 || n.is_power_of_two()
}

fn dropped(counter: &AtomicU64, layer: &str, why: &'static str) {
    let n = counter.fetch_add(1, Relaxed) + 1;
    if said(n) {
        tracing::warn!("LARP_RR_RAW_SURFACE_DROPPED layer={layer} n={n} why=\"{why}\"");
    }
}

pub(crate) fn note_recorded(water: bool, glass: bool) {
    if water {
        recorded(&WATER, "water");
    }
    if glass {
        recorded(&GLASS, "glass");
    }
}

fn recorded(counter: &AtomicU64, layer: &str) {
    if counter.fetch_add(1, Relaxed) == 0 {
        tracing::info!("LARP_RR_RAW_SURFACE layer={layer} first=1");
    }
}

pub(crate) struct Scene<'a> {
    pub depth: &'a ID3D12Resource,
    pub render: [u32; 2],
    pub grid: [u32; 2],
    pub diffuse_albedo: &'a ID3D12Resource,
    pub policy: GuidePolicy,
}

pub(crate) struct Layers<'a> {
    pub water: Option<water::Inputs<'a>>,
    pub glass: Option<glass::Inputs<'a>>,
    access: Access<'a>,
}

impl<'a> Layers<'a> {
    fn none(list: &'a HostList) -> Self {
        Self {
            water: None,
            glass: None,
            access: entered(list, Vec::new()),
        }
    }

    pub(crate) fn transitions(&self) -> usize {
        self.access.transitions()
    }
}

fn ray_grid(rays: &ID3D12Resource, render: [u32; 2], hint: [u32; 2]) -> [u32; 2] {
    let desc = unsafe { rays.GetDesc() };
    let size = [u32::try_from(desc.Width).unwrap_or(u32::MAX), desc.Height];
    [render, render.map(|n| n.div_ceil(2))]
        .into_iter()
        .find(|grid| *grid == size)
        .unwrap_or(hint)
}

fn owners_of<'a>(
    list: &HostList,
    owners: Option<&'a TitleView>,
    grid: [u32; 2],
    no_owners: &AtomicU64,
) -> Option<Request<'a>> {
    let Some(owners) = owners else {
        no_owners.fetch_add(1, Relaxed);
        return None;
    };
    let request = Request::read(owners, OWNER_FORMATS, grid);
    let facts = request.facts(list);
    let validation = (facts.size[0] >= grid[0] && facts.size[1] >= grid[1])
        .then_some(())
        .ok_or("the ray owners do not match the ray grid")
        .and_then(|_| check_texture(owners.resource(), grid, DXGI_FORMAT_R32_UINT))
        .and_then(|_| plan_access(&[facts]).map(|_| ()));
    if let Err(why) = validation {
        dropped(&OWNERS_DROPPED, "owners", why);
        return None;
    }
    Some(request)
}

fn check_read(list: &HostList, request: Request<'_>, no_layout: &'static str) -> Result<(), &'static str> {
    plan_access(&[request.facts(list)]).map(|_| ()).map_err(|why| {
        if why == "a raw reflection surface has no defined layout" { no_layout } else { why }
    })
}

fn water_layer<'a>(
    list: &HostList,
    noted: &'a WaterPrepass,
    owners: Option<&'a TitleView>,
    scene: &Scene<'a>,
) -> Result<(water::Inputs<'a>, Vec<Request<'a>>), &'static str> {
    water::prepare()?;
    let render = scene.render;
    let grid = ray_grid(noted.hit.resource(), render, scene.grid);
    texture_desc(noted.surface.resource(), render)?;
    depth_view(noted.depth.resource(), render)?;
    depth_view(scene.depth, render)?;
    ray_views(noted.hit.resource(), None, render, grid)?;
    let roughness_bias = noted.bias.constants();
    if let Constants::Gpu(slice) = &roughness_bias {
        validate_slice(slice, BIAS_BYTES as u32)?;
    }
    let mut requests = vec![
        Request::read(&noted.surface, SURFACE_FORMATS, render),
        Request::read(&noted.depth, DEPTH_FORMATS, render),
        Request::read(&noted.hit, RAY_FORMATS, grid),
    ];
    for (request, site) in requests.iter().copied().zip([
        "water surface has no defined layout", "water depth has no defined layout", "water distance has no defined layout",
    ]) {
        check_read(list, request, site)?;
    }
    let owners = owners_of(list, owners, grid, &WATER_NO_OWNERS);
    requests.extend(owners);
    let inputs = water::Inputs {
        surface: noted.surface.resource(),
        surface_depth: noted.depth.resource(),
        scene_depth: scene.depth,
        distance: noted.hit.resource(),
        owners: owners.map(|request| request.view.resource()),
        grid,
        roughness_bias,
    };
    Ok((inputs, requests))
}

fn glass_layer<'a>(
    list: &HostList,
    noted: &'a GlassResolve,
    scene: &Scene<'a>,
) -> Result<(glass::Inputs<'a>, Vec<Request<'a>>), &'static str> {
    glass::prepare()?;
    let render = scene.render;
    let grid = ray_grid(noted.distance.resource(), render, scene.grid);
    texture_desc(noted.layer.resource(), render)?;
    depth_view(scene.depth, render)?;
    ray_views(noted.distance.resource(), None, render, grid)?;
    WriteView::texture(scene.diffuse_albedo, render, DXGI_FORMAT_R16G16B16A16_FLOAT)?;
    let mut requests = vec![
        Request::read(&noted.layer, LAYER_FORMATS, render),
        Request::read(&noted.distance, RAY_FORMATS, grid),
    ];
    for (request, site) in requests.iter().copied().zip([
        "glass layer has no defined layout", "glass distance has no defined layout",
    ]) {
        check_read(list, request, site)?;
    }
    let owners = owners_of(list, noted.owners.as_ref(), grid, &GLASS_NO_OWNERS);
    requests.extend(owners);
    let inputs = glass::Inputs {
        layer: noted.layer.resource(),
        scene_depth: scene.depth,
        distance: noted.distance.resource(),
        owners: owners.map(|request| request.view.resource()),
        grid,
        diffuse_albedo: scene.diffuse_albedo,
    };
    Ok((inputs, requests))
}

fn kept<'a, T>(
    planned: Result<(T, Vec<Request<'a>>), &'static str>,
    requests: &mut Vec<Request<'a>>,
    counter: &AtomicU64,
    layer: &str,
) -> Option<T> {
    match planned {
        Ok((inputs, reads)) => {
            requests.extend(reads);
            Some(inputs)
        }
        Err(why) => {
            dropped(counter, layer, why);
            None
        }
    }
}

impl Held {
    pub(crate) fn layers<'a>(&'a self, list: &'a HostList, scene: Scene<'a>) -> Layers<'a> {
        if scene.policy == GuidePolicy::Off || (self.water.is_none() && self.glass.is_none()) {
            return Layers::none(list);
        }
        let mut requests = Vec::new();
        let water = self.water.as_ref().and_then(|noted| {
            let layer = water_layer(list, noted, self.water_owners.as_ref(), &scene);
            kept(layer, &mut requests, &WATER_DROPPED, "water")
        });
        let glass = self.glass.as_ref().and_then(|noted| {
            let layer = glass_layer(list, noted, &scene);
            kept(layer, &mut requests, &GLASS_DROPPED, "glass")
        });
        let pairs = match planned(list, &requests) {
            Ok(pairs) => pairs,
            Err(why) => {
                if water.is_some() {
                    dropped(&WATER_DROPPED, "water", why);
                }
                if glass.is_some() {
                    dropped(&GLASS_DROPPED, "glass", why);
                }
                return Layers::none(list);
            }
        };
        Layers {
            water,
            glass,
            access: entered(list, pairs),
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Origin {
    Position,
    Offset,
}

pub(crate) fn jitter_retained(camera: &Camera, render: [u32; 2], title_jitter: [f32; 2]) -> bool {
    let traced = camera.jitter_pixels(render);
    (0..2).all(|axis| (traced[axis] - title_jitter[axis]).abs() <= 0.015)
}

pub(crate) fn eye_origin_from_hint(camera: &Camera, hint: &[[f32; 4]; 4]) -> Option<Origin> {
    let error = |origin| {
        let position = match origin {
            Origin::Position => camera.position,
            Origin::Offset => camera.position.map(|at| -at),
        };
        let ours = crate::rrhit::GpuCamera::from_rh_pose(camera.world_to_view, position, [0.0; 2])?.world_to_view_lh;
        if !hint.iter().flatten().all(|value| value.is_finite()) {
            return None;
        }
        let rotation = (0..3)
            .flat_map(|r| (0..3).map(move |c| (ours[r][c] - hint[r][c]).abs()))
            .fold(0.0f32, f32::max);
        let translation = (0..3)
            .map(|c| (ours[3][c] - hint[3][c]).abs())
            .fold(0.0f32, f32::max);
        (rotation <= 1e-2 && translation.is_finite()).then_some(translation)
    };
    let position = error(Origin::Position)?;
    let offset = error(Origin::Offset)?;
    let (best, least, most) = if position <= offset {
        (Origin::Position, position, offset)
    } else {
        (Origin::Offset, offset, position)
    };
    (most > 0.5 && least <= 0.05 && least * 4.0 < most).then_some(best)
}

