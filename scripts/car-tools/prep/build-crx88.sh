# The '88 CRX with its SIR parts, to a pack: build-crx88.sh <out folder>
cd D:/GTA6/Squeegeeta/squeegeeta-data/car-tools; W=D:/GTA6/Squeegeeta/squeegeeta-data/car-tools; PY="C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe"
export BLENDER_USER_RESOURCES=$W/blender OPENSIX_DATA_FOLDER=$W/data
nice -n 10 "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --threads 8 -P prep/prepcar.py -- prep/crx88.py "$W/models/crx88/source/1988 Honda CR-X.glb" $W/mods/crx88/crx88.blend 2>&1 | grep -E "^SAVED|rror|NO MAT"
OPENSIX_PAINT_AREAS=0,1,2,3,5,59,60,61,62,69,71 OPENSIX_LIVERY_LAYOUT=$W/work/livery-blista2.json nice -n 10 opensix-new/opensix.exe gta6 vehicle-port $W/mods/crx88 --name crx88 --donor blista2 --display-name "CR-X" --make "Honda" --game D:/GTA6 --mods $W/no-mods --work $W/work/crx88 --pack-only > work/crx88/log.txt 2>&1 || { tail -3 work/crx88/log.txt; exit 1; }
dump/bin/Release/net10.0/dump.exe pack work/crx88/crx88.o6veh work/crx88/out > /dev/null
"$PY" work/tail.py; bash work/cut.sh | grep STEM; bash work/parts.sh | grep -iE "rror|xception"; rm -rf "$1"; bash work/pack-new.sh "$1" | grep -E "^part|crx88|differ|rror|own.bin"; ls -la "$1" | cut -c30-
