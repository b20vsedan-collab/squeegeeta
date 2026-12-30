from pathlib import Path
import json,os,re
d=Path('fbshop')
s=(Path(os.environ['T'])/'work/vinfo/sfb1000_vehicleinfo.xml').read_text()
items=json.load(open(d/'items.json'))
moves={};mod=[]
for k,n,b,h in items:
 if not n.startswith('sfb1000_'):continue
 cfg=None
 if 'mirror_' in n:
  cfg=dict(at=[0,.67,.41],by=[0,-.017,-.008])
  if n.endswith('_01'):cfg=dict(at=[0,0,0],by=[0,.69,.25],scale=[.001]*3)
  if 'base_' in n:mod.append(f'hide {k} '+','.join(h+['mirrorglass_'+n[15]]))
 if 'fairing_r' in n:
  cfg=dict(by=[0,-.007,.024])
  if n.endswith('_03'):cfg=dict(by=[0,-.65,.34],scale=[.001]*3)
 if 'fuel_tank' in n:cfg=dict(by=[0,-.044,-.031])
 if 'exhaust' in n:cfg=dict(at=[0,-.16,-.32],tilt=-6,by=[.004,-.004,.005])
 if 'wind' in n:cfg=dict(by=[0,-.005,0],scale=[1.04,1,1])
 if 'handguard' in n:cfg=dict(by=[.018 if '_l_' in n else -.018,.017,-.03])
 if 'seat_' in n:
  cfg=dict(by=[0,-.45,.28],scale=[.001]*3);mod.append('hide '+k+' exhaust_2')
 if cfg:moves[n]=cfg
mod.extend(['label 35A6E04C Mirror Delete','label 87037908 Plate Delete'])
curated=[];blank=[]
for block in s.split('<Item type="UNK_TYPE_0x44CC9D8C">')[1:]:
 b=block.split('    </Item>')[0];key,rec,_,_,group=re.findall('>0x(.*?)<',b)[:5]
 use=group=='37934520'
 (curated if use else blank).append(rec)
 for row in s.split('<Item type="UNK_TYPE_0x0CAEF606">')[1:]:
  row=row.split('    </Item>')[0]
  if '0x'+key+'<' in row:
   lab=re.search('73B59518>0x(.*?)<',row)
   if lab:mod.append('label '+lab[1]+(' Fireblade' if use else ' OEM'))
assert len(curated)==6 and len(blank)==12
(d/'palette.txt').write_text(' '.join([v+'=5351464952454240' for v in curated]+[v+'=5351464952454250' for v in blank]))
(d/'move.json').write_text(json.dumps(moves,indent=1))
for l in (d/'stockparts/list.txt').read_text().splitlines():
 n,_,flags,kind=l.split()
 if re.sub('_(mid|hi)$','',n) in moves:mod.append(f'part {n} parts/{n}.bin {int(flags,16):016X}')
(d/'fireblade.parts').write_text('\n'.join(dict.fromkeys(mod))+'\n')
print(len(moves),mod[:10])
for pair in ['7B169DE9 038B3444','1EE76471 8D9CE171','AD2100E6 279692BC','0EABF66C F9C5B06D']:
 with (d/'fireblade.parts').open('a') as out:print('liverydrop',pair,file=out)
