# Honda CR-X (1988, US) on blista2. Metres, front +y, driver's side -x, ground z 0.
def flat(shader, r, g, b, spec, **k): return dict(shader=shader, flat=(r, g, b), spec=spec, **k)
CAR = dict(scale=.4095, turn=True, textures='', skip=('Wheel', 'LicPlate01', 'LicPlate02', 'Taillights_Diffuser', 'Headlights_Diffuser', 'Blinker_Front_Diffuser', 'Taillights_AddStop_Diffuser', 'Windows_Side_BlackRegion', 'Lights_Lamps'),
    crease={'': None}, lower={'Interior_Seats': -.07}, squash={'Interior_Seats': (.26, .93)},
    collision=dict(file='D:/GTA6/Squeegeeta/squeegeeta-data/car-tools/work/crx5/honcrx91_hi_collision.json', move=(0, .005, .392), nose=(1.4, .87)),
    decimate={'Body_Bolts': .02, 'Body_Plastic': .3, 'Body': .5, 'Windows_Side_Black': .28, 'Windows_Side_Glass': .6, 'Window_Back_Rubber': .25, 'Taillights_Glass_Red': .8, 'Taillights_Reflector': .8, 'Headlights_Reflector': .3,
        'Headlights_Glass_White': .4, 'Window_Back_Glass': .4, 'Window_BackBot': .35, 'Window_Front': .5, 'Car_s_Bottom': .4, 'Doors_Handles': .5, 'Mirrors_Side': .4, 'Taillights_AddStop': .4, 'Keyholes': .2, 'Wippers_Black': .5, 'Bummper_Back_Lip': .4, 'Interior_Steering_wheel': .6, 'Taillights_Glass': .5, 'Blinker': .5},
    materials={
        'paint': flat('vehicle_paint1', 1, 1, 1, (1, 1)), 'plastic': flat('vehicle_mesh', .035, .035, .037, (.15, .25)), 'black': flat('vehicle_mesh', .02, .02, .02, (.1, .1)),
        'chrome': flat('vehicle_mesh', .7, .7, .7, (1, 1)), 'badge': flat('vehicle_mesh', .75, .75, .77, (1, .9)), 'lamp': flat('vehicle_lightsemissive', .8, .8, .8, (1, .9)),
        'lamp turn': flat('vehicle_lightsemissive', .8, .8, .79, (1, .9)), 'lamp side': flat('vehicle_lightsemissive', .8, .79, .8, (1, .9)),
        'cabin': flat('vehicle_paint1', .055, .057, .062, (.1, .2), id=113), 'card': flat('vehicle_paint1', .055, .057, .062, (.1, .2), id=113), 'dash': flat('vehicle_paint1', .035, .036, .04, (.12, .25), id=113), 'cloth': flat('vehicle_paint1', .075, .078, .088, (.05, .08), id=113), 'wheel': flat('vehicle_paint1', .025, .025, .027, (.2, .35), id=113),
        'reverse': flat('vehicle_mesh', .72, .72, .70, (.2, .6)),
        'glass': flat('vehicle_vehglass', .02, .02, .02, (1, 1)), 'glass dark': flat('vehicle_vehglass', .01, .01, .01, (1, 1)),
        'lens clear': flat('vehicle_decal', 1, 1, 1, (1, 1), see=.5), 'lens amber': flat('vehicle_decal', .9, .35, .02, (1, 1), see=.65), 'lens red': flat('vehicle_decal', .55, .01, .01, (1, 1), see=.7)},
    bones={'chassis': (0, 0, .5), 'bodyshell': (0, 0, .5), 'wheel_lf': (-.727, 1.155, .299), 'wheel_rf': (.727, 1.155, .299), 'wheel_lr': (-.727, -1.173, .299), 'wheel_rr': (.727, -1.173, .299),
        'hub_lf': (-.70, 1.155, .299), 'hub_rf': (.70, 1.155, .299), 'hub_lr': (-.70, -1.173, .299), 'hub_rr': (.70, -1.173, .299),
        'door_dside_f': (-.79, .64, .58), 'door_pside_f': (.79, .64, .58), 'bonnet': (0, .72, .86), 'boot': (0, -.80, 1.21), 'bumper_f': (0, 1.7, .42), 'bumper_r': (0, -1.7, .45),
        'seat_dside_f': (-.39, .04, .385), 'seat_pside_f': (.39, .04, .385), 'seat_base_lf': (-.39, -.07, .16), 'seat_base_rf': (.39, -.07, .16), 'chassis_dummy': (0, 0, .5), 'steeringwheel': (-.395, .34, .83),
        'headlight_l': (-.55, 1.63, .60), 'headlight_r': (.55, 1.63, .60), 'taillight_l': (-.70, -1.69, .725), 'taillight_r': (.70, -1.69, .725), 'brakelight_m': (0, -1.75, .96),
        'wing_lf': (-.758, 1.234, .576), 'wing_rf': (.758, 1.234, .576), 'exhaust': (-.58, -1.8, .33), 'engine': (0, 1.2, .6)},
    parents={'windscreen_r': 'boot', 'brakelight_m': 'boot', 'window_lf': 'door_dside_f', 'window_rf': 'door_pside_f'},
    hinges={'door_dside_f': ('z', -1.15, 0), 'door_pside_f': ('z', 0, 1.15), 'bonnet': ('x', 0, .9), 'boot': ('x', -1.2, 0)},
    panels=('door_dside_f', 'door_pside_f', 'bonnet', 'boot', 'bumper_f', 'bumper_r', 'windscreen', 'windscreen_r', 'window_lf', 'window_rf', 'window_lr', 'window_rr'))
MAT = {'Body_Bolts': 'plastic', 'Body_Plastic': 'plastic', 'Body': 'paint', 'Bummper': 'plastic', 'Car_s_Bottom': 'black', 'Doors': 'plastic', 'Exhaust': 'chrome', 'Fuel_Cap': 'paint', 'Interior_Seats': 'cloth', 'Interior_Backseats': 'cloth',
       'Interior_Panel': 'dash', 'Interior_Steering': 'wheel', 'Interior_Base': 'cabin', 'Keyholes': 'chrome', 'Logos': 'badge', 'Mirrors_Side_Glass': 'chrome', 'Mirrors_Side_Base': 'plastic', 'Taillights_AddStop_Body': 'plastic', 'Window': 'plastic', 'Wippers': 'plastic'}
def door(c): return 'door_%s_f' % ('dside' if c[0] < 0 else 'pside')
# (The front wings and front lamps are on the game's wing bones, the tail lamps' covers on its tail lamps': a shop bumper that brings its own hides them.)
def wing(c): return 'wing_%sf' % ('l' if c[0] < 0 else 'r')
def cut(obj, c, n, uv):
    if obj == 'Interior_Base' and abs(c[0]) > .60 and -.60 < c[1] < .56 and .36 < c[2] < .845 and n[0] * c[0] < 0 and abs(n[0]) > .5: return door(c), 'card'
    # (One reflector lies behind several lamps: apart, each goes to its own lamp of the game's.)
    if obj == 'Headlights_Reflector' and abs(c[0]) > .675: return wing(c), 'lamp turn'
    if obj == 'Taillights_Reflector' and abs(c[0]) > .655: return 'bodyshell', 'lamp turn' if abs(c[0]) < .725 else 'lamp side'
def rule(obj, mat, lo, hi, faces):
    c = (lo + hi) / 2; s = 'l' if c[0] < 0 else 'r'; side = abs(c[0]) > .45
    if obj == 'Window_Front_Glass': return 'windscreen', 'glass'
    if obj == 'Window_Back_Glass': return 'windscreen_r', 'glass'
    if obj == 'Window_BackBot_Glass': return 'boot', 'glass dark'
    if obj == 'Windows_Side_Glass': return 'window_%s%s' % (s, 'f' if c[1] > -.3 else 'r'), 'glass'
    if 'Reflector' in obj: return 'boot' if 'AddStop' in obj else 'bumper_f' if 'Blinker' in obj else wing(c) if c[1] > 0 else 'bodyshell', 'lamp'
    if obj.startswith('Blinker'): return 'bumper_f', 'lens amber'
    if 'AddStop_Glass' in obj: return 'boot', 'lens red'
    if obj.startswith('Taillights_Glass_White'): return 'bumper_r', 'reverse'      # white all through: on a lamp's bone it is drawn as its chrome reflector
    if '_Glass_' in obj: return wing(c) if c[1] > 0 else 'taillight_' + s, 'lens ' + {'White': 'clear', 'Orange': 'amber', 'Red': 'red'}[obj.rsplit('_', 1)[1]]
    m = next(v for k, v in MAT.items() if obj.startswith(k))
    if obj == 'Interior_Seats' or obj.startswith('Interior_Seats'): return 'seat_base_%sf' % s, m      # (the shop's seats take their place)
    if obj.startswith('Interior'): return ('steeringwheel' if 'Steering' in obj and hi[1] - lo[1] < .2 else 'chassis'), m
    if obj in ('Car_s_Bottom', 'Exhaust'): return 'chassis', m
    if obj == 'Logos': return ('boot' if lo[2] > .79 else 'bonnet' if c[1] > 0 else 'bodyshell'), m
    if 'AddStop' in obj or obj.startswith('Window_BackBot') or obj == 'Window_Back_BlackRegion' or (obj == 'Window_Back_Rubber' and hi[1] < -.78 and hi[1] - lo[1] > .5): return 'boot', m
    if obj.startswith('Wippers') and c[1] < 0: return 'boot', m
    if obj.startswith(('Doors', 'Keyholes', 'Mirrors')): return door(c), m
    if side and lo[1] >= -.715 and hi[1] <= .67 and lo[2] >= .28 and obj.startswith(('Body', 'Windows_Side')): return door(c), m
    if obj == 'Body' and side and lo[1] > .6 and 1.5 < hi[1] < 1.65 and lo[2] > .5: return wing(c), m
    if obj == 'Body' and lo[1] > .6 and hi[0] > .6 and lo[0] < -.6 and lo[2] > .55: return 'bonnet', m
    if obj == 'Body' and lo[2] > .95 and hi[1] < -1.5: return 'boot', m
    if hi[1] < -1.40 and hi[2] <= .67 and hi[0] - lo[0] > 1: return 'bumper_r', m
    if lo[1] > 1.42 and hi[2] <= .57: return 'bumper_f', m
    return 'bodyshell', m
