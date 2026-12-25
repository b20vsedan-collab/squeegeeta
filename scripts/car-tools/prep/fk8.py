# Honda Civic Type R (FK8, 2017) on sugoi. Metres, front +y, driver's side -x, ground z 0.
H = 'Honda_CivicTypeR_2017_'
CAR = dict(scale=100, turn=True, textures='D:/GTA6/Squeegeeta/squeegeeta-data/car-tools/models/fk8/source/FINAL_MODEL', skip=('polySurface', '3DWheel', 'Calliper'),
    crease={'body:': 35, 'x': None},
    materials={
        'paint': dict(shader='vehicle_paint1', flat=(1, 1, 1), spec=(1, 1)), 'red': dict(shader='vehicle_mesh', flat=(.62, .02, .02), spec=(.4, .7)),
        'trim': dict(shader='vehicle_mesh', image='Global_Texture_Coloured_Diffuse.png', spec=(.3, .45)), 'black': dict(shader='vehicle_mesh', flat=(.03, .03, .03), spec=(.1, .1)),
        'chrome mirror': dict(shader='vehicle_mesh', flat=(.7, .7, .7), spec=(1, 1)), 'carbon': dict(shader='vehicle_mesh', flat=(.05, .05, .055), spec=(.5, .7)),
        'badge': dict(shader='vehicle_badges', image=H + 'BadgeA_DiffuseAOSO.png', alpha=H + 'BadgeA_MaterialOpacity.png', spec=(.5, .7)),
        'engine': dict(shader='vehicle_mesh', image=H + 'EngineA_DiffuseAOSO.png', mr=H + 'EngineA_MaterialOpacity.png'),
        'grille1': dict(shader='vehicle_cutout', image=H + 'Grille1A_DiffuseAOSO.png', alpha=H + 'Grille1A_MaterialOpacity.png'),
        'grille2': dict(shader='vehicle_mesh', image=H + 'Grille2A_DiffuseAOSO.png'), 'grille3': dict(shader='vehicle_mesh', image=H + 'Grille3A_DiffuseAOSO.png'),
        'grille4': dict(shader='vehicle_mesh', image=H + 'Grille4A_DiffuseAOSO.png'),
        'cabin': dict(shader='vehicle_interior', image=H + 'InteriorA_DiffuseAOSO.png', glow=H + 'InteriorA_Emissive.png', mr=H + 'InteriorA_MaterialOpacity.png'),
        'cloth': dict(shader='vehicle_interior', image=H + 'InteriorTillingA_DiffuseAOSO.png', spec=(.1, .1)), 'plate': dict(shader='vehicle_licenseplate', image=H + 'ManufacturerPlateA_Diffuse.png'),
        'lamp': dict(shader='vehicle_lightsemissive', image=H + 'LightA_Diffuse.png', mr=H + 'LightA_Material.png'),
        'glass': dict(shader='vehicle_vehglass', flat=(.02, .02, .02)), 'glass inner': dict(shader='vehicle_vehglass_inner', flat=(.02, .02, .02)),
        'lens clear': dict(shader='vehicle_decal', flat=(1, 1, 1), see=.6), 'lens amber': dict(shader='vehicle_decal', flat=(.9, .35, .02), see=.6), 'lens red': dict(shader='vehicle_decal', flat=(.6, .01, .01), see=.6)},
    bones={'chassis': (0, 0, .5), 'bodyshell': (0, 0, .5), 'wheel_lf': (-.814, 1.352, .321), 'wheel_rf': (.814, 1.352, .321), 'wheel_lr': (-.796, -1.345, .321), 'wheel_rr': (.796, -1.345, .321),
        'hub_lf': (-.79, 1.352, .321), 'hub_rf': (.79, 1.352, .321), 'hub_lr': (-.77, -1.345, .321), 'hub_rr': (.77, -1.345, .321),
        'door_dside_f': (-.84, .90, .60), 'door_pside_f': (.84, .90, .60), 'door_dside_r': (-.86, -.24, .60), 'door_pside_r': (.86, -.24, .60),
        'bonnet': (0, 1.04, .90), 'boot': (0, -1.22, 1.31), 'bumper_f': (0, 1.9, .45), 'bumper_r': (0, -1.9, .5),
        'seat_dside_f': (-.375, .05, .53), 'seat_pside_f': (.375, .01, .53), 'seat_dside_r': (-.36, -.72, .56), 'seat_pside_r': (.36, -.72, .56), 'steeringwheel': (-.365, .425, .855),
        'headlight_l': (-.66, 1.93, .67), 'headlight_r': (.66, 1.93, .67), 'taillight_l': (-.72, -1.93, .87), 'taillight_r': (.72, -1.93, .87), 'brakelight_m': (0, -2.09, 1.06),
        'exhaust': (0, -2.2, .27), 'engine': (0, 1.5, .7)},
    parents={'windscreen_r': 'boot', 'brakelight_m': 'boot', 'window_lf': 'door_dside_f', 'window_rf': 'door_pside_f', 'window_lr': 'door_dside_r', 'window_rr': 'door_pside_r'},
    hinges={'door_dside_f': ('z', -1.15, 0), 'door_pside_f': ('z', 0, 1.15), 'door_dside_r': ('z', -1.15, 0), 'door_pside_r': ('z', 0, 1.15), 'bonnet': ('x', 0, .9), 'boot': ('x', -1.2, 0)},
    panels=('door_dside_f', 'door_pside_f', 'door_dside_r', 'door_pside_r', 'bonnet', 'boot', 'bumper_f', 'bumper_r', 'windscreen', 'windscreen_r', 'window_lf', 'window_rf', 'window_lr', 'window_rr'))
MAT = {'body:': 'paint', 'Kit0_Badge': 'badge', 'Kit0_Base': 'black', 'Kit0_Carbon1_': 'carbon', 'Kit0_Carbon1M': 'carbon', 'Kit0_Coloured': 'trim', 'Kit0_Engine': 'engine', 'Kit0_Grille1': 'grille1',
       'Grille2': 'grille2', 'Grille3': 'grille3', 'Kit0_Grille4': 'grille4', 'InteriorTilling': 'cloth', 'Interior_': 'cabin', 'Light_': 'lamp', 'ManufacturerPlate': 'plate', 'SeatBelt': 'trim'}
def panel(lo, hi):
    side = 'dside' if hi[0] < 0 else 'pside'; near = min(abs(lo[0]), abs(hi[0])) if lo[0] * hi[0] > 0 else 0; far = max(abs(lo[0]), abs(hi[0]))
    if near > .54 and lo[2] >= .22:
        belt = far < .72 and lo[1] > -.34 and hi[1] < -.05 and hi[2] - lo[2] > .25
        if lo[1] >= -.36 and hi[1] <= .935 and not belt: return 'door_%s_f' % side
        if lo[1] >= -1.28 and hi[1] <= -.2 and not belt: return 'door_%s_r' % side
    if lo[1] >= 1.0 and lo[2] >= .72 and hi[2] <= 1.0 and far <= .84: return 'bonnet'
    if hi[1] <= -1.19 and lo[2] >= .60 and far <= .765 and not (lo[2] > 1.27 and lo[1] > -1.4): return 'boot'
    if hi[1] <= -1.5 and hi[2] <= .82 and not (far < .21 and hi[2] < .36): return 'bumper_r'
    if lo[1] >= 1.55 and hi[2] <= .80: return 'bumper_f'
    return 'bodyshell'
def rule(obj, mat, lo, hi, faces):
    c = (lo + hi) / 2; s = 'l' if c[0] < 0 else 'r'
    if obj.startswith(('Kit0_Window_', 'Kit0_WindowInside')):
        inner = 'Inside' in obj
        if c[1] > 1.5: return None if inner else ('bodyshell', 'lens amber' if abs(c[0]) > .84 else 'lens clear')
        if hi[2] < 1.1: return None if inner else ('bumper_r' if hi[2] < .74 else 'boot' if 'RED' in mat else 'bodyshell', 'lens red')
        g = 'glass inner' if inner else 'glass'
        if hi[0] - lo[0] > .8: return ('windscreen' if c[1] > 0 else 'windscreen_r', g)
        return ('window_%s%s' % (s, 'f' if c[1] > -.3 else 'r'), g)
    m = 'red' if mat == 'RED_PAINT' else 'chrome mirror' if mat == 'MIRROR' else next((v for k, v in MAT.items() if obj.startswith(k)), None)
    if m in ('cabin', 'cloth'):
        if lo[0] > -.57 and hi[0] < -.16 and lo[1] > .29 and hi[1] < .54 and lo[2] > .66 and hi[2] < 1.05: return 'steeringwheel', m
        p = panel(lo, hi); return p if p.startswith(('door', 'boot')) else 'chassis', m
    if m == 'engine': return 'chassis', m
    if m == 'lamp': return 'boot' if lo[2] > .95 and c[1] < 0 else 'bodyshell', m
    if m == 'black' and c[1] > 1.5 and lo[2] > .5: return 'bodyshell', m
    return panel(lo, hi), m
