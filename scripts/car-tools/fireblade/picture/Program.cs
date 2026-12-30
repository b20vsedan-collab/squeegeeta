using System.Runtime.InteropServices; using OpenSix.Core.Formats.Gta6;
// pic4 <game> <out> <size> <name>=<raw rgba> ... : a design's pictures added to a copy of the sticker file, each as a colour picture and a
// mask (R: 255 the design, 0 the bike's paint; G 255 and B 24 name the black of the palette for the edge between), 64-bit name and name+1.
// out: SQPIC1, the file's name, its size, the runs of bytes that differ, those past its end too.
const string file="ttdb_vehicles_loose_1_1.ttpf",other="ttdb_vehicles_loose_1_1.ttpf";
var (game,outp,size)=(args[0],args[1],int.Parse(args[2]));string src=$"{game}/data/ttdb/vehicles/{file}",tmp=outp+".ttpf";File.Copy(src,tmp,true);File.SetAttributes(tmp,FileAttributes.Normal);
using(var r=new BinaryReader(File.OpenRead(args[3])))
using(var o=File.Open(tmp,FileMode.Open,FileAccess.Write,FileShare.Read)){
 if(!r.ReadBytes(8).SequenceEqual("SQPIC1\0\0"u8.ToArray()) || System.Text.Encoding.ASCII.GetString(r.ReadBytes(64)).TrimEnd((char)0)!=file || r.ReadInt64()!=o.Length)throw new Exception("Sticker base mismatch");
 long oldRuns=r.ReadInt64();
 for(int j=0;j<oldRuns;j++){o.Position=r.ReadInt64();int n=checked((int)r.ReadInt64());if(n<0){long start=o.Position;long end=o.Length;byte[] buf=new byte[1<<20];
using var rd=File.Open(tmp,FileMode.Open,FileAccess.Read,FileShare.ReadWrite);
while(end>start){int count=(int)Math.Min(buf.Length,end-start);end-=count;rd.Position=end;rd.ReadExactly(buf,0,count);o.Position=end-n;o.Write(buf,0,count);}continue;}
var bytes=r.ReadBytes(n);if(bytes.Length!=n)throw new EndOfStreamException();o.Write(bytes);}
}
var like=Gta6TexturePack.Open($"{game}/data/ttdb/vehicles/{other}").ShapeOf(0x13E05EA67884F5DB)!;
Gta6TextureShape Shape(byte dxgi)=>like with{Texture=like.Texture with{DxgiFormat=dxgi},A=like.A&~(0x7FUL<<35)|(ulong)dxgi<<35};
Console.WriteLine($"like {like.Texture} A {like.A:X16} -> {Shape(99).A:X16} {Shape(98).A:X16}");
var add=new List<(ulong,byte[],int,int)>();var shapes=new Dictionary<ulong,Gta6TextureShape>();
foreach(var a in args.Skip(4)){var p=a.Split('=',2);ulong id=Convert.ToUInt64(p[0],16);var s=File.ReadAllBytes(p[1]);size=(int)Math.Sqrt(s.Length/4);var c=new byte[s.Length];var m=new byte[s.Length];
 for(int i=0;i<s.Length;i+=4){c[i]=s[i+2];c[i+1]=s[i+1];c[i+2]=s[i];c[i+3]=255;m[i]=24;m[i+1]=255;m[i+2]=s[i+3];m[i+3]=255;}
 add.Add((id,c,size,size));shapes[id]=Shape(99);add.Add((id+1,m,size,size));shapes[id+1]=Shape(98);}
var before=Gta6TexturePack.Open(tmp);foreach(var (id,_,_,_) in add)if(before.Find(id)!=null)throw new Exception($"{id:X} is taken");
var stock=Gta6TexturePack.Open(src);
var prior=before.Textures.Where(t=>stock.Find(t.Hash)==null).ToDictionary(t=>t.Hash,t=>System.Security.Cryptography.SHA256.HashData(before.ReadTexture(t,"x",out _).Data));
foreach(var l in Gta6TexturePack.AddTextures(tmp,add,shapes:shapes))Console.WriteLine(l);
static long Start(string f){using var r=new BinaryReader(File.OpenRead(f));r.ReadBytes(16);return(long)(r.ReadUInt64()&0xFFFFFF)*256;}
// The table of blocks outgrew its room (4 rows a picture and as many for its mask): the data went down. One run (from, -by) says so, before the others: they are against the moved file.
long old=new FileInfo(src).Length,now=new FileInfo(tmp).Length,from=Start(src),by=Start(tmp)-from,mid=old+by;var runs=new List<(long At,long N)>();if(by>0)runs.Add((from,-by));
using(var a=File.OpenRead(src))using(var b=File.OpenRead(tmp)){var y=new byte[1<<20];var x=new byte[1<<20];for(long at=0;at<mid;at+=y.Length){int n=(int)Math.Min(y.Length,mid-at);b.ReadExactly(y,0,n);
 int low=(int)Math.Clamp(from+by-at,0,n);if(low>0){a.Position=at;a.ReadExactly(x,0,low);}if(n>low){a.Position=at+low-by;a.ReadExactly(x,low,n-low);}
 for(int i=0;i<n;i+=256){int k=Math.Min(256,n-i);if(x.AsSpan(i,k).SequenceEqual(y.AsSpan(i,k)))continue;if(runs.Count>0&&runs[^1].N>0&&runs[^1].At+runs[^1].N==at+i)runs[^1]=(runs[^1].At,runs[^1].N+k);else runs.Add((at+i,k));}}}
for(long at=mid;at<now;at+=8<<20)runs.Add((at,Math.Min(8<<20,now-at)));
using(var o=new BinaryWriter(File.Create(outp)))using(var n=File.OpenRead(tmp)){o.Write("SQPIC1\0\0"u8);var nm=new byte[64];System.Text.Encoding.ASCII.GetBytes(file).CopyTo(nm,0);o.Write(nm);o.Write(old);o.Write((long)runs.Count);foreach(var r in runs){o.Write(r.At);o.Write(r.N);if(r.N<0)continue;var b=new byte[r.N];n.Position=r.At;n.ReadExactly(b);o.Write(b);}}
var back=Gta6TexturePack.Open(tmp);foreach(var (id,_,_,_) in add){var t=back.ReadTexture(back.Find(id)!,"x",out var first);Console.WriteLine($"{id:X} {back.Find(id)} level {first} {t.Data.Length}");}
Console.WriteLine($"{runs.Count} runs, {runs.Where(r=>r.N>0).Sum(r=>r.N):N0} bytes, {old:N0} -> {now:N0}");

foreach(var (id,digest) in prior){
 var tex=back.ReadTexture(back.Find(id)!,"x",out _);
 if(!digest.SequenceEqual(System.Security.Cryptography.SHA256.HashData(tex.Data)))throw new Exception($"Changed {id:X}");
 Console.WriteLine($"Preserved {id:X}");
}
