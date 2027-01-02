using System.Runtime.InteropServices; using OpenSix.Core.Formats.Gta6;
// (A file .idx is an index picture itself, for a design in the player's own colours: R 128, G 0, B 8 + 16 x the colour's number.)
// (A picture smaller than <size> gets no mask: it goes with another design's.)
// pic4 <game> <out> <size> <name>=<raw rgba> ... : a design's pictures added to a copy of the sticker file, each as a colour picture and a
// mask (R: 255 the design, 0 the bike's paint; G 255 and B 24 name the black of the palette for the edge between), 64-bit name and name+1.
// out: SQPIC1, the file's name, its size, the runs of bytes that differ, those past its end too.
const string file="ttdb_vehicles_loose_1_1.ttpf",other="ttdb_vehicles_loose_1_1.ttpf";
var (game,outp,size)=(args[0],args[1],int.Parse(args[2]));string src=$"{game}/data/ttdb/vehicles/{file}",tmp=outp+".ttpf";File.Copy(src,tmp,true);File.SetAttributes(tmp,FileAttributes.Normal);
var like=Gta6TexturePack.Open($"{game}/data/ttdb/vehicles/{other}").ShapeOf(0x13E05EA67884F5DB)!;
// (.idx4: the same, kept at its full 4096. Smooth it first: smooth-designs.py.)
// The player's own colours: 2048 like the game's own index pictures. Every second dot, never a mix: the dots are numbers.
var half=Gta6TexturePack.Open(src).ShapeOf(0x000DD1F79FD7DF89)!;
static byte[] Half(byte[] s,int side){var o=new byte[s.Length/4];for(int y=0;y<side/2;y++)for(int x=0;x<side/2;x++)Array.Copy(s,(y*2*side+x*2)*4,o,(y*side/2+x)*4,4);return o;}
Gta6TextureShape Shape(byte dxgi)=>like with{Texture=like.Texture with{DxgiFormat=dxgi},A=like.A&~(0x7FUL<<35)|(ulong)dxgi<<35};
var add=new List<(ulong,byte[],int,int)>();var shapes=new Dictionary<ulong,Gta6TextureShape>();
// One colour all over: a small picture of the kind the game loads whole (64 x 64, no streamed parts). As a big one it crashed the game's streaming.
var little=Gta6TexturePack.Open(src).Textures.Where(t=>t.Width==64&&t.Height==64&&t.DxgiFormat==98&&t.Dimension==1&&t.Depth==1&&!t.IsArray).Select(t=>Gta6TexturePack.Open(src).ShapeOf(t.Hash)!).First(s=>(s.A>>32&7)==0);
Gta6TextureShape Little(byte dxgi)=>little with{Texture=little.Texture with{DxgiFormat=dxgi},A=little.A&~(0x7FUL<<35)|(ulong)dxgi<<35};
void Add(ulong id,byte[] px,int side,byte dxgi){bool one=true;for(int i=4;i<px.Length&&one;i+=4)one=px[i]==px[0]&&px[i+1]==px[1]&&px[i+2]==px[2];
 if(one){add!.Add((id,px[..(64*64*4)],64,64));shapes![id]=Little(dxgi);Console.WriteLine($"{id:X} one colour");}else{add!.Add((id,px,side,side));shapes![id]=side==2048&&dxgi==98?half:Shape(dxgi);}}
Console.WriteLine($"like {like.Texture} A {like.A:X16} -> {Shape(99).A:X16} {Shape(98).A:X16}");

foreach(var a in args.Skip(3)){var p=a.Split('=',2);ulong id=Convert.ToUInt64(p[0],16);var s=File.ReadAllBytes(p[1]);int side=(int)Math.Sqrt(s.Length/4);bool flat=side<size;var c=new byte[s.Length];var m=new byte[s.Length];
 for(int i=0;i<s.Length;i+=4){c[i]=s[i+2];c[i+1]=s[i+1];c[i+2]=s[i];c[i+3]=255;m[i]=24;m[i+1]=255;m[i+2]=s[i+3];m[i+3]=255;}
 if(p[1].EndsWith(".idx")||p[1].EndsWith(".idx4")){if(side==4096&&p[1].EndsWith(".idx")){c=Half(c,side);side=2048;}Add(id,c,side,98);continue;}
 Add(id,c,side,99);if(flat)continue;Add(id+1,m,size,98);}
var before=Gta6TexturePack.Open(src);foreach(var (id,_,_,_) in add)if(before.Find(id)!=null)throw new Exception($"{id:X} is taken");
foreach(var l in Gta6TexturePack.AddTextures(tmp,add,shapes:shapes))Console.WriteLine(l);
// The game keeps at most 1024 pages (4 MB) in one block, in every file it has. A larger one of ours is the best suspect for the 636's crash: opensix-blocks.patch makes them right.
{using var r=new BinaryReader(File.OpenRead(tmp));r.ReadInt32();int n=r.ReadInt32();r.ReadUInt64();long last=0;for(int i=0;i<n;i++){long page=(long)(r.ReadUInt64()>>30)&0x3FFFFF;if(page-last>1024)throw new Exception($"a block of {page-last} pages: build OpenSix with opensix-blocks.patch");last=page;}}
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
