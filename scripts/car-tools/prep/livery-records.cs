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
foreach(var a in args.Skip(4)){var p=a.Split('=');int into=Record(Convert.ToUInt32(p[0],16));
 // <record>=~<index picture>: one whose colours the player picks. It stays as it is but for that picture; the game's pattern of scales under it goes, and its own logos.
 if(p[1][0]=='~'){BinaryPrimitives.WriteUInt64LittleEndian(data.AsSpan(into+16),Convert.ToUInt64(p[1][1..],16));BinaryPrimitives.WriteUInt64LittleEndian(data.AsSpan(into+24),0);
  if(BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(into+8))==0x8F7EB896EFF2D002)BinaryPrimitives.WriteUInt64LittleEndian(data.AsSpan(into+8),0x790E7AE74F998CD9);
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

