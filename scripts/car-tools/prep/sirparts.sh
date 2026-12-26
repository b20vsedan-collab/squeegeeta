# The SiR's parts as the game's: each on a game part that has working lamps, its bones under the names needed.
cd D:/GTA6/Squeegeeta/squeegeeta-data/car-tools; W=D:/GTA6/Squeegeeta/squeegeeta-data/car-tools; export OPENSIX_DATA_FOLDER=$W/data OPENSIX_PAINT_AREAS=0,1,2,3,5,59,60,61,62,65,66,69,71; O=work/sirparts/out; mkdir -p $O
PY="C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe"
"$PY" prep/mkdamage.py work/crx88/out/made_blista2_hi.streams work/bones88.txt work/sirparts/body.dmg 0,0,0 bodyshell chassis; "$PY" prep/mkdamage.py work/crx88/out/made_blista2_hi.streams work/bones88.txt work/sirparts/hood.dmg 0,.72777,.38621 bonnet_mesh
one() { OPENSIX_PART_DAMAGE=$W/work/sirparts/$1.dmg nice -n 19 opensix-new/opensix.exe gta6 vehicle-body $2 $3$6 work/sirparts/$4 $O/$5$6 --game D:/GTA6 --rename "$7" --streams $O/$5$6.streams --obj $O/$5$6.obj > $O/$5$6.log 2>&1; }
for e in _hi _mid ""; do one body cars_muscle phoenix_dmg_mod_bumper_f_001 sirfront blista2_bumf_offr_04a "$e" "phoenix_dmg_mod_bumper_f_001=blista2_bumf_offr_04a" & one body cars_muscle tulip_dmg_mod_bumper_r_001 sirrear blista2_bumr_offr_02 "$e" "tulip_dmg_mod_bumper_r_001=blista2_bumr_offr_02,brakelight_l_glass_mod=indicator_lr_mod,brakelight_r_glass_mod=indicator_rr_mod" & one hood cars_muscle phoenix_dmg_mod_bumper_f_001 sirhood blista2_bonnet_01 "$e" "phoenix_dmg_mod_bumper_f_001=blista2_bonnet_01,headlightcase_lf_mod=xeadlightcase_lf_mod,headlight_hi_l_mod=xeadlight_hi_l_mod,headlight_hi_l_glass_mod=xeadlight_hi_l_glass_mod,headlight_l_mod=xeadlight_l_mod,headlight_l_glass_mod=xeadlight_l_glass_mod,headlightcase_rf_mod=xeadlightcase_rf_mod,headlight_hi_r_mod=xeadlight_hi_r_mod,headlight_hi_r_glass_mod=xeadlight_hi_r_glass_mod,headlight_r_mod=xeadlight_r_mod,headlight_r_glass_mod=xeadlight_r_glass_mod,indicator_lf_mod=xndicator_lf_mod,indicator_lf_glass_mod=xndicator_lf_glass_mod,indicator_rf_mod=xndicator_rf_mod,indicator_rf_glass_mod=xndicator_rf_glass_mod,mod_plate_f=xod_plate_f" & done; wait
grep -hE "^flags|rror|xception|read back LOD 0" $O/*.log
python -I - <<'P'
import re
N='bumper_f,plate_f,headlightcase_lf,headlightcase_rf,wing_lf,wing_rf'+''.join(f',{a}_{b},{a}_{b}_glass' for a,b in (('headlight','l'),('headlight','r'),('indicator','lf'),('indicator','rf')))
R='bumper_r'+''.join(f',{a}_{b},{a}_{b}_glass' for a,b in (('taillight','l'),('taillight','r'),('brakelight','l'),('brakelight','r'),('reversinglight','l'),('reversinglight','r'),('indicator','lr'),('indicator','rr')))
L=[f"part {n}{e} ../sirparts/out/{n}{e}.bin {re.search(r'^flags (\w+)', open(f'work/sirparts/out/{n}{e}.log').read(), re.M).group(1)}" for n in ('blista2_bumf_offr_04a','blista2_bumr_offr_02','blista2_bonnet_01') for e in ('_hi','_mid','')]
L+=['hide 90D2CA3B '+N,'hide B1859966 '+R,'label 9DAE7FEA SiR front end','label 24C05DAF SiR rear bumper and tail lights','label C23A2BF6 SiR hood']
open('work/crx88/crx88.parts','w',newline='\n').write('\n'.join(L)+'\n')
P
