# Honda Integra Type R sedan (DB8, 1998, Japan) on chavosxs, with the cabin of the 1988 CR-X (its own is a few boxes).
# Metres, front +y, driver's side -x, ground z 0.
import runpy
def flat(shader, r, g, b, spec, **k): return dict(shader=shader, flat=(r, g, b), spec=spec, **k)
W = 'D:/GTA6/Squeegeeta/squeegeeta-data/car-tools/models/'
crx = runpy.run_path('prep/crx88.py'); keep = crx['CAR']['materials']
def side(c): return 'dside' if c[0] < 0 else 'pside'
def door(c): return 'door_%s_%s' % (side(c), 'f' if c[1] > -.20 else 'r')
def cards(obj, c, n, uv):
    if obj.startswith('Interior_Base') and abs(c[0]) > .60 and -1.10 < c[1] < .86 and .38 < c[2] < .87 and n[0] * c[0] < 0 and abs(n[0]) > .5 and not -.26 < c[1] < -.16: return door(c), 'card'
def inside(obj, mat, lo, hi, faces): return ('steeringwheel' if 'Steering' in obj and hi[1] - lo[1] < .2 else 'chassis'), {'Seats': 'cloth', 'Backseats': 'cloth', 'Panel': 'dash', 'Steering': 'wheel', 'Base': 'cabin'}[obj.split('.')[0].split('_')[1]]
others = ('Wheel', 'LicPlate', 'Taillights', 'Headlights', 'Blinker', 'Windows', 'Window', 'Lights', 'Body', 'Bummper', 'Car_s', 'Doors', 'Exhaust', 'Fuel', 'Keyholes', 'Logos', 'Mirrors', 'Wippers')
def cabin(move, stretch, *skip): return dict(file=W + 'crx88/source/1988 Honda CR-X.glb', scale=.4095, turn=True, move=move, stretch=stretch, skip=others + skip, crease={'': None}, decimate={'Interior_Steering_wheel': .6}, cut=cards, rule=inside)
CAR = dict(scale=1.54, turn=True, textures=W + 'db8/textures', skip=('wheel', 'brakes', 'focus', 'number', 'numberplate'),
    crease={'body': 28, 'logos': None, '': None},
    also=[cabin((0, .24, .02), (1, 1, 1), 'Interior_Base', 'Interior_Backseats'), cabin((0, -.17, -.035), (1, 1, 1), 'Interior_Base', 'Interior_Seats', 'Interior_Panel', 'Interior_Steering'), cabin((0, .12, .02), (.98, 1.15, 1), 'Interior_Seats', 'Interior_Backseats', 'Interior_Panel', 'Interior_Steering')],
    materials={k: keep[k] for k in ('paint', 'plastic', 'black', 'chrome', 'badge', 'lamp', 'lamp turn', 'lamp side', 'cabin', 'card', 'dash', 'cloth', 'wheel', 'glass', 'lens clear', 'lens amber', 'lens red')} | {
        'well': flat('vehicle_mesh', .021, .02, .02, (.1, .1)), 'red': flat('vehicle_mesh', .6, .01, .01, (.4, .7)), 'type r': dict(shader='vehicle_badges', image='typer.png', spec=(.3, .5), **{'own alpha': True})},
    **{'no shell': ('well',)}, bones={'chassis': (0, 0, .5), 'bodyshell': (0, 0, .5), 'wheel_lf': (-.735, 1.417, .279), 'wheel_rf': (.735, 1.417, .279), 'wheel_lr': (-.735, -1.232, .279), 'wheel_rr': (.735, -1.232, .279),
        'hub_lf': (-.73, 1.417, .279), 'hub_rf': (.73, 1.417, .279), 'hub_lr': (-.73, -1.232, .279), 'hub_rr': (.73, -1.232, .279),
        'door_dside_f': (-.82, .91, .60), 'door_pside_f': (.82, .91, .60), 'door_dside_r': (-.82, -.21, .60), 'door_pside_r': (.82, -.21, .60),
        'bonnet': (0, 1.04, .89), 'boot': (0, -1.55, 1.02), 'bumper_f': (0, 2.0, .4), 'bumper_r': (0, -1.9, .45),
        'seat_dside_f': (-.39, .28, .55), 'seat_pside_f': (.39, .28, .55), 'seat_dside_r': (-.36, -.78, .53), 'seat_pside_r': (.36, -.78, .53), 'steeringwheel': (-.395, .58, .85),
        'headlight_l': (-.47, 2.12, .60), 'headlight_r': (.47, 2.12, .60), 'taillight_l': (-.66, -1.98, .785), 'taillight_r': (.66, -1.98, .785),
        'exhaust': (.4, -1.9, .25), 'engine': (0, 1.5, .6)},
    parents={'window_lf': 'door_dside_f', 'window_rf': 'door_pside_f', 'window_lr': 'door_dside_r', 'window_rr': 'door_pside_r'},
    hinges={'door_dside_f': ('z', -1.15, 0), 'door_pside_f': ('z', 0, 1.15), 'door_dside_r': ('z', -1.15, 0), 'door_pside_r': ('z', 0, 1.15), 'bonnet': ('x', 0, .9), 'boot': ('x', -1.2, 0)},
    panels=('door_dside_f', 'door_pside_f', 'door_dside_r', 'door_pside_r', 'bonnet', 'boot', 'bumper_f', 'bumper_r', 'windscreen', 'windscreen_r', 'window_lf', 'window_rf', 'window_lr', 'window_rr'))
def gap(y):   # half the bonnet's width there, along the line the model draws
    xs = ((1.0, .7195), (1.2, .7165), (1.4, .7095), (1.57, .699), (1.71, .688), (1.85, .674), (1.98, .657), (2.4, .655))
    for (a, p), (b, q) in zip(xs, xs[1:]):
        if y <= b: return p + (q - p) * (y - a) / (b - a)
    return .655
def cut(obj, c, n, uv):
    if obj != 'body': return
    if cut.mat == 'taillights': return 'bodyshell', 'lens clear' if uv[0] % 1 < 1 / 3 else 'lens red' if uv[0] % 1 < 2 / 3 else 'lens amber'
    if cut.mat == 'glasslight': return 'bodyshell', 'lens clear' if c[1] > 1.5 else 'lens amber'
    if cut.mat not in ('paint', 'nothing.'): return
    if n[2] < -.7 and c[2] < .42: return 'chassis', 'black'
    if cut.mat == 'paint':
        if 1.0 < c[1] and abs(c[0]) < gap(c[1]) and c[2] > .585 and n[2] > .05 and not (c[1] < 1.15 and c[2] > .895 and abs(c[0]) < .3 and n[2] < .5): return 'bonnet'
        if c[1] > 1.62 and c[2] < .5715: return 'bumper_f'
        if c[1] < -1.60 and c[2] < .655: return 'bumper_r'
def rule(obj, mat, lo, hi, faces):
    c = (lo + hi) / 2; s = 'l' if c[0] < 0 else 'r'; mat = mat.split('.0')[0].strip('. '); wide = lo[0] * hi[0] < 0; cut.mat = 'nothing.' if mat == 'nothing' else mat
    if obj == 'wipper': return 'bodyshell', 'plastic'
    if obj == 'exhaust': return 'chassis', 'chrome'
    if obj == 'logos':
        b = 'bonnet' if c[1] > 2 else 'bumper_r' if c[1] < -1.9 and hi[2] < .67 else 'boot' if c[1] < -1.9 else door(c)
        return b, {'logo_tex': 'type r', 'logo_red': 'red', 'logo_paint': 'paint'}.get(mat, 'badge')
    if mat == 'glass': return ('windscreen_r' if wide and c[1] < 0 else 'windscreen' if wide else 'window_%s%s' % (s, 'f' if c[1] > -.1 else 'r')), 'glass'
    if mat == 'glass_frame': return 'bodyshell', 'black'
    if mat == 'glasslight': return 'bodyshell', 'lens clear' if c[1] > 1.5 else 'lens amber'
    if mat == 'taillights': return 'bodyshell', 'lens red'
    if mat == 'chromelight':
        if c[1] > 1.5: return 'bodyshell', 'lamp turn' if abs(c[0]) > .67 else 'lamp' if abs(c[0]) > .43 else 'lamp side'
        if c[1] > 0: return 'bodyshell', 'lamp'
        return 'bodyshell', 'chrome' if hi[0] - lo[0] > .4 else 'lamp' if abs(c[0]) > .57 else 'lamp turn' if abs(c[0]) > .33 else 'lamp side'
    m = {'paint': 'paint', 'nothing': 'well', 'rubber': 'plastic', 'plastic': 'plastic', 'chrome': 'chrome', 'mirror': 'chrome'}[mat]
    if not wide and lo[2] > .255 and lo[1] > -1.185 and hi[1] < .94 and not (lo[2] > 1.2 and m == 'paint') and not (m == 'paint' and hi[1] - lo[1] > 1.6): return door(c), m
    if mat == 'nothing' and c[1] > 2.1: return 'bumper_f', m
    if m == 'paint' and wide and hi[1] < -1.5 and lo[2] > .785: return 'boot', m
    if m == 'paint' and hi[1] < -2.1 and hi[2] < .56: return 'bumper_r', m
    return 'bodyshell', m
