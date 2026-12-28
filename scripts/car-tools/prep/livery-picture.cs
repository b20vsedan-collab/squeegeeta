using OpenSix.Core.Formats.Gta6; using OpenSix.Core.Imaging;
// picture <game> <raw rgb> <size> <id> <file> <out>: one full-colour livery picture in place, as the runs of bytes that change in the player's file
var (game,raw,size,id,file,outp)=(args[0],args[1],int.Parse(args[2]),Convert.ToUInt64(args[3],16),args[4],args[5]);
var rgb=File.ReadAllBytes(raw); var im=new byte[size*size*4]; for(int i=0;i<size*size;i++){im[i*4]=rgb[i*3+2];im[i*4+1]=rgb[i*3+1];im[i*4+2]=rgb[i*3];im[i*4+3]=255;}
string src=$"{game}/data/ttdb/vehicles/{file}",tmp=outp+".tmp";File.Copy(src,tmp,true);
var bc1=typeof(Gta6TexturePack).Assembly.GetType("OpenSix.Core.Imaging.Bc1Encoder")!.GetMethod("Encode")!;
var t=Gta6TexturePack.Open(src).Find(id)!;var levels=new List<byte[]>();int w=size;
for(int l=0;l<t.Levels;l++){levels.Add((byte[])bc1.Invoke(null,[im,w,w,0])!);if(w>1){int h=w/2;var s=new byte[h*h*4];for(int y=0;y<h;y++)for(int x=0;x<h;x++)for(int c=0;c<4;c++){double v=0;foreach(var (a,b) in new[]{(0,0),(1,0),(0,1),(1,1)})v+=Math.Pow(im[((2*y+b)*w+2*x+a)*4+c]/255.0,2.2);s[(y*h+x)*4+c]=(byte)Math.Round(Math.Pow(v/4,1/2.2)*255);}im=s;w=h;}}
var runs=new List<(long Offset,long Length)>();Gta6TexturePack.ReplaceTextureBlocks(tmp,id,levels,runs);
using(var o=new BinaryWriter(File.Create(outp)))using(var n=File.OpenRead(tmp)){o.Write("SQPIC1\0\0"u8);var nm=new byte[64];System.Text.Encoding.ASCII.GetBytes(file).CopyTo(nm,0);o.Write(nm);o.Write(new FileInfo(src).Length);o.Write((long)runs.Count);foreach(var r in runs){o.Write(r.Offset);o.Write(r.Length);var b=new byte[r.Length];n.Position=r.Offset;n.ReadExactly(b);o.Write(b);}}
var back=Gta6TexturePack.Open(tmp);var tex=back.ReadTexture(back.Find(id)!,"x",out _);
Console.WriteLine($"{runs.Count} runs, {runs.Sum(r=>r.Length)} bytes; reads back {tex.Data.AsSpan(0,levels[0].Length).SequenceEqual(levels[0])}");
