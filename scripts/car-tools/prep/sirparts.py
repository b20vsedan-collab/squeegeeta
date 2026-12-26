"""The CR-X SiR's front, rear and bonnet as parts of the '88 (each a converter stem, as export_vehicle.py writes one).
    blender -b -P sirparts.py -- <sir stem> <'88 stem> <out folder>
front: bumper, headlamps, corner lamps and front wings; rear: bumper and tail lamps; hood: the bonnet.
The '88's own pieces there are hidden by the part's list in the vehicle's information."""
import bpy, json, sys, os, shutil, numpy as np
from mathutils import Vector
SIR, OLD, OUT = sys.argv[sys.argv.index('--') + 1:][:3]; os.makedirs(OUT, exist_ok=True)
def load(stem):
    d = json.load(open(stem + '.json', encoding='utf-8')); b = open(stem + '.bin', 'rb').read(); r = []
    for p in d['parts']:
        n, m, at = p['vertices'], p['indices'], p['at']; r.append((p, np.frombuffer(b, np.float32, n * 8, at).reshape(n, 8).copy(), np.frombuffer(b, np.uint32, m, at + n * 32).reshape(-1, 3).astype(int)))
    return d, r
d, sir = load(SIR); _, old = load(OLD)
SHIFT = np.array([0, .005, -.108])                      # the SiR's space onto the '88's as it is ported (both have their wheels there)
BONNET = np.array([0, .72777, .38621])                  # the ported '88's bonnet hinge: its shop part is measured from there
TEXT = 'black', 'rgba0a0a0aff', 'dinghyblack', 'ptn_grill', 'rgba4d4d4dff.001'
K = {'front': [], 'rear': [], 'hood': []}
def put(v, t, wide=1., out=0., ahead=0., up=0.):
    w = v.copy(); w[:, :3] += SHIFT; w[:, 0] *= wide; w[:, :3] += w[:, 3:6] * out; w[:, 1] += ahead; w[:, 2] += up; return w
def cut(v, t, keep):
    t = t[keep]; u, i = np.unique(t, return_inverse=True); return v[u], i.reshape(-1, 3)
def clip(v, t, f):
    """The mesh where f(vertices) >= 0, its triangles cut along the line."""
    d = f(v); n = [v]; T = [t[(d[t] >= 0).all(1)]]; at = len(v)
    for a in t[(d[t] >= 0).any(1) & (d[t] < 0).any(1)]:
        while not (d[a[0]] >= 0 and d[a[2]] < 0): a = np.roll(a, 1)      # (a[0] kept, a[2] not)
        def mid(p, q): k = d[p] / (d[p] - d[q]); return v[p] + (v[q] - v[p]) * k
        if d[a[1]] >= 0: n.append(np.array([mid(a[1], a[2]), mid(a[0], a[2])])); T.append(np.array([[a[0], a[1], at], [a[0], at, at + 1]])); at += 2
        else: n.append(np.array([mid(a[0], a[1]), mid(a[0], a[2])])); T.append(np.array([[a[0], at, at + 1]])); at += 2
    v, t = np.vstack(n), np.vstack(T); return cut(v, t, np.ones(len(t), bool))
def take(which, p, v, t, bone, cat='paint', layer=None, shader='vehicle_paint1.sps', **k):
    if len(t): K[which].append((dict(p, layer=layer if cat == 'paint' else p['layer'], bone=bone, category=cat, shader=shader, material=(p['material'].split(' [')[0] + ' [%s]' % layer) if cat == 'paint' else p['material']), put(v, t, **k), t))
def halves(v, t):
    x = v[t][:, :, 0].mean(1); return (('l', x < 0), ('r', x >= 0))
# The '88's own front wings: where they end at the door, by height, and on top, by length.
W88 = np.vstack([v[t].reshape(-1, 8)[:, :3] for p, v, t in old if p['bone'].startswith('wing_') and p['category'] == 'paint']) - [0, 0, .5]
zs = np.arange(.04, .36, .02); door = np.array([W88[np.abs(W88[:, 2] - z) < .02][:, 1].min() for z in zs]); ys = np.arange(.64, 1.6, .04); top = np.array([W88[np.abs(W88[:, 1] - y) < .04][:, 2].max() for y in ys])
print('DOOR', door.round(3).tolist(), 'TOP', top.round(3).tolist())
TAIL = dict(wide=1.022, ahead=-.006, up=-.002)            # the SiR's tail lamps in the '88's opening (1.3 cm wider each side; the letters on the tail show through)
LAMP = dict(cat='textured', shader='vehicle_lightsemissive.sps'); LENS = dict(cat='textured', shader='vehicle_badges.sps')       # (on the part's own bone: the port gives a see-through cover over a lamp to that lamp)
def back(v):
    # The SiR's door starts 4 cm further on: the last 17 cm of its wing drawn out to the '88's door.
    y, z = v[:, 1] + .005, v[:, 2] - .108; edge = np.interp(z, [.14, .22, .26, .30, .34], [.708, .706, .701, .693, .685]); w = v.copy()
    k = np.clip((.88 - y) / (.88 - edge), 0, 1) * (np.abs(v[:, 0]) > .6) * (y > .5); w[:, 1] -= k * np.maximum(0, edge - np.interp(z, zs, door) - .003) * (y > edge - .003); return w
for p, v, t in sir:
    b, m, paint = p['bone'], p['material'], p['category'] == 'paint'; c = v[t].mean(1)[:, :3] + SHIFT; ax = np.abs(c[:, 0]); dark = m.startswith(TEXT)
    lens = any(q in m for q in ('ridges_002b', 'transp', 'gls_', 'squares_0', 'clear red')); root = {'bumper_r': 'part_r'}.get(b, 'part_f')
    if m.startswith('squares_018 tw'): take('rear', dict(p, material=m + ' [lens]'), v, t, 'part_r', **LENS, out=.002, **TAIL); continue       # (the reverse lamps' clear cover)
    if p['category'] == 'decal' or 'plate' in m: continue
    if b == 'bumper_f' and (paint or dark): take('front', p, v, t, 'part_f', layer='ID 2' if paint else 'ID 65', wide=1.012)
    elif b in ('misc_c', 'misc_f') and dark: take('front', p, v, t, 'part_f', layer='ID 65', out=.001)
    elif b in ('bumper_f', 'misc_c', 'misc_f'):
        for s, k in halves(v, t):
            for name, q in (('headlight_%s' % s, ax < .665), ('indicator_%sf' % s, ax >= .665)) if b != 'bumper_f' else (('indicator_%sf' % s, ax > 0),):
                vv, tt = cut(v, t, k & q); take('front', p, vv, tt, 'part_f' if lens else name + '_mod', **(LENS if lens else LAMP), **(dict(wide=1.012) if b == 'bumper_f' else {}))
    elif b == 'bodyshell' and paint:
        for s, k in halves(v, t):
            vv, tt = cut(v, t, k & (ax > .55) & (c[:, 1] > .5))
            if not len(tt): continue
            for f in (lambda q: q[:, 1] + .005 - np.interp(q[:, 2] - .108, zs, door) - .001, lambda q: .352 - (q[:, 2] - .108) + np.maximum(0, q[:, 1] - .72), lambda q: q[:, 2] - .108 - .02, lambda q: np.abs(q[:, 0]) - .60):
                if len(tt): vv, tt = clip(vv, tt, f)
            vv = back(vv); take('front', p, vv, tt, 'part_f', layer='ID %d' % (61 if s == 'l' else 62), out=.001)
    elif b == 'bodyshell':                                # the side markers in the wings
        for s, k in halves(v, t):
            vv, tt = cut(back(v), t, k & (ax > .79) & (c[:, 1] > .70) & (c[:, 1] < .90) & (c[:, 2] > .10) & (c[:, 2] < .20))
            take('front', p, vv, tt, 'part_f' if lens else 'indicator_%sf_mod' % s, **(LENS if lens else LAMP), out=.001)
    elif b == 'bumper_r': take('rear', p, v, t, 'part_r', layer='ID 3' if paint else 'ID 66', wide=1.03, ahead=-.012)
    elif b == 'bonnet': take('hood', p, v, t, 'part_h', layer='ID 1' if paint else 'ID 65' if dark or 'rug' in m else 'ID 1')
    elif b in ('misc_e', 'misc_g'):
        # Across the tail, from the middle: dark red panel (.236), grey-white reverse (.336), red brake and tail, amber turn (.615 to .72), red round the corner.
        # ("[lens]": the port makes a cover a lens wherever it is; the panel, far from a lamp, came out as bright mesh. The dark red one is the frame, others the lamps' faces.)
        turn = (ax >= .615) & (ax < .72); rev = (ax >= .236) & (ax < .336)
        if lens:
            vv, tt = cut(v, t, ax > (-1 if 't orange red' in m else .2)); take('rear', dict(p, material=m + ' [lens]'), vv, tt, 'part_r', **LENS, out=.0035 if 'orange' in m and 'red' not in m else .002, **TAIL)
            continue
        if dark and 'rgba4d' not in m: take('rear', p, v, t, 'part_r', layer='ID 66', out=.001, **TAIL); continue
        vv, tt = cut(v, t, ax < .236); take('rear', p, vv, tt, 'part_r', layer='ID 66', out=.001, **TAIL)
        if 'efd3a7' in m: vv, tt = cut(v, t, rev); take('rear', p, vv, tt, 'part_r', layer='ID 136', out=.002, **TAIL)       # (a grey plastic: the part has no shader with a picture, which came out chrome)
        for s, k in halves(v, t):
            vv, tt = cut(v, t, k & turn); take('rear', p, vv, tt, 'part_r', layer='ID 96', out=.002, **TAIL)       # (the game's part has four lamps: the turn signal only looks the part)
            for name, q in (('brakelight_%s' % s, (ax >= .336) & (ax < .48)), ('taillight_%s' % s, (ax >= .48) & (ax < .615) | (ax >= .72))): vv, tt = cut(v, t, k & q); take('rear', p, vv, tt, name + '_mod', **LAMP, out=.002, **TAIL)
BONES = {}
for w, L in K.items():
    if w == 'hood': K[w] = L = [(p, np.hstack([v[:, :3] - BONNET, v[:, 3:]]), t) for p, v, t in L]
    G = {}
    for p, v, t in L: G.setdefault(p['bone'].replace('_glass_mod', '_mod'), []).append(v[:, :3])
    BONES[w] = {n: ((np.vstack(g).min(0) + np.vstack(g).max(0)) / 2).round(4).tolist() for n, g in G.items() if n.endswith('_mod')}
    if w == 'front': BONES[w].update(mod_plate_f=[0, 1.93, -.126], **{'headlightcase_%sf_mod' % s: BONES[w]['headlight_%s_mod' % s] for s in 'lr'})
    if w == 'rear': BONES[w].update(mod_plate_r=[0, -1.845, -.045])
    print('BONES', w, BONES[w])
for w, L in K.items():
    blob = b''; parts = []
    for p, v, t in L: q = dict(p, vertices=len(v), indices=t.size, at=len(blob)); blob += v.astype(np.float32).tobytes() + t.astype(np.uint32).tobytes(); parts.append(q)
    json.dump(dict(d, parts=parts, bones=BONES[w], axes={}, parents={}, hinges={}, sliding=[]), open(f'{OUT}/sir{w}.json', 'w')); open(f'{OUT}/sir{w}.bin', 'wb').write(blob)
    for f in os.listdir(os.path.dirname(SIR)):
        s = os.path.basename(SIR)
        if f.startswith(s + '_') and f.endswith('.bgra'): shutil.copy(os.path.join(os.path.dirname(SIR), f), f'{OUT}/sir{w}{f[len(s):]}')
    a = np.vstack([v[:, :3] for _, v, _ in L]); print('STEM', w, len(L), 'parts', sum(len(t) for *_, t in L), 'triangles', a.min(0).round(3), a.max(0).round(3))
S = bpy.context.scene
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
cam = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cam); S.collection.objects.link(co); S.camera = co; cam.type = 'ORTHO'
S.render.engine = 'BLENDER_WORKBENCH'; S.display.shading.light = 'STUDIO'; S.display.shading.color_type = 'OBJECT'; S.render.resolution_x, S.render.resolution_y = 1000, 600; S.render.image_settings.file_format = 'JPEG'
O = []
def obj(kind, p, v, t, col):
    me = bpy.data.meshes.new('m'); me.from_pydata(v[:, :3].tolist(), [], t.tolist()); o = bpy.data.objects.new('o', me); S.collection.objects.link(o); o.color = col; O.append((kind, p['bone'], o))
for p, v, t in old: w = v.copy(); w[:, 2] -= .5; obj('old', p, w, t, (.35, .65, .35, 1) if p['category'] == 'paint' else (.2, .45, .75, 1) if 'l' in p['material'][:1] else (.3, .3, .32, 1))
for w, L in K.items():
    for p, v, t in L: obj(w, p, v + np.r_[BONNET, np.zeros(5)] if w == 'hood' else v, t, (.05, .05, .05, 1) if p['layer'] in ('ID 65', 'ID 66') else (.85, .15, .15, 1) if p['category'] == 'paint' else (.95, .55, .1, 1) if 'ind' in p['bone'] else (.6, .8, .95, 1) if 'head' in p['bone'] or 'rev' in p['bone'] else (.75, .1, .5, 1) if 'brake' in p['bone'] else (.5, .1, .75, 1))
F88 = ('bumper_f', 'wing_lf', 'wing_rf'); R88 = ('bumper_r', 'taillight_l', 'taillight_r')
def shot(f, kinds, hide, dr, at, sc):
    for k, b, o in O: o.hide_render = k not in kinds or (k == 'old' and b in hide)
    dr = Vector(dr).normalized(); co.location = Vector(at) + dr * 5; co.rotation_euler = (-dr).to_track_quat('-Z', 'Y').to_euler(); cam.ortho_scale = sc; S.render.filepath = f'{OUT}/{f}.jpg'; bpy.ops.render.render(write_still=True)
shot('a', ('old', 'front'), F88, (-.8, 1.4, .4), (0, 1.4, .1), 2.2); shot('b', ('old', 'front', 'hood'), F88 + ('bonnet',), (-.5, 1.4, .6), (0, 1.4, .1), 2.2)
shot('c', ('old', 'rear'), R88, (-.8, -1.4, .35), (0, -1.5, .15), 2.2); shot('d', ('old', 'front'), F88, (-1, .1, .1), (0, 1.2, .1), 1.7)
