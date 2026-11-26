//! `xmem.dll`: console memory, served from host memory. The GPU side works
//! from CPU addresses (unified memory), so memory types and bandwidth
//! classes change nothing here; what constrains addresses (alignment,
//! 2 MiB pages, address-bit limits) is honoured.
#![allow(non_snake_case)]
// Title code calls these through its import table, passing pointers the real
// API would trust.
#![allow(clippy::not_unsafe_ptr_arg_deref)]

use std::alloc::{Layout, alloc, dealloc};
use std::collections::{BTreeMap, HashMap};
use std::ffi::c_void;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, LazyLock, Mutex, MutexGuard};

use windows_sys::Win32::Foundation::{
    CloseHandle, ERROR_COMMITMENT_LIMIT, HANDLE, INVALID_HANDLE_VALUE,
};
use windows_sys::Win32::System::Memory::{
    CreateFileMappingW, MEM_ADDRESS_REQUIREMENTS, MEM_COMMIT, MEM_EXTENDED_PARAMETER,
    MEM_PRESERVE_PLACEHOLDER, MEM_RELEASE, MEM_REPLACE_PLACEHOLDER, MEM_RESERVE,
    MEM_RESERVE_PLACEHOLDER, MEMORY_BASIC_INFORMATION, MEMORY_MAPPED_VIEW_ADDRESS, MapViewOfFile3,
    MemExtendedParameterAddressRequirements, PAGE_NOACCESS, PAGE_READWRITE, SEC_COMMIT,
    SEC_RESERVE, UnmapViewOfFile2, VirtualAlloc, VirtualAlloc2, VirtualFree, VirtualQuery,
    VirtualQueryEx,
};
use windows_sys::Win32::System::ProcessStatus::{
    K32GetPerformanceInfo, K32GetProcessMemoryInfo, PERFORMANCE_INFORMATION,
    PROCESS_MEMORY_COUNTERS,
};
use windows_sys::Win32::System::Threading::GetCurrentProcess;
use windows_sys::core::BOOL;

use crate::{HleModule, hle_export};

const MIB: usize = 1 << 20;

/// Whether we run under Wine (its ntdll exports `wine_get_version`).
pub(crate) fn on_wine() -> bool {
    static WINE: LazyLock<bool> = LazyLock::new(|| {
        use windows_sys::Win32::System::LibraryLoader::{GetModuleHandleA, GetProcAddress};
        // SAFETY: plain lookups in ntdll, always loaded.
        unsafe {
            let ntdll = GetModuleHandleA(c"ntdll.dll".as_ptr().cast());
            !ntdll.is_null() && GetProcAddress(ntdll, c"wine_get_version".as_ptr().cast()).is_some()
        }
    });
    *WINE
}

/// Standard memory the title has handed to the system.
static TRANSFERRED: AtomicUsize = AtomicUsize::new(0);

// Console additions to the host's flags.
/// 2 MiB pages; the host reads this bit as large pages, which need a
/// privilege.
const PAGES_2M: u32 = 0x2000_0000;
/// With `PAGES_2M`: 64 KiB pages; the host reads it as AWE memory.
const PAGES_64K_BIT: u32 = 0x40_0000;
const PAGES_64K: u32 = PAGES_2M | PAGES_64K_BIT;
/// The host's protection constants and `PAGE_GUARD`. Above them the console
/// adds GPU access bits (0x800-0x40000). Write-combining and uncached are
/// dropped too: our GPU side reads this memory through the CPU.
const HOST_PROTECTION: u32 = 0x1ff;
/// XMem flags of memory both processors reach: all of ours.
const GRAPHICS: u64 = 3;
/// XMem flag bit of 32-bit graphics memory.
const ADDRESS_32BIT: u64 = 4;
/// The host's write watching (not in windows-sys' memory module).
const MEM_WRITE_WATCH: u32 = 0x20_0000;
/// Coalesces adjacent placeholders back into one (not in windows-sys' memory module).
const MEM_COALESCE_PLACEHOLDERS: u32 = 0x0000_0001;

/// The addresses XMem `flags` allow, first and last: the low 4 GiB for
/// 32-bit memory; else from 4 GiB (kept for 32-bit requests, which the
/// title's big pools would otherwise crowd out) up to 46 down to 40 bits
/// from the field at bit 12, or 40 bits without one: the console keeps
/// title memory there, and its ray-tracing structures must be (Grand Theft
/// Auto VI's BVH builder refuses one above; the title asks for its GPU heap
/// with no field). Decision 0001.
fn address_range(flags: u64) -> (usize, usize) {
    let bits = match (flags & ADDRESS_32BIT, flags >> 12 & 7) {
        (0, 0) => 40,
        (0, field) => 47 - field,
        _ => return (0, u32::MAX as usize),
    };
    (1 << 32, (1 << bits) - 1)
}

pub extern "system" fn XMemVirtualAlloc(
    base: *mut c_void,
    size: usize,
    kind: u32,
    flags: u64,
    protect: u32,
) -> *mut c_void {
    let (lowest, highest) = address_range(flags);
    let mut requirements = MEM_ADDRESS_REQUIREMENTS {
        LowestStartingAddress: lowest as *mut c_void,
        HighestEndingAddress: highest as *mut c_void,
        Alignment: if kind & (PAGES_2M | PAGES_64K_BIT) == PAGES_2M {
            2 * MIB
        } else {
            0
        },
    };
    let mut protect = match protect & HOST_PROTECTION {
        0 => PAGE_NOACCESS,
        p => p,
    };
    // A reservation of 64 KiB pages takes physical pages later
    // (`XMemMapPhysicalPages`); on the host only a placeholder can.
    // shortcut: committing part of such a reservation later would fail
    // (Grand Theft Auto VI's 23 calls never do); replace that part of the
    // placeholder then.
    let placeholder = kind & PAGES_64K == PAGES_64K && kind & MEM_COMMIT == 0;
    if placeholder {
        if kind & MEM_REPLACE_PLACEHOLDER != 0 {
            // Part of a placeholder the title split: it stays one.
            return base;
        }
        protect = PAGE_NOACCESS;
    }
    let mut kind = kind & !(PAGES_2M | PAGES_64K_BIT);
    if placeholder {
        kind |= MEM_RESERVE | MEM_RESERVE_PLACEHOLDER;
    }
    let mut parameter = MEM_EXTENDED_PARAMETER::default();
    parameter.Anonymous1._bitfield = MemExtendedParameterAddressRequirements as u64;
    parameter.Anonymous2.Pointer = (&raw mut requirements).cast();
    // Address requirements apply to reservations at an address of our choice.
    let constrained = base.is_null();
    if constrained {
        kind |= MEM_RESERVE;
        // The GPU side copies only the pages the title wrote since its last
        // copy (`victory_gpu`, decision 0007); placeholders cannot be
        // watched (their physical-page views are copied whole).
        if kind & MEM_RESERVE_PLACEHOLDER == 0 {
            kind |= MEM_WRITE_WATCH;
        }
    }
    // SAFETY: the title's own arguments, cleaned of console bits; the
    // parameter points at `requirements`, which outlives the call.
    let allocate = |parameter: &mut MEM_EXTENDED_PARAMETER| unsafe {
        VirtualAlloc2(
            GetCurrentProcess(),
            base,
            size,
            kind,
            protect,
            if constrained {
                parameter
            } else {
                std::ptr::null_mut()
            },
            constrained.into(),
        )
    };
    let mut at = allocate(&mut parameter);
    // A 32-bit request that found no room below 4 GiB: the guards there
    // make way for it.
    if at.is_null() && constrained && highest < FOUR_GIB {
        at = low_guards::retry(size, || allocate(&mut parameter));
    }
    if at.is_null() {
        let error = std::io::Error::last_os_error();
        if kind & MEM_COMMIT != 0 {
            commit_refused(size, "virtual memory", error);
        } else {
            tracing::warn!(
                size,
                kind = format_args!("{kind:#x}"),
                flags = format_args!("{flags:#x}"),
                %error,
                "XMemVirtualAlloc refused"
            );
        }
    }
    if base.is_null() {
        tracing::debug!(
            size,
            kind = format_args!("{kind:#x}"),
            flags = format_args!("{flags:#x}"),
            at = format_args!("{at:p}"),
            "XMemVirtualAlloc"
        );
    }
    at
}

/// `MEMORY_BASIC_INFORMATION` (the console's first 0x30 bytes are the
/// same), then the XMem flags and tag.
#[repr(C)]
pub struct BasicInformation {
    host: MEMORY_BASIC_INFORMATION,
    flags: u64,
    tag_code: u32,
    tag: [u8; 4],
}

// shortcut: every committed page reports graphics memory and no tag, since
// all of it is GPU-reachable here (Grand Theft Auto VI's BVH builder, the
// only caller, wants graphics memory); remember the flags of
// `XMemVirtualAlloc` regions if a title tells CPU-only memory apart.
pub extern "system" fn XMemVirtualQuery(
    process: HANDLE,
    address: *const c_void,
    out: *mut BasicInformation,
) -> BOOL {
    let size = size_of::<MEMORY_BASIC_INFORMATION>();
    // SAFETY: the title passes room for the whole structure; the host
    // fails on a null one.
    unsafe {
        if VirtualQueryEx(process, address, out.cast(), size) == 0 {
            return 0;
        }
        let info = &mut *out;
        info.flags = if info.host.State == MEM_COMMIT {
            GRAPHICS
        } else {
            0
        };
        info.tag_code = 0;
        info.tag = [0; 4];
    }
    1
}

// `XMemAlloc` attributes: alignment as log2 (5 bits at 24, 4 bytes and up
// from 2), then the memory type, then bit 33: a 32-bit address.
const ALIGNMENT_SHIFT: u64 = 24;
const ALLOC_32BIT: u64 = 1 << 33;
/// Our block header: the block's size and alignment, just below the
/// pointer handed out.
const HEADER: usize = 2 * size_of::<usize>();

fn layout(size: usize, attributes: u64) -> Option<Layout> {
    // An alignment of at least 16 leaves room for the header.
    let align = 1usize << (attributes >> ALIGNMENT_SHIFT & 0x1f).max(4);
    Layout::from_size_align(size.checked_add(align)?, align).ok()
}

type AllocRoutine = extern "system" fn(usize, u64) -> *mut c_void;
type FreeRoutine = extern "system" fn(*mut c_void, u64);

/// The allocation and free routines the title's exe exports as
/// `__XMemAllocationHooks__` (Grand Theft Auto VI does): `XMemAlloc` and
/// `XMemFree` call them, for the title's own calls and its middleware's;
/// the `…Default` exports do not.
fn hooks() -> [usize; 2] {
    static AT: std::sync::OnceLock<usize> = std::sync::OnceLock::new();
    let at = match AT.get() {
        Some(&at) => at,
        // Looked up once the title is mapped, which is before it runs.
        None => match crate::runtime::main_image() {
            Some(base) => *AT.get_or_init(|| {
                use windows_sys::Win32::System::LibraryLoader::GetProcAddress;
                // SAFETY: a mapped image and a NUL-terminated name.
                let at = unsafe {
                    GetProcAddress(base as _, c"__XMemAllocationHooks__".as_ptr().cast())
                }
                .map_or(0, |f| f as usize);
                tracing::info!(found = at != 0, "xmem allocation hooks");
                at
            }),
            None => 0,
        },
    };
    if at == 0 {
        return [0; 2];
    }
    // SAFETY: the export is two routine pointers.
    unsafe { (at as *const [usize; 2]).read() }
}

/// The title's general allocator, for middleware too: its hook if it has
/// one, else [`XMemAllocDefault`].
pub extern "system" fn XMemAlloc(size: usize, attributes: u64) -> *mut c_void {
    match hooks()[0] {
        0 => XMemAllocDefault(size, attributes),
        hook => {
            // SAFETY: the title's own routine of this type.
            let alloc: AllocRoutine = unsafe { std::mem::transmute(hook) };
            alloc(size, attributes)
        }
    }
}

/// See [`XMemAlloc`].
pub extern "system" fn XMemFree(address: *mut c_void, attributes: u64) {
    match hooks()[1] {
        0 => XMemFreeDefault(address, attributes),
        hook => {
            // SAFETY: the title's own routine of this type.
            let free: FreeRoutine = unsafe { std::mem::transmute(hook) };
            free(address, attributes)
        }
    }
}

/// The system allocator behind [`XMemAlloc`].
pub extern "system" fn XMemAllocDefault(size: usize, attributes: u64) -> *mut c_void {
    if attributes & ALLOC_32BIT != 0 {
        return XMemVirtualAlloc(
            std::ptr::null_mut(),
            size,
            MEM_RESERVE | MEM_COMMIT,
            GRAPHICS | ADDRESS_32BIT,
            PAGE_READWRITE,
        );
    }
    let Some(layout) = layout(size, attributes) else {
        return std::ptr::null_mut();
    };
    // shortcut: the host heap's addresses lie above 2^40, unlike the
    // console's; nothing seen builds ray-tracing structures in this memory
    // (Grand Theft Auto VI uses its GPU heap). Sub-allocate from a
    // reservation below 2^40 if one does.
    // SAFETY: the layout has a non-zero size.
    let block = unsafe { alloc(layout) };
    if block.is_null() {
        tracing::warn!(size, "XMemAllocDefault: the host heap is out of memory");
        return block.cast();
    }
    // SAFETY: the block holds the alignment (at least the header) and then
    // `size` bytes.
    unsafe {
        let user = block.add(layout.align());
        user.sub(HEADER)
            .cast::<[usize; 2]>()
            .write([layout.size(), layout.align()]);
        user.cast()
    }
}

/// Frees what [`XMemAllocDefault`] returned, given the same attributes.
pub extern "system" fn XMemFreeDefault(address: *mut c_void, attributes: u64) {
    if address.is_null() {
        return;
    }
    // SAFETY: the address came from `XMemAlloc` with these attributes: a
    // whole reservation, or a header-prefixed block.
    unsafe {
        if attributes & ALLOC_32BIT != 0 {
            VirtualFree(address, 0, MEM_RELEASE);
            return;
        }
        let user = address.cast::<u8>();
        let [size, align] = user.sub(HEADER).cast::<[usize; 2]>().read();
        dealloc(
            user.sub(align),
            Layout::from_size_align_unchecked(size, align),
        );
    }
}

/// A retail console has no tools memory.
pub extern "system" fn XMemIsToolsMemAvailable() -> BOOL {
    0
}

// Physical pages: on the console, 64 KiB frames a title maps into its own
// reservations, at more than one address if it likes. Here each allocation
// is a pagefile-backed section, its pages are 64 KiB slices of it, and a
// mapping is a view of consecutive slices in place of a host placeholder.

const PAGE: usize = 64 << 10;

static NEXT_SECTION: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(1);

struct Section {
    id: u64,
    handle: HANDLE,
    size: usize,
    committed_whole: bool,
}

// SAFETY: a section handle may be used from any thread.
unsafe impl Send for Section {}
// SAFETY: as above.
unsafe impl Sync for Section {}

impl Drop for Section {
    fn drop(&mut self) {
        // SAFETY: our handle; views keep the section alive on their own.
        unsafe { CloseHandle(self.handle) };
    }
}

/// A live reference to an `xmem` physical-page backing section.
#[derive(Clone)]
pub struct PhysicalSection(Arc<Section>);

impl PhysicalSection {
    /// Monotonic identifier for this section allocation.
    pub fn id(&self) -> u64 {
        self.0.id
    }

    /// Underlying Win32 section handle (`HANDLE` as `isize`), kept alive by `self`.
    pub fn raw_handle(&self) -> isize {
        self.0.handle as isize
    }

    /// Total byte size of the section.
    pub fn size(&self) -> usize {
        self.0.size
    }

    /// Whether the section was created with `SEC_COMMIT`.
    pub fn committed_whole(&self) -> bool {
        self.0.committed_whole
    }
}

/// A contiguous mapped view slice of physical pages inside a queried address range.
#[derive(Clone)]
pub struct MappedRun {
    pub va: usize,
    pub len: usize,
    pub section: PhysicalSection,
    pub start_page: usize,
}

/// Returns the mapped physical-page runs intersecting `[base, base + len)`, clipped to it.
pub fn mapped_runs(base: usize, len: usize) -> Vec<MappedRun> {
    if len == 0 {
        return Vec::new();
    }
    let end = base.saturating_add(len);
    let physical = physical();
    let first = physical
        .views
        .range(..=base)
        .next_back()
        .filter(|(at, (size, _))| at.saturating_add(*size) > base)
        .map(|(at, _)| *at);
    let tail = (base < end).then(|| {
        physical
            .views
            .range((
                std::ops::Bound::Excluded(base),
                std::ops::Bound::Excluded(end),
            ))
            .map(|(at, _)| *at)
    });
    let mut out = Vec::new();
    for at in first.into_iter().chain(tail.into_iter().flatten()) {
        let (size, slice) = &physical.views[&at];
        let from = at.max(base);
        let to = at.saturating_add(*size).min(end);
        if from < to {
            out.push(MappedRun {
                va: from,
                len: to - from,
                section: PhysicalSection(slice.section.clone()),
                start_page: slice.index + (from - at) / PAGE,
            });
        }
    }
    out
}

/// Where a page lives, or what a view starts with: a section and a page
/// index in it.
#[derive(Clone)]
struct Slice {
    section: Arc<Section>,
    index: usize,
}

#[derive(Default)]
struct Physical {
    next_page: usize,
    pages: HashMap<usize, Slice>,
    /// Mapped views by address: their length and what they show.
    views: BTreeMap<usize, (usize, Slice)>,
    /// Where each slice (section, page index) is mapped: the addresses of
    /// its page in every view showing it (the GPU side's change tracking
    /// follows writes through one view to the others, `aliases`).
    shown: HashMap<(usize, usize), Vec<usize>>,
}

impl Slice {
    /// The key of page `k` of the slices from this one on in `shown`.
    fn key(&self, k: usize) -> (usize, usize) {
        (Arc::as_ptr(&self.section) as usize, self.index + k)
    }
}

/// Every address of a title view showing a page that title memory at
/// `[at, at + len)` shows, except the page's own address: pushed to `out`
/// as (page address, other address). The GPU side's change tracking
/// (`victory_gpu::watch`) marks writes there too.
pub fn aliases(at: usize, len: usize, out: &mut Vec<(usize, usize)>) {
    let physical = physical();
    let end = at.saturating_add(len);
    let first = physical
        .views
        .range(..=at)
        .next_back()
        .filter(|(base, (size, _))| *base + size > at)
        .map(|(base, _)| *base);
    let starts = first.into_iter().chain(physical.views.range(at.saturating_add(1)..end).map(|(b, _)| *b));
    for base in starts.collect::<Vec<_>>() {
        let (size, slice) = &physical.views[&base];
        let (from, to) = (at.max(base), end.min(base + size));
        for page in (from / PAGE..to.div_ceil(PAGE)).map(|p| p * PAGE) {
            let k = (page - base) / PAGE;
            if let Some(addresses) = physical.shown.get(&slice.key(k)) {
                out.extend(addresses.iter().filter(|&&a| a != page).map(|&a| (page, a)));
            }
        }
    }
}

/// The addresses of title views showing `pages` (page numbers): writes into
/// them through our own views must be reported there.
fn shown_at(pages: &[usize]) -> Vec<usize> {
    let physical = physical();
    pages
        .iter()
        .filter_map(|p| physical.pages.get(p))
        .filter_map(|slice| physical.shown.get(&slice.key(0)))
        .flatten()
        .copied()
        .collect()
}

/// Reports writes into physical pages through our own views at every title
/// view showing them (DirectStorage's page destinations).
fn report_written(shown: &[usize]) {
    for &page in shown {
        #[cfg(test)]
        REPORTED.with(|r| r.borrow_mut().push(page));
        drop(victory_gpu::kernel_will_write(page, PAGE));
    }
}

#[cfg(test)]
thread_local! {
    /// The title addresses this thread's writes into physical pages reported.
    static REPORTED: std::cell::RefCell<Vec<usize>> = const { std::cell::RefCell::new(Vec::new()) };
}

static PHYSICAL: LazyLock<Mutex<Physical>> = LazyLock::new(|| {
    Mutex::new(Physical {
        // Page numbers are opaque to titles; 0 stays unused.
        next_page: 0x10_0000,
        ..Default::default()
    })
});

fn physical() -> MutexGuard<'static, Physical> {
    PHYSICAL.lock().unwrap_or_else(|e| e.into_inner())
}

/// `count` is in and out (pages wanted, pages given); all or nothing here.
pub extern "system" fn XMemAllocatePhysicalPages(
    flags: u64,
    count: *mut usize,
    pages: *mut usize,
) -> BOOL {
    if count.is_null() || pages.is_null() {
        return 0;
    }
    // SAFETY: checked non-null.
    let n = unsafe { *count };
    let Some(allocated) = allocate_pages_inner(flags, n, on_wine()) else {
        // SAFETY: checked non-null.
        unsafe { count.write(0) };
        return 0;
    };
    for (index, number) in allocated.into_iter().enumerate() {
        // SAFETY: the title passes room for `n` page numbers.
        unsafe { pages.add(index).write(number) };
    }
    1
}

fn allocate_pages_inner(flags: u64, n: usize, commit_whole: bool) -> Option<Vec<usize>> {
    let size = n.checked_mul(PAGE).filter(|&s| s > 0)?;
    // A pagefile-backed section of `size` bytes, its pages committed when
    // first mapped or written (`commit`): Grand Theft Auto VI asks for 6.1
    // GiB at once, which a busy host often cannot commit (error 1450).
    // SAFETY: plain section creation.
    let handle = unsafe {
        CreateFileMappingW(
            INVALID_HANDLE_VALUE,
            std::ptr::null(),
            // Under Wine a committed section is a sparse file, free until
            // touched, and committing a reserved one page by page costs a
            // wineserver request each that scans every range committed so
            // far: commit it whole there.
            PAGE_READWRITE | if commit_whole { SEC_COMMIT } else { SEC_RESERVE },
            (size as u64 >> 32) as u32,
            size as u32,
            std::ptr::null(),
        )
    };
    if handle.is_null() {
        let error = std::io::Error::last_os_error();
        tracing::warn!(n, %error, "XMemAllocatePhysicalPages failed");
        return None;
    }
    tracing::debug!(
        n,
        flags = format_args!("{flags:#x}"),
        commit_whole,
        "XMemAllocatePhysicalPages"
    );
    let section = Arc::new(Section {
        id: NEXT_SECTION.fetch_add(1, Ordering::Relaxed),
        handle,
        size,
        committed_whole: commit_whole,
    });
    let mut physical = physical();
    let first = physical.next_page;
    physical.next_page += n * FRAMES;
    let mut numbers = Vec::with_capacity(n);
    for index in 0..n {
        let slice = Slice {
            section: section.clone(),
            index,
        };
        let number = first + index * FRAMES;
        physical.pages.insert(number, slice);
        numbers.push(number);
    }
    Some(numbers)
}

/// Allocates `n` physical 64 KiB pages backed by a `SEC_COMMIT` section (for
/// D3D12 in-place mapping paths/tests that require committed section objects).
pub fn allocate_committed_physical_pages(n: usize) -> Option<Vec<usize>> {
    allocate_pages_inner(0, n, true)
}

/// Page numbers count 4 KiB frames, so a 64 KiB page's is a multiple of
/// 16: Grand Theft Auto VI keeps them as 21-bit `number >> 4` and rebuilds
/// them with `<< 4` (128 GiB of pages at most).
const FRAMES: usize = PAGE >> 12;

/// How many of `pages` are no allocated page (diagnostics: a DirectStorage
/// destination that could not be written).
pub(crate) fn unknown_pages(pages: &[usize]) -> usize {
    let physical = physical();
    pages.iter().filter(|p| !physical.pages.contains_key(p)).count()
}

/// Pages still mapped stay readable through their views until unmapped.
pub extern "system" fn XMemFreePhysicalPages(n: usize, pages: *const usize) -> BOOL {
    if pages.is_null() {
        return 0;
    }
    let mut physical = physical();
    for i in 0..n {
        // SAFETY: the title passes `n` page numbers.
        physical.pages.remove(&unsafe { *pages.add(i) });
    }
    1
}

/// A view of our own on consecutive slices of one section, committed and
/// writable, unmapped when dropped.
struct View {
    at: MEMORY_MAPPED_VIEW_ADDRESS,
    len: usize,
}

impl View {
    /// Maps `n` slices from `slice` on.
    fn map(slice: &Slice, n: usize) -> Option<View> {
        use windows_sys::Win32::System::Memory::{FILE_MAP_WRITE, MapViewOfFile};
        let (offset, len) = ((slice.index * PAGE) as u64, n * PAGE);
        // SAFETY: slices of a section we own; the view is ours until dropped.
        let at = unsafe {
            MapViewOfFile(
                slice.section.handle,
                FILE_MAP_WRITE,
                (offset >> 32) as u32,
                offset as u32,
                len,
            )
        };
        if at.Value.is_null() {
            return None;
        }
        let view = View { at, len };
        commit(at.Value as usize, len).then_some(view)
    }

    fn bytes(&mut self) -> &mut [u8] {
        // SAFETY: the view holds `len` committed read-write bytes, ours
        // alone while `self` lives (other views of the slices only alias
        // them, as the console's do).
        unsafe { std::slice::from_raw_parts_mut(self.at.Value.cast(), self.len) }
    }
}

impl Drop for View {
    fn drop(&mut self) {
        use windows_sys::Win32::System::Memory::UnmapViewOfFile;
        // SAFETY: our view.
        unsafe { UnmapViewOfFile(self.at) };
    }
}

/// The pages behind bytes `[offset, offset + len)` of `pages` (64 KiB
/// each), as runs of consecutive slices of one section: each run's first
/// slice and its length in pages. One look at the page table, which the
/// title's own mapping calls share with every DirectStorage worker. `None`
/// if a page is unknown or `pages` ends early.
fn runs(pages: &[usize], offset: usize, len: usize) -> Option<Vec<(Slice, usize)>> {
    let end = offset.checked_add(len)?;
    let pages = pages.get(offset / PAGE..end.div_ceil(PAGE))?;
    let physical = physical();
    let mut runs: Vec<(Slice, usize)> = Vec::new();
    for page in pages {
        let slice = physical.pages.get(page)?;
        match runs.last_mut() {
            Some((first, n))
                if Arc::ptr_eq(&first.section, &slice.section)
                    && slice.index == first.index + *n =>
            {
                *n += 1;
            }
            _ => runs.push((slice.clone(), 1)),
        }
    }
    Some(runs)
}

/// Copies `data` into physical pages, from `offset` bytes into the first,
/// whether or not they are mapped anywhere (DirectStorage destinations).
/// One view per run of consecutive pages, not one per page: each view
/// costs a map, a commit and an unmap (which flushes every core's TLB).
/// False if a page is unknown or the host fails.
pub(crate) fn write_physical(pages: &[usize], offset: usize, data: &[u8]) -> bool {
    let Some(runs) = runs(pages, offset, data.len()) else {
        return false;
    };
    let (mut within, mut done) = (offset % PAGE, 0);
    for (slice, n) in &runs {
        let Some(mut view) = View::map(slice, *n) else {
            return false;
        };
        let k = (n * PAGE - within).min(data.len() - done);
        view.bytes()[within..within + k].copy_from_slice(&data[done..done + k]);
        (within, done) = (0, done + k);
    }
    // Where the pages show once written (see `PageWindow`).
    report_written(&shown_at(pages.get(offset / PAGE..(offset + data.len()).div_ceil(PAGE)).unwrap_or(&[])));
    true
}

/// Bytes `[offset, offset + len)` of physical pages, writable in place
/// until dropped: DirectStorage decodes into it instead of a buffer it
/// would then copy.
pub(crate) struct PageWindow {
    view: View,
    within: usize,
    len: usize,
    /// The pages (page numbers) the bytes reach: the title views showing
    /// them when the window is done are told. Looked up then, not when the
    /// window opens: a decode takes milliseconds, and the title may map a
    /// page at another address meanwhile (its GPU heap); a copy that took
    /// the page there before the bytes landed would never hear of them. An
    /// address that stops showing a page meanwhile was told by the unmap.
    pages: Vec<usize>,
}

impl Drop for PageWindow {
    fn drop(&mut self) {
        report_written(&shown_at(&self.pages));
    }
}

impl PageWindow {
    pub(crate) fn bytes(&mut self) -> &mut [u8] {
        let (within, len) = (self.within, self.len);
        &mut self.view.bytes()[within..within + len]
    }
}

/// A window on bytes `[offset, offset + len)` of `pages` when they are
/// consecutive pages of one allocation (how titles usually hand them out);
/// `None` otherwise (pages of several allocations, out of order, or
/// unknown, or a host failure), which `write_physical` then handles or
/// reports.
pub(crate) fn page_window(pages: &[usize], offset: usize, len: usize) -> Option<PageWindow> {
    let runs = runs(pages, offset, len)?;
    let [(slice, n)] = runs.as_slice() else {
        return None;
    };
    Some(PageWindow {
        view: View::map(slice, *n)?,
        within: offset % PAGE,
        len,
        pages: pages.get(offset / PAGE..(offset + len).div_ceil(PAGE)).unwrap_or(&[]).to_vec(),
    })
}

/// Maps `n` pages at `address`, in place of what is mapped there; null
/// `pages` unmaps. Returns `address`, or null if a page or the host fails.
pub extern "system" fn XMemMapPhysicalPages(
    address: *mut c_void,
    n: usize,
    pages: *const usize,
) -> *mut c_void {
    let base = address as usize;
    let mut physical = physical();
    unmap(&mut physical, base, n * PAGE);
    if pages.is_null() {
        return address;
    }
    // SAFETY: the title passes `n` page numbers.
    let pages = unsafe { std::slice::from_raw_parts(pages, n) };
    let mut i = 0;
    while i < n {
        let Some(first) = physical.pages.get(&pages[i]).cloned() else {
            tracing::warn!(page = pages[i], "XMemMapPhysicalPages: unknown page");
            return std::ptr::null_mut();
        };
        // One view per run of consecutive slices of one section.
        let run = 1 + pages[i + 1..]
            .iter()
            .zip(1..)
            .take_while(|&(page, k)| {
                physical.pages.get(page).is_some_and(|s| {
                    Arc::ptr_eq(&s.section, &first.section) && s.index == first.index + k
                })
            })
            .count();
        if !map(&mut physical, base + i * PAGE, run * PAGE, first) {
            return std::ptr::null_mut();
        }
        i += run;
    }
    address
}

/// One page at each address; null `pages`, or a page number 0, unmaps
/// (Grand Theft Auto VI passes 0 for addresses to clear).
pub extern "system" fn XMemMapPhysicalPagesScatter(
    addresses: *const *mut c_void,
    n: usize,
    pages: *const usize,
) -> BOOL {
    if addresses.is_null() {
        return 0;
    }
    for i in 0..n {
        // SAFETY: the title passes `n` addresses and, unless null, `n` pages.
        let (address, page) = unsafe {
            (
                *addresses.add(i),
                if pages.is_null() || *pages.add(i) == 0 {
                    std::ptr::null()
                } else {
                    pages.add(i)
                },
            )
        };
        if XMemMapPhysicalPages(address, 1, page).is_null() {
            return 0;
        }
    }
    1
}

/// Maps the physical pages shown at `[from, from + len)` at `to` as well,
/// in place of what `to` shows; `from` 0 unmaps. The GPU's page-mapping
/// copies (`victory_gpu`, queue `CopyPageMappingsBatchX`): Grand Theft Auto
/// VI maps pages into a pool view, then has the GPU map them into its tiled
/// heap. Page by page; false if a source page is not mapped physical memory.
pub fn map_alias(to: u64, from: u64, len: u64) -> bool {
    let (to, from, len) = (to as usize, from as usize, len as usize);
    let mut physical = physical();
    unmap(&mut physical, to, len);
    for k in (0..len).step_by(PAGE) {
        if from == 0 {
            break;
        }
        let at = from + k;
        let Some(slice) = physical
            .views
            .range(..=at)
            .next_back()
            .filter(|(base, (size, _))| at < *base + size)
            .map(|(base, (_, s))| Slice {
                index: s.index + (at - base) / PAGE,
                section: s.section.clone(),
            })
        else {
            return false;
        };
        if !map(&mut physical, to + k, PAGE, slice) {
            return false;
        }
    }
    true
}

/// Splits and/or coalesces placeholders so that `[base, base + len)` is a single
/// exact `MEM_RESERVE` placeholder ready for `MapViewOfFile3(..., MEM_REPLACE_PLACEHOLDER)`.
fn prepare_placeholder(base: usize, len: usize) -> bool {
    let Some(end) = base.checked_add(len) else {
        return false;
    };
    if len == 0 {
        return true;
    }
    let mut regions: Vec<(usize, usize)> = Vec::new();
    let mut cursor = base;
    while cursor < end {
        // SAFETY: querying our own process virtual address space.
        let mut info: MEMORY_BASIC_INFORMATION = unsafe { std::mem::zeroed() };
        // SAFETY: valid pointer to zeroed MEMORY_BASIC_INFORMATION.
        let queried = unsafe { VirtualQuery(cursor as *const c_void, &mut info, size_of_val(&info)) };
        if queried == 0 || info.State != MEM_RESERVE {
            return false;
        }
        // `VirtualQuery` sets `BaseAddress` to the queried page and `RegionSize`
        // to the distance from there to the end of the region; `AllocationBase`
        // is the true start of the placeholder VAD.
        let r_base = info.AllocationBase as usize;
        let r_end = (info.BaseAddress as usize).saturating_add(info.RegionSize);
        if r_end <= cursor {
            return false;
        }
        regions.push((r_base, r_end));
        cursor = r_end;
    }
    if regions.len() == 1 {
        let (r_base, r_end) = regions[0];
        if r_base == base && r_end == end {
            return true;
        }
        // SAFETY: `[base, base + len)` lies strictly inside one placeholder.
        return unsafe {
            VirtualFree(
                base as *mut c_void,
                len,
                MEM_RELEASE | MEM_PRESERVE_PLACEHOLDER,
            ) != 0
        };
    }
    let (f_base, f_end) = regions[0];
    if f_base < base {
        // SAFETY: splits `[f_base, f_end)` at `base` while preserving placeholders.
        if unsafe {
            VirtualFree(
                base as *mut c_void,
                f_end - base,
                MEM_RELEASE | MEM_PRESERVE_PLACEHOLDER,
            )
        } == 0
        {
            return false;
        }
    }
    let (l_base, l_end) = *regions.last().expect("regions has >1 element");
    if l_end > end {
        // SAFETY: splits `[l_base, l_end)` at `end` while preserving placeholders.
        if unsafe {
            VirtualFree(
                l_base as *mut c_void,
                end - l_base,
                MEM_RELEASE | MEM_PRESERVE_PLACEHOLDER,
            )
        } == 0
        {
            return false;
        }
    }
    // SAFETY: `[base, end)` now consists solely of contiguous placeholders.
    unsafe {
        VirtualFree(
            base as *mut c_void,
            len,
            MEM_RELEASE | MEM_COALESCE_PLACEHOLDERS,
        ) != 0
    }
}

/// Maps `slice` and the slices after it over `[base, base + len)`, which
/// must lie in placeholder reservation(s).
fn map(physical: &mut Physical, base: usize, len: usize, slice: Slice) -> bool {
    if !prepare_placeholder(base, len) {
        tracing::warn!(
            address = format_args!("{base:#x}"),
            len,
            error = %std::io::Error::last_os_error(),
            "preparing placeholder for physical pages failed"
        );
        return false;
    }
    // SAFETY: `[base, base + len)` is now a single exact placeholder; mapping replaces it.
    let view = unsafe {
        MapViewOfFile3(
            slice.section.handle,
            GetCurrentProcess(),
            base as *const c_void,
            (slice.index * PAGE) as u64,
            len,
            MEM_REPLACE_PLACEHOLDER,
            PAGE_READWRITE,
            std::ptr::null_mut(),
            0,
        )
    };
    if view.Value as usize != base {
        tracing::warn!(
            address = format_args!("{base:#x}"),
            len,
            error = %std::io::Error::last_os_error(),
            "mapping physical pages failed (not a placeholder?)"
        );
        return false;
    }
    if !commit(base, len) {
        // SAFETY: the view just mapped, back to a placeholder.
        unsafe { UnmapViewOfFile2(GetCurrentProcess(), view, MEM_PRESERVE_PLACEHOLDER) };
        return false;
    }
    // New contents, read-write: the GPU side's copies no longer guard it.
    victory_gpu::title_memory_remapped(base, len);
    for k in 0..len / PAGE {
        let shown = physical.shown.entry(slice.key(k)).or_default();
        // Pages shown elsewhere already: guarded here too if they are there.
        victory_gpu::title_memory_aliased(base + k * PAGE, shown);
        shown.push(base + k * PAGE);
    }
    physical.views.insert(base, (len, slice));
    true
}

/// Commits the section pages a view shows (once per page, whichever view).
fn commit(base: usize, len: usize) -> bool {
    if on_wine() {
        return true; // sections are committed whole there
    }
    // SAFETY: `[base, base + len)` is a view of a reserved section.
    if !unsafe { VirtualAlloc(base as *const c_void, len, MEM_COMMIT, PAGE_READWRITE) }.is_null() {
        return true;
    }
    commit_refused(len, "physical pages", std::io::Error::last_os_error());
    false
}

/// Reports memory the host would not give: at the Windows commit limit to
/// `crashes.log`, since the title usually faults soon after on the null it
/// gets; otherwise as a warning.
fn commit_refused(len: usize, what: &str, error: std::io::Error) {
    if error.raw_os_error() == Some(ERROR_COMMITMENT_LIMIT as i32) {
        victory_loader::log_crash(&commit_limit_message(
            len,
            what,
            &error,
            system_commit().as_ref(),
        ));
    } else {
        tracing::warn!(len, %error, "committing {what} failed");
    }
}

/// Reports to `crashes.log` that the host allocator refused `len_bytes` of
/// APU heap memory. There is no Windows error code to give: `std::alloc`
/// allocates with `HeapAlloc`, which does not set one when it fails.
pub(crate) fn report_allocator_refusal(len_bytes: usize) {
    victory_loader::log_crash(&allocator_refusal_message(
        len_bytes,
        system_commit().as_ref(),
    ));
}

/// The system commit, if Windows reports it.
fn system_commit() -> Option<PERFORMANCE_INFORMATION> {
    let mut info = PERFORMANCE_INFORMATION {
        cb: size_of::<PERFORMANCE_INFORMATION>() as u32,
        ..Default::default()
    };
    // SAFETY: the buffer and size describe a writable PERFORMANCE_INFORMATION.
    (unsafe { K32GetPerformanceInfo(&mut info, info.cb) } != 0).then_some(info)
}

fn commit_limit_message(
    len: usize,
    what: &str,
    error: &std::io::Error,
    info: Option<&PERFORMANCE_INFORMATION>,
) -> String {
    refusal_message(
        format_args!(
            "Windows commit limit reached while committing {len} bytes of {what}: {error}"
        ),
        info,
    )
}

fn allocator_refusal_message(len_bytes: usize, info: Option<&PERFORMANCE_INFORMATION>) -> String {
    refusal_message(
        format_args!("the host allocator refused {len_bytes} bytes of APU heap memory"),
        info,
    )
}

/// What the host refused, then the system commit and what the user can do.
fn refusal_message(
    refusal: std::fmt::Arguments<'_>,
    info: Option<&PERFORMANCE_INFORMATION>,
) -> String {
    let mut message = format!("VIctory: {refusal}.\n");
    if let Some(info) = info {
        use std::fmt::Write;

        let committed = info.CommitTotal * info.PageSize / MIB;
        let limit = info.CommitLimit * info.PageSize / MIB;
        let _ = writeln!(
            message,
            "System commit: {committed} MiB of {limit} MiB in use."
        );
    }
    message.push_str(
        "Close other applications or increase the Windows paging file size, then retry.\n",
    );
    message
}

/// Returns `[base, base + len)` to placeholders; views reaching past it
/// are mapped again outside it.
fn unmap(physical: &mut Physical, base: usize, len: usize) {
    // No bytes: no view to return. The search below would still find the
    // view holding `base` and cut it in two there, and its range of views
    // starting inside would run backwards (which `BTreeMap` panics on).
    if len == 0 {
        return;
    }
    let end = base + len;
    // Views do not overlap: the one holding `base`, then those starting
    // inside (the GPU's page mappings make one view per page).
    let first = physical
        .views
        .range(..=base)
        .next_back()
        .filter(|(at, (size, _))| *at + size > base)
        .map(|(at, _)| *at);
    let hit: Vec<usize> = first
        .into_iter()
        .chain(physical.views.range(base + 1..end).map(|(at, _)| *at))
        .collect();
    for at in hit {
        let Some((size, slice)) = physical.views.remove(&at) else {
            continue;
        };
        for k in 0..size / PAGE {
            let key = slice.key(k);
            if let Some(addresses) = physical.shown.get_mut(&key) {
                addresses.retain(|&a| a != at + k * PAGE);
                if addresses.is_empty() {
                    physical.shown.remove(&key);
                }
            }
        }
        victory_gpu::title_memory_remapped(at, size);
        // SAFETY: a view we mapped; it becomes a placeholder again.
        unsafe {
            UnmapViewOfFile2(
                GetCurrentProcess(),
                MEMORY_MAPPED_VIEW_ADDRESS {
                    Value: at as *mut c_void,
                },
                MEM_PRESERVE_PLACEHOLDER,
            )
        };
        if at < base {
            map(physical, at, base - at, slice.clone());
        }
        if at + size > end {
            let index = slice.index + (end - at) / PAGE;
            map(physical, end, at + size - end, Slice { index, ..slice });
        }
    }
}

/// The oldest layout we know; newer titles pass other flag values (Minecraft
/// 0x20000001) and read the same leading fields.
#[repr(C)]
#[derive(Debug, Default)]
pub struct WorkingSet {
    pub title_limit: usize,
    pub title_used: usize,
    pub tools_limit: usize,
    pub tools_used: usize,
    pub stack_used: u32,
    pub physical_pages: u32,
    pub gpu_optimal_limit: usize,
    pub gpu_optimal_used: usize,
    pub tools_gpu_optimal_limit: usize,
    pub tools_gpu_optimal_used: usize,
    pub kernel_pool_used: u32,
    pub kernel_pool_limit: u32,
}

/// The title's budget and our process's commit as what it uses. No tools
/// memory: a retail console.
// shortcut: all fields are filled whatever the flags ask for, and use is
// not split by bandwidth class (GPU-optimal use reads 0); track
// allocations per class if a title budgets from that field.
pub extern "system" fn XMemGetWorkingSetStatistics(_which: u32, out: *mut WorkingSet) -> BOOL {
    if out.is_null() {
        return 0;
    }
    let mut counters = PROCESS_MEMORY_COUNTERS {
        cb: size_of::<PROCESS_MEMORY_COUNTERS>() as u32,
        ..Default::default()
    };
    // SAFETY: our own process and a sized structure.
    unsafe { K32GetProcessMemoryInfo(GetCurrentProcess(), &mut counters, counters.cb) };
    let (gpu_optimal, standard) = victory_gpu::console::current().title_memory();
    let stats = WorkingSet {
        title_limit: gpu_optimal + standard - TRANSFERRED.load(Ordering::Relaxed),
        title_used: counters.PagefileUsage,
        gpu_optimal_limit: gpu_optimal,
        ..Default::default()
    };
    // SAFETY: checked non-null; the title passes room for the structure.
    unsafe { out.write(stats) };
    1
}

/// Hands title memory (standard, in 2 MiB pages) to the system. The other
/// transfers involve tools memory, which a retail console has none of.
pub extern "system" fn XMemTransferMemory(kind: u32, size: usize) -> BOOL {
    const TITLE_TO_SYSTEM: u32 = 0;
    tracing::info!(kind, size, "XMemTransferMemory");
    if size == 0 {
        return 1;
    }
    let Some(size) = size.checked_next_multiple_of(2 * MIB) else {
        return 0;
    };
    let standard = victory_gpu::console::current().title_memory().1;
    let moved = kind == TITLE_TO_SYSTEM
        && TRANSFERRED
            .fetch_update(Ordering::Relaxed, Ordering::Relaxed, |t| {
                t.checked_add(size).filter(|&t| t <= standard)
            })
            .is_ok();
    moved.into()
}

pub(crate) fn module() -> HleModule {
    HleModule {
        name: "xmem",
        dlls: &["xmem.dll"],
        exports: vec![
            hle_export!(XMemAlloc),
            hle_export!(XMemFree),
            hle_export!(XMemAllocDefault),
            hle_export!(XMemFreeDefault),
            hle_export!(XMemIsToolsMemAvailable),
            hle_export!(XMemAllocatePhysicalPages),
            hle_export!(XMemFreePhysicalPages),
            hle_export!(XMemMapPhysicalPages),
            hle_export!(XMemMapPhysicalPagesScatter),
            hle_export!(XMemVirtualAlloc),
            hle_export!(XMemVirtualQuery),
            hle_export!(XMemGetWorkingSetStatistics),
            hle_export!(XMemTransferMemory),
        ],
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn query(address: *const c_void) -> BasicInformation {
        // SAFETY: plain data; zero is a valid value.
        let mut info: BasicInformation = unsafe { std::mem::zeroed() };
        // SAFETY: a pseudo handle needs no closing.
        let process = unsafe { GetCurrentProcess() };
        assert_eq!(XMemVirtualQuery(process, address, &mut info), 1);
        info
    }

    #[test]
    fn alloc_honours_alignment_and_frees() {
        for (field, align) in [(0, 16), (4, 16), (0xc, 4096), (0x10, 64 * 1024)] {
            let attributes = field << ALIGNMENT_SHIFT | 1 << 29; // a graphics type
            let p = XMemAlloc(100, attributes);
            assert!(!p.is_null());
            assert_eq!(p as usize % align, 0, "field {field:#x}");
            // SAFETY: 100 bytes were allocated.
            unsafe { p.cast::<u8>().write_bytes(0xab, 100) };
            XMemFree(p, attributes);
        }
        let p = XMemAlloc(4096, ALLOC_32BIT);
        assert!(!p.is_null() && (p as usize) < 1 << 32);
        XMemFree(p, ALLOC_32BIT);
    }

    #[test]
    fn virtual_alloc_meets_console_constraints() {
        const GPU_READ_WRITE: u32 = 0x2000;
        let p = XMemVirtualAlloc(
            std::ptr::null_mut(),
            4 * MIB,
            PAGES_2M | MEM_RESERVE | MEM_COMMIT,
            GRAPHICS | 7 << 12, // 40-bit addresses
            PAGE_READWRITE | GPU_READ_WRITE,
        );
        assert!(!p.is_null());
        assert_eq!(p as usize % (2 * MIB), 0);
        assert!((p as usize) < 1 << 40);
        let info = query(p);
        assert_eq!(info.host.State, MEM_COMMIT);
        assert_eq!(info.host.Protect, PAGE_READWRITE);
        assert_eq!(info.flags & GRAPHICS, GRAPHICS);
        // Write-watched, for the GPU side's copies.
        let (mut found, mut count, mut granularity) = ([0usize; 4], 4, 0);
        // SAFETY: room for `count` addresses.
        let watched = unsafe {
            windows_sys::Win32::System::Memory::GetWriteWatch(
                0,
                p,
                4 * MIB,
                found.as_mut_ptr().cast(),
                &mut count,
                &mut granularity,
            )
        };
        assert_eq!(watched, 0);
        // SAFETY: our own reservation.
        assert_ne!(unsafe { VirtualFree(p, 0, MEM_RELEASE) }, 0);
        assert_eq!(query(p).flags, 0);
        // No address field: above the 32-bit range and below 2^40, where
        // the console keeps it.
        let p = XMemVirtualAlloc(
            std::ptr::null_mut(),
            16 << 30,
            MEM_RESERVE,
            GRAPHICS,
            PAGE_NOACCESS,
        );
        assert!(!p.is_null() && (p as usize) >= 1 << 32, "{p:p}");
        assert!((p as usize) + (16 << 30) <= 1 << 40, "{p:p}");
        // SAFETY: our own reservation.
        assert_ne!(unsafe { VirtualFree(p, 0, MEM_RELEASE) }, 0);
    }

    #[test]
    fn transfers_shrink_the_title_budget() {
        let mut before = WorkingSet::default();
        assert_eq!(XMemGetWorkingSetStatistics(0x2000_0001, &mut before), 1);
        assert!(before.title_used > 0);
        assert_eq!(XMemTransferMemory(0, 128 * MIB - 1), 1);
        assert_eq!(XMemTransferMemory(2, MIB), 0, "no tools memory");
        let standard = victory_gpu::console::current().title_memory().1;
        assert_eq!(XMemTransferMemory(0, standard), 0, "over budget");
        let mut after = WorkingSet::default();
        XMemGetWorkingSetStatistics(0x2000_0001, &mut after);
        assert_eq!(before.title_limit - after.title_limit, 128 * MIB);
    }

    #[test]
    fn statistics_have_the_console_layout() {
        assert_eq!(size_of::<WorkingSet>(), 0x50);
        assert_eq!(size_of::<BasicInformation>(), 0x40);
        assert_eq!(std::mem::offset_of!(WorkingSet, gpu_optimal_limit), 0x28);
    }

    #[test]
    fn commit_limit_report_includes_request_and_system_commit() {
        let error = std::io::Error::from_raw_os_error(ERROR_COMMITMENT_LIMIT as i32);
        let info = PERFORMANCE_INFORMATION {
            CommitTotal: 512,
            CommitLimit: 768,
            PageSize: 4096,
            ..Default::default()
        };
        let report = commit_limit_message(4 * MIB, "physical pages", &error, Some(&info));
        assert!(report.contains("4194304 bytes of physical pages"));
        assert!(report.contains("2 MiB of 3 MiB in use"));
        let fallback = commit_limit_message(4 * MIB, "virtual memory", &error, None);
        assert!(fallback.contains("4194304 bytes of virtual memory"));
        for report in [&report, &fallback] {
            assert!(report.contains("os error 1455"));
            assert!(report.contains("Windows paging file size"));
        }
        assert!(!fallback.contains("System commit:"));
    }

    #[test]
    fn allocator_refusal_report_names_apu_heap_and_system_commit() {
        let info = PERFORMANCE_INFORMATION {
            CommitTotal: 512,
            CommitLimit: 768,
            PageSize: 4096,
            ..Default::default()
        };
        let report = allocator_refusal_message(4 * MIB, Some(&info));
        assert!(report.contains("host allocator refused 4194304 bytes of APU heap memory"));
        assert!(report.contains("System commit: 2 MiB of 3 MiB in use"));
        assert!(report.contains("Windows paging file size"));
        let fallback = allocator_refusal_message(4 * MIB, None);
        assert!(fallback.contains("4194304 bytes of APU heap memory"));
        assert!(!fallback.contains("System commit:"));
    }

    #[test]
    fn physical_pages_map_alias_and_unmap() {
        let mut pages = [0usize; 3];
        let mut n = 3;
        assert_eq!(XMemAllocatePhysicalPages(0, &mut n, pages.as_mut_ptr()), 1);
        assert_eq!(n, 3);
        // Packed into 21 bits as `number >> 4`, as the title keeps them.
        for p in pages {
            assert_eq!((p >> 4 & 0x1f_ffff) << 4, p);
        }
        // Reservations of 64 KiB pages, as titles make them for mapping.
        let reserve = || {
            XMemVirtualAlloc(
                std::ptr::null_mut(),
                3 * PAGE,
                MEM_RESERVE | PAGES_64K,
                0,
                PAGE_READWRITE,
            )
        };
        let (a, b) = (reserve(), reserve());
        assert!(!a.is_null() && !b.is_null());
        let at = |p: *mut c_void, page: usize| p.wrapping_byte_add(page * PAGE);
        assert_eq!(XMemMapPhysicalPages(a, 3, pages.as_ptr()), a);

        // The same page at a second address shows the same bytes.
        assert_eq!(
            XMemMapPhysicalPages(at(b, 1), 1, pages[2..].as_ptr()),
            at(b, 1)
        );
        // SAFETY: both pages are mapped read-write.
        unsafe {
            at(a, 2).cast::<u8>().write(7);
            assert_eq!(at(b, 1).cast::<u8>().read(), 7);
            a.cast::<u8>().write(1);
        }
        // Each mapping knows the other (the GPU side's change tracking).
        let others = |p: *mut c_void| {
            let mut out = Vec::new();
            aliases(p as usize, PAGE, &mut out);
            out.into_iter().map(|(_, a)| a).collect::<Vec<_>>()
        };
        assert_eq!(others(at(a, 2)), [at(b, 1) as usize]);
        assert_eq!(others(at(b, 1)), [at(a, 2) as usize]);
        assert!(others(a).is_empty());
        // Writes into pages (DirectStorage's) show through their views.
        assert!(write_physical(&pages[2..], 1, &[9]));
        // SAFETY: mapped read-write.
        assert_eq!(unsafe { at(b, 1).cast::<u8>().add(1).read() }, 9);

        // Unmapping the middle page keeps its neighbours.
        assert_eq!(
            XMemMapPhysicalPages(at(a, 1), 1, std::ptr::null()),
            at(a, 1)
        );
        assert_eq!(query(at(a, 1)).host.State, MEM_RESERVE);
        assert_eq!(query(a).host.State, MEM_COMMIT);
        assert_eq!(query(at(a, 2)).host.State, MEM_COMMIT);
        // SAFETY: still mapped.
        assert_eq!(unsafe { at(a, 2).cast::<u8>().read() }, 7);

        // A scattered page lands in the hole.
        let addresses = [at(a, 1)];
        assert_eq!(
            XMemMapPhysicalPagesScatter(addresses.as_ptr(), 1, pages.as_ptr()),
            1
        );
        // SAFETY: page 0 is now mapped at both `a` and `a + PAGE`.
        assert_eq!(unsafe { at(a, 1).cast::<u8>().read() }, 1);
        // Page number 0 unmaps.
        assert_eq!(
            XMemMapPhysicalPagesScatter(addresses.as_ptr(), 1, [0usize].as_ptr()),
            1
        );
        assert_eq!(query(at(a, 1)).host.State, MEM_RESERVE);
        // The GPU's page-mapping copy: what `a + 2 pages` shows, at `b`.
        assert!(map_alias(b as u64, at(a, 2) as u64, PAGE as u64));
        // SAFETY: mapped read-write.
        assert_eq!(unsafe { b.cast::<u8>().read() }, 7);
        let mut both = others(at(a, 2));
        both.sort_unstable();
        assert_eq!(both, [b as usize, at(b, 1) as usize]);
        assert!(map_alias(b as u64, 0, PAGE as u64));
        assert_eq!(others(at(a, 2)), [at(b, 1) as usize], "unmapped views are forgotten");
        assert_eq!(query(b).host.State, MEM_RESERVE);
        assert!(!map_alias(b as u64, at(a, 1) as u64, PAGE as u64));
        assert_eq!(XMemFreePhysicalPages(3, pages.as_ptr()), 1);
        assert_eq!(XMemIsToolsMemAvailable(), 0);
    }

    #[test]
    fn mapping_no_pages_changes_nothing() {
        let pages = allocate(2);
        let a = XMemVirtualAlloc(
            std::ptr::null_mut(),
            2 * PAGE,
            MEM_RESERVE | PAGES_64K,
            0,
            PAGE_READWRITE,
        );
        assert!(!a.is_null());
        assert_eq!(XMemMapPhysicalPages(a, 2, pages.as_ptr()), a);
        // SAFETY: both pages are mapped read-write.
        unsafe { a.cast::<u8>().write(5) };
        let second = a.wrapping_byte_add(PAGE);

        // A count of 0 at the start of a view, inside it and past it: with
        // pages, without (an unmap), and as the GPU's page-mapping copy.
        for at in [a, second, a.wrapping_byte_add(2 * PAGE)] {
            assert_eq!(XMemMapPhysicalPages(at, 0, pages.as_ptr()), at);
            assert_eq!(XMemMapPhysicalPages(at, 0, std::ptr::null()), at);
            assert!(map_alias(at as u64, a as u64, 0));
            assert!(map_alias(at as u64, 0, 0));
        }

        // The view is still the one view it was.
        let view = physical().views.get(&(a as usize)).map(|v| v.0);
        assert_eq!(view, Some(2 * PAGE));
        assert_eq!(query(a).host.State, MEM_COMMIT);
        assert_eq!(query(second).host.State, MEM_COMMIT);
        // SAFETY: still mapped.
        assert_eq!(unsafe { a.cast::<u8>().read() }, 5);

        // A count of 1 still unmaps that page alone.
        assert_eq!(XMemMapPhysicalPages(second, 1, std::ptr::null()), second);
        assert_eq!(query(second).host.State, MEM_RESERVE);
        assert_eq!(query(a).host.State, MEM_COMMIT);
        assert_eq!(XMemMapPhysicalPages(a, 1, std::ptr::null()), a);
        assert_eq!(XMemFreePhysicalPages(2, pages.as_ptr()), 1);
    }

    /// `n` pages of one new allocation.
    fn allocate(n: usize) -> Vec<usize> {
        let (mut pages, mut given) = (vec![0; n], n);
        assert_eq!(
            XMemAllocatePhysicalPages(0, &mut given, pages.as_mut_ptr()),
            1
        );
        assert_eq!(given, n);
        pages
    }

    /// The bytes of one page, through a view of our own.
    fn page_bytes(page: usize) -> Vec<u8> {
        let slice = physical().pages.get(&page).cloned().expect("known page");
        View::map(&slice, 1).expect("mapped").bytes().to_vec()
    }

    #[test]
    fn runs_group_consecutive_pages_of_one_allocation() {
        let (a, b) = (allocate(3), allocate(1));
        let lengths = |pages: &[usize], offset, len| {
            runs(pages, offset, len).map(|r| r.iter().map(|&(_, n)| n).collect::<Vec<_>>())
        };
        assert_eq!(lengths(&a, 0, 3 * PAGE), Some(vec![3]));
        // Only the pages the bytes reach.
        assert_eq!(lengths(&a, PAGE + 5, 10), Some(vec![1]));
        assert_eq!(lengths(&a, PAGE - 1, 2), Some(vec![2]));
        assert_eq!(lengths(&a, 0, 0), Some(vec![]));
        // Out of order, or across allocations: one run each.
        assert_eq!(
            lengths(&[a[0], a[2], a[1]], 0, 3 * PAGE),
            Some(vec![1, 1, 1])
        );
        assert_eq!(lengths(&[a[1], a[2], b[0]], 0, 3 * PAGE), Some(vec![2, 1]));
        // A slice that follows on in another section starts a run.
        assert_eq!(lengths(&[b[0], a[1]], 0, 2 * PAGE), Some(vec![1, 1]));
        // Too few pages for the bytes, or an unknown one.
        assert_eq!(lengths(&a, 0, 3 * PAGE + 1), None);
        assert_eq!(lengths(&[a[0], 0x10], 0, 2 * PAGE), None);
        assert_eq!(lengths(&a, usize::MAX, 2), None);
        assert_eq!(XMemFreePhysicalPages(3, a.as_ptr()), 1);
        assert_eq!(XMemFreePhysicalPages(1, b.as_ptr()), 1);
    }

    #[test]
    fn writes_cross_runs_and_allocations() {
        let (a, b) = (allocate(2), allocate(1));
        let pages = [a[0], a[1], b[0]];
        let data: Vec<u8> = (0..2 * PAGE + 64).map(|i| (i * 7 % 251) as u8).collect();
        let offset = PAGE - 32;
        // Past the third page: the second run is too short.
        assert!(!write_physical(&pages, offset, &data));
        assert!(write_physical(&pages, offset, &data[..2 * PAGE]));
        let seen: Vec<u8> = pages.iter().flat_map(|&p| page_bytes(p)).collect();
        assert!(seen[..offset].iter().all(|&b| b == 0), "before the offset");
        assert_eq!(seen[offset..offset + 2 * PAGE], data[..2 * PAGE]);
        assert!(seen[offset + 2 * PAGE..].iter().all(|&b| b == 0), "after");
        assert!(
            !write_physical(&[a[0], 0x10], 0, &data[..PAGE + 1]),
            "unknown page"
        );
        assert_eq!(XMemFreePhysicalPages(2, a.as_ptr()), 1);
        assert_eq!(XMemFreePhysicalPages(1, b.as_ptr()), 1);
    }

    /// A page mapped at a second address while a window writes it is
    /// reported there too when the window is done (the title maps streamed
    /// pages into its GPU heap while their reads decode); an address that
    /// stopped showing it meanwhile is not.
    #[test]
    fn page_windows_report_where_the_pages_show_when_done() {
        let pages = allocate(1);
        let reserve = || XMemVirtualAlloc(std::ptr::null_mut(), PAGE, MEM_RESERVE | PAGES_64K, 0, PAGE_READWRITE);
        let (a, b) = (reserve(), reserve());
        assert!(!a.is_null() && !b.is_null());
        assert_eq!(XMemMapPhysicalPages(a, 1, pages.as_ptr()), a);
        REPORTED.with(|r| r.borrow_mut().clear());
        let mut window = page_window(&pages, 0, 16).expect("one run");
        // Mapped at `b`, unmapped from `a`, while the bytes are written.
        assert_eq!(XMemMapPhysicalPages(b, 1, pages.as_ptr()), b);
        assert_eq!(XMemMapPhysicalPages(a, 1, std::ptr::null()), a);
        window.bytes().fill(3);
        drop(window);
        assert_eq!(REPORTED.with(|r| r.borrow().clone()), [b as usize]);
        // SAFETY: mapped read-write.
        assert_eq!(unsafe { b.cast::<u8>().read() }, 3);
        // `write_physical` the same way.
        REPORTED.with(|r| r.borrow_mut().clear());
        assert!(write_physical(&pages, 0, &[4]));
        assert_eq!(REPORTED.with(|r| r.borrow().clone()), [b as usize]);
        assert_eq!(XMemMapPhysicalPages(b, 1, std::ptr::null()), b);
        assert_eq!(XMemFreePhysicalPages(1, pages.as_ptr()), 1);
    }

    #[test]
    fn page_windows_cover_one_run_in_place() {
        let (a, b) = (allocate(3), allocate(1));
        let mut window = page_window(&a, PAGE + 3, PAGE).expect("one run");
        assert_eq!(window.bytes().len(), PAGE);
        window.bytes().fill(0x5a);
        drop(window);
        let (second, third) = (page_bytes(a[1]), page_bytes(a[2]));
        assert!(second[..3].iter().all(|&b| b == 0));
        assert!(second[3..].iter().all(|&b| b == 0x5a));
        assert!(third[..3].iter().all(|&b| b == 0x5a));
        assert!(third[3..].iter().all(|&b| b == 0));
        // Several runs, or an unknown page: no window.
        assert!(page_window(&[a[0], b[0]], 0, PAGE + 1).is_none());
        assert!(page_window(&[a[1], a[0]], 0, PAGE + 1).is_none());
        assert!(page_window(&[0x10], 0, 1).is_none());
        // One page of several is still one run.
        assert!(page_window(&[a[0], b[0]], 0, PAGE).is_some());
        assert_eq!(XMemFreePhysicalPages(3, a.as_ptr()), 1);
        assert_eq!(XMemFreePhysicalPages(1, b.as_ptr()), 1);
    }

    /// Unmaps and coalesces `[base, base + len)` so the whole `VirtualAlloc2`
    /// placeholder reservation can be released cleanly.
    unsafe fn release_placeholder_region(base: *mut c_void, len: usize) {
        if base.is_null() {
            return;
        }
        assert_eq!(XMemMapPhysicalPages(base, len / PAGE, std::ptr::null()), base);
        assert!(
            prepare_placeholder(base as usize, len),
            "coalescing placeholder before VirtualFree failed: {:?}",
            std::io::Error::last_os_error()
        );
        // SAFETY: `[base, base + len)` is a single coalesced placeholder reservation.
        assert_ne!(unsafe { VirtualFree(base, 0, MEM_RELEASE) }, 0);
    }

    #[test]
    fn placeholder_split_half_remap_and_coalesce_across_64k_and_2m() {
        use windows_sys::Win32::Foundation::GetLastError;

        // 1. Reproduce PR #1947: calling VirtualFree(MEM_RELEASE | MEM_PRESERVE_PLACEHOLDER)
        // directly on half of an already-mapped section view fails before any GPU read.
        let pages_a = allocate(4);
        let pages_b = allocate(4);
        let range_64k = XMemVirtualAlloc(
            std::ptr::null_mut(),
            4 * PAGE,
            MEM_RESERVE | PAGES_64K,
            0,
            PAGE_READWRITE,
        );
        assert!(!range_64k.is_null());
        assert_eq!(
            XMemMapPhysicalPages(range_64k, 4, pages_a.as_ptr()),
            range_64k
        );
        // SAFETY: `range_64k` has 4 committed 64 KiB pages.
        unsafe {
            for p in 0..4 {
                range_64k
                    .cast::<u32>()
                    .wrapping_byte_add(p * PAGE)
                    .write(0xA000_0000 + p as u32);
            }
            let direct_split = VirtualFree(
                range_64k.wrapping_byte_add(2 * PAGE),
                2 * PAGE,
                MEM_RELEASE | MEM_PRESERVE_PLACEHOLDER,
            );
            let direct_err = GetLastError();
            assert_eq!(direct_split, 0, "mapped view is not a placeholder");
            eprintln!("xmem probe: direct VirtualFree(MEM_PRESERVE_PLACEHOLDER) on mapped view -> 0, GetLastError={direct_err}");
            assert_eq!(direct_err, 87); // ERROR_INVALID_PARAMETER
        }

        // 2. Proper xmem remap on half of the 64 KiB view (`UnmapViewOfFile2(MEM_PRESERVE_PLACEHOLDER)`
        // -> split placeholder -> `MapViewOfFile3(MEM_REPLACE_PLACEHOLDER)`):
        let half_64k = range_64k.wrapping_byte_add(2 * PAGE);
        assert_eq!(
            XMemMapPhysicalPages(half_64k, 2, pages_b[2..].as_ptr()),
            half_64k
        );
        let runs_after_half = mapped_runs(range_64k as usize, 4 * PAGE);
        assert_eq!(runs_after_half.len(), 2);
        assert_eq!(runs_after_half[0].va, range_64k as usize);
        assert_eq!(runs_after_half[0].len, 2 * PAGE);
        assert_eq!(runs_after_half[1].va, half_64k as usize);
        assert_eq!(runs_after_half[1].len, 2 * PAGE);
        assert_ne!(
            runs_after_half[0].section.id(),
            runs_after_half[1].section.id()
        );
        // SAFETY: all 4 pages are mapped read-write (first half pages_a, second half fresh pages_b).
        unsafe {
            assert_eq!(range_64k.cast::<u32>().read(), 0xA000_0000);
            assert_eq!(
                range_64k.cast::<u32>().wrapping_byte_add(PAGE).read(),
                0xA000_0001
            );
            assert_eq!(half_64k.cast::<u32>().read(), 0);
            half_64k.cast::<u32>().write(0xB000_0002);
            half_64k
                .cast::<u32>()
                .wrapping_byte_add(PAGE)
                .write(0xB000_0003);
        }

        // 3. Coalescing test (64K): unmap all 4 pages (leaving two adjacent 2-page placeholders
        // `[0..2]` and `[2..4]`), then map one contiguous 4-page run from `pages_a` across them.
        assert_eq!(
            XMemMapPhysicalPages(range_64k, 4, std::ptr::null()),
            range_64k
        );
        assert_eq!(
            XMemMapPhysicalPages(range_64k, 4, pages_a.as_ptr()),
            range_64k
        );
        let runs_coalesced = mapped_runs(range_64k as usize, 4 * PAGE);
        assert_eq!(
            runs_coalesced.len(),
            1,
            "adjacent placeholders coalesced into a single contiguous view"
        );
        assert_eq!(runs_coalesced[0].len, 4 * PAGE);
        // SAFETY: `pages_a` pages 0..2 preserved 0xA000_0000/1 and 2..4 preserved 0xA000_0002/3.
        unsafe {
            for p in 0..4 {
                assert_eq!(
                    range_64k.cast::<u32>().wrapping_byte_add(p * PAGE).read(),
                    0xA000_0000 + p as u32
                );
            }
            release_placeholder_region(range_64k, 4 * PAGE);
        }

        // 4. Repeat split/half-remap/coalesce at 2 MiB slice granularity (64 pages = 4 MiB,
        // remapping 32 pages = 2 MiB, and coalescing two 1 MiB views into one 2 MiB view).
        let pages_2m_a = allocate(64);
        let pages_2m_b = allocate(64);
        let range_2m = XMemVirtualAlloc(
            std::ptr::null_mut(),
            64 * PAGE,
            MEM_RESERVE | PAGES_64K,
            0,
            PAGE_READWRITE,
        );
        assert!(!range_2m.is_null());
        assert_eq!(
            XMemMapPhysicalPages(range_2m, 64, pages_2m_a.as_ptr()),
            range_2m
        );
        // SAFETY: 4 MiB mapped read-write.
        unsafe {
            range_2m.cast::<u32>().write(0x2A00_0000);
            range_2m
                .cast::<u32>()
                .wrapping_byte_add(31 * PAGE)
                .write(0x2A00_001F);
            range_2m
                .cast::<u32>()
                .wrapping_byte_add(32 * PAGE)
                .write(0x2A00_0020);
        }
        let second_2m = range_2m.wrapping_byte_add(32 * PAGE);
        assert_eq!(
            XMemMapPhysicalPages(second_2m, 32, pages_2m_b[32..].as_ptr()),
            second_2m
        );
        let runs_2m_split = mapped_runs(range_2m as usize, 64 * PAGE);
        assert_eq!(runs_2m_split.len(), 2);
        assert_eq!(runs_2m_split[0].len, 32 * PAGE);
        assert_eq!(runs_2m_split[1].len, 32 * PAGE);
        // SAFETY: first 2 MiB preserved, second 2 MiB is zeroed new pages.
        unsafe {
            assert_eq!(range_2m.cast::<u32>().read(), 0x2A00_0000);
            assert_eq!(
                range_2m.cast::<u32>().wrapping_byte_add(31 * PAGE).read(),
                0x2A00_001F
            );
            assert_eq!(second_2m.cast::<u32>().read(), 0);
        }
        // Split first 2 MiB into two 1 MiB views (pages 0..16 from b, 16..32 from a), unmap 0..32,
        // then coalesce back into one 2 MiB contiguous view from `pages_2m_a[0..32]`.
        assert_eq!(
            XMemMapPhysicalPages(range_2m, 16, pages_2m_b.as_ptr()),
            range_2m
        );
        assert_eq!(mapped_runs(range_2m as usize, 64 * PAGE).len(), 3);
        assert_eq!(XMemMapPhysicalPages(range_2m, 32, std::ptr::null()), range_2m);
        assert_eq!(
            XMemMapPhysicalPages(range_2m, 32, pages_2m_a.as_ptr()),
            range_2m
        );
        let runs_2m_coalesced = mapped_runs(range_2m as usize, 64 * PAGE);
        assert_eq!(runs_2m_coalesced.len(), 2);
        assert_eq!(runs_2m_coalesced[0].len, 32 * PAGE);
        assert_eq!(runs_2m_coalesced[1].len, 32 * PAGE);
        // SAFETY: cleanup placeholder and pages.
        unsafe {
            release_placeholder_region(range_2m, 64 * PAGE);
        }
        assert_eq!(XMemFreePhysicalPages(4, pages_a.as_ptr()), 1);
        assert_eq!(XMemFreePhysicalPages(4, pages_b.as_ptr()), 1);
        assert_eq!(XMemFreePhysicalPages(64, pages_2m_a.as_ptr()), 1);
        assert_eq!(XMemFreePhysicalPages(64, pages_2m_b.as_ptr()), 1);
    }

    #[test]
    fn aliases_stay_coherent_across_half_range_remap_and_unmap() {
        let pages_a = allocate(4);
        let pages_b = allocate(2);
        let reserve = || {
            XMemVirtualAlloc(
                std::ptr::null_mut(),
                4 * PAGE,
                MEM_RESERVE | PAGES_64K,
                0,
                PAGE_READWRITE,
            )
        };
        let (view_a, view_b) = (reserve(), reserve());
        assert!(!view_a.is_null() && !view_b.is_null());
        assert_eq!(XMemMapPhysicalPages(view_a, 4, pages_a.as_ptr()), view_a);
        assert!(map_alias(
            view_b as u64,
            view_a.wrapping_byte_add(2 * PAGE) as u64,
            2 * PAGE as u64
        ));
        // SAFETY: mapped read-write across both aliases.
        unsafe {
            view_a
                .wrapping_byte_add(2 * PAGE)
                .cast::<u32>()
                .write(0xCAFE_1111);
            assert_eq!(view_b.cast::<u32>().read(), 0xCAFE_1111);
        }
        // Remap upper half of view_a to pages_b; view_b still holds pages_a[2..4].
        let a_half = view_a.wrapping_byte_add(2 * PAGE);
        assert_eq!(XMemMapPhysicalPages(a_half, 2, pages_b.as_ptr()), a_half);
        // SAFETY: distinct physical backing now on a_half vs view_b.
        unsafe {
            assert_eq!(a_half.cast::<u32>().read(), 0);
            a_half.cast::<u32>().write(0xDEAD_2222);
            assert_eq!(view_b.cast::<u32>().read(), 0xCAFE_1111);
        }
        let mut alias_list = Vec::new();
        aliases(a_half as usize, 2 * PAGE, &mut alias_list);
        assert!(
            alias_list.is_empty(),
            "stale alias removed after half-range remap"
        );
        // SAFETY: cleanup both placeholder regions.
        unsafe {
            release_placeholder_region(view_a, 4 * PAGE);
            release_placeholder_region(view_b, 4 * PAGE);
        }
        assert_eq!(XMemFreePhysicalPages(4, pages_a.as_ptr()), 1);
        assert_eq!(XMemFreePhysicalPages(2, pages_b.as_ptr()), 1);
    }

    #[test]
    fn page_guard_noaccess_and_write_watch_behavior() {
        use std::sync::atomic::AtomicUsize;
        use windows_sys::Win32::Foundation::{GetLastError, STATUS_GUARD_PAGE_VIOLATION};
        use windows_sys::Win32::System::Diagnostics::Debug::{
            AddVectoredExceptionHandler, EXCEPTION_CONTINUE_EXECUTION, EXCEPTION_CONTINUE_SEARCH,
            EXCEPTION_POINTERS, RemoveVectoredExceptionHandler,
        };
        use windows_sys::Win32::System::Memory::{
            GetWriteWatch, PAGE_GUARD, PAGE_NOACCESS, ResetWriteWatch, VirtualProtect,
        };

        static GUARD_START: AtomicUsize = AtomicUsize::new(0);
        static GUARD_END: AtomicUsize = AtomicUsize::new(0);
        static GUARD_HITS: AtomicUsize = AtomicUsize::new(0);
        static VEH_LOCK: Mutex<()> = Mutex::new(());

        unsafe extern "system" fn guard_veh(info: *mut EXCEPTION_POINTERS) -> i32 {
            // SAFETY: system passes valid EXCEPTION_POINTERS during dispatch.
            let record = unsafe { &*(*info).ExceptionRecord };
            if record.ExceptionCode == STATUS_GUARD_PAGE_VIOLATION && record.NumberParameters >= 2
            {
                let addr = record.ExceptionInformation[1];
                let start = GUARD_START.load(Ordering::Acquire);
                let end = GUARD_END.load(Ordering::Acquire);
                if addr >= start && addr < end {
                    GUARD_HITS.fetch_add(1, Ordering::AcqRel);
                    return EXCEPTION_CONTINUE_EXECUTION;
                }
            }
            EXCEPTION_CONTINUE_SEARCH
        }

        struct VehGuard(*mut c_void);
        impl Drop for VehGuard {
            fn drop(&mut self) {
                GUARD_START.store(0, Ordering::Release);
                GUARD_END.store(0, Ordering::Release);
                // SAFETY: handle returned by AddVectoredExceptionHandler.
                unsafe { RemoveVectoredExceptionHandler(self.0) };
            }
        }

        let _serial = VEH_LOCK.lock().unwrap_or_else(|e| e.into_inner());

        // 1. Verify Windows rejects MEM_RESERVE_PLACEHOLDER | MEM_WRITE_WATCH.
        // SAFETY: testing OS refusal of invalid combination.
        let placeholder_watch = unsafe {
            VirtualAlloc2(
                GetCurrentProcess(),
                std::ptr::null(),
                PAGE,
                MEM_RESERVE | MEM_RESERVE_PLACEHOLDER | MEM_WRITE_WATCH,
                PAGE_NOACCESS,
                std::ptr::null_mut(),
                0,
            )
        };
        // SAFETY: reading last error on current thread.
        let pw_err = unsafe { GetLastError() };
        assert!(placeholder_watch.is_null());
        eprintln!(
            "xmem probe: VirtualAlloc2(MEM_RESERVE_PLACEHOLDER | MEM_WRITE_WATCH) -> NULL, GetLastError={pw_err}"
        );

        // 2. Test PAGE_GUARD + PAGE_NOACCESS on mapped 64K section view & alias.
        let pages = allocate(4);
        let view_a = XMemVirtualAlloc(
            std::ptr::null_mut(),
            4 * PAGE,
            MEM_RESERVE | PAGES_64K,
            0,
            PAGE_READWRITE,
        );
        let view_b = XMemVirtualAlloc(
            std::ptr::null_mut(),
            4 * PAGE,
            MEM_RESERVE | PAGES_64K,
            0,
            PAGE_READWRITE,
        );
        assert!(!view_a.is_null() && !view_b.is_null());
        assert_eq!(XMemMapPhysicalPages(view_a, 4, pages.as_ptr()), view_a);
        assert_eq!(XMemMapPhysicalPages(view_b, 4, pages.as_ptr()), view_b);

        // SAFETY: mapped read-write pages.
        unsafe {
            for p in 0..4 {
                view_a
                    .wrapping_byte_add(p * PAGE)
                    .cast::<u32>()
                    .write(0x1111_0000 + p as u32);
            }
        }

        let guard_target = view_a.wrapping_byte_add(PAGE);
        GUARD_HITS.store(0, Ordering::Release);
        GUARD_START.store(guard_target as usize, Ordering::Release);
        GUARD_END.store(guard_target as usize + (16 << 10), Ordering::Release);
        // SAFETY: registers scoped handler removed by VehGuard::drop.
        let _veh = VehGuard(unsafe { AddVectoredExceptionHandler(1, Some(guard_veh)) });

        let mut old = 0u32;
        // SAFETY: valid mapped 16 KiB subrange inside page 1.
        let vp_ok =
            unsafe { VirtualProtect(guard_target, 16 << 10, PAGE_READWRITE | PAGE_GUARD, &mut old) };
        assert_ne!(vp_ok, 0);
        assert_eq!(query(guard_target).host.Protect, PAGE_READWRITE | PAGE_GUARD);
        assert_eq!(
            query(guard_target.wrapping_byte_add(16 << 10)).host.Protect,
            PAGE_READWRITE,
            "remaining 48 KiB of the 64 KiB page stays PAGE_READWRITE"
        );
        assert_eq!(
            query(view_b.wrapping_byte_add(PAGE)).host.Protect,
            PAGE_READWRITE,
            "PAGE_GUARD is per-VA-mapping, not per-physical-section"
        );

        // Touching the guarded 16 KiB triggers one-shot STATUS_GUARD_PAGE_VIOLATION and clears PAGE_GUARD.
        // SAFETY: handler catches STATUS_GUARD_PAGE_VIOLATION and allows the write to complete.
        unsafe {
            assert_eq!(guard_target.cast::<u32>().read_volatile(), 0x1111_0001);
        }
        assert_eq!(GUARD_HITS.load(Ordering::Acquire), 1);
        assert_eq!(
            query(guard_target).host.Protect,
            PAGE_READWRITE,
            "PAGE_GUARD clears automatically after first access"
        );

        // 16 KiB PAGE_NOACCESS + restore preserves bytes on all pages.
        // SAFETY: valid mapped 16 KiB subrange.
        unsafe {
            assert_ne!(
                VirtualProtect(guard_target, 16 << 10, PAGE_NOACCESS, &mut old),
                0
            );
            assert_eq!(view_a.cast::<u32>().read(), 0x1111_0000);
            assert_eq!(
                view_a.wrapping_byte_add(3 * PAGE).cast::<u32>().read(),
                0x1111_0003
            );
            assert_eq!(
                view_b.wrapping_byte_add(PAGE).cast::<u32>().read(),
                0x1111_0001
            );
            assert_ne!(VirtualProtect(guard_target, 16 << 10, old, &mut old), 0);
            assert_eq!(guard_target.cast::<u32>().read(), 0x1111_0001);
        }

        // 3. Interaction between MEM_WRITE_WATCH and PAGE_GUARD.
        let watched = XMemVirtualAlloc(
            std::ptr::null_mut(),
            4 * PAGE,
            PAGES_2M | MEM_RESERVE | MEM_COMMIT,
            GRAPHICS,
            PAGE_READWRITE,
        );
        assert!(!watched.is_null());
        // SAFETY: resetting write watch and testing PAGE_GUARD write reporting.
        unsafe {
            assert_eq!(ResetWriteWatch(watched, 4 * PAGE), 0);
            let w_guard = watched.wrapping_byte_add(PAGE);
            GUARD_HITS.store(0, Ordering::Release);
            GUARD_START.store(w_guard as usize, Ordering::Release);
            GUARD_END.store(w_guard as usize + (16 << 10), Ordering::Release);
            assert_ne!(
                VirtualProtect(w_guard, 16 << 10, PAGE_READWRITE | PAGE_GUARD, &mut old),
                0
            );
            w_guard.cast::<u32>().write_volatile(0x5555_6666);
            assert_eq!(GUARD_HITS.load(Ordering::Acquire), 1);
            assert_eq!(query(w_guard).host.Protect, PAGE_READWRITE);

            let mut addrs = [std::ptr::null_mut(); 16];
            let mut count = addrs.len();
            let mut gran = 0u32;
            let ww_res = GetWriteWatch(
                0,
                watched,
                4 * PAGE,
                addrs.as_mut_ptr(),
                &mut count,
                &mut gran,
            );
            assert_eq!(ww_res, 0);
            eprintln!(
                "xmem probe: MEM_WRITE_WATCH after PAGE_GUARD write -> count={count}, gran={gran}, first={:?}",
                addrs.get(..count)
            );
            assert_eq!(count, 1, "write after PAGE_GUARD fault is still recorded by MEM_WRITE_WATCH");
            assert_eq!(addrs[0] as usize, w_guard as usize);
            assert_ne!(VirtualFree(watched, 0, MEM_RELEASE), 0);
        }

        // SAFETY: cleanup placeholder views and physical pages.
        unsafe {
            release_placeholder_region(view_a, 4 * PAGE);
            release_placeholder_region(view_b, 4 * PAGE);
        }
        assert_eq!(XMemFreePhysicalPages(4, pages.as_ptr()), 1);
    }

    #[test]
    fn xmem_inplace_gpu_survives_guard_remap_alias_and_coalesce() {
        use windows_sys::Win32::System::Memory::{
            MEMORY_BASIC_INFORMATION, PAGE_GUARD, PAGE_NOACCESS, VirtualProtect, VirtualQuery,
        };

        let Ok(mut ctx) = victory_gpu::inplace::InplaceContext::new_from_env() else {
            return;
        };
        let mut arena = ctx.new_arena().unwrap();

        fn sync_region_to_arena(
            arena: &mut victory_gpu::inplace::InplaceArena,
            base: usize,
            len: usize,
        ) {
            arena.unmap_pages(base, len / PAGE).unwrap();
            for run in mapped_runs(base, len) {
                let sec_id = run.section.id();
                if !arena.has_section(sec_id) {
                    arena
                        .import_section(sec_id, run.section.raw_handle(), run.section.size())
                        .unwrap();
                }
                arena
                    .map_pages(run.va, run.len / PAGE, sec_id, run.start_page)
                    .unwrap();
            }
        }

        let pages_a = allocate_committed_physical_pages(8).unwrap();
        let pages_b = allocate_committed_physical_pages(8).unwrap();

        let view_a = XMemVirtualAlloc(
            std::ptr::null_mut(),
            8 * PAGE,
            MEM_RESERVE | PAGES_64K,
            0,
            PAGE_READWRITE,
        );
        let view_b = XMemVirtualAlloc(
            std::ptr::null_mut(),
            8 * PAGE,
            MEM_RESERVE | PAGES_64K,
            0,
            PAGE_READWRITE,
        );
        assert!(!view_a.is_null() && !view_b.is_null());

        assert_eq!(XMemMapPhysicalPages(view_a, 8, pages_a.as_ptr()), view_a);
        assert_eq!(XMemMapPhysicalPages(view_b, 8, pages_b.as_ptr()), view_b);

        // SAFETY: both 512 KiB views are committed read-write.
        unsafe {
            for p in 0..8 {
                view_a
                    .cast::<u32>()
                    .wrapping_byte_add(p * PAGE)
                    .write_volatile(0xA100_0000 + p as u32);
                view_b
                    .cast::<u32>()
                    .wrapping_byte_add(p * PAGE)
                    .write_volatile(0xB200_0000 + p as u32);
            }
        }

        let runs_a_init = mapped_runs(view_a as usize, 8 * PAGE);
        assert_eq!(runs_a_init.len(), 1);
        assert!(runs_a_init[0].section.committed_whole());

        sync_region_to_arena(&mut arena, view_a as usize, 8 * PAGE);
        sync_region_to_arena(&mut arena, view_b as usize, 8 * PAGE);

        let stats_after_init = arena.stats();
        assert_eq!(stats_after_init.imports_created, 2);
        assert_eq!(stats_after_init.resources_created, 2);
        assert_eq!(stats_after_init.descriptors_created, 4);

        let addrs_a: Vec<u64> = (0..8).map(|p| view_a as u64 + (p * PAGE) as u64).collect();
        assert_eq!(
            ctx.read_guest_dwords(&arena, &addrs_a).unwrap(),
            vec![
                0xA100_0000,
                0xA100_0001,
                0xA100_0002,
                0xA100_0003,
                0xA100_0004,
                0xA100_0005,
                0xA100_0006,
                0xA100_0007,
            ]
        );

        // 1. Apply PAGE_GUARD + PAGE_NOACCESS on view_a CPU PTEs while section heaps remain imported.
        let mut old = 0u32;
        let guard_va = view_a.wrapping_byte_add(PAGE);
        let noaccess_va = view_a.wrapping_byte_add(2 * PAGE);
        // SAFETY: protecting 16 KiB subranges inside committed view_a pages 1 and 2.
        unsafe {
            assert_ne!(
                VirtualProtect(guard_va, 16 << 10, PAGE_READWRITE | PAGE_GUARD, &mut old),
                0
            );
            assert_ne!(
                VirtualProtect(noaccess_va, 16 << 10, PAGE_NOACCESS, &mut old),
                0
            );
        }
        assert_eq!(
            ctx.read_guest_dwords(&arena, &[addrs_a[0], addrs_a[1], addrs_a[2], addrs_a[3]])
                .unwrap(),
            vec![0xA100_0000, 0xA100_0001, 0xA100_0002, 0xA100_0003]
        );
        // Confirm GPU read via independent section handle did not even strip CPU PAGE_GUARD.
        // SAFETY: querying MBI of guarded page after GPU read.
        let mut mbi: MEMORY_BASIC_INFORMATION = unsafe { std::mem::zeroed() };
        // SAFETY: valid MBI pointer.
        unsafe { VirtualQuery(guard_va, &mut mbi, size_of_val(&mbi)) };
        assert_eq!(mbi.Protect, PAGE_READWRITE | PAGE_GUARD);

        // Restore protection, mutate from CPU, and verify GPU UAV write is immediately visible on CPU.
        // SAFETY: restoring PAGE_READWRITE and mutating page 1.
        unsafe {
            assert_ne!(
                VirtualProtect(guard_va, 16 << 10, PAGE_READWRITE, &mut old),
                0
            );
            assert_ne!(
                VirtualProtect(noaccess_va, 16 << 10, PAGE_READWRITE, &mut old),
                0
            );
            guard_va.cast::<u32>().write_volatile(0xA100_9001);
        }
        assert_eq!(
            ctx.read_guest_dwords(&arena, &[addrs_a[1]]).unwrap(),
            vec![0xA100_9001]
        );
        ctx.write_guest_dword(&arena, addrs_a[3] + 16, 0x5A5A_3333)
            .unwrap();
        // SAFETY: GPU wrote directly to shared physical page; CPU observes immediately.
        let gpu_written = unsafe {
            view_a
                .wrapping_byte_add(3 * PAGE + 16)
                .cast::<u32>()
                .read_volatile()
        };
        assert_eq!(gpu_written, 0x5A5A_3333);

        // 2. Half-range remap view_a[4..8] to pages_b[4..8] and alias view_b[0..4] -> view_a[0..4].
        let a_half = view_a.wrapping_byte_add(4 * PAGE);
        assert_eq!(
            XMemMapPhysicalPages(a_half, 4, pages_b[4..].as_ptr()),
            a_half
        );
        assert!(map_alias(view_b as u64, view_a as u64, 4 * PAGE as u64));
        sync_region_to_arena(&mut arena, view_a as usize, 8 * PAGE);
        sync_region_to_arena(&mut arena, view_b as usize, 8 * PAGE);

        assert_eq!(
            ctx.read_guest_dwords(&arena, &[addrs_a[1], addrs_a[4], view_b as u64 + PAGE as u64])
                .unwrap(),
            vec![0xA100_9001, 0xB200_0004, 0xA100_9001]
        );

        // 3. Multi-placeholder split -> unmap middle -> coalesce back to one 8-page run.
        let a_p6 = view_a.wrapping_byte_add(6 * PAGE);
        assert_eq!(XMemMapPhysicalPages(view_a, 2, pages_b.as_ptr()), view_a);
        assert_eq!(XMemMapPhysicalPages(a_p6, 2, pages_a[6..].as_ptr()), a_p6);
        assert_eq!(mapped_runs(view_a as usize, 8 * PAGE).len(), 4);
        sync_region_to_arena(&mut arena, view_a as usize, 8 * PAGE);
        assert_eq!(
            ctx.read_guest_dwords(
                &arena,
                &[addrs_a[0], addrs_a[2], addrs_a[4], addrs_a[6]]
            )
            .unwrap(),
            vec![0xB200_0000, 0xA100_0002, 0xB200_0004, 0xA100_0006]
        );

        // Unmap pages [2..4] of view_a and check GPU reads 0 from null descriptor slot 0.
        let a_p2 = view_a.wrapping_byte_add(2 * PAGE);
        assert_eq!(XMemMapPhysicalPages(a_p2, 2, std::ptr::null()), a_p2);
        sync_region_to_arena(&mut arena, view_a as usize, 8 * PAGE);
        assert_eq!(
            ctx.read_guest_dwords(&arena, &[addrs_a[2]]).unwrap(),
            vec![0]
        );

        // Coalesce entire view_a [0..8] onto pages_b[0..8], write via GPU UAV to page 7, and verify
        // both view_a and pages_b alias view_b[7] see the write with ZERO new imports/resources.
        assert_eq!(XMemMapPhysicalPages(view_a, 8, pages_b.as_ptr()), view_a);
        assert_eq!(mapped_runs(view_a as usize, 8 * PAGE).len(), 1);
        sync_region_to_arena(&mut arena, view_a as usize, 8 * PAGE);
        assert_eq!(
            ctx.read_guest_dwords(&arena, &addrs_a).unwrap(),
            vec![
                0xB200_0000,
                0xB200_0001,
                0xB200_0002,
                0xB200_0003,
                0xB200_0004,
                0xB200_0005,
                0xB200_0006,
                0xB200_0007,
            ]
        );
        ctx.write_guest_dword(&arena, addrs_a[7] + 32, 0x7777_BEEF)
            .unwrap();
        // SAFETY: both `view_a + 7*PAGE` and `view_b + 7*PAGE` view physical `pages_b[7]`.
        unsafe {
            assert_eq!(
                view_a
                    .wrapping_byte_add(7 * PAGE + 32)
                    .cast::<u32>()
                    .read_volatile(),
                0x7777_BEEF
            );
            assert_eq!(
                view_b
                    .wrapping_byte_add(7 * PAGE + 32)
                    .cast::<u32>()
                    .read_volatile(),
                0x7777_BEEF
            );
        }

        let stats_final = arena.stats();
        assert_eq!(stats_final.imports_created, stats_after_init.imports_created);
        assert_eq!(
            stats_final.resources_created,
            stats_after_init.resources_created
        );
        assert_eq!(
            stats_final.descriptors_created,
            stats_after_init.descriptors_created
        );
        assert!(ctx.drain_debug_errors().is_empty());

        // SAFETY: cleanup placeholder views and physical pages.
        unsafe {
            release_placeholder_region(view_a, 8 * PAGE);
            release_placeholder_region(view_b, 8 * PAGE);
        }
        assert_eq!(XMemFreePhysicalPages(8, pages_a.as_ptr()), 1);
        assert_eq!(XMemFreePhysicalPages(8, pages_b.as_ptr()), 1);
    }

    #[test]
    fn mapped_runs_max_bounds_and_partial_multi_placeholder_coalesce() {
        assert!(mapped_runs(usize::MAX, 1).is_empty());
        assert!(mapped_runs(usize::MAX, PAGE).is_empty());
        assert!(mapped_runs(usize::MAX - 1, 1).is_empty());
        assert!(mapped_runs(usize::MAX - 1, PAGE).is_empty());

        let pages_a = allocate(4);
        let pages_b = allocate(2);
        let range = XMemVirtualAlloc(
            std::ptr::null_mut(),
            4 * PAGE,
            MEM_RESERVE | PAGES_64K,
            0,
            PAGE_READWRITE,
        );
        assert!(!range.is_null());

        let half = range.wrapping_byte_add(2 * PAGE);
        assert_eq!(XMemMapPhysicalPages(range, 2, pages_a[..2].as_ptr()), range);
        assert_eq!(XMemMapPhysicalPages(half, 2, pages_a[2..].as_ptr()), half);
        // SAFETY: all 4 pages are mapped read-write across two adjacent placeholders.
        unsafe {
            for p in 0..4 {
                range
                    .cast::<u32>()
                    .wrapping_byte_add(p * PAGE)
                    .write(0xAA00_0000 + p as u32);
            }
        }
        assert_eq!(XMemMapPhysicalPages(range, 4, std::ptr::null()), range);

        // Map `[1..3)` across the boundary of the `[0..2)` and `[2..4)` placeholders,
        // exercising both leading and trailing splits followed by coalesce.
        let middle = range.wrapping_byte_add(PAGE);
        assert_eq!(XMemMapPhysicalPages(middle, 2, pages_b.as_ptr()), middle);
        let tail = range.wrapping_byte_add(3 * PAGE);
        assert_eq!(XMemMapPhysicalPages(range, 1, pages_a[..1].as_ptr()), range);
        assert_eq!(XMemMapPhysicalPages(tail, 1, pages_a[3..].as_ptr()), tail);

        let runs = mapped_runs(range as usize, 4 * PAGE);
        assert_eq!(runs.len(), 3);
        assert_eq!((runs[0].len, runs[1].len, runs[2].len), (PAGE, 2 * PAGE, PAGE));
        // SAFETY: outer pages preserve `pages_a` data; middle range is writable.
        unsafe {
            assert_eq!(range.cast::<u32>().read(), 0xAA00_0000);
            assert_eq!(tail.cast::<u32>().read(), 0xAA00_0003);
            middle.cast::<u32>().write(0xBB00_0000);
            assert_eq!(middle.cast::<u32>().read(), 0xBB00_0000);
            release_placeholder_region(range, 4 * PAGE);
        }
        assert_eq!(XMemFreePhysicalPages(4, pages_a.as_ptr()), 1);
        assert_eq!(XMemFreePhysicalPages(2, pages_b.as_ptr()), 1);
    }
}

/// The space below 4 GiB, which the title's 32-bit memory (`XMemVirtualAlloc`
/// with the 32-bit address flag) has to fit in.
const FOUR_GIB: usize = 1 << 32;

/// Guards over the space below 4 GiB. Windows places allocations bottom up,
/// so the host's own memory (the driver's, heaps, the shader and pipeline
/// caches read at startup) filled it first: with a large pipeline cache only
/// 22 MB was left, in pieces, when Grand Theft Auto VI asked for a 185 MB
/// 32-bit placeholder at startup, the request was refused
/// (`ERROR_NOT_ENOUGH_MEMORY`) and the title stopped at an assertion. The
/// debug layer's memory did the same. So the free space below 4 GiB is
/// reserved at startup, past [`low_guards::SLACK`] left for the host, and a
/// 32-bit request that finds no room releases guards and tries again.
pub mod low_guards {
    use std::sync::Mutex;

    use windows_sys::Win32::System::Memory::{
        MEM_FREE, MEM_RELEASE, MEM_RESERVE, MEMORY_BASIC_INFORMATION, PAGE_NOACCESS, VirtualAlloc,
        VirtualFree, VirtualQuery,
    };

    use super::FOUR_GIB;

    /// Free space left to the host below 4 GiB (the lowest free space).
    pub(crate) const SLACK: usize = 256 << 20;
    /// The allocation granularity of Windows.
    const GRANULE: usize = 64 << 10;

    /// The guards, `(base, bytes)`.
    static GUARDS: Mutex<Vec<(usize, usize)>> = Mutex::new(Vec::new());

    fn guards() -> std::sync::MutexGuard<'static, Vec<(usize, usize)>> {
        GUARDS.lock().unwrap_or_else(|e| e.into_inner())
    }

    /// The free runs in `[from, to)`, granule-aligned.
    fn free_runs(from: usize, to: usize) -> Vec<(usize, usize)> {
        let mut runs = Vec::new();
        let mut at = from.max(GRANULE);
        while at < to {
            // SAFETY: plain data filled in by the query.
            let mut m: MEMORY_BASIC_INFORMATION = unsafe { std::mem::zeroed() };
            // SAFETY: a valid out pointer of the right size.
            if unsafe { VirtualQuery(at as *const _, &mut m, size_of_val(&m)) } == 0 {
                break;
            }
            let base = m.BaseAddress as usize;
            let end = (base + m.RegionSize).min(to);
            if m.State == MEM_FREE {
                let (start, end) = (
                    base.max(from).next_multiple_of(GRANULE),
                    end & !(GRANULE - 1),
                );
                if end > start {
                    runs.push((start, end - start));
                }
            }
            at = base + m.RegionSize;
        }
        runs
    }

    /// Reserves `[base, base + bytes)` as a guard; false if something took it.
    fn guard(base: usize, bytes: usize) -> bool {
        // SAFETY: a reservation of free address space; nothing refers to it.
        let at = unsafe { VirtualAlloc(base as *const _, bytes, MEM_RESERVE, PAGE_NOACCESS) };
        at as usize == base
    }

    /// Reserves the free space below 4 GiB but the lowest [`SLACK`]. Call
    /// once, before the host allocates much (the GPU device, the caches).
    pub fn install() {
        let mut guards = guards();
        let mut slack = SLACK;
        for (mut base, mut bytes) in free_runs(0, FOUR_GIB) {
            let left = slack.min(bytes);
            (base, bytes, slack) = (base + left, bytes - left, slack - left);
            if bytes > 0 && guard(base, bytes) {
                guards.push((base, bytes));
            }
        }
        let total: usize = guards.iter().map(|g| g.1).sum();
        tracing::info!(
            guards = guards.len(),
            mb = total >> 20,
            "space below 4 GiB kept for the title"
        );
    }

    /// Try the smallest fitting guards first, then try smaller guards in
    /// descending size order. A replacement guard cannot be retried here.
    pub(crate) fn retry(
        bytes: usize,
        mut allocate: impl FnMut() -> *mut std::ffi::c_void,
    ) -> *mut std::ffi::c_void {
        use windows_sys::Win32::Foundation::{GetLastError, SetLastError};

        // Preserve the allocation error across address queries and reservations.
        // SAFETY: reads this thread's last-error value.
        let mut error = unsafe { GetLastError() };
        let mut guards = guards();
        let mut candidates = guards.clone();
        candidates.sort_unstable_by_key(|&(_, size)| {
            let fits = size >= bytes;
            (!fits, if fits { size } else { usize::MAX - size })
        });
        for (base, size) in candidates {
            // SAFETY: our own reservation, with no allocations inside it.
            if unsafe { VirtualFree(base as *mut _, 0, MEM_RELEASE) } == 0 {
                continue;
            }
            guards.retain(|&(b, _)| b != base);
            let at = allocate();
            // SAFETY: reads this thread's last-error value.
            error = unsafe { GetLastError() };
            for (start, len) in free_runs(base, base + size) {
                if guard(start, len) {
                    guards.push((start, len));
                }
            }
            if !at.is_null() {
                return at;
            }
        }
        // SAFETY: sets this thread's last-error value.
        unsafe { SetLastError(error) };
        std::ptr::null_mut()
    }

    #[cfg(test)]
    mod tests {
        use super::*;

        static TEST: Mutex<()> = Mutex::new(());

        #[test]
        fn a_refused_retry_leaves_the_guards_in_place() {
            let _one = TEST.lock().unwrap();
            // SAFETY: a fresh reservation, released at once.
            let hole =
                unsafe { VirtualAlloc(std::ptr::null(), 4 * GRANULE, MEM_RESERVE, PAGE_NOACCESS) };
            assert!(!hole.is_null());
            let first = hole as usize;
            // SAFETY: ours.
            assert_ne!(unsafe { VirtualFree(hole, 0, MEM_RELEASE) }, 0);
            assert!(guard(first, 4 * GRANULE));
            guards().push((first, 4 * GRANULE));
            let mut attempts = 0;
            let result = retry(4 * GRANULE, || {
                attempts += 1;
                std::ptr::null_mut()
            });
            assert!(result.is_null());
            assert_eq!(attempts, 1);
            assert!(guards().contains(&(first, 4 * GRANULE)));
            guards().retain(|&(base, _)| base != first);
            // SAFETY: the guard the retry put back, ours.
            assert_ne!(unsafe { VirtualFree(hole, 0, MEM_RELEASE) }, 0);
        }

        /// A released guard is guarded again around what took part of it.
        #[test]
        fn a_released_guard_is_guarded_again_around_what_took_it() {
            let _one = TEST.lock().unwrap();
            // A known hole of four granules: reserved, then freed.
            // SAFETY: a fresh reservation, released at once.
            let hole =
                unsafe { VirtualAlloc(std::ptr::null(), 4 * GRANULE, MEM_RESERVE, PAGE_NOACCESS) }
                    as usize;
            assert_ne!(hole, 0);
            // SAFETY: ours.
            unsafe { VirtualFree(hole as *mut _, 0, MEM_RELEASE) };
            assert!(guard(hole, 4 * GRANULE));
            guards().push((hole, 4 * GRANULE));
            let taken = retry(GRANULE, || {
                // SAFETY: a reservation of the first granule at a known address.
                unsafe { VirtualAlloc(hole as *const _, GRANULE, MEM_RESERVE, PAGE_NOACCESS) }
            }) as usize;
            assert_eq!(taken, hole);
            assert!(guards().contains(&(hole + GRANULE, 3 * GRANULE)));
            guards().retain(|&(b, _)| b != hole + GRANULE);
            // SAFETY: ours.
            unsafe {
                VirtualFree(taken as *mut _, 0, MEM_RELEASE);
                VirtualFree((hole + GRANULE) as *mut _, 0, MEM_RELEASE);
            }
        }
    }
}
