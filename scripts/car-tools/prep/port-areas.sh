W=D:/GTA6/Squeegeeta/squeegeeta-data/car-tools; cd $W; export OPENSIX_DATA_FOLDER=$W/data BLENDER_USER_RESOURCES=$W/blender
A=0,1,2,3,5,59,60,61,62,69,71
one() { mkdir -p work/$2/out; OPENSIX_PAINT_AREAS=$6 OPENSIX_LIVERY_LAYOUT=$W/work/livery-$4.json nice -n 19 opensix-new/opensix.exe gta6 vehicle-port $W/mods/$1 --name $3 --donor $4 --display-name "$5" --make "Honda" --game D:/GTA6 --mods $W/no-mods --work $W/work/$2 --pack-only > work/$2/log.txt 2>&1; echo "$3: $(tail -1 work/$2/log.txt | cut -c1-200)"; dump/bin/Release/net10.0/dump.exe pack $W/work/$2/$3.o6veh $W/work/$2/out > /dev/null; }
one db8 db8 db8 chavosxs "Integra Type R" $A,4,63,64 & one fk8 fk8 civicfk8 sugoi "Civic Type R" $A,4,63,64 & one crx88 crx88 crx88 blista2 "CR-X" $A & wait
one crx-xml crx5 crxsir blista2 "CR-X SiR" $A
echo ALLDONE
