// Writes GTA V vehicle files (.yft, .ytd) as CodeWalker's XML with their textures as .dds, the form Sollumz reads
// without PyMateria. gtav2xml <folder or .rpf> <out>
using System.Text;
using CodeWalker.GameFiles;
Encoding.RegisterProvider(CodePagesEncodingProvider.Instance);
string source = Path.GetFullPath(args[0]), into = Path.GetFullPath(args[1]);
Directory.CreateDirectory(into);
foreach (var line in File.ReadLines(Path.Combine(AppContext.BaseDirectory, "names.txt"))) { JenkIndex.Ensure(line); JenkIndex.Ensure(line.ToLowerInvariant()); }
if (File.Exists(source))
{
    var rpf = new RpfFile(source, Path.GetFileName(source));
    rpf.ScanStructure(_ => { }, e => Console.WriteLine("ERROR " + e));
    Console.WriteLine($"archive: {rpf.Encryption}");
    void Walk(RpfFile f)
    {
        foreach (var e in f.AllEntries ?? new())
        {
            if (e is not RpfFileEntry file || !(e.NameLower.EndsWith(".yft") || e.NameLower.EndsWith(".ytd") || e.NameLower.EndsWith(".meta"))) continue;
            if (e.Path.Contains("vehiclemods")) { Console.WriteLine($"left out {e.Path}"); continue; }
            var data = f.ExtractFile(file) ?? throw new Exception($"{e.Path}: {f.LastError}");
            if (file is RpfResourceFileEntry r) data = ResourceBuilder.AddResourceHeader(r, ResourceBuilder.Compress(data));
            File.WriteAllBytes(Path.Combine(into, Path.GetFileName(e.Name)), data);
            Console.WriteLine($"{e.Path} {data.Length}");
        }
        foreach (var c in f.Children ?? new()) { Console.WriteLine($"in it: {c.Name} {c.Encryption}"); Walk(c); }
    }
    Walk(rpf);
}
else
    foreach (var f in Directory.EnumerateFiles(source, "*", SearchOption.AllDirectories))
        if (f.ToLowerInvariant() is var l && (l.EndsWith(".yft") || l.EndsWith(".ytd") || l.EndsWith(".meta"))) File.Copy(f, Path.Combine(into, Path.GetFileName(f)), true);
foreach (var f in Directory.GetFiles(into))
{
    string ext = Path.GetExtension(f).ToLowerInvariant(), textures = Path.Combine(into, Path.GetFileNameWithoutExtension(f));
    if (ext == ".yft")
    {
        Directory.CreateDirectory(textures);
        var y = new YftFile(); y.Load(File.ReadAllBytes(f));
        File.WriteAllText(f + ".xml", YftXml.GetXml(y, textures));
    }
    else if (ext == ".ytd")
    {
        Directory.CreateDirectory(textures);
        var y = new YtdFile(); y.Load(File.ReadAllBytes(f));
        File.WriteAllText(f + ".xml", YtdXml.GetXml(y, textures));
    }
    else continue;
    var xml = File.ReadAllText(f + ".xml");
    var unknown = System.Text.RegularExpressions.Regex.Matches(xml, "hash_[0-9A-F]{8}").Select(m => m.Value).Distinct().ToList();
    Console.WriteLine($"{Path.GetFileName(f)}: xml {xml.Length}, textures {Directory.GetFiles(textures).Length}, names not known {unknown.Count} {string.Join(" ", unknown.Take(8))}");
}
