from pathlib import Path
import struct,os,mmap
src=Path('D:/GTA6/data/ttdb/vehicles/ttdb_vehicles_loose_1_1.ttpf').read_bytes()
def apply(f):
 b=bytearray(src)
 with open(f,'rb') as r:
  r.seek(72);size,runs=struct.unpack('<qq',r.read(16));assert size==len(b)
  for _ in range(runs):
   off,n=struct.unpack('<qq',r.read(16))
   if n<0:b[off:off]=bytes(-n)
   else:b[off:off+n]=r.read(n)
  assert not r.read(1)
 return b
a=apply(Path(os.environ['T']).parent/'launcher/own-cars/own-picture.bin')
b=apply('fbshop/packs/own-picture.bin')
with open('fbshop/own-picture.bin.ttpf','rb') as f:assert b==mmap.mmap(f.fileno(),0,access=mmap.ACCESS_READ)
print('Staged sticker delta matches export')
