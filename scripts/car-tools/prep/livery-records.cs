using System.Buffers.Binary;
using OpenSix.Core.Archives.Rpf9;
using OpenSix.Core.Formats.Gta6;
using OpenSix.Core.Formats.Gta6.Port;
// livpack <packs folder> <key> <file joaat> <from record> <record>=<colour picture> ... : gives a model's painted designs their own
// pictures. Each named palette record (type B07176AB, 208 bytes) becomes the full-colour one's, with the picture and its mask (name + 1, or the one after a colon).
var game=Environment.GetEnvironmentVariable("GTA6_PACKS")??"packs.rpf";var folder=args[0];var who=args[1];var id=Convert.ToUInt32(args[2],16);
using var ar=Rpf9Archive.Open(game,Rpf9Keys.Load(Rpf9Keys.DefaultFile),Rpf9Names.Shared());
var nested=ar.Entries.Single(e=>e.IsArchive&&e.NameHash==Rpf9Names.Hash(Gta6VehicleMetadata.NestedPath));
using var inner=ar.OpenNested(nested);var file=inner.EntriesByJoaat()[id];var data=inner.Extract(file);ulong flags=file.ResourceFlags!.Value;
var block=Gta6Pso.LoadResource(data,flags).Blocks.Single(b=>b.TypeHash==0xB07176AB);
int Record(uint h)=>Enumerable.Range(0,block.Length/208).Select(k=>block.Offset+8+k*208).Single(i=>BinaryPrimitives.ReadUInt32LittleEndian(data.AsSpan(i))==h);
int from=Record(Convert.ToUInt32(args[3],16));
foreach(var a in args.Skip(4)){var p=a.Split('=');
 // id<paint ID>=<other ID>: that number of the model's gets the other's own material (12 bytes a number, and its place in the common list), so faces can have a colour no respray reaches.
 if(p[0].StartsWith("id")){int to_=int.Parse(p[0][2..]),of=int.Parse(p[1].Split(':')[0]);bool bare=p[1].EndsWith(":bare"); // :bare = this model's list of places is empty (Carbon RS), the table alone says it
  var tables=Enumerable.Range(0,data.Length/4-768).Select(k=>k*4).Where(k=>BinaryPrimitives.ReadUInt32LittleEndian(data.AsSpan(k+4))==0xBBE2B9FD&&Enumerable.Range(0,256).All(n=>BinaryPrimitives.ReadUInt32LittleEndian(data.AsSpan(k+12*n+4))==0xBBE2B9FD)&&Enumerable.Range(0,256).Count(n=>BinaryPrimitives.ReadUInt32LittleEndian(data.AsSpan(k+12*n+8))!=0xE4DF46D5)<8).ToList();
  // (Some donors have more numbers right behind the 256: one long run, whose beginning is the table.)
  if(tables.Count==0||tables[^1]-tables[0]!=12*(tables.Count-1))throw new Exception($"{tables.Count} paint tables");int table=tables[0];
  uint Of(int n)=>BinaryPrimitives.ReadUInt32LittleEndian(data.AsSpan(table+12*n));ushort At(int k,int n)=>BinaryPrimitives.ReadUInt16LittleEndian(data.AsSpan(k+2*n));
  // The places: 256 short numbers, the same for the same material and another for another.
  ulong Row(int n)=>BinaryPrimitives.ReadUInt32LittleEndian(data.AsSpan(table+12*n+8))|(ulong)Of(n)<<32; // (the Carbon RS has one number with a third value of its own)
  var places=Enumerable.Range(0,data.Length/8-64).Select(k=>k*8).Where(k=>Enumerable.Range(0,256).All(n=>At(k,n)<8192)&&Enumerable.Range(0,256).Select(n=>(Row(n),At(k,n))).Distinct().Count()==Enumerable.Range(0,256).Select(Row).Distinct().Count()&&Enumerable.Range(0,256).Select(n=>At(k,n)).Distinct().Count()==Enumerable.Range(0,256).Select(Row).Distinct().Count()).ToList();
  if(bare){if(places.Count!=0)throw new Exception("it has a list of places");Console.WriteLine($"ID {to_}: {Of(to_):X8} -> {Of(of):X8}, no list of places");data.AsSpan(table+12*of,12).ToArray().CopyTo(data,table+12*to_);continue;}
  if(places.Count!=1)throw new Exception($"{places.Count} lists of places");
  Console.WriteLine($"ID {to_}: {Of(to_):X8} {At(places[0],to_)} -> {Of(of):X8} {At(places[0],of)}");
  data.AsSpan(table+12*of,12).ToArray().CopyTo(data,table+12*to_);BinaryPrimitives.WriteUInt16LittleEndian(data.AsSpan(places[0]+2*to_),At(places[0],of));continue;}
 int into=Record(Convert.ToUInt32(p[0],16));
 // <record>=~<index picture>: one whose colours the player picks. It stays as it is but for that picture; the game's pattern of scales under it goes, and its own logos.
 // <record>=~<index picture>@<other record>: with that one's colours too (which number is sprayed, picked, fixed), for a record whose picks reach nothing.
 if(p[1][0]=='~'){var c=p[1][1..].Split('@');if(c.Length>1)data.AsSpan(Record(Convert.ToUInt32(c[1],16))+4,196).ToArray().CopyTo(data,into+4);
  BinaryPrimitives.WriteUInt64LittleEndian(data.AsSpan(into+16),Convert.ToUInt64(c[0],16));BinaryPrimitives.WriteUInt64LittleEndian(data.AsSpan(into+24),0);
  if(BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(into+8)) is 0x8F7EB896EFF2D002 or 0x3C5A2849CB839E83 or 0x908F7F0A61B6ABD6)BinaryPrimitives.WriteUInt64LittleEndian(data.AsSpan(into+8),0x790E7AE74F998CD9);
  Console.WriteLine($"{p[0]} at {into}: {Convert.ToHexString(data.AsSpan(into,64))}");continue;}
 ulong pic=Convert.ToUInt64(p[1].Split(':')[0],16),mask=p[1].Contains(':')?Convert.ToUInt64(p[1].Split(':')[1],16):pic+1;data.AsSpan(from+4,196).ToArray().CopyTo(data,into+4);
 BinaryPrimitives.WriteUInt64LittleEndian(data.AsSpan(into+8),mask);BinaryPrimitives.WriteUInt64LittleEndian(data.AsSpan(into+16),0);BinaryPrimitives.WriteUInt64LittleEndian(data.AsSpan(into+24),pic);Console.WriteLine($"{p[0]} at {into}: {Convert.ToHexString(data.AsSpan(into,64))}");}
Gta6Pso.LoadResource(data,flags);{var o=inner.Extract(file);var ch=Enumerable.Range(0,o.Length).Where(i=>o[i]!=data[i]).ToList();Console.WriteLine($"{ch.Count} bytes differ, {ch[0]}..{ch[^1]}");}
var place=inner.TablePlace(file);var size=(int)(flags&0xFFFFFFF0);if(size!=data.Length)throw new Exception("resource size");
var (chain,streams)=Gta6AddonParts.Chain(data,flags,true);
if(streams.Count>place.Items.Length/8)throw new Exception("too many chunks");
long end=Rpf9Redirect.DataEnd(game),trailer=new FileInfo(game).Length-end,begin=end+131091424-trailer;
string binPath=Path.Combine(folder,"own-packs.bin");long to;
using(var bin=File.Open(binPath,FileMode.Open,FileAccess.ReadWrite)){
 bin.Position=bin.Length-trailer;to=begin+bin.Position;
 bin.Write(inner.ReadStored(file.Offset-16,16));bin.Write(chain);bin.Write(new byte[(16-bin.Position%16)%16]);
 using(var orig=File.OpenRead(game)){orig.Position=end;orig.CopyTo(bin);}bin.SetLength(bin.Position);
}
var record=new byte[Rpf9Archive.ResourceRecordSize];BinaryPrimitives.WriteUInt64LittleEndian(record,flags);
BinaryPrimitives.WriteUInt32LittleEndian(record.AsSpan(8),checked((uint)((16+chain.Length)/16)));
BinaryPrimitives.WriteUInt32LittleEndian(record.AsSpan(12),checked((uint)((to-nested.Offset)/16)));
BinaryPrimitives.WriteUInt32LittleEndian(record.AsSpan(16),file.Flags&0xFF);
var redirect=new Rpf9Redirect(inner.Header.ArchiveId,place.RecordAt,place.ChunkRowAt,record,place.Row[7],[.. streams.SelectMany(s=>Rpf9Redirect.ChunkItem(s.Inflated,s.Stored))]);
var lp=Path.Combine(folder,"own-packs.txt");var lines=File.ReadAllLines(lp).Where(l=>l.Split('\t')[0].Split('+').Contains(who)).DistinctBy(l=>l.Split('\t')[0]).ToArray();
File.AppendAllLines(lp,lines.Select(l=>l.Split('\t')[0]+"\t"+redirect.ToLine()));
Console.WriteLine($"{id:X8}: {lines.Length} mixes, {streams.Count} chunks, redirect {redirect.ToLine()}");

