// The name, kind and flags of every entry the packs' lines are for: names <game> <folder for the game's own tables> <lines.txt>... See docs/friend-packs.md.
// To build: a console project (net10.0, implicit usings) with a reference to OpenSix.Core.dll. OPENSIX_DATA_FOLDER: where `squeecars keys` put the names.
using OpenSix.Core.Archives.Rpf9;
var keys = Rpf9Keys.Load(Rpf9Keys.DefaultFile); var want = new HashSet<(string, int)>(); var arch = new Dictionary<string, HashSet<string>>(); var said = new HashSet<string>();
foreach (var f in args.Skip(2)) foreach (var l in File.ReadAllLines(f)) { var p = l.Split('\t', 3); if (p.Length < 3) continue; var r = Rpf9Redirect.Parse(p[2]); var id = r.ArchiveId.ToString("X16"); want.Add((id, r.RecordAt)); if (!arch.ContainsKey(p[0])) arch[p[0]] = new(); arch[p[0]].Add(id); }
foreach (var (n, ids) in arch)
{
    using var outer = Rpf9Archive.Open(Path.Combine(args[0], n + ".rpf"), keys, Rpf9Names.Shared());
    foreach (var e in outer.Entries.Where(e => e.IsArchive))
    {
        Rpf9Archive a; try { a = outer.OpenNested(e); } catch { continue; }
        using (a)
        {
            var id = a.Header.ArchiveId.ToString("X16"); if (!ids.Contains(id)) continue;
            foreach (var x in a.Entries.Where(x => !x.IsArchive))
            {
                int at; try { at = a.TablePlace(x).RecordAt; } catch { continue; }
                var line = $"{id}\t{at:X}\t{x.Path}\t{x.Flags & 0xFF}\t{(x.IsResource ? x.ResourceFlags.Value.ToString("X16") : "-")}\t{x.NameHash:X16}\t{n}.rpf\t{e.NameHash:X16}";
                if (!want.Contains((id, at)) || !said.Add(line)) continue;
                Console.WriteLine(line); if ((x.Flags & 0xFF) == 11) File.WriteAllBytes(Path.Combine(args[1], $"{x.NameHash:X16}.stock"), a.Extract(x));
            }
        }
    }
}
