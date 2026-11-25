//! Zero-reimport in-place memory remap prototype for Issue #1905.
//!
//! Empirical Windows D3D12 findings (verified on AMD Radeon RX 7600, D3D12 Debug
//! Layer, and WARP) show that:
//! 1. Both `OpenExistingHeapFromAddress` and `OpenExistingHeapFromFileMapping`
//!    return heaps with `D3D12_HEAP_FLAG_SHARED_CROSS_ADAPTER` (`0x20`), so placed
//!    resources created over them must include `D3D12_RESOURCE_FLAG_ALLOW_CROSS_ADAPTER`.
//! 2. `ID3D12CommandQueue::UpdateTileMappings` unconditionally refuses cross-adapter
//!    shared heaps (`DXGI_ERROR_INVALID_CALL` device removal) and `OpenExistingHeapFromFileMapping`
//!    rejects `SEC_RESERVE` sections even when pages are committed.
//!
//! Therefore, [`InplaceArena`] achieves zero-reimport in-place remapping by:
//! - Importing each `SEC_COMMIT` physical section **once** via
//!   `ID3D12Device3::OpenExistingHeapFromFileMapping`, creating **one** placed buffer
//!   (`ALLOW_CROSS_ADAPTER | ALLOW_UNORDERED_ACCESS`) and **one** persistent raw
//!   `(SRV, UAV)` descriptor pair;
//! - Translating 64 KiB guest pages below `2^40` via a persistently mapped two-level
//!   GPU page table matching [`crate::memory`]'s `views[e.x].Load(a - e.y)` contract.
//!
//! Remapping, aliasing, unmapping, and `VirtualProtect` guard pages never re-import
//! heaps, never rebuild `ID3D12Resource`s, and never allocate descriptors.

use std::collections::HashMap;
use std::ffi::c_void;

use windows::Win32::Foundation::{CloseHandle, HANDLE};
use windows::Win32::Graphics::Direct3D::Fxc::D3DCompile;
use windows::Win32::Graphics::Direct3D::{D3D_FEATURE_LEVEL_12_0, ID3DBlob};
use windows::Win32::Graphics::Direct3D12::*;
use windows::Win32::Graphics::Dxgi::Common::*;
use windows::Win32::Graphics::Dxgi::*;
use windows::Win32::System::Threading::{CreateEventW, INFINITE, WaitForSingleObject};
use windows::core::{Interface, s};

/// D3D12 tiled resource tile size and console physical page size (64 KiB).
pub const TILE_SIZE: usize = 64 << 10;

/// Pages per level-2 page-table block (4096 x 64 KiB = 256 MiB).
const BLOCK_PAGES: usize = 4096;
/// Level-1 directory entries covering `[0, 2^40)` in 256 MiB blocks.
const LEVEL1_ENTRIES: usize = 4096;
/// Maximum distinct 256 MiB guest regions tracked by one [`InplaceArena`] table
/// besides the null block (block 0).
const TABLE_BLOCK_CAPACITY: usize = 64;
/// Maximum imported physical sections (`(SRV, UAV)` pairs starting at slot 2).
const MAX_IMPORTED_SECTIONS: u32 = 1024;
/// Maximum byte size of an imported section matching `write_raw_pair`'s `1 << 27` raw dword limit (512 MiB).
const MAX_SECTION_BYTES: usize = (1 << 27) * 4;

/// Adapter capabilities relevant to zero-reimport in-place mapping.
#[derive(Debug, Clone)]
pub struct AdapterCaps {
    pub description: String,
    pub vendor_id: u32,
    pub device_id: u32,
    pub is_software: bool,
    pub tiled_resources_tier: i32,
    pub uma: bool,
    pub cache_coherent_uma: bool,
    pub has_device13: bool,
    pub debug_layer_enabled: bool,
}

/// Lifetime counters for verifying zero-reimport remap invariants.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct ArenaStats {
    pub imports_created: u64,
    pub resources_created: u64,
    pub descriptors_created: u64,
    pub page_table_updates: u64,
    pub pages_remapped: u64,
}

struct ImportedSection {
    resource: ID3D12Resource,
    _heap: ID3D12Heap,
    gpu_va: u64,
    pair_slot: u32,
    pages: usize,
}

/// Zero-reimport in-place arena over `OpenExistingHeapFromFileMapping` section
/// buffers and a two-level GPU page table.
pub struct InplaceArena {
    device: ID3D12Device3,
    desc_heap: ID3D12DescriptorHeap,
    desc_cpu_start: usize,
    desc_step: u32,
    next_pair_slot: u32,
    _table_resource: ID3D12Resource,
    table_ptr: *mut u32,
    table_gpu_va: u64,
    level1_blocks: [u32; LEVEL1_ENTRIES],
    next_block: usize,
    sections: HashMap<u64, ImportedSection>,
    stats: ArenaStats,
}

// SAFETY: D3D12 devices, descriptor heaps, heaps, and resources are free-threaded;
// `table_ptr` points to a persistently mapped CUSTOM/WRITE_BACK buffer.
unsafe impl Send for InplaceArena {}
// SAFETY: as above.
unsafe impl Sync for InplaceArena {}

impl InplaceArena {
    /// Creates an [`InplaceArena`] on `device` with a shader-visible descriptor heap
    /// for imported section views and a persistently mapped two-level page table.
    pub fn new(device: ID3D12Device3) -> Result<Self, String> {
        let num_descriptors = 2 * (1 + MAX_IMPORTED_SECTIONS);
        // SAFETY: creating shader-visible CBV/SRV/UAV heap and page-table buffer.
        unsafe {
            let desc_heap: ID3D12DescriptorHeap = device
                .CreateDescriptorHeap(&D3D12_DESCRIPTOR_HEAP_DESC {
                    Type: D3D12_DESCRIPTOR_HEAP_TYPE_CBV_SRV_UAV,
                    NumDescriptors: num_descriptors,
                    Flags: D3D12_DESCRIPTOR_HEAP_FLAG_SHADER_VISIBLE,
                    NodeMask: 0,
                })
                .map_err(|e| format!("CreateDescriptorHeap(arena) failed: {e}"))?;
            let desc_step =
                device.GetDescriptorHandleIncrementSize(D3D12_DESCRIPTOR_HEAP_TYPE_CBV_SRV_UAV);
            let desc_cpu_start = desc_heap.GetCPUDescriptorHandleForHeapStart().ptr;

            // Initialize slot 0/1 as the null (SRV, UAV) pair.
            write_raw_pair(&device, desc_cpu_start, desc_step, 0, None, 0);

            let table_dwords =
                LEVEL1_ENTRIES + (TABLE_BLOCK_CAPACITY + 1) * BLOCK_PAGES * 2;
            let table_bytes = (table_dwords * size_of::<u32>()) as u64;
            let props = D3D12_HEAP_PROPERTIES {
                Type: D3D12_HEAP_TYPE_CUSTOM,
                CPUPageProperty: D3D12_CPU_PAGE_PROPERTY_WRITE_BACK,
                MemoryPoolPreference: D3D12_MEMORY_POOL_L0,
                ..Default::default()
            };
            let desc = D3D12_RESOURCE_DESC {
                Dimension: D3D12_RESOURCE_DIMENSION_BUFFER,
                Alignment: 0,
                Width: table_bytes,
                Height: 1,
                DepthOrArraySize: 1,
                MipLevels: 1,
                Format: DXGI_FORMAT_UNKNOWN,
                SampleDesc: DXGI_SAMPLE_DESC {
                    Count: 1,
                    Quality: 0,
                },
                Layout: D3D12_TEXTURE_LAYOUT_ROW_MAJOR,
                Flags: D3D12_RESOURCE_FLAG_NONE,
            };
            let mut table_resource: Option<ID3D12Resource> = None;
            device
                .CreateCommittedResource(
                    &props,
                    D3D12_HEAP_FLAG_NONE,
                    &desc,
                    D3D12_RESOURCE_STATE_COMMON,
                    None,
                    &mut table_resource,
                )
                .map_err(|e| format!("CreateCommittedResource(page_table) failed: {e}"))?;
            let table_resource = table_resource
                .ok_or_else(|| "CreateCommittedResource(page_table) returned None".to_owned())?;
            let mut raw_ptr = std::ptr::null_mut();
            table_resource
                .Map(0, None, Some(&mut raw_ptr))
                .map_err(|e| format!("page_table.Map failed: {e}"))?;
            let table_ptr = raw_ptr.cast::<u32>();
            std::ptr::write_bytes(table_ptr, 0, table_dwords);
            let table_gpu_va = table_resource.GetGPUVirtualAddress();

            Ok(Self {
                device,
                desc_heap,
                desc_cpu_start,
                desc_step,
                next_pair_slot: 2,
                _table_resource: table_resource,
                table_ptr,
                table_gpu_va,
                level1_blocks: [0u32; LEVEL1_ENTRIES],
                next_block: 1,
                sections: HashMap::new(),
                stats: ArenaStats::default(),
            })
        }
    }

    /// Cumulative lifetime counters (imports, placed resources, descriptors, page-table updates).
    pub fn stats(&self) -> ArenaStats {
        self.stats
    }

    /// Returns whether `section_id` has already been imported into this arena.
    pub fn has_section(&self, section_id: u64) -> bool {
        self.sections.contains_key(&section_id)
    }

    /// Shader-visible descriptor heap holding the arena's null + per-section `(SRV, UAV)` pairs.
    pub fn descriptor_heap(&self) -> &ID3D12DescriptorHeap {
        &self.desc_heap
    }

    /// GPU descriptor handle at slot 0 of the arena's descriptor heap.
    pub fn descriptor_heap_gpu(&self) -> D3D12_GPU_DESCRIPTOR_HANDLE {
        // SAFETY: `self.desc_heap` is a live shader-visible descriptor heap.
        unsafe { self.desc_heap.GetGPUDescriptorHandleForHeapStart() }
    }

    /// Host GPU virtual address of the two-level page-table buffer.
    pub fn page_table_gpu(&self) -> u64 {
        self.table_gpu_va
    }

    /// Returns the placed `ID3D12Resource` backing `section_id`, if imported.
    pub fn section_resource(&self, section_id: u64) -> Option<&ID3D12Resource> {
        self.sections.get(&section_id).map(|s| &s.resource)
    }

    /// Returns the host GPU virtual address of `section_id`'s placed buffer, if imported.
    pub fn section_gpu_va(&self, section_id: u64) -> Option<u64> {
        self.sections.get(&section_id).map(|s| s.gpu_va)
    }

    /// Returns the descriptor slot pair index (`e.x`) for `section_id`, if imported.
    pub fn section_pair_slot(&self, section_id: u64) -> Option<u32> {
        self.sections.get(&section_id).map(|s| s.pair_slot)
    }

    /// Imports an `xmem` section handle **once** via `OpenExistingHeapFromFileMapping`,
    /// places one `ID3D12Resource` (`ALLOW_CROSS_ADAPTER | ALLOW_UNORDERED_ACCESS`) on it,
    /// and writes one persistent raw `(SRV, UAV)` descriptor pair.
    ///
    /// Returns `Err` cleanly when `size_bytes` is zero or not 64 KiB aligned, when
    /// D3D12 rejects `OpenExistingHeapFromFileMapping` (e.g., `SEC_RESERVE`), or when
    /// `CreatePlacedResource` fails, so callers can fall back to copy-based tracking.
    pub fn import_section(
        &mut self,
        section_id: u64,
        file_mapping_handle: isize,
        size_bytes: usize,
    ) -> Result<D3D12_HEAP_DESC, String> {
        if size_bytes == 0 || !size_bytes.is_multiple_of(TILE_SIZE) {
            return Err(format!(
                "section {section_id} size {size_bytes:#x} is not a non-zero multiple of 64 KiB"
            ));
        }
        if size_bytes > MAX_SECTION_BYTES {
            return Err(format!(
                "section {section_id} size {size_bytes:#x} exceeds raw view limit ({MAX_SECTION_BYTES:#x})"
            ));
        }
        if let Some(existing) = self.sections.get(&section_id) {
            // SAFETY: querying live ID3D12Heap descriptor.
            return Ok(unsafe { existing._heap.GetDesc() });
        }
        if file_mapping_handle == 0 || file_mapping_handle == -1 {
            return Err(format!("invalid file mapping handle {file_mapping_handle}"));
        }
        let max_slots = 2 * (1 + MAX_IMPORTED_SECTIONS);
        if self.next_pair_slot + 2 > max_slots {
            return Err("arena descriptor heap section limit reached".to_owned());
        }

        let handle = HANDLE(file_mapping_handle as *mut c_void);
        // SAFETY: `handle` is a valid live section handle held by the caller.
        let heap: ID3D12Heap = unsafe { self.device.OpenExistingHeapFromFileMapping(handle) }
            .map_err(|e| format!("OpenExistingHeapFromFileMapping failed: {e}"))?;
        // SAFETY: querying newly opened heap descriptor.
        let desc = unsafe { heap.GetDesc() };
        if desc.SizeInBytes < size_bytes as u64 {
            return Err(format!(
                "imported heap size {} < expected {size_bytes}",
                desc.SizeInBytes
            ));
        }
        let resource = make_cross_adapter_placed_buffer(&self.device, &heap, size_bytes as u64)?;
        // SAFETY: querying GPU VA of newly placed live buffer.
        let gpu_va = unsafe { resource.GetGPUVirtualAddress() };
        let pair_slot = self.next_pair_slot;
        self.next_pair_slot += 2;
        write_raw_pair(
            &self.device,
            self.desc_cpu_start,
            self.desc_step,
            pair_slot,
            Some(&resource),
            size_bytes as u64,
        );

        self.sections.insert(
            section_id,
            ImportedSection {
                _heap: heap,
                resource,
                gpu_va,
                pair_slot,
                pages: size_bytes / TILE_SIZE,
            },
        );
        self.stats.imports_created += 1;
        self.stats.resources_created += 1;
        self.stats.descriptors_created += 2;
        Ok(desc)
    }

    /// Ensures level-2 page-table blocks exist for `[guest_va, guest_va + size_bytes)`.
    pub fn ensure_region(&mut self, guest_va: usize, size_bytes: usize) -> Result<(), String> {
        if size_bytes == 0
            || !guest_va.is_multiple_of(TILE_SIZE)
            || !size_bytes.is_multiple_of(TILE_SIZE)
        {
            return Err(format!(
                "region {guest_va:#x}+{size_bytes:#x} must be non-zero and 64 KiB aligned"
            ));
        }
        let end = guest_va
            .checked_add(size_bytes)
            .filter(|&e| (e as u64) <= (1u64 << 40))
            .ok_or_else(|| format!("region {guest_va:#x}+{size_bytes:#x} exceeds 2^40 guest range"))?;
        let first_l1 = guest_va >> 28;
        let last_l1 = (end - 1) >> 28;
        for l1 in first_l1..=last_l1 {
            if self.level1_blocks[l1] == 0 {
                if self.next_block > TABLE_BLOCK_CAPACITY {
                    return Err(format!(
                        "page-table block capacity ({TABLE_BLOCK_CAPACITY} x 256 MiB) exceeded"
                    ));
                }
                let block = self.next_block as u32;
                self.next_block += 1;
                self.level1_blocks[l1] = block;
                // SAFETY: `l1 < LEVEL1_ENTRIES` and `table_ptr` covers the full page table.
                unsafe { self.table_ptr.add(l1).write_volatile(block) };
            }
        }
        Ok(())
    }

    /// Maps `page_count` contiguous 64 KiB guest pages starting at `guest_va` to
    /// consecutive pages starting at `section_first_page` in `section_id`.
    pub fn map_pages(
        &mut self,
        guest_va: usize,
        page_count: usize,
        section_id: u64,
        section_first_page: usize,
    ) -> Result<(), String> {
        if page_count == 0 {
            return Ok(());
        }
        let len = page_count
            .checked_mul(TILE_SIZE)
            .ok_or_else(|| "page_count overflow".to_owned())?;
        self.ensure_region(guest_va, len)?;
        let (pair_slot, sec_pages) = {
            let s = self
                .sections
                .get(&section_id)
                .ok_or_else(|| format!("section {section_id} not imported"))?;
            (s.pair_slot, s.pages)
        };
        if section_first_page
            .checked_add(page_count)
            .is_none_or(|e| e > sec_pages)
        {
            return Err(format!(
                "section page range {section_first_page}+{page_count} exceeds section pages {sec_pages}"
            ));
        }
        for k in 0..page_count {
            let page_va = guest_va + k * TILE_SIZE;
            let sec_byte_offset = (section_first_page + k) * TILE_SIZE;
            let adjust = (page_va as u32).wrapping_sub(sec_byte_offset as u32);
            self.write_entry(page_va, pair_slot, adjust);
        }
        self.stats.page_table_updates += 1;
        self.stats.pages_remapped += page_count as u64;
        Ok(())
    }

    /// Maps `page_count` guest pages starting at `guest_va` to one repeated page
    /// `section_page` in `section_id` (`CopyPageMappingsBatchX` kind 1).
    pub fn map_repeated_page(
        &mut self,
        guest_va: usize,
        page_count: usize,
        section_id: u64,
        section_page: usize,
    ) -> Result<(), String> {
        if page_count == 0 {
            return Ok(());
        }
        let len = page_count
            .checked_mul(TILE_SIZE)
            .ok_or_else(|| "page_count overflow".to_owned())?;
        self.ensure_region(guest_va, len)?;
        let (pair_slot, sec_pages) = {
            let s = self
                .sections
                .get(&section_id)
                .ok_or_else(|| format!("section {section_id} not imported"))?;
            (s.pair_slot, s.pages)
        };
        if section_page >= sec_pages {
            return Err(format!(
                "section page {section_page} out of bounds ({sec_pages})"
            ));
        }
        let sec_byte_offset = section_page * TILE_SIZE;
        for k in 0..page_count {
            let page_va = guest_va + k * TILE_SIZE;
            let adjust = (page_va as u32).wrapping_sub(sec_byte_offset as u32);
            self.write_entry(page_va, pair_slot, adjust);
        }
        self.stats.page_table_updates += 1;
        self.stats.pages_remapped += page_count as u64;
        Ok(())
    }

    /// Unmaps `page_count` guest pages starting at `guest_va` by pointing them at the null pair.
    pub fn unmap_pages(&mut self, guest_va: usize, page_count: usize) -> Result<(), String> {
        if page_count == 0 {
            return Ok(());
        }
        let len = page_count
            .checked_mul(TILE_SIZE)
            .ok_or_else(|| "page_count overflow".to_owned())?;
        self.ensure_region(guest_va, len)?;
        for k in 0..page_count {
            self.write_entry(guest_va + k * TILE_SIZE, 0, 0);
        }
        self.stats.page_table_updates += 1;
        self.stats.pages_remapped += page_count as u64;
        Ok(())
    }

    fn write_entry(&self, page_va: usize, slot: u32, adjust: u32) {
        let l1 = page_va >> 28;
        let block = self.level1_blocks[l1] as usize;
        let page_in_block = (page_va >> 16) & 0xFFF;
        let entry = block * BLOCK_PAGES + page_in_block;
        let dword_idx = LEVEL1_ENTRIES + entry * 2;
        // SAFETY: `block <= TABLE_BLOCK_CAPACITY` and `page_in_block < BLOCK_PAGES`.
        unsafe {
            self.table_ptr.add(dword_idx).write_volatile(slot);
            self.table_ptr.add(dword_idx + 1).write_volatile(adjust);
        }
    }
}

/// Creates a placed buffer over an imported cross-adapter heap (`OpenExistingHeapFromAddress`
/// or `OpenExistingHeapFromFileMapping`).
pub fn make_cross_adapter_placed_buffer(
    device: &ID3D12Device3,
    heap: &ID3D12Heap,
    size_bytes: u64,
) -> Result<ID3D12Resource, String> {
    let desc = D3D12_RESOURCE_DESC {
        Dimension: D3D12_RESOURCE_DIMENSION_BUFFER,
        Alignment: 0,
        Width: size_bytes,
        Height: 1,
        DepthOrArraySize: 1,
        MipLevels: 1,
        Format: DXGI_FORMAT_UNKNOWN,
        SampleDesc: DXGI_SAMPLE_DESC {
            Count: 1,
            Quality: 0,
        },
        Layout: D3D12_TEXTURE_LAYOUT_ROW_MAJOR,
        Flags: D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS
            | D3D12_RESOURCE_FLAG_ALLOW_CROSS_ADAPTER,
    };
    let mut resource: Option<ID3D12Resource> = None;
    // SAFETY: placing buffer at offset 0 on an existing cross-adapter imported heap.
    unsafe {
        device.CreatePlacedResource(
            heap,
            0,
            &desc,
            D3D12_RESOURCE_STATE_COMMON,
            None,
            &mut resource,
        )
    }
    .map_err(|e| format!("CreatePlacedResource failed: {e}"))?;
    resource.ok_or_else(|| "CreatePlacedResource returned None".to_owned())
}

fn write_raw_pair(
    device: &ID3D12Device3,
    cpu_start: usize,
    step: u32,
    slot: u32,
    buffer: Option<&ID3D12Resource>,
    bytes: u64,
) {
    let elements = (bytes / 4).min(1 << 27) as u32;
    let srv = D3D12_SHADER_RESOURCE_VIEW_DESC {
        Format: DXGI_FORMAT_R32_TYPELESS,
        ViewDimension: D3D12_SRV_DIMENSION_BUFFER,
        Shader4ComponentMapping: D3D12_DEFAULT_SHADER_4_COMPONENT_MAPPING,
        Anonymous: D3D12_SHADER_RESOURCE_VIEW_DESC_0 {
            Buffer: D3D12_BUFFER_SRV {
                FirstElement: 0,
                NumElements: elements,
                StructureByteStride: 0,
                Flags: D3D12_BUFFER_SRV_FLAG_RAW,
            },
        },
    };
    let uav = D3D12_UNORDERED_ACCESS_VIEW_DESC {
        Format: DXGI_FORMAT_R32_TYPELESS,
        ViewDimension: D3D12_UAV_DIMENSION_BUFFER,
        Anonymous: D3D12_UNORDERED_ACCESS_VIEW_DESC_0 {
            Buffer: D3D12_BUFFER_UAV {
                FirstElement: 0,
                NumElements: elements,
                StructureByteStride: 0,
                CounterOffsetInBytes: 0,
                Flags: D3D12_BUFFER_UAV_FLAG_RAW,
            },
        },
    };
    let srv_handle = D3D12_CPU_DESCRIPTOR_HANDLE {
        ptr: cpu_start + (slot * step) as usize,
    };
    let uav_handle = D3D12_CPU_DESCRIPTOR_HANDLE {
        ptr: cpu_start + ((slot + 1) * step) as usize,
    };
    // SAFETY: `srv_handle` and `uav_handle` are valid slots in a live descriptor heap.
    unsafe {
        device.CreateShaderResourceView(buffer, Some(&srv), srv_handle);
        device.CreateUnorderedAccessView(buffer, None, Some(&uav), uav_handle);
    }
}

/// Self-contained D3D12 device/queue/shader context for probing and verifying
/// zero-reimport behavior without touching the process-global `crate::host::host()`.
pub struct InplaceContext {
    pub device: ID3D12Device3,
    pub queue: ID3D12CommandQueue,
    allocator: ID3D12CommandAllocator,
    list: ID3D12GraphicsCommandList,
    fence: ID3D12Fence,
    fence_value: u64,
    event: HANDLE,
    info_queue: Option<ID3D12InfoQueue>,
    pub caps: AdapterCaps,
    desc_heap: ID3D12DescriptorHeap,
    desc_step: u32,
    read_root: ID3D12RootSignature,
    read_pso: ID3D12PipelineState,
    pt_read_root: ID3D12RootSignature,
    pt_read_pso: ID3D12PipelineState,
    pt_write_root: ID3D12RootSignature,
    pt_write_pso: ID3D12PipelineState,
    in_buf: ID3D12Resource,
    in_ptr: *mut u32,
    out_buf: ID3D12Resource,
    out_ptr: *mut u32,
}

// SAFETY: D3D12 interfaces are free-threaded; `out_ptr` is read only after queue fence completion.
unsafe impl Send for InplaceContext {}
// SAFETY: as above.
unsafe impl Sync for InplaceContext {}

impl Drop for InplaceContext {
    fn drop(&mut self) {
        let _ = self.wait_queue();
        for (sev, text) in self.drain_debug_messages() {
            if sev <= D3D12_MESSAGE_SEVERITY_WARNING.0 {
                eprintln!("[D3D12 sev={sev}] {text}");
            }
        }
        // SAFETY: `self.event` was created by `CreateEventW`.
        unsafe {
            let _ = CloseHandle(self.event);
        }
    }
}

impl InplaceContext {
    /// Creates an isolated D3D12 context obeying `VICTORY_D3D12_DEBUG` and `VICTORY_D3D12_WARP`.
    pub fn new_from_env() -> Result<Self, String> {
        let debug = crate::switch::on("VICTORY_D3D12_DEBUG");
        let warp = crate::switch::on("VICTORY_D3D12_WARP");

        if debug {
            let mut layer: Option<ID3D12Debug> = None;
            // SAFETY: enabling D3D12 debug layer before creating our isolated device.
            if unsafe { D3D12GetDebugInterface(&mut layer) }.is_ok()
                && let Some(layer) = layer
            {
                // SAFETY: valid debug interface.
                unsafe { layer.EnableDebugLayer() };
            }
        }

        // SAFETY: DXGI factory and adapter enumeration.
        let (adapter, desc): (IDXGIAdapter, DXGI_ADAPTER_DESC1) = unsafe {
            let factory: IDXGIFactory4 = CreateDXGIFactory2(DXGI_CREATE_FACTORY_FLAGS(0))
                .map_err(|e| format!("CreateDXGIFactory2 failed: {e}"))?;
            if warp {
                let adapter: IDXGIAdapter = factory
                    .EnumWarpAdapter()
                    .map_err(|e| format!("EnumWarpAdapter failed: {e}"))?;
                let desc = adapter
                    .cast::<IDXGIAdapter1>()
                    .map_err(|e| format!("IDXGIAdapter1 cast failed: {e}"))?
                    .GetDesc1()
                    .map_err(|e| format!("GetDesc1 failed: {e}"))?;
                if desc.Flags & DXGI_ADAPTER_FLAG_SOFTWARE.0 as u32 == 0 {
                    return Err("EnumWarpAdapter did not return a software adapter".to_owned());
                }
                (adapter, desc)
            } else {
                let adapter1: IDXGIAdapter1 = factory
                    .EnumAdapters1(0)
                    .map_err(|e| format!("EnumAdapters1(0) failed: {e}"))?;
                let desc = adapter1
                    .GetDesc1()
                    .map_err(|e| format!("GetDesc1 failed: {e}"))?;
                let adapter: IDXGIAdapter = adapter1
                    .cast()
                    .map_err(|e| format!("IDXGIAdapter cast failed: {e}"))?;
                (adapter, desc)
            }
        };

        let mut base_device: Option<ID3D12Device> = None;
        // SAFETY: creating an isolated D3D12 device at feature level 12.0.
        unsafe { D3D12CreateDevice(&adapter, D3D_FEATURE_LEVEL_12_0, &mut base_device) }
            .map_err(|e| format!("D3D12CreateDevice failed: {e}"))?;
        let base_device = base_device.ok_or_else(|| "D3D12CreateDevice returned None".to_owned())?;
        let device: ID3D12Device3 = base_device
            .cast()
            .map_err(|e| format!("ID3D12Device3 cast failed: {e}"))?;
        let has_device13 = base_device.cast::<ID3D12Device13>().is_ok();

        let mut options = D3D12_FEATURE_DATA_D3D12_OPTIONS::default();
        let mut arch = D3D12_FEATURE_DATA_ARCHITECTURE1::default();
        // SAFETY: feature support queries with valid structs of exact sizes.
        unsafe {
            let _ = device.CheckFeatureSupport(
                D3D12_FEATURE_D3D12_OPTIONS,
                (&raw mut options).cast(),
                size_of_val(&options) as u32,
            );
            let _ = device.CheckFeatureSupport(
                D3D12_FEATURE_ARCHITECTURE1,
                (&raw mut arch).cast(),
                size_of_val(&arch) as u32,
            );
        }

        let name_len = desc
            .Description
            .iter()
            .position(|&c| c == 0)
            .unwrap_or(desc.Description.len());
        let description = String::from_utf16_lossy(&desc.Description[..name_len]);
        let caps = AdapterCaps {
            description,
            vendor_id: desc.VendorId,
            device_id: desc.DeviceId,
            is_software: desc.Flags & DXGI_ADAPTER_FLAG_SOFTWARE.0 as u32 != 0,
            tiled_resources_tier: options.TiledResourcesTier.0,
            uma: arch.UMA.as_bool(),
            cache_coherent_uma: arch.CacheCoherentUMA.as_bool(),
            has_device13,
            debug_layer_enabled: debug,
        };

        let info_queue = debug
            .then(|| device.cast::<ID3D12InfoQueue>().ok())
            .flatten();

        // SAFETY: creating queue, allocator, closed list, fence, event, and shader resources.
        unsafe {
            let queue: ID3D12CommandQueue = device
                .CreateCommandQueue(&D3D12_COMMAND_QUEUE_DESC {
                    Type: D3D12_COMMAND_LIST_TYPE_DIRECT,
                    ..Default::default()
                })
                .map_err(|e| format!("CreateCommandQueue failed: {e}"))?;
            let allocator: ID3D12CommandAllocator = device
                .CreateCommandAllocator(D3D12_COMMAND_LIST_TYPE_DIRECT)
                .map_err(|e| format!("CreateCommandAllocator failed: {e}"))?;
            let list: ID3D12GraphicsCommandList = device
                .CreateCommandList(0, D3D12_COMMAND_LIST_TYPE_DIRECT, &allocator, None)
                .map_err(|e| format!("CreateCommandList failed: {e}"))?;
            list.Close().map_err(|e| format!("Close failed: {e}"))?;
            let fence: ID3D12Fence = device
                .CreateFence(0, D3D12_FENCE_FLAG_NONE)
                .map_err(|e| format!("CreateFence failed: {e}"))?;
            let event = CreateEventW(None, false, false, None)
                .map_err(|e| format!("CreateEventW failed: {e}"))?;
            let desc_heap: ID3D12DescriptorHeap = device
                .CreateDescriptorHeap(&D3D12_DESCRIPTOR_HEAP_DESC {
                    Type: D3D12_DESCRIPTOR_HEAP_TYPE_CBV_SRV_UAV,
                    NumDescriptors: 16,
                    Flags: D3D12_DESCRIPTOR_HEAP_FLAG_SHADER_VISIBLE,
                    NodeMask: 0,
                })
                .map_err(|e| format!("CreateDescriptorHeap failed: {e}"))?;
            let desc_step =
                device.GetDescriptorHandleIncrementSize(D3D12_DESCRIPTOR_HEAP_TYPE_CBV_SRV_UAV);

            use windows::Win32::Graphics::Direct3D::Fxc::D3DCOMPILE_ENABLE_UNBOUNDED_DESCRIPTOR_TABLES;
            let (read_root, read_pso) =
                compile_compute(&device, READ_SHADER_SRC, s!("inplace_read"), 0)?;
            let (pt_read_root, pt_read_pso) = compile_compute(
                &device,
                PAGE_TABLE_READ_SHADER_SRC,
                s!("inplace_pt_read"),
                D3DCOMPILE_ENABLE_UNBOUNDED_DESCRIPTOR_TABLES,
            )?;
            let (pt_write_root, pt_write_pso) = compile_compute(
                &device,
                PAGE_TABLE_WRITE_SHADER_SRC,
                s!("inplace_pt_write"),
                D3DCOMPILE_ENABLE_UNBOUNDED_DESCRIPTOR_TABLES,
            )?;

            let out_props = D3D12_HEAP_PROPERTIES {
                Type: D3D12_HEAP_TYPE_CUSTOM,
                CPUPageProperty: D3D12_CPU_PAGE_PROPERTY_WRITE_BACK,
                MemoryPoolPreference: D3D12_MEMORY_POOL_L0,
                ..Default::default()
            };
            let out_desc = D3D12_RESOURCE_DESC {
                Dimension: D3D12_RESOURCE_DIMENSION_BUFFER,
                Width: 4096,
                Height: 1,
                DepthOrArraySize: 1,
                MipLevels: 1,
                SampleDesc: DXGI_SAMPLE_DESC {
                    Count: 1,
                    Quality: 0,
                },
                Layout: D3D12_TEXTURE_LAYOUT_ROW_MAJOR,
                Flags: D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS,
                ..Default::default()
            };
            let mut in_buf: Option<ID3D12Resource> = None;
            device
                .CreateCommittedResource(
                    &out_props,
                    D3D12_HEAP_FLAG_NONE,
                    &out_desc,
                    D3D12_RESOURCE_STATE_COMMON,
                    None,
                    &mut in_buf,
                )
                .map_err(|e| format!("CreateCommittedResource(in) failed: {e}"))?;
            let in_buf = in_buf.ok_or_else(|| "in_buf was None".to_owned())?;
            let mut in_ptr = std::ptr::null_mut();
            in_buf
                .Map(0, None, Some(&mut in_ptr))
                .map_err(|e| format!("in_buf.Map failed: {e}"))?;

            let mut out_buf: Option<ID3D12Resource> = None;
            device
                .CreateCommittedResource(
                    &out_props,
                    D3D12_HEAP_FLAG_NONE,
                    &out_desc,
                    D3D12_RESOURCE_STATE_COMMON,
                    None,
                    &mut out_buf,
                )
                .map_err(|e| format!("CreateCommittedResource(out) failed: {e}"))?;
            let out_buf = out_buf.ok_or_else(|| "out_buf was None".to_owned())?;
            let mut out_ptr = std::ptr::null_mut();
            out_buf
                .Map(0, None, Some(&mut out_ptr))
                .map_err(|e| format!("out_buf.Map failed: {e}"))?;

            Ok(Self {
                device,
                queue,
                allocator,
                list,
                fence,
                fence_value: 0,
                event,
                info_queue,
                caps,
                desc_heap,
                desc_step,
                read_root,
                read_pso,
                pt_read_root,
                pt_read_pso,
                pt_write_root,
                pt_write_pso,
                in_buf,
                in_ptr: in_ptr.cast(),
                out_buf,
                out_ptr: out_ptr.cast(),
            })
        }
    }

    /// Creates a new [`InplaceArena`] bound to this context's device.
    pub fn new_arena(&self) -> Result<InplaceArena, String> {
        InplaceArena::new(self.device.clone())
    }

    /// Drains and returns all stored D3D12 Debug Layer messages (`(severity, text)`).
    pub fn drain_debug_messages(&self) -> Vec<(i32, String)> {
        let Some(queue) = &self.info_queue else {
            return Vec::new();
        };
        let mut out = Vec::new();
        // SAFETY: reading stored messages from live ID3D12InfoQueue and clearing it.
        unsafe {
            for i in 0..queue.GetNumStoredMessages() {
                let mut size = 0;
                if queue.GetMessage(i, None, &mut size).is_err() || size == 0 {
                    continue;
                }
                let mut buf = vec![0u64; size.div_ceil(8)];
                let msg = buf.as_mut_ptr().cast::<D3D12_MESSAGE>();
                if queue.GetMessage(i, Some(msg), &mut size).is_ok() {
                    let m = &*msg;
                    let text = std::slice::from_raw_parts(m.pDescription, m.DescriptionByteLength);
                    let text = String::from_utf8_lossy(text)
                        .trim_end_matches('\0')
                        .to_owned();
                    out.push((m.Severity.0, text));
                }
            }
            queue.ClearStoredMessages();
        }
        out
    }

    /// Returns only error/corruption messages from the D3D12 Debug Layer.
    pub fn drain_debug_errors(&self) -> Vec<String> {
        self.drain_debug_messages()
            .into_iter()
            .filter(|(sev, _)| *sev <= D3D12_MESSAGE_SEVERITY_ERROR.0)
            .map(|(_, text)| text)
            .collect()
    }

    /// Signals `self.fence` on `self.queue` and waits for completion, checking device removal.
    pub fn wait_queue(&mut self) -> Result<(), String> {
        self.fence_value += 1;
        let target = self.fence_value;
        // SAFETY: signaling live queue and waiting on event.
        unsafe {
            self.queue
                .Signal(&self.fence, target)
                .map_err(|e| format!("queue.Signal failed: {e}"))?;
            self.fence
                .SetEventOnCompletion(target, self.event)
                .map_err(|e| format!("SetEventOnCompletion failed: {e}"))?;
            WaitForSingleObject(self.event, INFINITE);
            if let Err(e) = self.device.GetDeviceRemovedReason() {
                return Err(format!("device removed: {e}"));
            }
        }
        Ok(())
    }

    /// Writes a raw `ByteAddressBuffer` SRV for `resource` at descriptor slot `slot`.
    pub fn create_raw_srv(&self, slot: u32, resource: &ID3D12Resource, size_bytes: u64) {
        write_raw_pair(
            &self.device,
            self.cpu_slot(slot).ptr,
            self.desc_step,
            0,
            Some(resource),
            size_bytes,
        );
    }

    /// Dispatches the GPU read shader on SRV slot `srv_slot` for up to 1024 byte offsets.
    pub fn read_dwords_srv(&mut self, srv_slot: u32, byte_offsets: &[u32]) -> Result<Vec<u32>, String> {
        assert!(!byte_offsets.is_empty() && byte_offsets.len() <= 1024);
        let count = byte_offsets.len() as u32;
        // SAFETY: writing offsets into mapped `in_buf` and clearing `out_buf`.
        unsafe {
            std::ptr::copy_nonoverlapping(byte_offsets.as_ptr(), self.in_ptr, byte_offsets.len());
            std::ptr::write_bytes(self.out_ptr, 0xCC, byte_offsets.len());
        }

        // SAFETY: recording, closing, executing, and waiting on the isolated command list.
        unsafe {
            self.allocator
                .Reset()
                .map_err(|e| format!("allocator.Reset: {e}"))?;
            self.list
                .Reset(&self.allocator, Some(&self.read_pso))
                .map_err(|e| format!("list.Reset: {e}"))?;
            self.list
                .SetDescriptorHeaps(&[Some(self.desc_heap.clone())]);
            self.list.SetComputeRootSignature(&self.read_root);
            self.list
                .SetComputeRootDescriptorTable(0, self.gpu_slot(srv_slot));
            self.list
                .SetComputeRootShaderResourceView(1, self.in_buf.GetGPUVirtualAddress());
            self.list
                .SetComputeRootUnorderedAccessView(2, self.out_buf.GetGPUVirtualAddress());
            self.list
                .SetComputeRoot32BitConstants(3, 1, (&raw const count).cast(), 0);
            self.list.Dispatch(1, 1, 1);
            self.list.Close().map_err(|e| format!("list.Close: {e}"))?;
            let list_base: ID3D12CommandList = self
                .list
                .cast()
                .map_err(|e| format!("command list cast: {e}"))?;
            self.queue.ExecuteCommandLists(&[Some(list_base)]);
        }
        self.wait_queue()?;
        // SAFETY: GPU execution finished and `out_buf` is write-back mapped.
        Ok(unsafe { std::slice::from_raw_parts(self.out_ptr, byte_offsets.len()).to_vec() })
    }

    /// Reads up to 512 64-bit guest addresses through `arena`'s two-level page table.
    pub fn read_guest_dwords(
        &mut self,
        arena: &InplaceArena,
        guest_addrs: &[u64],
    ) -> Result<Vec<u32>, String> {
        assert!(!guest_addrs.is_empty() && guest_addrs.len() <= 512);
        let count = guest_addrs.len() as u32;
        // SAFETY: writing (lo, hi) u64 addresses into mapped `in_buf` and clearing `out_buf`.
        unsafe {
            for (i, &addr) in guest_addrs.iter().enumerate() {
                self.in_ptr.add(2 * i).write_volatile(addr as u32);
                self.in_ptr
                    .add(2 * i + 1)
                    .write_volatile((addr >> 32) as u32);
            }
            std::ptr::write_bytes(self.out_ptr, 0xCC, guest_addrs.len());
        }

        // SAFETY: recording, closing, executing, and waiting on the isolated command list.
        unsafe {
            self.allocator
                .Reset()
                .map_err(|e| format!("allocator.Reset: {e}"))?;
            self.list
                .Reset(&self.allocator, Some(&self.pt_read_pso))
                .map_err(|e| format!("list.Reset: {e}"))?;
            self.list
                .SetDescriptorHeaps(&[Some(arena.descriptor_heap().clone())]);
            self.list.SetComputeRootSignature(&self.pt_read_root);
            self.list
                .SetComputeRootDescriptorTable(0, arena.descriptor_heap_gpu());
            self.list
                .SetComputeRootShaderResourceView(1, arena.page_table_gpu());
            self.list
                .SetComputeRootShaderResourceView(2, self.in_buf.GetGPUVirtualAddress());
            self.list
                .SetComputeRootUnorderedAccessView(3, self.out_buf.GetGPUVirtualAddress());
            self.list
                .SetComputeRoot32BitConstants(4, 1, (&raw const count).cast(), 0);
            self.list.Dispatch(1, 1, 1);
            self.list.Close().map_err(|e| format!("list.Close: {e}"))?;
            let list_base: ID3D12CommandList = self
                .list
                .cast()
                .map_err(|e| format!("command list cast: {e}"))?;
            self.queue.ExecuteCommandLists(&[Some(list_base)]);
        }
        self.wait_queue()?;
        // SAFETY: GPU finished writing output dwords.
        Ok(unsafe { std::slice::from_raw_parts(self.out_ptr, guest_addrs.len()).to_vec() })
    }

    /// Writes `value` at 64-bit `guest_addr` through `arena`'s two-level page table.
    pub fn write_guest_dword(
        &mut self,
        arena: &InplaceArena,
        guest_addr: u64,
        value: u32,
    ) -> Result<(), String> {
        let constants = [guest_addr as u32, (guest_addr >> 32) as u32, value];
        // SAFETY: recording, closing, executing, and waiting on the isolated command list.
        unsafe {
            self.allocator
                .Reset()
                .map_err(|e| format!("allocator.Reset: {e}"))?;
            self.list
                .Reset(&self.allocator, Some(&self.pt_write_pso))
                .map_err(|e| format!("list.Reset: {e}"))?;
            self.list
                .SetDescriptorHeaps(&[Some(arena.descriptor_heap().clone())]);
            self.list.SetComputeRootSignature(&self.pt_write_root);
            self.list
                .SetComputeRootDescriptorTable(0, arena.descriptor_heap_gpu());
            self.list
                .SetComputeRootShaderResourceView(1, arena.page_table_gpu());
            self.list
                .SetComputeRoot32BitConstants(2, 3, constants.as_ptr().cast(), 0);
            self.list.Dispatch(1, 1, 1);
            self.list.Close().map_err(|e| format!("list.Close: {e}"))?;
            let list_base: ID3D12CommandList = self
                .list
                .cast()
                .map_err(|e| format!("command list cast: {e}"))?;
            self.queue.ExecuteCommandLists(&[Some(list_base)]);
        }
        self.wait_queue()
    }

    fn cpu_slot(&self, slot: u32) -> D3D12_CPU_DESCRIPTOR_HANDLE {
        // SAFETY: `self.desc_heap` is a live descriptor heap.
        let mut h = unsafe { self.desc_heap.GetCPUDescriptorHandleForHeapStart() };
        h.ptr += (slot * self.desc_step) as usize;
        h
    }

    fn gpu_slot(&self, slot: u32) -> D3D12_GPU_DESCRIPTOR_HANDLE {
        // SAFETY: `self.desc_heap` is shader-visible.
        let mut h = unsafe { self.desc_heap.GetGPUDescriptorHandleForHeapStart() };
        h.ptr += u64::from(slot * self.desc_step);
        h
    }
}

const READ_SHADER_SRC: &str = r#"
#define RS "DescriptorTable(SRV(t0, numDescriptors=1)), SRV(t0, space=3), UAV(u0), RootConstants(num32BitConstants=1, b0)"
ByteAddressBuffer src : register(t0);
ByteAddressBuffer offsets : register(t0, space3);
RWByteAddressBuffer dst : register(u0);
cbuffer Params : register(b0) {
    uint count;
};
[RootSignature(RS)]
[numthreads(16, 1, 1)]
void main(uint3 id : SV_DispatchThreadID) {
    if (id.x >= count) return;
    uint o = offsets.Load(id.x * 4);
    dst.Store(id.x * 4, src.Load(o));
}
"#;

const PAGE_TABLE_READ_SHADER_SRC: &str = r#"
#define RS "DescriptorTable(SRV(t0, numDescriptors=unbounded)), SRV(t0, space=2), SRV(t0, space=3), UAV(u0), RootConstants(num32BitConstants=1, b0)"
ByteAddressBuffer views[] : register(t0);
ByteAddressBuffer table : register(t0, space2);
ByteAddressBuffer addrs : register(t0, space3);
RWByteAddressBuffer dst : register(u0);
cbuffer Params : register(b0) {
    uint count;
};
[RootSignature(RS)]
[numthreads(16, 1, 1)]
void main(uint3 id : SV_DispatchThreadID) {
    if (id.x >= count) return;
    uint2 lh = addrs.Load2(id.x * 8);
    uint a = lh.x;
    uint hi = lh.y;
    bool inside = hi < 256;
    uint l1 = inside ? (hi << 4 | a >> 28) : 0;
    uint block = inside ? table.Load(l1 * 4) : 0;
    uint entry = block << 12 | (a >> 16 & 0xFFF);
    uint2 e = table.Load2((4096 + 2 * entry) * 4);
    dst.Store(id.x * 4, views[NonUniformResourceIndex(e.x)].Load(a - e.y));
}
"#;

const PAGE_TABLE_WRITE_SHADER_SRC: &str = r#"
#define RS "DescriptorTable(UAV(u0, numDescriptors=unbounded)), SRV(t0, space=2), RootConstants(num32BitConstants=3, b0)"
RWByteAddressBuffer uavs[] : register(u0);
ByteAddressBuffer table : register(t0, space2);
cbuffer Params : register(b0) {
    uint lo;
    uint hi;
    uint val;
};
[RootSignature(RS)]
[numthreads(1, 1, 1)]
void main() {
    bool inside = hi < 256;
    uint l1 = inside ? (hi << 4 | lo >> 28) : 0;
    uint block = inside ? table.Load(l1 * 4) : 0;
    uint entry = block << 12 | (lo >> 16 & 0xFFF);
    uint2 e = table.Load2((4096 + 2 * entry) * 4);
    uavs[NonUniformResourceIndex(e.x + 1)].Store(lo - e.y, val);
}
"#;

fn compile_compute(
    device: &ID3D12Device3,
    source: &str,
    name: windows::core::PCSTR,
    flags: u32,
) -> Result<(ID3D12RootSignature, ID3D12PipelineState), String> {
    let mut code: Option<ID3DBlob> = None;
    let mut errors: Option<ID3DBlob> = None;
    // SAFETY: static shader strings compiled with FXC cs_5_1.
    let compiled = unsafe {
        D3DCompile(
            source.as_ptr().cast(),
            source.len(),
            name,
            None,
            None,
            s!("main"),
            s!("cs_5_1"),
            flags,
            0,
            &mut code,
            Some(&mut errors),
        )
    };
    if let Err(e) = compiled {
        let msg = errors
            .map(|err| {
                // SAFETY: error blob buffer pointer and size returned by D3DCompile.
                let slice = unsafe {
                    std::slice::from_raw_parts(
                        err.GetBufferPointer().cast::<u8>(),
                        err.GetBufferSize(),
                    )
                };
                String::from_utf8_lossy(slice).into_owned()
            })
            .unwrap_or_default();
        return Err(format!("D3DCompile failed ({e}): {msg}"));
    }
    let code = code.ok_or_else(|| "D3DCompile returned None".to_owned())?;
    // SAFETY: valid compiled DXBC blob containing embedded root signature.
    unsafe {
        let bytes = std::slice::from_raw_parts(
            code.GetBufferPointer().cast::<u8>(),
            code.GetBufferSize(),
        );
        let root: ID3D12RootSignature = device
            .CreateRootSignature(0, bytes)
            .map_err(|e| format!("CreateRootSignature failed: {e}"))?;
        let pso_desc = D3D12_COMPUTE_PIPELINE_STATE_DESC {
            pRootSignature: std::mem::transmute_copy(&root),
            CS: D3D12_SHADER_BYTECODE {
                pShaderBytecode: bytes.as_ptr().cast(),
                BytecodeLength: bytes.len(),
            },
            ..Default::default()
        };
        let pso: ID3D12PipelineState = device
            .CreateComputePipelineState(&pso_desc)
            .map_err(|e| format!("CreateComputePipelineState failed: {e}"))?;
        Ok((root, pso))
    }
}

#[cfg(test)]
fn reserved_buffer_desc(width: u64) -> D3D12_RESOURCE_DESC {
    D3D12_RESOURCE_DESC {
        Dimension: D3D12_RESOURCE_DIMENSION_BUFFER,
        Alignment: 0,
        Width: width.max(TILE_SIZE as u64),
        Height: 1,
        DepthOrArraySize: 1,
        MipLevels: 1,
        Format: DXGI_FORMAT_UNKNOWN,
        SampleDesc: DXGI_SAMPLE_DESC {
            Count: 1,
            Quality: 0,
        },
        Layout: D3D12_TEXTURE_LAYOUT_ROW_MAJOR,
        Flags: D3D12_RESOURCE_FLAG_ALLOW_UNORDERED_ACCESS,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::Mutex;
    use std::sync::atomic::{AtomicUsize, Ordering};
    use std::time::Instant;
    use windows_sys::Win32::Foundation::{
        CloseHandle, GetLastError, INVALID_HANDLE_VALUE, STATUS_GUARD_PAGE_VIOLATION,
    };
    use windows_sys::Win32::System::Diagnostics::Debug::{
        AddVectoredExceptionHandler, EXCEPTION_CONTINUE_EXECUTION, EXCEPTION_CONTINUE_SEARCH,
        EXCEPTION_POINTERS, RemoveVectoredExceptionHandler,
    };
    use windows_sys::Win32::System::Memory::{
        CreateFileMappingW, FILE_MAP_WRITE, MEM_ADDRESS_REQUIREMENTS, MEM_COMMIT,
        MEM_EXTENDED_PARAMETER, MEM_PRESERVE_PLACEHOLDER, MEM_RELEASE, MEM_REPLACE_PLACEHOLDER,
        MEM_RESERVE, MEM_RESERVE_PLACEHOLDER, MEMORY_BASIC_INFORMATION, MEMORY_MAPPED_VIEW_ADDRESS,
        MapViewOfFile, MapViewOfFile3, MemExtendedParameterAddressRequirements, PAGE_GUARD,
        PAGE_NOACCESS, PAGE_READONLY, PAGE_READWRITE, SEC_COMMIT, SEC_RESERVE, UnmapViewOfFile, UnmapViewOfFile2,
        VirtualAlloc, VirtualAlloc2, VirtualFree, VirtualProtect, VirtualQuery,
    };
    use windows_sys::Win32::System::Threading::GetCurrentProcess;

    const MEM_WRITE_WATCH: u32 = 0x20_0000;
    const MEM_COALESCE_PLACEHOLDERS: u32 = 0x0000_0001;

    /// Serializes tests in this module that share the process-singleton D3D12 device/info queue.
    static INPLACE_TEST_LOCK: Mutex<()> = Mutex::new(());

    /// Retries a Win32 VA operation briefly after dropping an `OpenExistingHeapFromAddress`
    /// heap, since WARP/WDDM may defer releasing the kernel VAD pin while other queues are
    /// active on the process-singleton `ID3D12Device`.
    fn retry_after_heap_drop(ctx: &mut InplaceContext, mut op: impl FnMut() -> i32) -> i32 {
        let mut ok = op();
        if ok != 0 {
            return ok;
        }
        for _ in 0..50 {
            let _ = ctx.wait_queue();
            std::thread::sleep(std::time::Duration::from_millis(5));
            ok = op();
            if ok != 0 {
                return ok;
            }
        }
        ok
    }

    struct OwnedSection {
        handle: windows_sys::Win32::Foundation::HANDLE,
        size: usize,
    }

    impl OwnedSection {
        fn create(size: usize, commit: bool) -> Self {
            let flags = PAGE_READWRITE | if commit { SEC_COMMIT } else { SEC_RESERVE };
            // SAFETY: creating an anonymous pagefile-backed section.
            let handle = unsafe {
                CreateFileMappingW(
                    INVALID_HANDLE_VALUE,
                    std::ptr::null(),
                    flags,
                    (size as u64 >> 32) as u32,
                    size as u32,
                    std::ptr::null(),
                )
            };
            assert!(!handle.is_null(), "CreateFileMappingW({size:#x}) failed");
            Self { handle, size }
        }

        fn map_temp_rw(&self) -> TempView {
            // SAFETY: mapping whole section read-write.
            let view = unsafe { MapViewOfFile(self.handle, FILE_MAP_WRITE, 0, 0, self.size) };
            assert!(!view.Value.is_null(), "MapViewOfFile failed");
            TempView {
                view,
                len: self.size,
            }
        }
    }

    impl Drop for OwnedSection {
        fn drop(&mut self) {
            // SAFETY: valid handle owned by `self`.
            unsafe { CloseHandle(self.handle) };
        }
    }

    struct TempView {
        view: MEMORY_MAPPED_VIEW_ADDRESS,
        len: usize,
    }

    impl TempView {
        fn ptr(&self) -> *mut c_void {
            self.view.Value
        }

        unsafe fn write_u32(&self, byte_offset: usize, val: u32) {
            assert!(byte_offset + 4 <= self.len);
            // SAFETY: caller ensures valid offset within mapped view.
            unsafe {
                self.view
                    .Value
                    .cast::<u8>()
                    .add(byte_offset)
                    .cast::<u32>()
                    .write_volatile(val);
            }
        }
    }

    impl Drop for TempView {
        fn drop(&mut self) {
            // SAFETY: valid view returned by MapViewOfFile.
            unsafe { UnmapViewOfFile(self.view) };
        }
    }

    /// Reserves a `size`-byte placeholder inside `[4 GiB, 2^40 - 1]` (matching `xmem`).
    fn reserve_placeholder_below_40bit(size: usize) -> *mut c_void {
        let mut req = MEM_ADDRESS_REQUIREMENTS {
            LowestStartingAddress: (1usize << 32) as *mut c_void,
            HighestEndingAddress: ((1usize << 40) - 1) as *mut c_void,
            Alignment: 0,
        };
        let mut param = MEM_EXTENDED_PARAMETER::default();
        param.Anonymous1._bitfield = MemExtendedParameterAddressRequirements as u64;
        param.Anonymous2.Pointer = (&raw mut req).cast();
        // SAFETY: `param` points to `req` for the duration of the call.
        let p = unsafe {
            VirtualAlloc2(
                GetCurrentProcess(),
                std::ptr::null(),
                size,
                MEM_RESERVE | MEM_RESERVE_PLACEHOLDER,
                PAGE_NOACCESS,
                &mut param,
                1,
            )
        };
        assert!(!p.is_null(), "VirtualAlloc2 placeholder below 2^40 failed");
        assert!((p as usize) + size <= (1usize << 40));
        p
    }

    #[test]
    fn probe_open_existing_heap_from_address_virtual_protect() {
        let _device_lock = INPLACE_TEST_LOCK.lock().unwrap_or_else(|e| e.into_inner());
        let Ok(mut ctx) = InplaceContext::new_from_env() else {
            return;
        };
        let _ = ctx.drain_debug_messages();
        eprintln!("probe(addr_vprotect): adapter={:?}", ctx.caps);

        let size = 4 * TILE_SIZE;
        // SAFETY: reserving and committing 4x64 KiB write-watched buffer.
        let va = unsafe {
            VirtualAlloc(
                std::ptr::null(),
                size,
                MEM_RESERVE | MEM_COMMIT | MEM_WRITE_WATCH,
                PAGE_READWRITE,
            )
        };
        assert!(!va.is_null());

        // SAFETY: writing distinct u32 markers at start and +16 KiB of each 64 KiB page.
        unsafe {
            for p in 0..4 {
                va.cast::<u8>()
                    .add(p * TILE_SIZE)
                    .cast::<u32>()
                    .write_volatile(0x1000_0000 + p as u32);
                va.cast::<u8>()
                    .add(p * TILE_SIZE + (16 << 10))
                    .cast::<u32>()
                    .write_volatile(0x1000_1000 + p as u32);
            }
        }

        // SAFETY: `va` is a valid committed allocation base.
        let heap: ID3D12Heap = unsafe { ctx.device.OpenExistingHeapFromAddress(va) }
            .expect("OpenExistingHeapFromAddress on committed MEM_WRITE_WATCH failed");
        let buf = make_cross_adapter_placed_buffer(&ctx.device, &heap, size as u64).unwrap();
        ctx.create_raw_srv(0, &buf, size as u64);

        let offsets = [
            0u32,
            TILE_SIZE as u32,
            (TILE_SIZE + (16 << 10)) as u32,
            (2 * TILE_SIZE) as u32,
            (3 * TILE_SIZE) as u32,
        ];
        assert_eq!(
            ctx.read_dwords_srv(0, &offsets).unwrap(),
            vec![0x1000_0000, 0x1000_0001, 0x1000_1001, 0x1000_0002, 0x1000_0003]
        );

        static GUARD_START: AtomicUsize = AtomicUsize::new(0);
        static GUARD_END: AtomicUsize = AtomicUsize::new(0);
        static GUARD_HITS: AtomicUsize = AtomicUsize::new(0);
        static VEH_LOCK: Mutex<()> = Mutex::new(());
        unsafe extern "system" fn guard_veh(info: *mut EXCEPTION_POINTERS) -> i32 {
            // SAFETY: reading exception record during VEH dispatch.
            let r = unsafe { &*(*info).ExceptionRecord };
            if r.ExceptionCode == STATUS_GUARD_PAGE_VIOLATION && r.NumberParameters >= 2 {
                let addr = r.ExceptionInformation[1];
                if addr >= GUARD_START.load(Ordering::Acquire)
                    && addr < GUARD_END.load(Ordering::Acquire)
                {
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
                // SAFETY: handle from AddVectoredExceptionHandler.
                unsafe { RemoveVectoredExceptionHandler(self.0) };
            }
        }

        let _lock = VEH_LOCK.lock().unwrap_or_else(|e| e.into_inner());
        let guard_addr = va.wrapping_byte_add(TILE_SIZE);
        GUARD_HITS.store(0, Ordering::Release);
        GUARD_START.store(guard_addr as usize, Ordering::Release);
        GUARD_END.store(guard_addr as usize + (16 << 10), Ordering::Release);
        // SAFETY: scoped VEH removed at end of scope.
        let _veh = VehGuard(unsafe { AddVectoredExceptionHandler(1, Some(guard_veh)) });

        let mut old = 0u32;
        // Test `PAGE_READONLY` (used by `watch.rs`) before arming `PAGE_GUARD` so that
        // on WARP resetting back to `PAGE_READWRITE` cannot disarm the guard probe below.
        // SAFETY: protecting 16 KiB with PAGE_READONLY while heap is live.
        let ro_ok = unsafe { VirtualProtect(guard_addr, 16 << 10, PAGE_READONLY, &mut old) };
        let ro_err = if ro_ok == 0 {
            // SAFETY: querying last Win32 error immediately after VirtualProtect.
            unsafe { GetLastError() }
        } else {
            assert_eq!(
                ctx.read_dwords_srv(0, &offsets).unwrap(),
                vec![0x1000_0000, 0x1000_0001, 0x1000_1001, 0x1000_0002, 0x1000_0003]
            );
            // SAFETY: restoring PAGE_READWRITE after probing PAGE_READONLY.
            unsafe {
                assert_ne!(
                    VirtualProtect(guard_addr, 16 << 10, PAGE_READWRITE, &mut old),
                    0
                );
            }
            0
        };
        eprintln!(
            "probe(addr_vprotect PAGE_READONLY on MEM_WRITE_WATCH while heap live): ok={ro_ok}, err={ro_err}"
        );

        // SAFETY: protecting 16 KiB inside page 1 with PAGE_GUARD while heap is live.
        let guard_vp_ok = unsafe {
            VirtualProtect(guard_addr, 16 << 10, PAGE_READWRITE | PAGE_GUARD, &mut old)
        };
        // SAFETY: reading thread error.
        let guard_vp_err = if guard_vp_ok == 0 {
            // SAFETY: querying last Win32 error immediately after VirtualProtect.
            unsafe { GetLastError() }
        } else {
            0
        };
        eprintln!(
            "probe(addr_vprotect PAGE_GUARD on MEM_WRITE_WATCH while heap live): ok={guard_vp_ok}, err={guard_vp_err}"
        );

        if guard_vp_ok != 0 {
            let guard_read = ctx.read_dwords_srv(0, &offsets);
            // SAFETY: querying PTE state of guarded 16 KiB after GPU read.
            let mut mbi: MEMORY_BASIC_INFORMATION = unsafe { std::mem::zeroed() };
            // SAFETY: valid MBI pointer.
            unsafe { VirtualQuery(guard_addr, &mut mbi, size_of_val(&mbi)) };
            eprintln!(
                "probe(addr_vprotect PAGE_GUARD): gpu_read={guard_read:?}, cpu_veh_hits={}, post_read_protect={:#x}, dbg={:?}",
                GUARD_HITS.load(Ordering::Acquire),
                mbi.Protect,
                ctx.drain_debug_errors()
            );
            assert_eq!(
                guard_read.unwrap(),
                vec![0x1000_0000, 0x1000_0001, 0x1000_1001, 0x1000_0002, 0x1000_0003]
            );
            if ctx.caps.is_software {
                assert_eq!(GUARD_HITS.load(Ordering::Acquire), 1);
                assert_eq!(mbi.Protect, PAGE_READWRITE);
            } else {
                assert_eq!(GUARD_HITS.load(Ordering::Acquire), 0);
                assert_eq!(mbi.Protect, PAGE_READWRITE | PAGE_GUARD);
            }

            // SAFETY: restoring PAGE_READWRITE and mutating CPU bytes without re-import.
            unsafe {
                assert_ne!(
                    VirtualProtect(guard_addr, 16 << 10, PAGE_READWRITE, &mut old),
                    0
                );
                guard_addr.cast::<u32>().write_volatile(0x1000_9991);
            }
            assert_eq!(
                ctx.read_dwords_srv(0, &offsets).unwrap(),
                vec![0x1000_0000, 0x1000_9991, 0x1000_1001, 0x1000_0002, 0x1000_0003]
            );

            // Apply PAGE_NOACCESS to 16 KiB of page 1.
            // SAFETY: setting PAGE_NOACCESS on 16 KiB subrange.
            let noaccess_ok =
                unsafe { VirtualProtect(guard_addr, 16 << 10, PAGE_NOACCESS, &mut old) };
            // SAFETY: reading thread error if VirtualProtect failed.
            let noaccess_err = if noaccess_ok == 0 {
                // SAFETY: querying last Win32 error immediately after VirtualProtect.
                unsafe { GetLastError() }
            } else {
                0
            };
            eprintln!(
                "probe(addr_vprotect PAGE_NOACCESS while heap live): ok={noaccess_ok}, err={noaccess_err}"
            );
            assert_ne!(noaccess_ok, 0);
            let surrounding_offsets = [
                0u32,
                (TILE_SIZE + (16 << 10)) as u32,
                (2 * TILE_SIZE) as u32,
                (3 * TILE_SIZE) as u32,
            ];
            let surr_read = ctx.read_dwords_srv(0, &surrounding_offsets);
            eprintln!(
                "probe(addr_vprotect PAGE_NOACCESS surrounding): read={surr_read:?}, dbg={:?}",
                ctx.drain_debug_errors()
            );
            assert_eq!(
                surr_read.unwrap(),
                vec![0x1000_0000, 0x1000_1001, 0x1000_0002, 0x1000_0003]
            );
            if !ctx.caps.is_software {
                let direct_noaccess = ctx.read_dwords_srv(0, &[TILE_SIZE as u32]);
                eprintln!(
                    "probe(addr_vprotect PAGE_NOACCESS direct on hardware): read={direct_noaccess:?}, dbg={:?}",
                    ctx.drain_debug_errors()
                );
                assert_eq!(direct_noaccess.unwrap(), vec![0x1000_9991]);
            }
            // SAFETY: restoring PAGE_READWRITE and verifying recovery.
            unsafe {
                assert_ne!(
                    VirtualProtect(guard_addr, 16 << 10, PAGE_READWRITE, &mut old),
                    0
                );
                guard_addr.cast::<u32>().write_volatile(0x1000_7771);
            }
            assert_eq!(
                ctx.read_dwords_srv(0, &offsets).unwrap(),
                vec![0x1000_0000, 0x1000_7771, 0x1000_1001, 0x1000_0002, 0x1000_0003]
            );
        } else {
            // Hardware WDDM locks OpenExistingHeapFromAddress VA protections while heap is live.
            // Check PAGE_NOACCESS too, check GPU read still works, and check plain VirtualAlloc (no MEM_WRITE_WATCH).
            // SAFETY: testing PAGE_NOACCESS while OpenExistingHeapFromAddress heap is live.
            let noaccess_ok =
                unsafe { VirtualProtect(guard_addr, 16 << 10, PAGE_NOACCESS, &mut old) };
            // SAFETY: reading thread error.
            let noaccess_err = if noaccess_ok == 0 {
                // SAFETY: querying last Win32 error.
                unsafe { GetLastError() }
            } else {
                0
            };
            eprintln!(
                "probe(addr_vprotect PAGE_NOACCESS on MEM_WRITE_WATCH while heap live): ok={noaccess_ok}, err={noaccess_err}"
            );
            assert_eq!(
                ctx.read_dwords_srv(0, &offsets).unwrap(),
                vec![0x1000_0000, 0x1000_0001, 0x1000_1001, 0x1000_0002, 0x1000_0003]
            );

            // Test plain VirtualAlloc (without MEM_WRITE_WATCH) + OpenExistingHeapFromAddress.
            // SAFETY: reserving and committing 4x64 KiB plain allocation.
            let plain_va = unsafe {
                VirtualAlloc(
                    std::ptr::null(),
                    size,
                    MEM_RESERVE | MEM_COMMIT,
                    PAGE_READWRITE,
                )
            };
            assert!(!plain_va.is_null());
            // SAFETY: initializing plain allocation and importing via OpenExistingHeapFromAddress.
            let plain_heap: ID3D12Heap = unsafe {
                plain_va.cast::<u32>().write_volatile(0x2000_0000);
                ctx.device
                    .OpenExistingHeapFromAddress(plain_va)
                    .expect("OpenExistingHeapFromAddress on plain VirtualAlloc failed")
            };
            let plain_guard = plain_va.wrapping_byte_add(TILE_SIZE);
            // SAFETY: attempting VirtualProtect(PAGE_GUARD) on plain VA while heap is live.
            let plain_vp_ok = unsafe {
                VirtualProtect(plain_guard, 16 << 10, PAGE_READWRITE | PAGE_GUARD, &mut old)
            };
            // SAFETY: reading thread error.
            let plain_vp_err = if plain_vp_ok == 0 {
                // SAFETY: querying last Win32 error.
                unsafe { GetLastError() }
            } else {
                0
            };
            eprintln!(
                "probe(addr_vprotect PAGE_GUARD on plain VirtualAlloc while heap live): ok={plain_vp_ok}, err={plain_vp_err}"
            );
            drop(plain_heap);
            // SAFETY: verifying VirtualProtect succeeds once OpenExistingHeapFromAddress heap is dropped.
            let plain_after_drop_ok = retry_after_heap_drop(&mut ctx, || unsafe {
                VirtualProtect(plain_guard, 16 << 10, PAGE_READWRITE | PAGE_GUARD, &mut old)
            });
            assert_ne!(plain_after_drop_ok, 0);
            // SAFETY: freeing plain allocation.
            assert_ne!(unsafe { VirtualFree(plain_va, 0, MEM_RELEASE) }, 0);
        }

        assert!(ctx.drain_debug_errors().is_empty());

        drop(buf);
        drop(heap);
        // After dropping `OpenExistingHeapFromAddress`, VirtualProtect on `guard_addr` must work.
        GUARD_HITS.store(0, Ordering::Release);
        // SAFETY: verifying VirtualProtect succeeds after releasing OpenExistingHeapFromAddress heap.
        let post_drop_ok = retry_after_heap_drop(&mut ctx, || unsafe {
            VirtualProtect(guard_addr, 16 << 10, PAGE_READWRITE | PAGE_GUARD, &mut old)
        });
        eprintln!(
            "probe(addr_vprotect PAGE_GUARD after drop(heap)): ok={post_drop_ok}, cpu_veh_hits_before_touch={}",
            GUARD_HITS.load(Ordering::Acquire)
        );
        assert_ne!(post_drop_ok, 0);
        // SAFETY: triggering and disarming PAGE_GUARD via CPU write to prove VEH sees it cleanly.
        unsafe {
            guard_addr.cast::<u32>().write_volatile(0x1000_8881);
        }
        assert_eq!(GUARD_HITS.load(Ordering::Acquire), 1);
        // SAFETY: freeing `VirtualAlloc` reservation after D3D12 objects are released.
        assert_ne!(unsafe { VirtualFree(va, 0, MEM_RELEASE) }, 0);
    }

    #[test]
    fn probe_open_existing_heap_from_address_across_placeholder_remap() {
        let _device_lock = INPLACE_TEST_LOCK.lock().unwrap_or_else(|e| e.into_inner());
        let Ok(mut ctx) = InplaceContext::new_from_env() else {
            return;
        };
        let _ = ctx.drain_debug_messages();
        eprintln!("probe(addr_remap): adapter={:?}", ctx.caps);

        let size = 4 * TILE_SIZE;
        let sec_a = OwnedSection::create(size, true);
        let sec_b = OwnedSection::create(size, true);
        {
            let va_view = sec_a.map_temp_rw();
            let vb_view = sec_b.map_temp_rw();
            // SAFETY: initializing distinct patterns per page in both sections.
            unsafe {
                for p in 0..4 {
                    va_view.write_u32(p * TILE_SIZE, 0xAAAA_0000 + p as u32);
                    vb_view.write_u32(p * TILE_SIZE, 0xBBBB_0000 + p as u32);
                }
            }
        }

        // SAFETY: reserving placeholder range.
        let placeholder = unsafe {
            VirtualAlloc2(
                GetCurrentProcess(),
                std::ptr::null(),
                size,
                MEM_RESERVE | MEM_RESERVE_PLACEHOLDER,
                PAGE_NOACCESS,
                std::ptr::null_mut(),
                0,
            )
        };
        assert!(!placeholder.is_null());

        // SAFETY: mapping Section A into the placeholder.
        let view_a = unsafe {
            MapViewOfFile3(
                sec_a.handle,
                GetCurrentProcess(),
                placeholder,
                0,
                size,
                MEM_REPLACE_PLACEHOLDER,
                PAGE_READWRITE,
                std::ptr::null_mut(),
                0,
            )
        };
        assert_eq!(view_a.Value, placeholder);

        // SAFETY: probing OpenExistingHeapFromAddress on a MapViewOfFile3 section view.
        let heap: ID3D12Heap = unsafe { ctx.device.OpenExistingHeapFromAddress(placeholder) }
            .expect("OpenExistingHeapFromAddress on mapped placeholder failed");
        let buf = make_cross_adapter_placed_buffer(&ctx.device, &heap, size as u64).unwrap();
        ctx.create_raw_srv(0, &buf, size as u64);
        let offsets = [
            0u32,
            TILE_SIZE as u32,
            (2 * TILE_SIZE) as u32,
            (3 * TILE_SIZE) as u32,
        ];
        assert_eq!(
            ctx.read_dwords_srv(0, &offsets).unwrap(),
            vec![0xAAAA_0000, 0xAAAA_0001, 0xAAAA_0002, 0xAAAA_0003]
        );

        // Remap upper half [2..4] at the same VA to Section B while the heap & placed resource stay live!
        // SAFETY: unmapping with MEM_PRESERVE_PLACEHOLDER, splitting, and mapping [0..2]=A, [2..4]=B.
        let unmap_ok =
            unsafe { UnmapViewOfFile2(GetCurrentProcess(), view_a, MEM_PRESERVE_PLACEHOLDER) };
        let unmap_err = if unmap_ok == 0 {
            // SAFETY: reading thread error immediately after UnmapViewOfFile2.
            unsafe { GetLastError() }
        } else {
            0
        };
        eprintln!(
            "probe(addr_remap): UnmapViewOfFile2(MEM_PRESERVE_PLACEHOLDER) while OpenExistingHeapFromAddress live -> ok={unmap_ok}, err={unmap_err}"
        );

        let mut heap_opt = Some(heap);
        let mut buf_opt = Some(buf);
        if unmap_ok != 0 {
            // SAFETY: splitting [0..4] at [0..2] and mapping A and B halves.
            unsafe {
                assert_ne!(
                    VirtualFree(
                        placeholder,
                        2 * TILE_SIZE,
                        MEM_RELEASE | MEM_PRESERVE_PLACEHOLDER
                    ),
                    0
                );
                let v0 = MapViewOfFile3(
                    sec_a.handle,
                    GetCurrentProcess(),
                    placeholder,
                    0,
                    2 * TILE_SIZE,
                    MEM_REPLACE_PLACEHOLDER,
                    PAGE_READWRITE,
                    std::ptr::null_mut(),
                    0,
                );
                assert_eq!(v0.Value, placeholder);
                let v1 = MapViewOfFile3(
                    sec_b.handle,
                    GetCurrentProcess(),
                    placeholder.wrapping_byte_add(2 * TILE_SIZE),
                    (2 * TILE_SIZE) as u64,
                    2 * TILE_SIZE,
                    MEM_REPLACE_PLACEHOLDER,
                    PAGE_READWRITE,
                    std::ptr::null_mut(),
                    0,
                );
                assert_eq!(v1.Value, placeholder.wrapping_byte_add(2 * TILE_SIZE));

                assert_eq!(placeholder.cast::<u32>().read_volatile(), 0xAAAA_0000);
                assert_eq!(
                    placeholder
                        .wrapping_byte_add(2 * TILE_SIZE)
                        .cast::<u32>()
                        .read_volatile(),
                    0xBBBB_0002
                );
            }

            let after_remap = ctx.read_dwords_srv(0, &offsets).unwrap();
            eprintln!(
                "probe(addr_remap): GPU read WITHOUT re-import after VA remap to B: result={after_remap:#x?}, dbg={:?}",
                ctx.drain_debug_errors()
            );
            if !ctx.caps.is_software {
                assert_eq!(
                    after_remap,
                    vec![0xAAAA_0000, 0xAAAA_0001, 0xAAAA_0002, 0xAAAA_0003],
                    "hardware GPU silently reads pinned old Section A PFNs after VA remap!"
                );
            } else {
                assert_eq!(
                    after_remap,
                    vec![0xAAAA_0000, 0xAAAA_0001, 0xBBBB_0002, 0xBBBB_0003],
                    "WARP reads live CPU VA directly"
                );
            }

            // Mutate old Section A pages 2..4 through a separate view to verify physical PFN pinning.
            {
                let va_alias = sec_a.map_temp_rw();
                // SAFETY: writing Section A pages 2..4 through separate view.
                unsafe {
                    va_alias.write_u32(2 * TILE_SIZE, 0xCCCC_0002);
                    va_alias.write_u32(3 * TILE_SIZE, 0xCCCC_0003);
                }
            }
            let after_mutate = ctx.read_dwords_srv(0, &offsets).unwrap();
            eprintln!(
                "probe(addr_remap): GPU read after mutating old Section A pages 2..4: result={after_mutate:#x?}, dbg={:?}",
                ctx.drain_debug_errors()
            );
            if !ctx.caps.is_software {
                assert_eq!(
                    after_mutate,
                    vec![0xAAAA_0000, 0xAAAA_0001, 0xCCCC_0002, 0xCCCC_0003]
                );
            } else {
                assert_eq!(
                    after_mutate,
                    vec![0xAAAA_0000, 0xAAAA_0001, 0xBBBB_0002, 0xBBBB_0003]
                );
            }
        } else {
            // Hardware WDDM pins/locks the mapped placeholder view while OpenExistingHeapFromAddress is live:
            // UnmapViewOfFile2(MEM_PRESERVE_PLACEHOLDER) fails with ERROR_INVALID_PARAMETER (87).
            assert_eq!(unmap_err, 87);
            // Also confirm view_a is still intact and GPU still reads A.
            assert_eq!(
                ctx.read_dwords_srv(0, &offsets).unwrap(),
                vec![0xAAAA_0000, 0xAAAA_0001, 0xAAAA_0002, 0xAAAA_0003]
            );
            // Dropping the OpenExistingHeapFromAddress heap + placed buffer unlocks placeholder unmap/remap,
            // proving that an OpenExistingHeapFromAddress workflow would have to tear down & re-import
            // the heap on every VA remap (unlike OpenExistingHeapFromFileMapping + page-table indirection).
            drop(buf_opt.take());
            drop(heap_opt.take());
            // SAFETY: unmapping, splitting, remapping [0..2]=A and [2..4]=B after dropping heap, then re-importing.
            unsafe {
                let unmap_after_drop = retry_after_heap_drop(&mut ctx, || {
                    UnmapViewOfFile2(GetCurrentProcess(), view_a, MEM_PRESERVE_PLACEHOLDER)
                });
                assert_ne!(unmap_after_drop, 0);
                assert_ne!(
                    VirtualFree(
                        placeholder,
                        2 * TILE_SIZE,
                        MEM_RELEASE | MEM_PRESERVE_PLACEHOLDER
                    ),
                    0
                );
                let v0 = MapViewOfFile3(
                    sec_a.handle,
                    GetCurrentProcess(),
                    placeholder,
                    0,
                    2 * TILE_SIZE,
                    MEM_REPLACE_PLACEHOLDER,
                    PAGE_READWRITE,
                    std::ptr::null_mut(),
                    0,
                );
                assert_eq!(v0.Value, placeholder);
                let v1 = MapViewOfFile3(
                    sec_b.handle,
                    GetCurrentProcess(),
                    placeholder.wrapping_byte_add(2 * TILE_SIZE),
                    (2 * TILE_SIZE) as u64,
                    2 * TILE_SIZE,
                    MEM_REPLACE_PLACEHOLDER,
                    PAGE_READWRITE,
                    std::ptr::null_mut(),
                    0,
                );
                assert_eq!(v1.Value, placeholder.wrapping_byte_add(2 * TILE_SIZE));
                let reimported: ID3D12Heap = ctx
                    .device
                    .OpenExistingHeapFromAddress(placeholder)
                    .expect("OpenExistingHeapFromAddress after split remap failed");
                let half_bytes = (2 * TILE_SIZE) as u64;
                let desc0 = reimported.GetDesc();
                eprintln!(
                    "probe(addr_remap): re-imported split placeholder[0] SizeInBytes={:#x} (expected half {:#x})",
                    desc0.SizeInBytes, half_bytes
                );
                assert_eq!(desc0.SizeInBytes, half_bytes);
                if let Ok(dev13) = ctx.device.cast::<ID3D12Device13>() {
                    let span_res: windows::core::Result<ID3D12Heap> =
                        dev13.OpenExistingHeapFromAddress1(placeholder, size);
                    eprintln!(
                        "probe(addr_remap): OpenExistingHeapFromAddress1 across two split views={:?}, dbg={:?}",
                        span_res.as_ref().err().map(|e| format!("{:#x}", e.code().0 as u32)),
                        ctx.drain_debug_errors()
                    );
                }
                let reimported_buf0 =
                    make_cross_adapter_placed_buffer(&ctx.device, &reimported, half_bytes)
                        .unwrap();
                ctx.create_raw_srv(0, &reimported_buf0, half_bytes);
                let r0 = ctx
                    .read_dwords_srv(0, &[0u32, TILE_SIZE as u32])
                    .unwrap();
                let reimported1: ID3D12Heap = ctx
                    .device
                    .OpenExistingHeapFromAddress(placeholder.wrapping_byte_add(2 * TILE_SIZE))
                    .expect("OpenExistingHeapFromAddress on second split placeholder failed");
                let reimported_buf1 =
                    make_cross_adapter_placed_buffer(&ctx.device, &reimported1, half_bytes)
                        .unwrap();
                ctx.create_raw_srv(0, &reimported_buf1, half_bytes);
                let r1 = ctx
                    .read_dwords_srv(0, &[0u32, TILE_SIZE as u32])
                    .unwrap();
                eprintln!(
                    "probe(addr_remap): after dropping heap -> unmap/split/remap -> separate re-imports: v0={r0:#x?}, v1={r1:#x?}"
                );
                assert_eq!(r0, vec![0xAAAA_0000, 0xAAAA_0001]);
                assert_eq!(r1, vec![0xBBBB_0002, 0xBBBB_0003]);
            }
        }

        // Also probe ID3D12Device13::OpenExistingHeapFromAddress1 on a 256 KiB sub-range inside a 4 MiB VirtualAlloc.
        if let Ok(dev13) = ctx.device.cast::<ID3D12Device13>() {
            const BIG: usize = 4 << 20;
            // SAFETY: 4 MiB committed region for sub-range import probe.
            let big = unsafe {
                VirtualAlloc(
                    std::ptr::null(),
                    BIG,
                    MEM_RESERVE | MEM_COMMIT,
                    PAGE_READWRITE,
                )
            };
            assert!(!big.is_null());
            let sub_ptr = big.wrapping_byte_add(1 << 20);
            // SAFETY: writing marker at sub-range start and end.
            unsafe {
                sub_ptr.cast::<u32>().write_volatile(0x0D13_0001);
                sub_ptr
                    .wrapping_byte_add(size - 4)
                    .cast::<u32>()
                    .write_volatile(0x0D13_FFFF);
            }
            // SAFETY: sub_ptr + size lies inside committed 4 MiB VirtualAlloc.
            let sub_heap: ID3D12Heap =
                unsafe { dev13.OpenExistingHeapFromAddress1(sub_ptr, size) }
                    .expect("OpenExistingHeapFromAddress1 sub-range import failed");
            // SAFETY: querying heap descriptor.
            let sub_desc = unsafe { sub_heap.GetDesc() };
            eprintln!(
                "probe(addr_remap): OpenExistingHeapFromAddress1(1MiB+256KiB) OK SizeInBytes={:#x} Flags={:#x}",
                sub_desc.SizeInBytes, sub_desc.Flags.0
            );
            assert_eq!(sub_desc.SizeInBytes, size as u64);
            let sub_buf =
                make_cross_adapter_placed_buffer(&ctx.device, &sub_heap, size as u64).unwrap();
            ctx.create_raw_srv(1, &sub_buf, size as u64);
            assert_eq!(
                ctx.read_dwords_srv(1, &[0, (size - 4) as u32]).unwrap(),
                vec![0x0D13_0001, 0x0D13_FFFF]
            );
            drop(sub_buf);
            drop(sub_heap);
            let big_freed = retry_after_heap_drop(&mut ctx, || {
                // SAFETY: freeing 4 MiB region after dropping sub-range heap.
                unsafe { VirtualFree(big, 0, MEM_RELEASE) }
            });
            assert_ne!(big_freed, 0);
        }

        assert!(ctx.drain_debug_errors().is_empty());
        drop(buf_opt);
        drop(heap_opt);
        let unmap0 = retry_after_heap_drop(&mut ctx, || {
            // SAFETY: unmapping first split view while preserving placeholder.
            unsafe {
                UnmapViewOfFile2(
                    GetCurrentProcess(),
                    MEMORY_MAPPED_VIEW_ADDRESS { Value: placeholder },
                    MEM_PRESERVE_PLACEHOLDER,
                )
            }
        });
        assert_ne!(unmap0, 0);
        let unmap1 = retry_after_heap_drop(&mut ctx, || {
            // SAFETY: unmapping second split view while preserving placeholder.
            unsafe {
                UnmapViewOfFile2(
                    GetCurrentProcess(),
                    MEMORY_MAPPED_VIEW_ADDRESS {
                        Value: placeholder.wrapping_byte_add(2 * TILE_SIZE),
                    },
                    MEM_PRESERVE_PLACEHOLDER,
                )
            }
        });
        assert_ne!(unmap1, 0);
        // SAFETY: coalescing unmapped adjacent placeholders and releasing reservation.
        unsafe {
            assert_ne!(
                VirtualFree(placeholder, size, MEM_RELEASE | MEM_COALESCE_PLACEHOLDERS),
                0
            );
            assert_ne!(VirtualFree(placeholder, 0, MEM_RELEASE), 0);
        }
    }

    #[test]
    fn probe_tiled_resource_and_file_mapping_constraints() {
        let _device_lock = INPLACE_TEST_LOCK.lock().unwrap_or_else(|e| e.into_inner());
        let Ok(mut ctx) = InplaceContext::new_from_env() else {
            return;
        };
        let _ = ctx.drain_debug_messages();
        eprintln!("probe(tiled_constraints): adapter={:?}", ctx.caps);

        // 1. OpenExistingHeapFromFileMapping: SEC_COMMIT succeeds (even at 4 KiB), SEC_RESERVE fails.
        let sec_commit_256k = OwnedSection::create(4 * TILE_SIZE, true);
        let sec_commit_64k = OwnedSection::create(TILE_SIZE, true);
        let sec_commit_4k = OwnedSection::create(4096, true);
        let sec_reserve_uncommitted = OwnedSection::create(4 * TILE_SIZE, false);
        let sec_reserve_full = OwnedSection::create(4 * TILE_SIZE, false);
        {
            let vf = sec_reserve_full.map_temp_rw();
            // SAFETY: commit all 4 tiles of `sec_reserve_full`.
            unsafe {
                assert!(!VirtualAlloc(vf.ptr(), 4 * TILE_SIZE, MEM_COMMIT, PAGE_READWRITE).is_null());
            }
        }

        for (label, sec, expect_ok) in [
            ("SEC_COMMIT 256KiB", &sec_commit_256k, true),
            ("SEC_COMMIT 64KiB", &sec_commit_64k, true),
            ("SEC_COMMIT 4KiB", &sec_commit_4k, true),
            ("SEC_RESERVE uncommitted", &sec_reserve_uncommitted, false),
            ("SEC_RESERVE full-committed", &sec_reserve_full, false),
        ] {
            let h = HANDLE(sec.handle);
            // SAFETY: probing OpenExistingHeapFromFileMapping on valid section handle.
            let res: windows::core::Result<ID3D12Heap> =
                unsafe { ctx.device.OpenExistingHeapFromFileMapping(h) };
            let errs = ctx.drain_debug_errors();
            assert_eq!(res.is_ok(), expect_ok, "{label}: {res:?} errs={errs:?}");
            if let Ok(heap) = res {
                // SAFETY: querying heap descriptor.
                let desc = unsafe { heap.GetDesc() };
                eprintln!(
                    "probe(file_mapping) {label}: OK Size={:#x} Type={} CPUPage={} Pool={} Flags={:#x}",
                    desc.SizeInBytes,
                    desc.Properties.Type.0,
                    desc.Properties.CPUPageProperty.0,
                    desc.Properties.MemoryPoolPreference.0,
                    desc.Flags.0
                );
            } else if let Err(e) = res {
                eprintln!(
                    "probe(file_mapping) {label}: ERR hr={:#x} dbg={errs:?}",
                    e.code().0
                );
            }
        }

        // 2. Verify CreateReservedResource(ALLOW_CROSS_ADAPTER) constraints.
        // (`UpdateTileMappings` refusal on cross-adapter `OpenExistingHeapFromFileMapping`
        // heaps removes the process-singleton `ID3D12Device` and is exercised
        // standalone by the `#[ignore]` test `probe_update_tile_mappings_cross_adapter_removal`.)
        let mut cross_reserved: Option<ID3D12Resource> = None;
        let mut cross_desc = reserved_buffer_desc((4 * TILE_SIZE) as u64);
        cross_desc.Flags |= D3D12_RESOURCE_FLAG_ALLOW_CROSS_ADAPTER;
        // SAFETY: probing CreateReservedResource with ALLOW_CROSS_ADAPTER.
        let cross_res = unsafe {
            ctx.device.CreateReservedResource(
                &cross_desc,
                D3D12_RESOURCE_STATE_COMMON,
                None,
                &mut cross_reserved,
            )
        };
        let cross_errs = ctx.drain_debug_errors();
        eprintln!(
            "probe(tiled_constraints) CreateReservedResource(ALLOW_CROSS_ADAPTER): res={cross_res:?} dbg={cross_errs:?}"
        );
        drop(cross_reserved);

        // 3. On our clean device, test standard DEFAULT heap + CUSTOM/L0 heap with UpdateTileMappings.
        let mut reserved: Option<ID3D12Resource> = None;
        let rdesc = reserved_buffer_desc(TILE_SIZE as u64);
        // SAFETY: creating reserved buffer for non-cross-adapter heap tests.
        unsafe {
            ctx.device
                .CreateReservedResource(&rdesc, D3D12_RESOURCE_STATE_COMMON, None, &mut reserved)
                .unwrap();
        }
        let reserved = reserved.unwrap();

        let default_heap_desc = D3D12_HEAP_DESC {
            SizeInBytes: TILE_SIZE as u64,
            Properties: D3D12_HEAP_PROPERTIES {
                Type: D3D12_HEAP_TYPE_DEFAULT,
                ..Default::default()
            },
            Alignment: 0,
            Flags: D3D12_HEAP_FLAG_ALLOW_ONLY_BUFFERS,
        };
        let mut default_heap: Option<ID3D12Heap> = None;
        // SAFETY: creating standard DEFAULT heap.
        unsafe { ctx.device.CreateHeap(&default_heap_desc, &mut default_heap) }.unwrap();
        let default_heap = default_heap.unwrap();
        let coord = D3D12_TILED_RESOURCE_COORDINATE::default();
        let region = D3D12_TILE_REGION_SIZE {
            NumTiles: 1,
            UseBox: false.into(),
            Width: 1,
            Height: 1,
            Depth: 1,
        };
        let flag = D3D12_TILE_RANGE_FLAG_NONE;
        let start = 0u32;
        let count = 1u32;
        // SAFETY: binding standard DEFAULT heap tile 0 to reserved buffer tile 0.
        unsafe {
            ctx.queue.UpdateTileMappings(
                &reserved,
                1,
                Some(&coord),
                Some(&region),
                &default_heap,
                1,
                Some(&flag),
                Some(&start),
                Some(&count),
                D3D12_TILE_MAPPING_FLAGS(0),
            );
        }
        ctx.wait_queue().unwrap();
        ctx.create_raw_srv(0, &reserved, TILE_SIZE as u64);
        let _ = ctx.read_dwords_srv(0, &[0]).unwrap();
        assert!(ctx.drain_debug_errors().is_empty());

        // Probe whether CreateHeap(CUSTOM, WRITE_BACK, L0) + UpdateTileMappings is allowed.
        let custom_heap_desc = D3D12_HEAP_DESC {
            SizeInBytes: TILE_SIZE as u64,
            Properties: D3D12_HEAP_PROPERTIES {
                Type: D3D12_HEAP_TYPE_CUSTOM,
                CPUPageProperty: D3D12_CPU_PAGE_PROPERTY_WRITE_BACK,
                MemoryPoolPreference: D3D12_MEMORY_POOL_L0,
                ..Default::default()
            },
            Alignment: 0,
            Flags: D3D12_HEAP_FLAG_ALLOW_ONLY_BUFFERS,
        };
        let mut custom_heap: Option<ID3D12Heap> = None;
        // SAFETY: creating CUSTOM/WRITE_BACK/L0 heap.
        let custom_made = unsafe { ctx.device.CreateHeap(&custom_heap_desc, &mut custom_heap) };
        eprintln!(
            "probe(tiled_constraints) CreateHeap(CUSTOM/WRITE_BACK/L0): res={custom_made:?}, dbg={:?}",
            ctx.drain_debug_errors()
        );
        if let Ok(()) = custom_made
            && let Some(custom_heap) = custom_heap
        {
            // SAFETY: binding CUSTOM/WRITE_BACK/L0 heap tile 0 to reserved buffer tile 0.
            unsafe {
                ctx.queue.UpdateTileMappings(
                    &reserved,
                    1,
                    Some(&coord),
                    Some(&region),
                    &custom_heap,
                    1,
                    Some(&flag),
                    Some(&start),
                    Some(&count),
                    D3D12_TILE_MAPPING_FLAGS(0),
                );
            }
            let w = ctx.wait_queue();
            eprintln!(
                "probe(tiled_constraints) UpdateTileMappings(CUSTOM/WRITE_BACK/L0): wait={w:?}, dbg={:?}",
                ctx.drain_debug_errors()
            );
        }
    }

    /// Standalone probe verifying that `UpdateTileMappings` rejects `OpenExistingHeapFromFileMapping`
    /// heaps (removes the process-singleton D3D12 device with `DXGI_ERROR_INVALID_CALL`).
    #[test]
    #[ignore = "removes process-singleton D3D12 device; run standalone with --ignored --exact"]
    fn probe_update_tile_mappings_cross_adapter_removal() {
        let _device_lock = INPLACE_TEST_LOCK.lock().unwrap_or_else(|e| e.into_inner());
        let Ok(mut ctx) = InplaceContext::new_from_env() else {
            return;
        };
        let _ = ctx.drain_debug_messages();
        let sec = OwnedSection::create(4 * TILE_SIZE, true);
        let mut reserved: Option<ID3D12Resource> = None;
        let rdesc = reserved_buffer_desc((4 * TILE_SIZE) as u64);
        // SAFETY: creating reserved buffer.
        unsafe {
            ctx.device
                .CreateReservedResource(&rdesc, D3D12_RESOURCE_STATE_COMMON, None, &mut reserved)
                .unwrap();
        }
        let reserved = reserved.unwrap();
        // SAFETY: importing SEC_COMMIT section.
        let imported_heap: ID3D12Heap = unsafe {
            ctx.device
                .OpenExistingHeapFromFileMapping(HANDLE(sec.handle))
                .unwrap()
        };
        let coord = D3D12_TILED_RESOURCE_COORDINATE::default();
        let region = D3D12_TILE_REGION_SIZE {
            NumTiles: 4,
            UseBox: false.into(),
            Width: 4,
            Height: 1,
            Depth: 1,
        };
        let flag = D3D12_TILE_RANGE_FLAG_NONE;
        let start = 0u32;
        let count = 4u32;
        // SAFETY: deliberately testing UpdateTileMappings against cross-adapter imported heap.
        unsafe {
            ctx.queue.UpdateTileMappings(
                &reserved,
                1,
                Some(&coord),
                Some(&region),
                &imported_heap,
                1,
                Some(&flag),
                Some(&start),
                Some(&count),
                D3D12_TILE_MAPPING_FLAGS(0),
            );
        }
        let wait_res = ctx.wait_queue();
        let dbg = ctx.drain_debug_errors();
        eprintln!(
            "probe(cross_adapter_removal): wait={wait_res:?} dbg={dbg:?}"
        );
        let err = wait_res.expect_err("UpdateTileMappings must refuse cross-adapter imported heap");
        assert!(err.contains("887A0001"), "expected DXGI_ERROR_INVALID_CALL, got {err}");
        if ctx.caps.debug_layer_enabled {
            assert!(
                dbg.iter()
                    .any(|m| m.contains("cross-adapter shared heaps")),
                "expected cross-adapter debug message, got {dbg:?}"
            );
        }
    }

    #[test]
    fn inplace_page_table_remap_alias_uav_and_unmap() {
        let _device_lock = INPLACE_TEST_LOCK.lock().unwrap_or_else(|e| e.into_inner());
        let Ok(mut ctx) = InplaceContext::new_from_env() else {
            return;
        };
        let _ = ctx.drain_debug_messages();
        let mut arena = ctx.new_arena().unwrap();

        let sec_4k = OwnedSection::create(4096, true);
        let sec_a = OwnedSection::create(4 * TILE_SIZE, true);
        let sec_b = OwnedSection::create(4 * TILE_SIZE, true);
        let sec_reserve = OwnedSection::create(4 * TILE_SIZE, false);

        // Reject sub-64K, SEC_RESERVE, and unaligned/out-of-range guest VAs cleanly.
        assert!(arena.import_section(901, sec_4k.handle as isize, 4096).is_err());
        assert!(
            arena
                .import_section(902, sec_reserve.handle as isize, 4 * TILE_SIZE)
                .is_err()
        );
        // Consume the expected D3D12 Debug Layer message from the intentional SEC_RESERVE rejection.
        let _ = ctx.drain_debug_errors();
        assert!(
            arena
                .import_section(903, sec_a.handle as isize, MAX_SECTION_BYTES + TILE_SIZE)
                .is_err()
        );
        assert!(arena.ensure_region(0x40_0000_1000, TILE_SIZE).is_err());
        assert!(arena.ensure_region(1usize << 40, TILE_SIZE).is_err());
        assert_eq!(arena.stats(), ArenaStats::default());

        let view_a = sec_a.map_temp_rw();
        let view_b = sec_b.map_temp_rw();
        // SAFETY: initializing distinct per-page patterns.
        unsafe {
            for p in 0..4 {
                view_a.write_u32(p * TILE_SIZE, 0xA000_0000 + p as u32);
                view_b.write_u32(p * TILE_SIZE, 0xB000_0000 + p as u32);
            }
        }

        arena
            .import_section(1, sec_a.handle as isize, 4 * TILE_SIZE)
            .unwrap();
        arena
            .import_section(2, sec_b.handle as isize, 4 * TILE_SIZE)
            .unwrap();
        // Re-importing section 1 is cached.
        arena
            .import_section(1, sec_a.handle as isize, 4 * TILE_SIZE)
            .unwrap();
        assert_eq!(arena.stats().imports_created, 2);
        assert_eq!(arena.stats().resources_created, 2);

        let guest_va = 0x40_0000_0000usize;
        let guest_va2 = 0x40_0010_0000usize;
        arena.map_pages(guest_va, 4, 1, 0).unwrap();

        let probe_addrs = [
            guest_va as u64,
            (guest_va + TILE_SIZE) as u64,
            (guest_va + 2 * TILE_SIZE) as u64,
            (guest_va + 3 * TILE_SIZE) as u64,
        ];
        assert_eq!(
            ctx.read_guest_dwords(&arena, &probe_addrs).unwrap(),
            vec![0xA000_0000, 0xA000_0001, 0xA000_0002, 0xA000_0003]
        );

        // CPU write -> GPU sees immediately without re-import or page-table update.
        // SAFETY: writing tile 1 of Section A.
        unsafe { view_a.write_u32(TILE_SIZE, 0xA000_1111) };
        assert_eq!(
            ctx.read_guest_dwords(&arena, &probe_addrs).unwrap(),
            vec![0xA000_0000, 0xA000_1111, 0xA000_0002, 0xA000_0003]
        );

        // GPU UAV write -> CPU sees immediately in Section A view!
        ctx.write_guest_dword(&arena, (guest_va + TILE_SIZE + 16) as u64, 0x55AA_CC33)
            .unwrap();
        // SAFETY: reading back GPU-written dword from Section A CPU view.
        let read_back = unsafe {
            view_a
                .ptr()
                .cast::<u8>()
                .add(TILE_SIZE + 16)
                .cast::<u32>()
                .read_volatile()
        };
        assert_eq!(read_back, 0x55AA_CC33);

        // Half-range remap [2..4] -> Section B[2..4] (zero imports, zero resources!).
        arena.map_pages(guest_va + 2 * TILE_SIZE, 2, 2, 2).unwrap();
        assert_eq!(arena.stats().imports_created, 2);
        assert_eq!(arena.stats().resources_created, 2);
        assert_eq!(
            ctx.read_guest_dwords(&arena, &probe_addrs).unwrap(),
            vec![0xA000_0000, 0xA000_1111, 0xB000_0002, 0xB000_0003]
        );

        // Aliasing: map Section A page 0 into guest_va+3*PAGE AND repeatedly into guest_va2[0..2].
        arena.map_pages(guest_va + 3 * TILE_SIZE, 1, 1, 0).unwrap();
        arena.map_repeated_page(guest_va2, 2, 1, 0).unwrap();
        // SAFETY: mutating Section A page 0 once -> visible at all 3 aliased guest pages.
        unsafe { view_a.write_u32(0, 0xCAFE_BEEF) };
        assert_eq!(
            ctx.read_guest_dwords(&arena, &probe_addrs).unwrap(),
            vec![0xCAFE_BEEF, 0xA000_1111, 0xB000_0002, 0xCAFE_BEEF]
        );
        assert_eq!(
            ctx.read_guest_dwords(&arena, &[guest_va2 as u64, (guest_va2 + TILE_SIZE) as u64])
                .unwrap(),
            vec![0xCAFE_BEEF, 0xCAFE_BEEF]
        );

        // Unmap page 2 -> reads 0 cleanly while neighbours stay intact, then remap back.
        arena.unmap_pages(guest_va + 2 * TILE_SIZE, 1).unwrap();
        assert_eq!(
            ctx.read_guest_dwords(&arena, &probe_addrs).unwrap(),
            vec![0xCAFE_BEEF, 0xA000_1111, 0, 0xCAFE_BEEF]
        );
        arena.map_pages(guest_va + 2 * TILE_SIZE, 1, 1, 2).unwrap();
        assert_eq!(
            ctx.read_guest_dwords(&arena, &probe_addrs).unwrap(),
            vec![0xCAFE_BEEF, 0xA000_1111, 0xA000_0002, 0xCAFE_BEEF]
        );

        assert_eq!(arena.stats().imports_created, 2);
        assert_eq!(arena.stats().resources_created, 2);
        assert_eq!(arena.stats().descriptors_created, 4);
        let errs = ctx.drain_debug_errors();
        assert!(errs.is_empty(), "debug errors: {errs:#?}");
    }

    #[test]
    fn issue_1905_64mib_inplace_survival_scenario() {
        let _device_lock = INPLACE_TEST_LOCK.lock().unwrap_or_else(|e| e.into_inner());
        let Ok(mut ctx) = InplaceContext::new_from_env() else {
            return;
        };
        let _ = ctx.drain_debug_messages();
        const SIZE: usize = 64 << 20; // 64 MiB = 1024 pages
        const SLICE_2M: usize = 2 << 20; // 32 pages
        let sec_a = OwnedSection::create(SIZE, true);
        let sec_b = OwnedSection::create(SIZE, true);

        let guest_va = reserve_placeholder_below_40bit(SIZE) as usize;
        // SAFETY: mapping Section A into the 64 MiB guest placeholder.
        unsafe {
            let v = MapViewOfFile3(
                sec_a.handle,
                GetCurrentProcess(),
                guest_va as *const c_void,
                0,
                SIZE,
                MEM_REPLACE_PLACEHOLDER,
                PAGE_READWRITE,
                std::ptr::null_mut(),
                0,
            );
            assert_eq!(v.Value as usize, guest_va);
        }

        let probe_pages = [0usize, 511, 512, 543, 544, 575, 576, 1023];
        // SAFETY: initializing probed pages in Section A (via `guest_va`) and Section B.
        unsafe {
            for &p in &probe_pages {
                (guest_va as *mut u8)
                    .add(p * TILE_SIZE)
                    .cast::<u32>()
                    .write_volatile(0x1905_A000 + p as u32);
            }
            let vb = sec_b.map_temp_rw();
            for &p in &probe_pages {
                vb.write_u32(p * TILE_SIZE, 0x1905_B000 + p as u32);
            }
        }

        let mut arena = ctx.new_arena().unwrap();
        arena
            .import_section(1, sec_a.handle as isize, SIZE)
            .unwrap();
        arena
            .import_section(2, sec_b.handle as isize, SIZE)
            .unwrap();
        arena.map_pages(guest_va, 1024, 1, 0).unwrap();
        let imports_before = arena.stats().imports_created;
        let resources_before = arena.stats().resources_created;
        assert_eq!((imports_before, resources_before), (2, 2));

        let addrs: Vec<u64> = probe_pages
            .iter()
            .map(|&p| (guest_va + p * TILE_SIZE) as u64)
            .collect();
        assert_eq!(
            ctx.read_guest_dwords(&arena, &addrs).unwrap(),
            probe_pages
                .iter()
                .map(|&p| 0x1905_A000 + p as u32)
                .collect::<Vec<_>>()
        );

        // 1. VirtualProtect a 16 KiB guard in the middle (page 512) and back.
        let mid_ptr = (guest_va + 512 * TILE_SIZE) as *mut c_void;
        let mut old = 0u32;
        // SAFETY: testing PAGE_GUARD / PAGE_NOACCESS + restore on CPU view while GPU reads in place.
        unsafe {
            assert_ne!(
                VirtualProtect(mid_ptr, 16 << 10, PAGE_READWRITE | PAGE_GUARD, &mut old),
                0
            );
            assert_eq!(
                ctx.read_guest_dwords(&arena, &addrs).unwrap(),
                probe_pages
                    .iter()
                    .map(|&p| 0x1905_A000 + p as u32)
                    .collect::<Vec<_>>()
            );
            assert_ne!(
                VirtualProtect(mid_ptr, 16 << 10, PAGE_NOACCESS, &mut old),
                0
            );
            let surr: Vec<u64> = probe_pages
                .iter()
                .filter(|&&p| p != 512)
                .map(|&p| (guest_va + p * TILE_SIZE) as u64)
                .collect();
            assert_eq!(
                ctx.read_guest_dwords(&arena, &surr).unwrap(),
                probe_pages
                    .iter()
                    .filter(|&&p| p != 512)
                    .map(|&p| 0x1905_A000 + p as u32)
                    .collect::<Vec<_>>()
            );
            assert_ne!(
                VirtualProtect(mid_ptr, 16 << 10, PAGE_READWRITE, &mut old),
                0
            );
        }
        assert_eq!(arena.stats().imports_created, imports_before);
        assert_eq!(arena.stats().resources_created, resources_before);

        // 2. Remap middle 2 MiB [512..544) on CPU placeholder + GPU page table, then neighbour [544..576).
        // SAFETY: unmap view, split placeholder, map [0..512)=A, [512..544)=B, [544..1024)=A.
        unsafe {
            assert_ne!(
                UnmapViewOfFile2(
                    GetCurrentProcess(),
                    MEMORY_MAPPED_VIEW_ADDRESS {
                        Value: guest_va as *mut c_void,
                    },
                    MEM_PRESERVE_PLACEHOLDER,
                ),
                0
            );
            assert_ne!(
                VirtualFree(
                    (guest_va + 512 * TILE_SIZE) as *mut c_void,
                    SLICE_2M,
                    MEM_RELEASE | MEM_PRESERVE_PLACEHOLDER,
                ),
                0
            );
            assert_eq!(
                MapViewOfFile3(
                    sec_a.handle,
                    GetCurrentProcess(),
                    guest_va as *const c_void,
                    0,
                    512 * TILE_SIZE,
                    MEM_REPLACE_PLACEHOLDER,
                    PAGE_READWRITE,
                    std::ptr::null_mut(),
                    0,
                )
                .Value as usize,
                guest_va
            );
            assert_eq!(
                MapViewOfFile3(
                    sec_b.handle,
                    GetCurrentProcess(),
                    (guest_va + 512 * TILE_SIZE) as *const c_void,
                    (512 * TILE_SIZE) as u64,
                    SLICE_2M,
                    MEM_REPLACE_PLACEHOLDER,
                    PAGE_READWRITE,
                    std::ptr::null_mut(),
                    0,
                )
                .Value as usize,
                guest_va + 512 * TILE_SIZE
            );
            assert_eq!(
                MapViewOfFile3(
                    sec_a.handle,
                    GetCurrentProcess(),
                    (guest_va + 544 * TILE_SIZE) as *const c_void,
                    (544 * TILE_SIZE) as u64,
                    SIZE - 544 * TILE_SIZE,
                    MEM_REPLACE_PLACEHOLDER,
                    PAGE_READWRITE,
                    std::ptr::null_mut(),
                    0,
                )
                .Value as usize,
                guest_va + 544 * TILE_SIZE
            );
        }
        arena.map_pages(guest_va + 512 * TILE_SIZE, 32, 2, 512).unwrap();
        arena.map_pages(guest_va + 544 * TILE_SIZE, 32, 2, 544).unwrap();

        assert_eq!(arena.stats().imports_created, imports_before);
        assert_eq!(arena.stats().resources_created, resources_before);
        let expected_mid: Vec<u32> = probe_pages
            .iter()
            .map(|&p| {
                if (512..576).contains(&p) {
                    0x1905_B000 + p as u32
                } else {
                    0x1905_A000 + p as u32
                }
            })
            .collect();
        assert_eq!(ctx.read_guest_dwords(&arena, &addrs).unwrap(), expected_mid);

        // 3. Remap [512..576) back to Section A without re-importing or rebuilding any resource.
        arena.map_pages(guest_va + 512 * TILE_SIZE, 64, 1, 512).unwrap();
        assert_eq!(arena.stats().imports_created, imports_before);
        assert_eq!(arena.stats().resources_created, resources_before);
        assert_eq!(
            ctx.read_guest_dwords(&arena, &addrs).unwrap(),
            probe_pages
                .iter()
                .map(|&p| 0x1905_A000 + p as u32)
                .collect::<Vec<_>>()
        );
        assert!(ctx.drain_debug_errors().is_empty());

        // SAFETY: unmap all 3 views, coalesce placeholders, and release reservation.
        unsafe {
            for off in [0usize, 512 * TILE_SIZE, 544 * TILE_SIZE] {
                UnmapViewOfFile2(
                    GetCurrentProcess(),
                    MEMORY_MAPPED_VIEW_ADDRESS {
                        Value: (guest_va + off) as *mut c_void,
                    },
                    MEM_PRESERVE_PLACEHOLDER,
                );
            }
            assert_ne!(
                VirtualFree(
                    guest_va as *mut c_void,
                    SIZE,
                    MEM_RELEASE | MEM_COALESCE_PLACEHOLDERS,
                ),
                0
            );
            assert_ne!(VirtualFree(guest_va as *mut c_void, 0, MEM_RELEASE), 0);
        }
    }

    fn summarize_us(label: &str, samples_us: &mut [f64], warmup: usize) {
        samples_us.sort_by(|a, b| a.total_cmp(b));
        let n = samples_us.len();
        let min = samples_us[0];
        let median = if n % 2 == 1 {
            samples_us[n / 2]
        } else {
            0.5 * (samples_us[n / 2 - 1] + samples_us[n / 2])
        };
        let p95_idx = ((n as f64 * 0.95).ceil() as usize)
            .saturating_sub(1)
            .min(n - 1);
        let p95 = samples_us[p95_idx];
        let mean = samples_us.iter().sum::<f64>() / n as f64;
        println!(
            "{label:<60} | w={warmup:>2} N={n:>2} | min={min:>9.1} us | p50={median:>9.1} us | p95={p95:>9.1} us | mean={mean:>9.1} us"
        );
    }

    #[test]
    #[ignore = "benchmark"]
    fn bench_inplace_remap_vs_reimport() {
        let _device_lock = INPLACE_TEST_LOCK.lock().unwrap_or_else(|e| e.into_inner());
        let Ok(mut ctx) = InplaceContext::new_from_env() else {
            return;
        };
        let _ = ctx.drain_debug_messages();
        println!(
            "=== Benchmark: {} (software={}, UMA={}, coherent={}) ===",
            ctx.caps.description,
            ctx.caps.is_software,
            ctx.caps.uma,
            ctx.caps.cache_coherent_uma
        );

        const WARMUP: usize = 10;
        let sizes: [(usize, &str, usize); 4] = [
            (TILE_SIZE, "64 KiB (1 page)", 50),
            (2 << 20, "2 MiB (32 pages)", 50),
            (64 << 20, "64 MiB (1024 pages)", 20),
            (174 << 20, "174 MiB (2784 pages)", 15),
        ];

        for (size, label, iters) in sizes {
            let pages = size / TILE_SIZE;
            let sec_a = OwnedSection::create(size, true);
            let sec_b = OwnedSection::create(size, true);
            {
                let va = sec_a.map_temp_rw();
                let vb = sec_b.map_temp_rw();
                // SAFETY: touching first and last dword of both sections.
                unsafe {
                    va.write_u32(0, 0x1111_0001);
                    vb.write_u32(0, 0x2222_0002);
                    va.write_u32(size - 4, 0x1111_FFFF);
                    vb.write_u32(size - 4, 0x2222_FFFF);
                }
            }

            // 1. One-time OpenExistingHeapFromFileMapping + CreatePlacedResource import cost.
            let mut import_samples = Vec::with_capacity(iters);
            for i in 0..(WARMUP + iters) {
                let t0 = Instant::now();
                let handle = HANDLE(sec_a.handle);
                // SAFETY: valid live SEC_COMMIT section handle.
                let heap: ID3D12Heap =
                    unsafe { ctx.device.OpenExistingHeapFromFileMapping(handle) }.unwrap();
                let buf =
                    make_cross_adapter_placed_buffer(&ctx.device, &heap, size as u64).unwrap();
                let elapsed = t0.elapsed().as_secs_f64() * 1e6;
                drop(buf);
                drop(heap);
                if i >= WARMUP {
                    import_samples.push(elapsed);
                }
            }
            summarize_us(
                &format!("{label}: OpenExistingHeapFromFileMapping+Placed"),
                &mut import_samples,
                WARMUP,
            );

            // 2. Zero-reimport page-table remap (CPU table update only, AND end-to-end with GPU read).
            let mut arena = ctx.new_arena().unwrap();
            arena
                .import_section(1, sec_a.handle as isize, size)
                .unwrap();
            arena
                .import_section(2, sec_b.handle as isize, size)
                .unwrap();
            let guest_va = 0x50_0000_0000usize;
            arena.ensure_region(guest_va, size).unwrap();

            let mut pt_cpu_samples = Vec::with_capacity(iters);
            for i in 0..(WARMUP + iters) {
                let sec_id = if i % 2 == 0 { 1 } else { 2 };
                let t0 = Instant::now();
                arena.map_pages(guest_va, pages, sec_id, 0).unwrap();
                let elapsed = t0.elapsed().as_secs_f64() * 1e6;
                if i >= WARMUP {
                    pt_cpu_samples.push(elapsed);
                }
            }
            summarize_us(
                &format!("{label}: Zero-reimport page-table update (CPU)"),
                &mut pt_cpu_samples,
                WARMUP,
            );

            let mut pt_e2e_samples = Vec::with_capacity(iters);
            for i in 0..(WARMUP + iters) {
                let sec_id = if i % 2 == 0 { 1 } else { 2 };
                let expected = if sec_id == 1 {
                    0x1111_0001
                } else {
                    0x2222_0002
                };
                let t0 = Instant::now();
                arena.map_pages(guest_va, pages, sec_id, 0).unwrap();
                let got = ctx.read_guest_dwords(&arena, &[guest_va as u64]).unwrap();
                let elapsed = t0.elapsed().as_secs_f64() * 1e6;
                assert_eq!(got[0], expected);
                if i >= WARMUP {
                    pt_e2e_samples.push(elapsed);
                }
            }
            summarize_us(
                &format!("{label}: Zero-reimport page-table + GPU read"),
                &mut pt_e2e_samples,
                WARMUP,
            );

            // 3. Reference UpdateTileMappings on a standard DEFAULT heap + fence wait.
            let default_heap_desc = D3D12_HEAP_DESC {
                SizeInBytes: size as u64,
                Properties: D3D12_HEAP_PROPERTIES {
                    Type: D3D12_HEAP_TYPE_DEFAULT,
                    ..Default::default()
                },
                Alignment: 0,
                Flags: D3D12_HEAP_FLAG_ALLOW_ONLY_BUFFERS,
            };
            let mut def_heap: Option<ID3D12Heap> = None;
            let mut def_res: Option<ID3D12Resource> = None;
            // SAFETY: creating standard DEFAULT heap + reserved buffer for baseline UpdateTileMappings timing.
            unsafe {
                ctx.device
                    .CreateHeap(&default_heap_desc, &mut def_heap)
                    .unwrap();
                ctx.device
                    .CreateReservedResource(
                        &reserved_buffer_desc(size as u64),
                        D3D12_RESOURCE_STATE_COMMON,
                        None,
                        &mut def_res,
                    )
                    .unwrap();
            }
            let def_heap = def_heap.unwrap();
            let def_res = def_res.unwrap();
            let tiles = pages as u32;
            let coord = D3D12_TILED_RESOURCE_COORDINATE::default();
            let region = D3D12_TILE_REGION_SIZE {
                NumTiles: tiles,
                UseBox: false.into(),
                Width: tiles,
                Height: 1,
                Depth: 1,
            };
            let flag = D3D12_TILE_RANGE_FLAG_NONE;
            let start = 0u32;
            let mut utm_samples = Vec::with_capacity(iters);
            for i in 0..(WARMUP + iters) {
                let t0 = Instant::now();
                // SAFETY: valid DEFAULT heap and matching reserved resource.
                unsafe {
                    ctx.queue.UpdateTileMappings(
                        &def_res,
                        1,
                        Some(&coord),
                        Some(&region),
                        &def_heap,
                        1,
                        Some(&flag),
                        Some(&start),
                        Some(&tiles),
                        D3D12_TILE_MAPPING_FLAGS(0),
                    );
                }
                ctx.wait_queue().unwrap();
                let elapsed = t0.elapsed().as_secs_f64() * 1e6;
                if i >= WARMUP {
                    utm_samples.push(elapsed);
                }
            }
            summarize_us(
                &format!("{label}: UpdateTileMappings(DEFAULT) + fence"),
                &mut utm_samples,
                WARMUP,
            );
            drop(def_res);
            drop(def_heap);

            // 4. Full re-import via OpenExistingHeapFromAddress + CreatePlacedResource(ALLOW_CROSS_ADAPTER).
            // SAFETY: committed allocation with every 4 KiB page faulted in, simulating live title memory.
            let mem = unsafe {
                VirtualAlloc(
                    std::ptr::null(),
                    size,
                    MEM_RESERVE | MEM_COMMIT,
                    PAGE_READWRITE,
                )
            };
            assert!(!mem.is_null());
            // SAFETY: touching every 4 KiB page inside `mem`.
            unsafe {
                for off in (0..size).step_by(4096) {
                    mem.cast::<u8>().add(off).write_volatile(0);
                }
                mem.cast::<u32>().write_volatile(0x3333_0003);
            }

            let mut reimport_api_samples = Vec::with_capacity(iters);
            for i in 0..(WARMUP + iters) {
                let t0 = Instant::now();
                // SAFETY: live committed range.
                let heap: ID3D12Heap =
                    unsafe { ctx.device.OpenExistingHeapFromAddress(mem) }.unwrap();
                let buf =
                    make_cross_adapter_placed_buffer(&ctx.device, &heap, size as u64).unwrap();
                ctx.create_raw_srv(1, &buf, size as u64);
                let elapsed = t0.elapsed().as_secs_f64() * 1e6;
                drop(buf);
                drop(heap);
                if i >= WARMUP {
                    reimport_api_samples.push(elapsed);
                }
            }
            summarize_us(
                &format!("{label}: Re-import FromAddress (no GPU read)"),
                &mut reimport_api_samples,
                WARMUP,
            );

            let mut reimport_e2e_samples = Vec::with_capacity(iters);
            for i in 0..(WARMUP + iters) {
                let t0 = Instant::now();
                // SAFETY: live committed range.
                let heap: ID3D12Heap =
                    unsafe { ctx.device.OpenExistingHeapFromAddress(mem) }.unwrap();
                let buf =
                    make_cross_adapter_placed_buffer(&ctx.device, &heap, size as u64).unwrap();
                ctx.create_raw_srv(1, &buf, size as u64);
                let got = ctx.read_dwords_srv(1, &[0]).unwrap();
                let elapsed = t0.elapsed().as_secs_f64() * 1e6;
                assert_eq!(got[0], 0x3333_0003);
                drop(buf);
                drop(heap);
                if i >= WARMUP {
                    reimport_e2e_samples.push(elapsed);
                }
            }
            summarize_us(
                &format!("{label}: Re-import FromAddress + GPU read"),
                &mut reimport_e2e_samples,
                WARMUP,
            );

            // 5. Sub-range re-import via ID3D12Device13::OpenExistingHeapFromAddress1 (for 64K/2M).
            if size <= (2 << 20)
                && let Ok(dev13) = ctx.device.cast::<ID3D12Device13>()
            {
                let mut sub_samples = Vec::with_capacity(iters);
                for i in 0..(WARMUP + iters) {
                    let t0 = Instant::now();
                    // SAFETY: live committed range.
                    let heap: ID3D12Heap =
                        unsafe { dev13.OpenExistingHeapFromAddress1(mem, size) }.unwrap();
                    let buf =
                        make_cross_adapter_placed_buffer(&ctx.device, &heap, size as u64).unwrap();
                    ctx.create_raw_srv(2, &buf, size as u64);
                    let got = ctx.read_dwords_srv(2, &[0]).unwrap();
                    let elapsed = t0.elapsed().as_secs_f64() * 1e6;
                    assert_eq!(got[0], 0x3333_0003);
                    drop(buf);
                    drop(heap);
                    if i >= WARMUP {
                        sub_samples.push(elapsed);
                    }
                }
                summarize_us(
                    &format!("{label}: Re-import FromAddress1 + GPU read"),
                    &mut sub_samples,
                    WARMUP,
                );
            }

            // SAFETY: freeing `VirtualAlloc` region.
            assert_ne!(unsafe { VirtualFree(mem, 0, MEM_RELEASE) }, 0);
        }
    }
}
