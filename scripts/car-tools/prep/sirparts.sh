# The SiR's parts as the game's: each on a game part that has working lamps, its bones under the names needed.
cd D:/GTA6/Squeegeeta/squeegeeta-data/car-tools; W=D:/GTA6/Squeegeeta/squeegeeta-data/car-tools; export OPENSIX_DATA_FOLDER=$W/data OPENSIX_PAINT_AREAS=0,1,2,3,5,59,60,61,62,65,66,69,71,96,136; O=work/sirparts/out; mkdir -p $O
PY="C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe"
"$PY" prep/mkdamage.py work/crx88/out/made_blista2_hi.streams work/bones88.txt work/sirparts/body.dmg 0,0,0 bodyshell chassis; "$PY" prep/mkdamage.py work/crx88/out/made_blista2_hi.streams work/bones88.txt work/sirparts/hood.dmg 0,.72777,.38621 bonnet_mesh
one() { OPENSIX_PART_DAMAGE=$W/work/sirparts/$1.dmg nice -n 19 opensix-new/opensix.exe gta6 vehicle-body $2 $3$6 work/sirparts/$4 $O/$5$6 --game D:/GTA6 --rename "$7" --streams $O/$5$6.streams --obj $O/$5$6.obj > $O/$5$6.log 2>&1; }
f=blista2_dmg_mod_bumper_f_003; r=blista2_dmg_mod_bumper_r_003
for e in _hi _mid ""; do one body cars_compact $f sirfront $f "$e" "dmg_splitter=headlight_l_mod,indicator_lf1_mod=indicator_lf_mod,indicator_lf1_glass_mod=headlight_r_mod,indicator_rf1_mod=indicator_rf_mod,indicator_rf1_glass_mod=x_rf" & one body cars_compact $r sirrear $r "$e" "platelight1_mod=taillight_l_mod,platelight1_glass_mod=brakelight_l_mod,platelight_mod=taillight_r_mod,platelight_glass_mod=brakelight_r_mod" & one hood cars_compact blista2_bonnet_01 sirhood blista2_bonnet_01 "$e" "blista2_bonnet_01=blista2_bonnet_01" & done; wait
grep -hE "^flags|rror|xception|read back LOD 0" $O/*.log
"$PY" - <<'P'
# The part's own centre and size in the file's head: they were the game's part's, and the game leaves out what it thinks is out of sight.
import struct,glob
for f in glob.glob('work/sirparts/out/*.bin'):
    b=bytearray(open(f,'rb').read()); P=lambda i:struct.unpack_from('<Q',b,i)[0]&0xFFFFFFF; d=P(0x18); s=struct.unpack_from('<4f',b,d+0x20); was=struct.unpack_from('<4f',b,0x80)
    b[0x60:0x6C]=struct.pack('<3f',*s[:3]); b[0x80:0x90]=struct.pack('<4f',*s); open(f,'wb').write(b); print('SPHERE',f.split('out')[-1][1:],[round(x,2) for x in was],'->',[round(x,2) for x in s])
P
python -I - <<'P'
import re
def J(t):
    h=0
    for c in t.lower().encode(): h=(h+c)&0xffffffff; h=(h+(h<<10))&0xffffffff; h^=h>>6
    h=(h+(h<<3))&0xffffffff; h^=h>>11; return (h+(h<<15))&0xffffffff
N='bumper_f,plate_f,headlightcase_lf,headlightcase_rf,wing_lf,wing_rf'+''.join(f',{a}_{b},{a}_{b}_glass' for a,b in (('headlight','l'),('headlight','r'),('indicator','lf'),('indicator','rf')))
R='bumper_r'+''.join(f',{a}_{b},{a}_{b}_glass' for a,b in (('taillight','l'),('taillight','r'),('brakelight','l'),('brakelight','r'),('reversinglight','l'),('reversinglight','r')))+',indicator_lr,indicator_lr_glass,indicator_rr,indicator_rr_glass'
L=[f"part {n}{e} ../sirparts/out/{n}{e}.bin {re.search(r'^flags (\w+)', open(f'work/sirparts/out/{n}{e}.log').read(), re.M).group(1)}" for n in ('blista2_dmg_mod_bumper_f_003','blista2_dmg_mod_bumper_r_003','blista2_bonnet_01') for e in ('_hi','_mid','')]
L+=['attach 0F05305E E7A4B1F5 D418625E','attach D075D6F9 8D48FD33 D418625E','model 81F5A1C7 0F05305E E7A4B1F5','model 302FB02D D075D6F9 D418625E','kit 2A8A66D2 %08X,431ED2D5'%J('blista2_spoiler_histr_04'),'hide 0F05305E '+N,'hide D075D6F9 '+R,'label 04B3CE25 SIR Front End','label 511F577B SIR Rear Bumper + Tail Lights']
open('work/crx88/crx88.parts','w',newline='\n').write('\n'.join(L)+'\n')
P
