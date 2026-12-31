// Vehicles of the player's own for the Cars tab, made from OpenSix vehicle packs (.o6veh, vehicle-port --pack-only).
//   squeecars keys <game folder>     the game's keys and its files' names, once
//   squeecars build <game folder> <the pack's own list> <out folder> <id>=<name>=<file.o6veh> ...
// build writes own.bin (what goes into levels.o6tail in place of its last TrailerSize bytes, the trailer again at its
// end) and own-cars.txt (id, key, name, line of the list, tab between). The key is the pack file's name; an id may come
// several times. An archive's shared table is there once for every mix of its models: *archive, the mix's keys with +.
// Shop parts: a text file beside the pack, <file>.parts, one line each (paths from that file's folder):
//   part <entry> <file> <flags>      a part's model, for the game's entry of that name in the vehicle's archive
//   hide <part's model item> <bones> the bones that go while it is fitted, all of them, comma between
//   label <hash> <text>              its name in the shop
//   modeldrop <item> <models> <slot> a shop item without those models (the vehicle's own part shows)
//   modelreplace <item> <old>:<new> <slot> a shop item with another of the game's models in one's place
//   liverydrop <design> <items> [slot] a painted design without those of its extra pieces (the game's own race numbers)
//   preset <preset> <from|-> <to|->  a ready-made one (traffic) wears that shop item in the other's place, or as one more (-); to -: it goes
//   design <item> <old>:<new>[,...] [slot]  other pieces in a painted design's list (or the default sticker's), in their places
//   designswap <item> <item> <slot>:<slot>  two of those lists change places (for one that needs a longer list)
//   default <slot> <first item> <new slot>:<item>|-  what a new bike picks at random for that slot becomes that one item, or nothing (-)
//   livery <one> <other>             two painted designs change places: each takes the other's pictures
// The hidden bones are in a file of packs.rpf that holds every vehicle's information: own-packs.bin (as own.bin, for
// packs.o6tail) and own-packs.txt (mix of keys, line); the names go in own-names.txt (key, hash, text).
// The game's own archives are only read. Uses OpenSix (GPL-3.0-or-later), https://github.com/mybugga/OpenSix.
using System.Buffers.Binary;
using System.IO.Compression;
using System.Numerics;
using OpenSix.Core.Archives.Rpf9;
using OpenSix.Core.Formats.Gta6;
using OpenSix.Core.Formats.Gta6.Port;

const long PackTail = 3581246160, PacksTail = 131091424;
if (args is ["keys", var folder])
{
    var found = Rpf9Keys.FindInExecutable(Path.Combine(folder, Rpf9Keys.ExecutableName)) ?? throw new Exception("The game's keys were not found: another build of the game.");
    found.Save(Rpf9Keys.DefaultFile);
    Console.WriteLine($"Keys ready (file data readable: {found.HasPayloadKeys}).");
    var names = Rpf9NameBuilder.Build(folder, found, Rpf9Names.TryLoad(Rpf9Names.DefaultFile), null, default);
    names.IsPartial = false;
    names.Save(Rpf9Names.DefaultFile);
    Console.WriteLine($"{names.Count:N0} names.");
    return;
}
if (args is not ["build", var game, var packList, var outFolder, .. var cars] || cars.Length == 0) throw new Exception("See the top of Program.cs.");

var keys = Rpf9Keys.Load(Rpf9Keys.DefaultFile);
string levels = Path.Combine(game, "levels.rpf"), tail = Path.Combine(game, "mods", "levels.o6tail");
long split = Rpf9Redirect.DataEnd(levels), trailerSize = new FileInfo(levels).Length - split;
var pack = File.ReadAllLines(packList).Where(l => l.StartsWith("redirect ")).Select(Rpf9Redirect.Parse).ToList();
using var tailFile = File.OpenRead(tail);
byte[] FromTail(long at, long length) { var b = new byte[length]; tailFile.Position = at; tailFile.ReadExactly(b); return b; }

Directory.CreateDirectory(outFolder);
using var own = File.Create(Path.Combine(outFolder, "own.bin"));
var list = new List<string>();
long Put(byte[] data)
{
    long at = own.Position;
    own.Write(data); own.Write(new byte[(16 - own.Position % 16) % 16]);
    return split + PackTail - trailerSize + at;
}

using var outer = Rpf9Archive.Open(levels, keys, Rpf9Names.Shared());
var packs = cars.Select(c => c.Split('=', 3)).Select(p => (Id: p[0], Name: p[1], Key: Path.GetFileNameWithoutExtension(p[2]).ToLowerInvariant(), Read: Gta6VehiclePackManifest.Read(p[2]))).ToList();
var parts = cars.Select(c => c.Split('=', 3)[2]).ToDictionary(f => Path.GetFileNameWithoutExtension(f).ToLowerInvariant(), Parts);
if (packs.Any(p => !p.Key.All(char.IsAsciiLetterOrDigit)) || packs.DistinctBy(p => p.Key).Count() != packs.Count) throw new Exception("Each pack file needs a name of its own, letters and digits only.");
foreach (var group in packs.GroupBy(p => p.Read.Manifest.Class))
{
    string nested = Gta6VehiclePort.NestedPath(group.Key), registry = Gta6VehicleRegistry.EntryPath(group.Key);
    var archiveEntry = outer.Entries.First(e => e.IsArchive && e.NameHash == Rpf9Names.Hash(nested));
    long start = archiveEntry.Offset;
    using var archive = outer.OpenNested(archiveEntry);

    var entry = archive.Find(registry) ?? throw new Exception($"{nested} has no {registry}.");
    var place = archive.TablePlace(entry);
    var packed = pack.LastOrDefault(r => r.ArchiveId == archive.Header.ArchiveId && r.RecordAt == place.RecordAt);
    // Always the game's own: the pack's names the pack's rims and sizes, and a car that starts from it has no rims without the pack.
    byte[] stock = archive.Extract(entry);
    if (Environment.GetEnvironmentVariable("SQUEE_DUMP") is { } dump) { File.WriteAllBytes($"{dump}/{group.Key}-game.bin", stock); if (packed != null) File.WriteAllBytes($"{dump}/{group.Key}-pack.bin", Inflate(packed, start)); }
    var log = new List<string> { $"{nested} at {start}: shared table the game's, {stock.Length} bytes" };

    foreach (var (id, name, key, (manifest, files)) in group)
    {
        if (!string.Equals(manifest.Donor, id, StringComparison.OrdinalIgnoreCase)) throw new Exception($"{manifest.Name} was made on {manifest.Donor}, not {id}.");
        // (The models, then the shop parts' models.)
        foreach (var body in manifest.Entries.Select(e => (e.Entry, Data: files[e.File], e.Flags, e.Kind, Part: false)).Concat(parts[key].Models.Select(p => (p.Entry, p.Data, p.Flags, Kind: 3u, Part: true))))
        {
            ulong hash = Rpf9Names.Hash(body.Entry);
            var model = archive.Entries.First(e => e.IsResource && e.NameHash == hash);
            var at = archive.TablePlace(model);
            var (data, flags) = (body.Data, body.Flags);
            var (chain, streams) = Gta6AddonParts.Chain(data, flags, true);
            // A section takes a piece for its 64 KB blocks and one for the rest: without a rest there are fewer.
            if (streams.Count > at.Items.Length / 8)
            {
                int system = (int)(flags & 0xFFFFFFF0), full = (system + 0xFFFF) & ~0xFFFF;
                data = [.. data.AsSpan(0, system), .. new byte[full - system], .. data.AsSpan(system)];
                (chain, streams) = Gta6AddonParts.Chain(data, flags = flags & ~0xFFFFFFF0UL | (uint)full, true);
            }
            if (at.ChunkRowAt < 0 || streams.Count > at.Items.Length / 8) throw new Exception($"{body.Entry}: {streams.Count} pieces, room for {at.Items.Length / 8}.");
            long to = Put([.. archive.ReadStored(model.Offset - 16, 16), .. chain]);
            var record = new byte[Rpf9Archive.ResourceRecordSize];
            BinaryPrimitives.WriteUInt64LittleEndian(record, flags);
            BinaryPrimitives.WriteUInt32LittleEndian(record.AsSpan(8), checked((uint)((16 + chain.Length) / 16)));
            BinaryPrimitives.WriteUInt32LittleEndian(record.AsSpan(12), checked((uint)((to - start) / 16)));
            BinaryPrimitives.WriteUInt32LittleEndian(record.AsSpan(16), body.Part ? (uint)model.Flags & 0xFF : body.Kind); // (A part keeps its entry's kind: one of the Double-T's seats is no fragment.)
            var line = new Rpf9Redirect(archive.Header.ArchiveId, at.RecordAt, at.ChunkRowAt, record, at.Row[7], [.. streams.SelectMany(s => Rpf9Redirect.ChunkItem(s.Inflated, s.Stored))]);
            // The pack's own lines are the check on this: the same car's entry has the same id and places.
            var theirs = pack.FirstOrDefault(r => r.ArchiveId == line.ArchiveId && r.RecordAt == line.RecordAt);
            log.Add($"{body.Entry}: {data.Length:N0} bytes in {streams.Count} pieces; the pack's line {(theirs == null ? "none" : theirs.ChunkRowAt == line.ChunkRowAt && theirs.RowKind == line.RowKind ? "agrees" : "DIFFERS")}");
            list.Add($"{id}\t{key}\t{name}\t{line.ToLine()}");
        }
    }

    // One table for every mix: of each vehicle none or one of its models.
    var mixes = new List<List<(string Id, string Key, Gta6VehiclePackManifest Manifest, IReadOnlyDictionary<string, byte[]> Files)>> { new() };
    foreach (var one in group.GroupBy(p => p.Id))
        mixes = [.. mixes.SelectMany(m => one.Select(p => m.Append((p.Id, p.Key, p.Read.Manifest, p.Read.Files)).ToList()).Prepend(m))];
    foreach (var mix in mixes.Where(m => m.Count > 0))
    {
        byte[] table = stock;
        var said = mix.Count == 1 ? log : [];
        foreach (var (id, key, manifest, files) in mix)
        {
            var boxes = manifest.Entries.Select(e => Gta6VehicleResize.Box(files[e.File], e.Flags, e.Kind)).ToList();
            var shift = manifest.Shift is [var x, var y, var z] ? new Vector3(x, y, z) : Vector3.Zero;
            if (manifest.LampMoves.Count > 0 || manifest.Size != 1 || manifest.Along != 1 || shift != Vector3.Zero)
                table = Gta6VehicleRegistry.MoveLights(table, id, manifest.LampMoves.ToDictionary(m => m.Key, m => new Vector3(m.Value[0], m.Value[1], m.Value[2])), false, said, manifest.Size, shift, manifest.Along);
            foreach (var light in parts[key].Edits.Where(e => e[0] == "light")) table = Light(table, id, light[1], light[2]);
            table = Gta6VehicleRegistry.SetSize(table, id, boxes.Select(b => b.Low).Aggregate(Vector3.Min), boxes.Select(b => b.High).Aggregate(Vector3.Max),
                manifest.WheelSizes.ToDictionary(w => w.Key, w => new Gta6VehicleWheel(w.Value[0], w.Value[1])), said);
        }

        var (tableChain, items) = Gta6AddonParts.FileChain(table);
        var tableRecord = archive.DecryptedTable().AsSpan(place.RecordAt, Rpf9Archive.RecordSize).ToArray();
        long tableAt = Put(tableChain);
        BinaryPrimitives.WriteUInt64LittleEndian(tableRecord.AsSpan(8), (ulong)(tableChain.Length / 16));
        BinaryPrimitives.WriteUInt64LittleEndian(tableRecord.AsSpan(16), (ulong)table.Length);
        ulong location = BinaryPrimitives.ReadUInt64LittleEndian(tableRecord);
        BinaryPrimitives.WriteUInt64LittleEndian(tableRecord, (location & ~0xFF_FFFF_FFFFUL) | (ulong)((tableAt - start) / 16));
        var tableLine = new Rpf9Redirect(archive.Header.ArchiveId, place.RecordAt, place.ChunkRowAt, tableRecord, place.Row[7], items);
        if (!Inflate(tableLine, start, true).AsSpan().SequenceEqual(table)) throw new Exception("The shared table does not read back.");
        log.Add($"shared table for {string.Join(" + ", mix.Select(m => m.Key))}: {table.Length} bytes, {items.Length / 8} pieces (the pack's {packed?.Items.Length / 8}, the game's {place.Items.Length / 8})");
        list.Add($"*{archive.Header.ArchiveId:X16}\t{string.Join('+', mix.Select(m => m.Key))}\t\t{tableLine.ToLine()}");
    }
    log.ForEach(Console.WriteLine);
}
own.Write(FromTail(tailFile.Length - trailerSize, trailerSize));
Hidden();
File.WriteAllLines(Path.Combine(outFolder, "own-cars.txt"), list);
Console.WriteLine($"own.bin {own.Length:N0} bytes, {list.Count} lines, trailer {trailerSize}");

(List<(string Entry, byte[] Data, ulong Flags)> Models, List<(uint Part, uint[] Bones)> Hide, List<string> Labels, List<string[]> Edits) Parts(string pack)
{
    var (models, hide, labels) = (new List<(string, byte[], ulong)>(), new List<(uint, uint[])>(), new List<string>());
    var edits = new List<string[]>();
    string file = Path.ChangeExtension(pack, ".parts");
    foreach (string l in File.Exists(file) ? File.ReadAllLines(file) : [])
        switch (l.Split(' ', 4))
        {
            case ["part", var entry, var model, var flags]: models.Add((entry, File.ReadAllBytes(Path.Combine(Path.GetDirectoryName(file)!, model)), Convert.ToUInt64(flags, 16))); break;
            case ["hide", var part, var bones]: hide.Add((Convert.ToUInt32(part, 16), [.. bones.Split(',').Select(OpenSix.Core.Hashing.GtaHash.Joaat)])); break;
            case ["attach" or "model" or "kit" or "seat" or "light" or "modeldrop" or "liverydrop" or "modelreplace" or "livery" or "preset" or "design" or "designswap" or "default", ..] edit: edits.Add(edit); break;
            case ["label", ..]: labels.Add(l.Split(' ', 3)[1] + "\t" + l.Split(' ', 3)[2]); break;
        }
    return (models, hide, labels, edits);
}

// light <lamp> x,y,z;x,y,z...: the points the game draws a lamp's glow at, set one by one. The donor's shape can be wrong
// for the new lamp: a single middle lamp whose glass became two lamps would glow halfway between them.
byte[] Light(byte[] table, string vehicle, string lamp, string points)
{
    var pso = Gta6Pso.Load(table);
    int At(Gta6PsoNode n) => pso.Blocks[n.Location.Block - 1].Offset + n.Location.Offset;
    ulong name = Rpf9Names.Hash(vehicle);
    var arch = Gta6PsoNode.Root(pso).Members().Select(m => m.Value).First(v => v.Member?.Offset == 0x28).Items()
        .First(i => i.Structure?.Hash == 0x35113883 && BinaryPrimitives.ReadUInt64LittleEndian(table.AsSpan(At(i) + 8)) == name);
    var place = arch.Field(0x25491BF3).Items().Single(p => p.Key.UInt32 == OpenSix.Core.Hashing.GtaHash.Joaat(lamp)).Value;
    var rows = arch.Field(0xD54FAEAC).Items().ToList();
    int first = (int)(place.UInt64 & 0xFFFF), count = (int)(place.UInt64 >> 16 & 0xFFFF);
    var set = points.Split(';').Select(p => p.Split(',').Select(v => float.Parse(v, System.Globalization.CultureInfo.InvariantCulture)).ToArray()).ToList();
    if (set.Count > count || set.Any(p => p.Length != 3)) throw new Exception($"{lamp}: {set.Count} points, the game has {count}.");
    var data = (byte[])table.Clone();
    // The fourth number is the point's share of the way through the lamp's points.
    for (int i = 0; i < set.Count; i++)
        for (int k = 0; k < 4; k++)
            BinaryPrimitives.WriteSingleLittleEndian(data.AsSpan(At(rows[first + i]) + 4 * k), k < 3 ? set[i][k] : (i + .5f) / set.Count);
    BinaryPrimitives.WriteUInt16LittleEndian(data.AsSpan(At(place) + 2), (ushort)set.Count);
    return data;
}

// The vehicles' information with the parts' lists of hidden bones, for every mix of the packs that have some.
void Hidden()
{
    var with = packs.Where(p => parts[p.Key].Hide.Count > 0).ToList();
    File.WriteAllLines(Path.Combine(outFolder, "own-names.txt"), packs.SelectMany(p => parts[p.Key].Labels.Select(l => $"{p.Key}\t{l}\t{Rpf9Names.Hash(p.Id):X16}")));
    // seat <metres>: how far the people in it sit off the height of the game's clips.
    File.WriteAllLines(Path.Combine(outFolder, "own-seats.txt"), packs.SelectMany(p => parts[p.Key].Edits.Where(e => e[0] == "seat").Select(e => $"{p.Key}\t{Rpf9Names.Hash(p.Id):X16}\t{e[1]}")));
    var lines = new List<string>();
    string packsFile = Path.Combine(game, "packs.rpf"), packsTail = Path.Combine(game, "mods", "packs.o6tail");
    long end = Rpf9Redirect.DataEnd(packsFile), trailer = new FileInfo(packsFile).Length - end, begin = end + PacksTail - trailer;
    using var bin = File.Create(Path.Combine(outFolder, "own-packs.bin"));
    using var archives = Rpf9Archive.Open(packsFile, keys, Rpf9Names.Shared());
    var nested = archives.Entries.First(e => e.IsArchive && e.NameHash == Rpf9Names.Hash(Gta6VehicleMetadata.NestedPath));
    using var info = archives.OpenNested(nested);
    var model = info.Entries.First(e => e.IsResource && e.NameHash == Rpf9Names.Hash("lights_and_vehicleinfo"));
    var at = info.TablePlace(model);
    var mixes = new List<List<string>> { new() };
    // (Two packs for one vehicle are never in the game together.)
    foreach (var p in with) mixes = [.. mixes.Concat(mixes.Where(m => !m.Any(k => with.First(q => q.Key == k).Id == p.Id)).Select(m => m.Append(p.Key).ToList()))];
    foreach (var mix in mixes.Where(m => m.Count > 0))
    {
        byte[] data = info.Extract(model); ulong flags = model.ResourceFlags!.Value;
        // attach <part model> <from> <to>: the bone it hangs on. model <from> <to>: the model a shop item shows. kit <kit> <items>: a full kit without those.
        foreach (string[] edit in mix.SelectMany(k => parts[k].Edits).Where(e => e[0] is not ("seat" or "light")))
        {
            uint H(string s) => Convert.ToUInt32(s, 16); uint U(int i) => BinaryPrimitives.ReadUInt32LittleEndian(data.AsSpan(i));
            var found = Enumerable.Range(0, data.Length / 4 - 1).Select(i => i * 4).Where(i => U(i) == H(edit[1])).ToList();
            void Put(int i, uint v) => BinaryPrimitives.WriteUInt32LittleEndian(data.AsSpan(i), v);
            if (edit[0] == "livery")
            {
                var designs = Gta6Pso.LoadResource(data, flags).Blocks.Where(b => b.TypeHash == 0x44CC9D8C).SelectMany(b => Enumerable.Range(0, b.Length / 4 - 9).Select(k => b.Offset + k * 4)).Where(i => U(i + 4) == 0 && U(i + 8) != 0).ToList();
                int one = designs.Single(i => U(i) == H(edit[1])), other = designs.Single(i => U(i) == H(edit[2])); var kept = data.AsSpan(one + 8, 32).ToArray();
                data.AsSpan(other + 8, 32).CopyTo(data.AsSpan(one + 8)); kept.CopyTo(data.AsSpan(other + 8));
            }
            else if (edit[0] is "design" or "designswap" or "default")
            {
                var pso = Gta6Pso.LoadResource(data, flags);
                ulong P(int i) => BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(i));
                // Where the list lies that the array at i (length, room, pointer) names; -1: no such array.
                int List(int i, int each)
                {
                    if (i + 16 > data.Length || U(i) is 0 or > 64 || U(i) > U(i + 4) || U(i + 4) > 64) return -1;
                    int b = (int)(P(i + 8) & 0xFFFFF); long a = (long)(P(i + 8) >> 20 & 0x7FFFFFFFFFF);
                    return b < 1 || b > pso.Blocks.Count || a + U(i) * each > pso.Blocks[b - 1].Length ? -1 : (int)(pso.Blocks[b - 1].Offset + a);
                }
                // (A list two records share would change for both.)
                void Alone(int i) { ulong p = P(i + 8); if (Enumerable.Range(0, data.Length / 8).Count(k => P(k * 8) == p) != 1) throw new Exception($"{string.Join(' ', edit)}: a shared list."); }
                int Design(uint item, uint slot)
                {
                    int i = Enumerable.Range(0, data.Length / 4 - 15).Select(k => k * 4).Single(k => U(k) == item && U(k + 4) == slot && List(k + 40, 4) >= 0) + 40;
                    Alone(i); return i;
                }
                if (edit[0] == "design")
                {
                    int i = Design(H(edit[1]), edit.Length > 3 ? H(edit[3]) : 0x805D8F10), l = List(i, 4);
                    foreach (string[] pair in edit[2].Split(',').Select(x => x.Split(':')))
                        Put(l + 4 * Enumerable.Range(0, (int)U(i)).Single(k => U(l + k * 4) == H(pair[0])), H(pair[1]));
                    Console.WriteLine($"Design {edit[1]}: {string.Join(' ', Enumerable.Range(0, (int)U(i)).Select(k => U(l + k * 4).ToString("X8")))}");
                }
                else if (edit[0] == "designswap")
                {
                    string[] slots = edit[3].Split(':'); int one = Design(H(edit[1]), H(slots[0])), other = Design(H(edit[2]), H(slots[1]));
                    var kept = data.AsSpan(one, 16).ToArray(); data.AsSpan(other, 16).CopyTo(data.AsSpan(one)); kept.CopyTo(data.AsSpan(other));
                }
                else
                {
                    // (slot, then an array of {item, chance}: 100 together)
                    var picks = found.SelectMany(i => Enumerable.Range(1, 5).Select(o => (Slot: i, At: i + o * 4))).Where(x => List(x.At, 8) is var l && l >= 0 && U(l) == H(edit[2])
                        && Enumerable.Range(0, (int)U(x.At)).Sum(k => BitConverter.UInt32BitsToSingle(U(l + k * 8 + 4))) is > 99 and < 101).ToList();
                    if (picks.Count != 1) throw new Exception($"Default {edit[1]}: {picks.Count} lists.");
                    if (edit[3] == "-")
                    {
                        // The whole entry goes: the ones behind it in the definition's list move up. (An entry: slot, then its arrays.)
                        int entry = picks[0].Slot;
                        var lists = Enumerable.Range(0, data.Length / 4 - 4).Select(k => k * 4).Where(k => U(k) is > 1 and <= 64 && U(k) <= U(k + 4) && U(k + 4) <= 64)
                            .Select(k => (Array: k, Block: (int)(P(k + 8) & 0xFFFFF), Off: (long)(P(k + 8) >> 20 & 0x7FFFFFFFFFF))).Where(x => x.Block >= 1 && x.Block <= pso.Blocks.Count)
                            .Select(x => (x.Array, From: pso.Blocks[x.Block - 1].Offset + x.Off, Type: pso.Blocks[x.Block - 1])).Where(x => x.From <= entry && entry < x.Type.Offset + x.Type.Length && entry >= x.Type.Offset)
                            .SelectMany(x => new[] { 56, 64, 72, 80, 88 }.Where(each => (entry - x.From) % each == 0 && (entry - x.From) / each < U(x.Array) && x.From + each * U(x.Array) <= x.Type.Offset + x.Type.Length
                                && Enumerable.Range(0, (int)U(x.Array)).All(n => List((int)(x.From + n * each) + picks[0].At - entry, 8) >= 0)).Select(each => (x.Array, From: (int)x.From, Each: each))).Distinct().ToList();
                        if (lists.Count != 1) throw new Exception($"Default {edit[1]}: {lists.Count} definitions ({string.Join(' ', lists)}).");
                        var (array, head, step) = lists[0]; int many = (int)U(array), end2 = head + many * step; Alone(array);
                        data.AsSpan(entry + step, end2 - entry - step).CopyTo(data.AsSpan(entry)); Put(array, (uint)many - 1);
                        Console.WriteLine($"Default {edit[1]}: gone, slots left {string.Join(' ', Enumerable.Range(0, many - 1).Select(n => U(head + n * step).ToString("X8")))}, {step} bytes each"); continue;
                    }
                    var (slot, at2) = picks[0]; Alone(at2); int start = List(at2, 8); string[] wear = edit[3].Split(':');
                    for (int k = 0; k < U(at2); k++) Put(start + k * 8, H(wear[1]));
                    Put(slot, H(wear[0])); Console.WriteLine($"Default {edit[1]} -> {edit[3]}: {U(at2)} picks");
                }
            }
            else if (edit[0] == "preset")
            {
                var pso = Gta6Pso.LoadResource(data, flags);
                // A preset's list of items: the first place in its record that points at a long enough list.
                var lists = new List<(int At, int Block, ulong High, int From, List<uint> Items)>();
                foreach (int i in found.Where(i => pso.Blocks.Any(b => b.TypeHash == 0x51019114 && i >= b.Offset && i < b.Offset + b.Length)))
                    for (int o = 8; o < 200 && i + o + 16 <= data.Length; o += 8)
                    {
                        uint n = U(i + o); if (n is < 40 or > 400 || n > U(i + o + 4) || U(i + o + 4) > 400) continue;
                        ulong p = BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(i + o + 8)); int b = (int)(p & 0xFFFFF), a = (int)(p >> 20 & 0x7FFFFFFFFFF);
                        if (b < 1 || b > pso.Blocks.Count || pso.Blocks[b - 1].Offset + a + n * 4 > data.Length) continue;
                        int l = pso.Blocks[b - 1].Offset + a; lists.Add((i + o, b, p & 0x80000000000FFFFF, l, [.. Enumerable.Range(0, (int)n).Select(k => U(l + k * 4))]));
                    }
                lists = [.. lists.OrderBy(l => l.At).Take(1)]; // (The next ones are the following records'.)
                if (lists.Count != 1) throw new Exception($"Preset {edit[1]}: {lists.Count} lists.");
                var (list, block, high, start, items) = lists[0];
                if (edit[3] == "-")
                {
                    items.RemoveAt(Enumerable.Range(0, items.Count).Single(k => items[k] == H(edit[2]))); for (int k = 0; k < items.Count; k++) Put(start + 4 * k, items[k]);
                    Put(list, (uint)items.Count); Console.WriteLine($"Preset {edit[1]}: {items.Count} items left"); continue;
                }
                uint wear = H(edit[3]);
                Console.WriteLine($"Preset {edit[1]}: {items.Count} items at {list}");
                if (items.Contains(wear)) throw new Exception($"Preset {edit[1]} has {edit[3]}.");
                if (edit[2] != "-") Put(start + 4 * Enumerable.Range(0, items.Count).Single(k => items[k] == H(edit[2])), wear);
                else
                {
                    items.Add(wear);
                    var grown = Gta6Pso.AppendToResourceBlock(data, flags, block, [.. items.SelectMany(BitConverter.GetBytes)], 4);
                    (data, flags) = (grown.Data, grown.Flags);
                    // (The block's growth moves what lies behind it, this record too.)
                    var after = Gta6Pso.LoadResource(data, flags); int which = pso.Blocks.ToList().FindIndex(b => list >= b.Offset && list < b.Offset + b.Length);
                    int now = list - pso.Blocks[which].Offset + after.Blocks[which].Offset;
                    if (BinaryPrimitives.ReadUInt32LittleEndian(data.AsSpan(now)) != items.Count - 1) throw new Exception("The preset moved.");
                    BinaryPrimitives.WriteUInt32LittleEndian(data.AsSpan(now), (uint)items.Count); BinaryPrimitives.WriteUInt32LittleEndian(data.AsSpan(now + 4), (uint)items.Count);
                    BinaryPrimitives.WriteUInt64LittleEndian(data.AsSpan(now + 8), high | (ulong)grown.At << 20);
                    if (!Enumerable.Range(0, items.Count).All(k => BinaryPrimitives.ReadUInt32LittleEndian(data.AsSpan(after.Blocks[block - 1].Offset + grown.At + k * 4)) == items[k])) throw new Exception("The preset's list does not read back.");
                }
            }
            else if (edit[0] == "attach") Put(found.Single(i => U(i + 4) == H(edit[2])) + 4, H(edit[3]));
            else if (edit[0] == "model") Put(found.Single(i => U(i + 4) != H(edit[3])), H(edit[2]));
            else
            {
                var pso = Gta6Pso.LoadResource(data, flags);
                if (edit[0] == "modelreplace")
                {
                    string[] pair = edit[2].Split(':');
                    if (pair.Length != 2) throw new Exception("Expected old:new model IDs");
                    int i = found.Single(i => i + 40 <= data.Length && U(i + 4) == H(edit[3]) && U(i + 24) > 0 && U(i + 24) <= U(i + 28));
                    int n = (int)U(i + 24);
                    ulong p = BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(i + 32));
                    int block = (int)(p & 0xFFFFF), off = (int)((p >> 20) & 0x7FFFFFFFFFF);
                    if (block < 1 || block > pso.Blocks.Count) throw new Exception("Bad part model array.");
                    int a = pso.Blocks[block - 1].Offset + off;
                    int k = Enumerable.Range(0, n).Single(k => U(a + k * 4) == H(pair[0]));
                    Put(a + k * 4, H(pair[1]));
                    Console.WriteLine($"Shop item {edit[1]} ({edit[3]}): {pair[0]} -> {pair[1]}");
                    continue;
                }
                // A design's list (its paint, and pieces such as a race number) is 40 bytes on in its record, a part's 24.
                if (edit[0] is "modeldrop" or "liverydrop")
                {
                    var remove = edit[2].Split(',').Select(H).ToHashSet();
                    int list = edit[0] == "liverydrop" ? 40 : 24;
                    uint slot = edit.Length > 3 ? H(edit[3]) : 0x805D8F10;
                    int i = found.Single(i => i + list + 16 <= data.Length && U(i + 4) == slot && U(i + list) > 0 && U(i + list) <= U(i + list + 4));
                    int n = (int)U(i + list);
                    ulong p = BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(i + list + 8));
                    int block = (int)(p & 0xFFFFF), off = (int)((p >> 20) & 0x7FFFFFFFFFF);
                    if (block < 1 || block > pso.Blocks.Count) throw new Exception("Bad part model array.");
                    int a = pso.Blocks[block - 1].Offset + off;
                    var original = Enumerable.Range(0,n).Select(k => U(a + k * 4)).ToList();
                    if (!remove.All(original.Contains)) throw new Exception($"Model list mismatch {edit[1]}");
                    var remaining = original.Where(x => !remove.Contains(x)).ToList();
                    for (int k=0;k<remaining.Count;k++) Put(a+4*k,remaining[k]);
                    Put(i+list,(uint)remaining.Count);
                    if (remaining.Count==0) { Put(i+list+4,0); BinaryPrimitives.WriteUInt64LittleEndian(data.AsSpan(i+list+8),0); }
                    Console.WriteLine($"{(list == 40 ? "Design" : "OEM fallback")} {edit[1]}: {original.Count} -> {remaining.Count} {(list == 40 ? "items" : "models")}");
                    continue;
                }
                var drop = edit[2].Split(',').Select(H).ToHashSet(); int done = 0;
                foreach (int i in found.Where(i => i + 24 <= data.Length && U(i + 8) is > 1 and < 64 && U(i + 8) <= U(i + 12)))
                {
                    ulong p = BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(i + 16)); int b = (int)(p & 0xFFFFF), a = (int)(p >> 20 & 0x7FFFFFFFFFF), n = (int)U(i + 8);
                    if (b < 1 || b > pso.Blocks.Count) continue;
                    int l = pso.Blocks[b - 1].Offset + a; var items = Enumerable.Range(0, n).Select(k => U(l + k * 4)).ToList();
                    if (!drop.All(items.Contains)) continue;
                    var kept = items.Where(x => !drop.Contains(x)).ToList(); for (int k = 0; k < kept.Count; k++) Put(l + k * 4, kept[k]);
                    Put(i + 8, (uint)kept.Count); done++;
                }
                if (done != 1) throw new Exception($"Kit {edit[1]}: {done} lists.");
            }
            Console.WriteLine($"part {string.Join(' ', edit)}: done");
        }
        // The lists of hidden bones, all of a block's added at once: each growth takes the block's whole size again (39 of them, one by
        // one, made 9 MB of information 47).
        int Record(byte[] d, uint part)
        {
            // (97ADA064: the slot of a bike's forks, which hide the leg they replace; 5A323121 and 70E8DE62: its left and right mirror.)
            foreach (uint slot in (uint[])[0xD418625E, 0x97ADA064, 0x5A323121, 0x70E8DE62])
            {
                byte[] find = new byte[8]; BinaryPrimitives.WriteUInt32LittleEndian(find, part); BinaryPrimitives.WriteUInt32LittleEndian(find.AsSpan(4), slot);
                int i = d.AsSpan().IndexOf(find);
                if (i >= 0 && d.AsSpan(i + 4).IndexOf(find) < 0) return i;
            }
            throw new Exception($"No one part model {part:X8} in the vehicles' information.");
        }
        var hides = mix.SelectMany(k => parts[k].Hide).ToList();
        ulong Pointer(uint part) => BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(Record(data, part) + 16));
        // (A part that hides nothing has no list yet: it goes where the others' are.)
        ulong template = hides.Select(h => Pointer(h.Part)).FirstOrDefault(p => p != 0);
        foreach (var group in hides.GroupBy(h => Pointer(h.Part) is var p and not 0 ? p & 0x80000000000FFFFF : template & 0x80000000000FFFFF).ToList())
        {
            int block = (int)(group.Key & 0xFFFFF), was = data.Length;
            if (block == 0) throw new Exception("No block for the lists of hidden bones.");
            byte[] list = [.. group.SelectMany(h => h.Bones).SelectMany(BitConverter.GetBytes)];
            var grown = Gta6Pso.AppendToResourceBlock(data, flags, block, list, 4);
            (data, flags) = (grown.Data, grown.Flags); int next = grown.At;
            foreach (var (part, bones) in group)
            {
                int record = Record(data, part);
                BinaryPrimitives.WriteUInt32LittleEndian(data.AsSpan(record + 8), (uint)bones.Length); BinaryPrimitives.WriteUInt32LittleEndian(data.AsSpan(record + 12), (uint)bones.Length);
                BinaryPrimitives.WriteUInt64LittleEndian(data.AsSpan(record + 16), group.Key | (ulong)next << 20); next += bones.Length * 4;
            }
            var pso = Gta6Pso.LoadResource(data, flags);
            if (!data.AsSpan(pso.Blocks[block - 1].Offset + grown.At, list.Length).SequenceEqual(list)) throw new Exception("The lists of hidden bones do not read back.");
            Console.WriteLine($"{group.Count()} parts' hidden bones; the vehicles' information {was:N0} -> {data.Length:N0} bytes, flags {flags:X16}");
        }
        int size = (int)(flags & 0xFFFFFFF0), full = (size + 0xFFFF) & ~0xFFFF;
        if (size != data.Length) throw new Exception($"The vehicles' information has {data.Length} bytes, its flags say {size}.");
        data = [.. data, .. new byte[full - size]]; flags = flags & ~0xFFFFFFF0UL | (uint)full;
        var (chain, streams) = Gta6AddonParts.Chain(data, flags, true);
        if (streams.Count > at.Items.Length / 8) throw new Exception($"The vehicles' information: {streams.Count} pieces, room for {at.Items.Length / 8}.");
        long to = begin + bin.Position;
        bin.Write(info.ReadStored(model.Offset - 16, 16)); bin.Write(chain); bin.Write(new byte[(16 - bin.Position % 16) % 16]);
        var record2 = new byte[Rpf9Archive.ResourceRecordSize];
        BinaryPrimitives.WriteUInt64LittleEndian(record2, flags);
        BinaryPrimitives.WriteUInt32LittleEndian(record2.AsSpan(8), checked((uint)((16 + chain.Length) / 16)));
        BinaryPrimitives.WriteUInt32LittleEndian(record2.AsSpan(12), checked((uint)((to - nested.Offset) / 16)));
        BinaryPrimitives.WriteUInt32LittleEndian(record2.AsSpan(16), model.Flags & 0xFF);
        var line = new Rpf9Redirect(info.Header.ArchiveId, at.RecordAt, at.ChunkRowAt, record2, at.Row[7], [.. streams.SelectMany(s => Rpf9Redirect.ChunkItem(s.Inflated, s.Stored))]);
        var theirs = pack.FirstOrDefault(r => r.ArchiveId == line.ArchiveId && r.RecordAt == line.RecordAt);
        Console.WriteLine($"vehicles' information for {string.Join('+', mix)}: {data.Length:N0} bytes in {streams.Count} pieces; the pack's line {(theirs == null ? "none" : theirs.ChunkRowAt == line.ChunkRowAt && theirs.RowKind == line.RowKind && theirs.Record.AsSpan(16).SequenceEqual(record2.AsSpan(16)) ? "agrees" : "DIFFERS")}");
        lines.Add($"{string.Join('+', mix)}\t{line.ToLine()}");
    }
    using (var f = File.OpenRead(packsFile)) { f.Position = end; f.CopyTo(bin); }
    File.WriteAllLines(Path.Combine(outFolder, "own-packs.txt"), lines);
}

byte[] Inflate(Rpf9Redirect line, long start, bool fromOwn = false)
{
    long at = (long)(BinaryPrimitives.ReadUInt64LittleEndian(line.Record) & 0xFF_FFFF_FFFFUL) * 16 + start - split;
    int length = checked((int)(BinaryPrimitives.ReadUInt64LittleEndian(line.Record.AsSpan(8)) * 16));
    byte[] stored;
    if (fromOwn)
    {
        long back = own.Position;
        own.Position = at - (PackTail - trailerSize); stored = new byte[length]; own.ReadExactly(stored); own.Position = back;
    }
    else stored = FromTail(at, length);
    var data = new byte[BinaryPrimitives.ReadUInt64LittleEndian(line.Record.AsSpan(16))];
    int to = 0;
    for (int i = 0; i < line.Items.Length; i += 8)
    {
        ulong item = BinaryPrimitives.ReadUInt64LittleEndian(line.Items.AsSpan(i));
        int from = checked((int)((item >> 32 & 0xFFF_FFFF) * 16)), size = (int)(-(long)(item >> 16) & 0xFFFF), full = (int)(-(long)item & 0xFFFF);
        size = size == 0 ? 0x10000 : size; full = full == 0 ? 0x10000 : full;
        if ((item >> 60 & 3) == 0) stored.AsSpan(from, full).CopyTo(data.AsSpan(to));
        else using (var z = new ZLibStream(new MemoryStream(stored, from, size), CompressionMode.Decompress)) z.ReadExactly(data.AsSpan(to, full));
        to += full;
    }
    return data;
}
