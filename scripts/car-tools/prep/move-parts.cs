using System.Numerics; using System.Text.Json; using OpenSix.Core.Formats.Gta6;
var root="./"; var J=JsonDocument.Parse(File.ReadAllText(root+"test/bike/move2.json")).RootElement;
foreach (var l in File.ReadAllLines(root+"test/bike/stockparts/list.txt")) { var w=l.Split(' ',StringSplitOptions.RemoveEmptyEntries); var name=w[0]; var stem=name.EndsWith("_mid")?name[..^4]:name.EndsWith("_hi")?name[..^3]:name;
  if (!J.TryGetProperty(stem,out var m)) continue;
  Vector3 V(string k,Vector3 d)=>m.TryGetProperty(k,out var a)?new(a[0].GetSingle(),a[1].GetSingle(),a[2].GetSingle()):d;
  var at=V("at",default);var by=V("by",default);var sc=V("scale",Vector3.One);float t=m.TryGetProperty("tilt",out var tl)?tl.GetSingle()*MathF.PI/180:0;bool tidy=m.TryGetProperty("tidy",out _);
  Vector3 F(Vector3 p){var q=p-at;q=new Vector3(q.X,q.Y*MathF.Cos(t)-q.Z*MathF.Sin(t),q.Y*MathF.Sin(t)+q.Z*MathF.Cos(t))*sc+at+by;if(tidy&&q.Y<-.86f)q=new(Math.Clamp(q.X,-.065f,.065f),Math.Max(q.Y,-.955f),Math.Max(q.Z,.325f));return q;}
  var data=File.ReadAllBytes(root+$"test/bike/stockparts/{name}.bin");ulong flags=Convert.ToUInt64(w[2],16);uint kind=uint.Parse(w[3]);
  try { var pos=Gta6MeshReshape.ReadPositions(data,flags,kind);var to=pos.Select(l=>l.Select(g=>g.Select(F).ToArray()).ToArray()).ToArray();
  var o=Gta6MeshReshape.WithPositions(data,flags,kind,to);var back=Gta6MeshReshape.ReadPositions(o,flags,kind);float worst=0;for(int a=0;a<to.Length;a++)for(int b=0;b<to[a].Length;b++)for(int c=0;c<to[a][b].Length;c++)worst=Math.Max(worst,Vector3.Distance(back[a][b][c],to[a][b][c]));
  File.WriteAllBytes(root+$"cbr-v2/parts/{name}.bin",o);Console.WriteLine($"{name} {data.Length}->{o.Length} worst {worst*1000:F2} mm"); } catch(Exception e){Console.WriteLine($"{name} FAILED {e.Message}");}
}
