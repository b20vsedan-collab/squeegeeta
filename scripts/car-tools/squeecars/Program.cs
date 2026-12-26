// Vehicles of the player's own for the Cars tab, made from OpenSix vehicle packs (.o6veh, vehicle-port --pack-only).
//   squeecars keys <game folder>     the game's keys and its files' names, once
//   squeecars build <game folder> <the pack's own list> <out folder> <id>=<name>=<file.o6veh> ...
// build writes own.bin (what goes into levels.o6tail in place of its last TrailerSize bytes, the trailer again at its
// end) and own-cars.txt (id, key, name, line of the list, tab between). The key is the pack file's name; an id may come
// several times. An archive's shared table is there once for every mix of its models: *archive, the mix's keys with +.
// The game's own archives are only read. Uses OpenSix (GPL-3.0-or-later), https://github.com/mybugga/OpenSix.
using System.Buffers.Binary;
using System.IO.Compression;
using System.Numerics;
using OpenSix.Core.Archives.Rpf9;
using OpenSix.Core.Formats.Gta6;
using OpenSix.Core.Formats.Gta6.Port;

const long PackTail = 3581246160;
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
        foreach (var body in manifest.Entries)
        {
            ulong hash = Rpf9Names.Hash(body.Entry);
            var model = archive.Entries.First(e => e.IsResource && e.NameHash == hash);
            var at = archive.TablePlace(model);
            var (chain, streams) = Gta6AddonParts.Chain(files[body.File], body.Flags, true);
            if (at.ChunkRowAt < 0 || streams.Count > at.Items.Length / 8) throw new Exception($"{body.Entry}: {streams.Count} pieces, room for {at.Items.Length / 8}.");
            long to = Put([.. archive.ReadStored(model.Offset - 16, 16), .. chain]);
            var record = new byte[Rpf9Archive.ResourceRecordSize];
            BinaryPrimitives.WriteUInt64LittleEndian(record, body.Flags);
            BinaryPrimitives.WriteUInt32LittleEndian(record.AsSpan(8), checked((uint)((16 + chain.Length) / 16)));
            BinaryPrimitives.WriteUInt32LittleEndian(record.AsSpan(12), checked((uint)((to - start) / 16)));
            BinaryPrimitives.WriteUInt32LittleEndian(record.AsSpan(16), body.Kind);
            var line = new Rpf9Redirect(archive.Header.ArchiveId, at.RecordAt, at.ChunkRowAt, record, at.Row[7], [.. streams.SelectMany(s => Rpf9Redirect.ChunkItem(s.Inflated, s.Stored))]);
            // The pack's own lines are the check on this: the same car's entry has the same id and places.
            var theirs = pack.FirstOrDefault(r => r.ArchiveId == line.ArchiveId && r.RecordAt == line.RecordAt);
            log.Add($"{body.Entry}: {files[body.File].Length:N0} bytes in {streams.Count} pieces; the pack's line {(theirs == null ? "none" : theirs.ChunkRowAt == line.ChunkRowAt && theirs.RowKind == line.RowKind ? "agrees" : "DIFFERS")}");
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
        foreach (var (id, _, manifest, files) in mix)
        {
            var boxes = manifest.Entries.Select(e => Gta6VehicleResize.Box(files[e.File], e.Flags, e.Kind)).ToList();
            var shift = manifest.Shift is [var x, var y, var z] ? new Vector3(x, y, z) : Vector3.Zero;
            if (manifest.LampMoves.Count > 0 || manifest.Size != 1 || manifest.Along != 1 || shift != Vector3.Zero)
                table = Gta6VehicleRegistry.MoveLights(table, id, manifest.LampMoves.ToDictionary(m => m.Key, m => new Vector3(m.Value[0], m.Value[1], m.Value[2])), false, said, manifest.Size, shift, manifest.Along);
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
File.WriteAllLines(Path.Combine(outFolder, "own-cars.txt"), list);
Console.WriteLine($"own.bin {own.Length:N0} bytes, {list.Count} lines, trailer {trailerSize}");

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
