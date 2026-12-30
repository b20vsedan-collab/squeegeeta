using OpenSix.Core.Archives.Rpf9;
using OpenSix.Core.Hashing;
using OpenSix.Core.Formats.Gta6;
using OpenSix.Core.Formats.Gta6.Port;
var keys = Rpf9Keys.Load(Rpf9Keys.DefaultFile); var names = Rpf9Names.Shared();
string game = args[0], car = args[1], to = args[2]; Directory.CreateDirectory(to);
foreach (var rpf in new[] { "levels.rpf", "packs.rpf" })
{
    using var outer = Rpf9Archive.Open(Path.Combine(game, rpf), keys, names);
    foreach (var e in outer.Entries.Where(e => e.IsArchive))
    {
        var n = names.Find(e.NameHash ?? 0) ?? "?"; if (!n.Contains("vehicle")) continue;
        Rpf9Archive a; try { a = outer.OpenNested(e); } catch { continue; }
        using (a) foreach (var x in a.Entries)
        {
            var m = names.Find(x.NameHash ?? 0); if (m is null) continue; var s = m.Split('/')[^1];
            if (s != car && !s.StartsWith(car + "_")) continue; if(!x.IsResource) continue;
            var d = a.Extract(x); string box = "";File.WriteAllBytes(Path.Combine(to,s+".bin"),d);File.AppendAllText(Path.Combine(to,"list.txt"),$"{s} {x.NameHash:X} {x.ResourceFlags:X} {x.Flags & 255}\n");
            if (s.EndsWith("_hi")) try { ulong f = x.ResourceFlags!.Value; Gta6VehicleBody.WriteStreams(d, f, x.Flags & 0xFF, Path.Combine(to, s + ".streams")); } catch (Exception q) { box = q.GetType().Name + " " + q.Message[..Math.Min(80, q.Message.Length)]; }
            Console.WriteLine($"{n.Split('/')[^1]}\t{s}\t{d.Length}\t{box}");
        }
    }
}

