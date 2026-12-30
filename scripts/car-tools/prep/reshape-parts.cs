// reshape-parts dump <list> <folder>          every vertex of each part, as floats, in the file's own order (.pos), and its bones (.bones)
// reshape-parts write <list> <folder> <out>   the same files with the positions (.new) and bones (.bonesnew) a script made of them; size and flags stay
// list: name, file, flags, kind. The script writes the part's centre and sphere itself (file +60 and +80, drawable +20). Reference OpenSix.Core.
using System.Numerics; using System.Text.Json; using OpenSix.Core.Formats.Gta6; using OpenSix.Core.Formats.Gta6.Port;
foreach (var l in File.ReadAllLines(args[1]))
{
    var w = l.Split(' ', StringSplitOptions.RemoveEmptyEntries);
    var (name, flags, kind, data, stem) = (w[0], Convert.ToUInt64(w[2], 16), uint.Parse(w[3]), File.ReadAllBytes(w[1]), args[2] + "/" + w[0]);
    try
    {
        var pos = Gta6MeshReshape.ReadPositions(data, flags, kind); var res = new Gta6Resource(data, flags);
        long drawable = kind == Gta6DrawableFile.FragmentKind ? res.PointerAt(0x18) : 0, head = res.PointerAt(drawable + 0x18);
        var skeleton = head > 0 ? Gta6Skeleton.Read(res, head) : null;
        if (args[0] == "dump")
        {
            using (var o = new BinaryWriter(File.Create(stem + ".pos")))
                foreach (var p in pos.SelectMany(a => a).SelectMany(b => b)) { o.Write(p.X); o.Write(p.Y); o.Write(p.Z); }
            File.WriteAllText(stem + ".bones", JsonSerializer.Serialize(skeleton == null ? [] : skeleton.ToSkeleton().Bones.Select((b, i) =>
                (object)new object[] { skeleton.Bones[i].Name, b.Global.Translation.X, b.Global.Translation.Y, b.Global.Translation.Z }).ToArray()));
            continue;
        }
        using var r = new BinaryReader(File.OpenRead(stem + ".new"));
        var to = pos.Select(a => a.Select(b => b.Select(_ => new Vector3(r.ReadSingle(), r.ReadSingle(), r.ReadSingle())).ToArray()).ToArray()).ToArray();
        if (r.BaseStream.Position != r.BaseStream.Length) throw new Exception("another number of vertices");
        var made = Gta6MeshReshape.WithPositions(data, flags, kind, to); var back = Gta6MeshReshape.ReadPositions(made, flags, kind);
        float worst = to.SelectMany(a => a).SelectMany(b => b).Zip(back.SelectMany(a => a).SelectMany(b => b)).Max(x => Vector3.Distance(x.First, x.Second)); int moved = 0;
        if (skeleton != null)
        {
            var want = JsonDocument.Parse(File.ReadAllText(stem + ".bonesnew")).RootElement.EnumerateArray().Select(x => new Vector3(x[1].GetSingle(), x[2].GetSingle(), x[3].GetSingle())).ToArray();
            res = new Gta6Resource(made, flags); var global = skeleton.ToSkeleton(); var was = global.Bones.Select(b => b.Global.Translation).ToArray();
            var patch = (byte[])made.Clone(); long l0 = res.PointerAt(head + 0x28), l1 = res.PointerAt(head + 0x30), l2 = res.PointerAt(head + 0x38);
            var move = typeof(Gta6VehicleBody).GetMethod("MoveBones", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Static)!;
            foreach (var b in skeleton.Bones)
            {
                var parent = b.Parent >= 0 ? want[b.Parent] - was[b.Parent] : default; var rest = want[b.Index] - was[b.Index] - parent;
                if (rest.Length() < 1e-6f) continue;
                move.Invoke(null, [res, patch, l0, l1, l2, skeleton, global, new List<Gta6Bone> { b }, rest, parent]); moved++;
            }
            if (moved > 0)
            {
                Gta6Skeleton.Sign(res, patch, head); made = patch; var now = Gta6Skeleton.Read(new Gta6Resource(made, flags), head)!.ToSkeleton();
                for (int i = 0; i < was.Length; i++) if (Vector3.Distance(now.Bones[i].Global.Translation, want[i]) > 1e-4f) throw new Exception("bone off: " + skeleton.Bones[i].Name);
            }
        }
        File.WriteAllBytes(args[3] + "/" + name + ".bin", made); Console.WriteLine($"{name} worst {worst * 1000:F2} mm, bones {moved}");
    }
    catch (Exception e) { Console.WriteLine($"{name} FAILED {e.Message} {e.InnerException?.Message}"); }
}
