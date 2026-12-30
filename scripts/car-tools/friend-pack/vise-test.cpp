// What VISE makes of the stream packs, with VISE's own code (its source, v1.2.2 or newer, on the include path) and the game's files, read only:
// vise-test <game> <packages folder> <names.txt> <folder for the merged tables>. See docs/friend-packs.md.
#include "../../vise-textures/src/pool_io.hpp"
#include "stream_index.hpp"
#include "table_merge.hpp"
#include <cstdio>
#include <fstream>
#include <map>
#include <sstream>
namespace fs = std::filesystem; using namespace vise_vfs; using Bytes = std::vector<std::uint8_t>;
static Bytes slurp(const fs::path& p) { std::ifstream f(p, std::ios::binary); return Bytes(std::istreambuf_iterator<char>(f), {}); }
int main(int c, char** v) {
    if (c != 5) return 2;
    int bad = 0; const fs::path game = v[1], out = v[4]; fs::create_directories(out);
    const auto scan = vise::mod_package::scan_packages(v[2]);
    std::vector<fs::path> streams; std::vector<table_merge::PackageTables> tables; std::vector<vise_textures::NamedDgtex> tex;
    if (!scan.root_error.empty()) { std::printf("BAD %s\n", scan.root_error.c_str()); return 1; }
    for (const auto& e : scan.active) {
        std::printf("package %s: %s\n", e.id.c_str(), e.valid ? "valid" : "NOT VALID"); if (!e.valid) { ++bad; continue; }
        if (auto d = vise::mod_package::package_subdir_if_valid(e, "stream"); !d.empty()) streams.push_back(d); else ++bad;
        if (auto d = vise::mod_package::package_subdir_if_valid(e, "tables"); !d.empty()) tables.push_back({e.id, d}); else ++bad;
        if (auto d = vise::mod_package::package_subdir_if_valid(e, "textures"); !d.empty()) for (auto& f : fs::directory_iterator(d)) {
            vise_textures::NamedDgtex t; t.file = f.path().filename().string(); const auto b = slurp(f.path());
            if (auto w = vise_textures::parse_dgtex(b, t.file, t.item); !w.empty()) { ++bad; std::printf("BAD %s: %s\n", t.file.c_str(), w.c_str()); } else tex.push_back(std::move(t));
        }
    }
    // Models: found, accepted, and each stands for an entry of the game with the same version.
    std::map<std::string, std::vector<std::string>> names; { std::ifstream f(v[3]); std::string l; while (std::getline(f, l)) { std::stringstream s(l); std::vector<std::string> w; std::string x; while (std::getline(s, x, '\t')) w.push_back(x); if (w.size() == 8) names[w[2]] = w; } }
    StreamIndex index; const auto st = index.scan(out / "no-loose-files", 65536u, streams); rpf9::Title title(game); std::size_t same = 0;
    std::printf("models %zu, ignored %zu, same name twice %zu, bad paths %zu\n", st.file_count, st.skipped_ignored, st.skipped_stem_collisions, st.skipped_invalid_paths + st.skipped_long_paths + st.skipped_symlinks);
    for (const auto& e : index.snapshot_entries()) {
        const std::string n = e.stem + "." + e.ext; const char* why = preflight_stream_file(e.local_utf8_path, e.ext); const auto it = names.find(n);
        if (why || it == names.end()) { ++bad; std::printf("BAD %s: %s\n", n.c_str(), why ? why : "not in the game"); continue; }
        try {
            std::string ext; const auto g = title.read(it->second[6], std::stoull(it->second[7], nullptr, 16), std::stoull(it->second[5], nullptr, 16), 512u << 20, ext); const auto m = slurp(fs::path(e.local_utf8_path));
            const auto w = [&](std::size_t i) { return table_merge::detail::rd32(m, i); };
            if (ext != e.ext || std::memcmp(g.data(), m.data(), 8) != 0 || m.size() != 16u + (w(8) & 0x7FFFFFF0u) + (w(12) & 0xFFFFFFF0u)) { ++bad; std::printf("BAD %s: header or size (%s)\n", n.c_str(), ext.c_str()); } else ++same;
        } catch (const std::exception& x) { ++bad; std::printf("BAD %s: %s\n", n.c_str(), x.what()); }
    }
    std::printf("models that fit the game's entry: %zu\n", same);
    table_merge::LoadReport r; const auto built = table_merge::load(tables, table_merge::title_reader(title, 512u << 20), r);
    for (auto& m : r.messages) std::printf("BAD %s\n", m.c_str());
    for (auto& m : r.built) std::printf("  %s\n", m.c_str());
    bad += int(r.skipped + r.bad_manifests);
    for (auto& b : built) std::ofstream(out / b.file_name(), std::ios::binary).write(reinterpret_cast<const char*>(b.bytes.data()), std::streamsize(b.bytes.size()));
    std::printf("tables: %zu merged from %zu changes, %zu skipped\n", built.size(), r.applied, r.skipped);
    if (!tex.empty()) {
        std::vector<vise_textures::PoolPlan> plans; std::vector<std::string> log;
        const auto w = vise_textures::plan_all(tex, [&](const std::string& rel, vise_textures::StockPool& o) { return vise_textures::read_stock_pool_file(game, rel, o); }, plans, log);
        for (auto& l : log) std::printf("  %s\n", l.c_str());
        std::size_t n = 0; for (auto& p : plans) for (auto k : p.added_keys()) { ++n; if (vise_textures::added_key_payload_is_blank(p, k)) ++bad; }
        std::printf("pictures: %zu of %zu added %s\n", n, tex.size(), w.c_str()); if (n != tex.size()) ++bad;
    }
    std::printf(bad ? "%d BAD\n" : "all right\n", bad); return bad != 0;
}
