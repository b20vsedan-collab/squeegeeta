using System.Numerics; using System.Text.Json; using OpenSix.Core.Formats.Gta6;
var root=Directory.GetCurrentDirectory()+Path.DirectorySeparatorChar; var J=JsonDocument.Parse(File.ReadAllText(root+"fbshop/move.json")).RootElement;
foreach (var l in File.ReadAllLines(root+"fbshop/stockparts/list.txt")) { var w=l.Split(' ',StringSplitOptions.RemoveEmptyEntries); var name=w[0]; var stem=name.EndsWith("_mid")?name[..^4]:name.EndsWith("_hi")?name[..^3]:name;
  if (!J.TryGetProperty(stem,out var m)) continue;
  Vector3 V(string k,Vector3 d)=>m.TryGetProperty(k,out var a)?new(a[0].GetSingle(),a[1].GetSingle(),a[2].GetSingle()):d;
  var at=V("at",default);var by=V("by",default);var sc=V("scale",Vector3.One);float t=m.TryGetProperty("tilt",out var tl)?tl.GetSingle()*MathF.PI/180:0;
  // slim: the muffler thinner round its own middle line ([y,x,z] rows, front to back) and lower, from the joint back
  float[][]? slim=m.TryGetProperty("slim",out var sl)?sl.EnumerateArray().Select(r=>r.EnumerateArray().Select(x=>x.GetSingle()).ToArray()).ToArray():null;float thin=m.TryGetProperty("thin",out var th)?th.GetSingle():1,drop=m.TryGetProperty("drop",out var dp)?dp.GetSingle():0;
  Vector3 F(Vector3 p){var q=p-at;q=new Vector3(q.X,q.Y*MathF.Cos(t)-q.Z*MathF.Sin(t),q.Y*MathF.Sin(t)+q.Z*MathF.Cos(t))*sc+at+by;if(slim!=null){float w=Math.Clamp((-.42f-q.Y)/.12f,0,1);w=w*w*(3-2*w);int n=0;while(n<slim.Length-2&&q.Y<slim[n+1][0])n++;float k=Math.Clamp((q.Y-slim[n][0])/(slim[n+1][0]-slim[n][0]),0,1),cx=slim[n][1]+(slim[n+1][1]-slim[n][1])*k,cz=slim[n][2]+(slim[n+1][2]-slim[n][2])*k,f=1-w*(1-thin);q.X=cx+(q.X-cx)*f;q.Z=cz+(q.Z-cz)*f-drop*w+.02f*Math.Clamp((-.72f-q.Y)/.18f,0,1);}return q;}
  var data=File.ReadAllBytes(root+$"fbshop/stockparts/{name}.bin");ulong flags=Convert.ToUInt64(w[2],16);uint kind=uint.Parse(w[3]);
  try { var pos=Gta6MeshReshape.ReadPositions(data,flags,kind);var to=pos.Select(l=>l.Select(g=>g.Select(F).ToArray()).ToArray()).ToArray();
  var o=Gta6MeshReshape.WithPositions(data,flags,kind,to);var back=Gta6MeshReshape.ReadPositions(o,flags,kind);float worst=0;for(int a=0;a<to.Length;a++)for(int b=0;b<to[a].Length;b++)for(int c=0;c<to[a][b].Length;c++)worst=Math.Max(worst,Vector3.Distance(back[a][b][c],to[a][b][c]));
  // the part's own bones go with it: the flames come from its mod_exhaust bones, the plate hangs from mod_plate_r, lamps glow at theirs
  var res=new Gta6Resource(o,flags);long dr=kind==Gta6DrawableFile.FragmentKind?res.PointerAt(0x18):0,head=res.PointerAt(dr+0x18);
  if(head>0&&Gta6Skeleton.Read(res,head) is {} sk){var glob=sk.ToSkeleton();var was=glob.Bones.Select(b=>b.Global.Translation).ToArray();var patch=(byte[])o.Clone();
    long L0=res.PointerAt(head+0x28),L1=res.PointerAt(head+0x30),L2=res.PointerAt(head+0x38);var mb=typeof(OpenSix.Core.Formats.Gta6.Port.Gta6VehicleBody).GetMethod("MoveBones",System.Reflection.BindingFlags.NonPublic|System.Reflection.BindingFlags.Static)!;
    var want=was.Select((p,i)=>p.Length()<=2e-3f?p:m.TryGetProperty("flame",out var fl)&&sk.Bones[i].Name.StartsWith("mod_exhaust")?new Vector3(fl[0].GetSingle(),fl[1].GetSingle(),fl[2].GetSingle()):F(p)).ToArray();
    // each bone by what its parents have not moved it already
    var before=new Vector3[was.Length];int n=0;foreach(var b in sk.Bones){int i=b.Index;before[i]=b.Parent>=0?want[b.Parent]-was[b.Parent]:default;var d=want[i]-was[i];var rest=d-before[i];if(rest.Length()<1e-6f)continue;mb.Invoke(null,[res,patch,L0,L1,L2,sk,glob,new List<Gta6Bone>{b},rest,before[i]]);n++;}
    if(n>0){Gta6Skeleton.Sign(res,patch,head);o=patch;var now=Gta6Skeleton.Read(new Gta6Resource(o,flags),head).ToSkeleton();for(int i=0;i<was.Length;i++)if(Vector3.Distance(now.Bones[i].Global.Translation,want[i])>1e-4f)throw new Exception("bone off "+sk.Bones[i].Name);if(name.EndsWith("_hi"))Console.WriteLine("   bones "+string.Join(" ",sk.Bones.Where(b=>want[b.Index]!=was[b.Index]).Select(b=>$"{b.Name} {now.Bones[b.Index].Global.Translation:F3}")));}}
  File.WriteAllBytes(root+$"fbshop/parts/{name}.bin",o);Console.WriteLine($"{name} {data.Length}->{o.Length} worst {worst*1000:F2} mm"); } catch(Exception e){Console.WriteLine($"{name} FAILED {e.Message}");}
}
