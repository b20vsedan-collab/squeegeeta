$t='D:\GTA6\Squeegeeta\squeegeeta-data\car-tools'
$env:OPENSIX_DATA_FOLDER="$t\data";$env:OPENSIX_LIVERY_PAINT="1";$env:OPENSIX_LIVERY_LAYOUT="$pwd\fbshop\layout.json";$env:OPENSIX_KEEP="bikedisc_f,bikedisc_r,hub_r,sprocket_mesh,chain_no_move,chain_skinbone,chain_spring,fuel_cap_mesh";$env:OPENSIX_KEEP_MOVE="fuel_cap_mesh:0:0,.104,.436:0,-.044,-.031:1"
& fbshop/tool/opensix.exe gta6 vehicle-port "$t\mods\fbarea\cbrrr_hi.yft" --name fireblade --donor sfb1000 --display-name CBR1000RR --make Honda --game D:/GTA6 --mods "$pwd\nomods" --work "$pwd\fbshop\build" --pack-only *> fbshop/port.log
