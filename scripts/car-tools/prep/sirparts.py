"""The CR-X SiR's front, rear and bonnet as parts of the '88 (each a converter stem, as export_vehicle.py writes one).
    blender -b -P sirparts.py -- <sir stem> <'88 stem> <out folder>
front: bumper, headlamps, corner lamps and front wings; rear: bumper and tail lamps; hood: the bonnet.
The '88's own pieces there are hidden by the part's list in the vehicle's information."""
import bpy, json, sys, os, shutil, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
SIR, OLD, OUT = sys.argv[sys.argv.index('--') + 1:][:3]; os.makedirs(OUT, exist_ok=True)
def load(stem):
    d = json.load(open(stem + '.json', encoding='utf-8')); b = open(stem + '.bin', 'rb').read(); r = []
    for p in d['parts']:
        n, m, at = p['vertices'], p['indices'], p['at']; r.append((p, np.frombuffer(b, np.float32, n * 8, at).reshape(n, 8).copy(), np.frombuffer(b, np.uint32, m, at + n * 32).reshape(-1, 3).astype(int)))
    return d, r
d, sir = load(SIR); _, old = load(OLD)
WIDE = 1.0252                                           # the port widens the '88 by this for the donor's track (bbox.py: its file against the built one) ...
MOVE88 = np.array([0, .0085, -.4737])                   # ... and moves it by this: `port` is the '88 as it is in the game
SHIFT = np.array([0, .002, -.101])                      # the SiR's space onto that
def port(v): w = v.copy(); w[:, 0] *= WIDE; w[:, :3] += MOVE88; return w
old = [(p, port(v), t) for p, v, t in old]
BONNET = np.array([0, .72777, .38621])                  # the ported '88's bonnet hinge: its shop part is measured from there
TEXT = 'black', 'rgba0a0a0aff', 'dinghyblack', 'ptn_grill', 'rgba4d4d4dff.001'
K = {'front': [], 'rear': [], 'hood': []}
def put(v, t, wide=1., out=0., ahead=0., up=0.):
    w = v.copy(); w[:, :3] += SHIFT; w[:, 0] *= wide * WIDE; w[:, :3] += w[:, 3:6] * out; w[:, 1] += ahead; w[:, 2] += up; return w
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
def take(which, p, v, t, bone, cat='paint', layer=None, shader='vehicle_paint1.sps', on=None, **k):
    if len(t): K[which].append((dict(p, layer=layer if cat == 'paint' else p['layer'], bone=bone, category=cat, shader=shader, material=(p['material'].split(' [')[0] + ' [%s]' % layer) if cat == 'paint' else p['material']), seat(on, put(v, t, **k)), t))
def halves(v, t):
    x = v[t][:, :, 0].mean(1); return (('l', x < 0), ('r', x >= 0))
class Skin:
    # The '88's surface: how far a point of the SiR is from it, evened out over its neighbours.
    def __init__(self, bones, cats=('paint',), test=lambda p: True):
        V, T, at = [], [], 0
        for p, v, t in old:
            if p['bone'] in bones and p['category'] in cats and test(p): V.append(v); T.append(t + at); at += len(v)
        self.v = np.vstack(V); self.t = np.vstack(T); self.b = BVHTree.FromPolygons(self.v[:, :3].tolist(), self.t.tolist())
        a, b, c = (self.v[self.t[:, k], :3] for k in range(3)); self.f = np.cross(b - a, c - a)
    def hit(self, p, n, far):
        q, _, i, d = self.b.find_nearest(Vector(p), far)
        if q is None: return None
        m = self.v[self.t[i], 3:6].mean(0); m = m / max(1e-6, np.linalg.norm(m)); return (np.array(q) - p, m) if abs(m @ n) > .75 else None
    def field(self, P, Nn, far=.06, wide=.03, apart=0):
        H = [(p, self.hit(p, n, far)) for p, n in zip(P, Nn)]; H = [(p, *h) for p, h in H if h]
        if apart: H = list({tuple(np.floor(h[0] / apart).astype(int)): h for h in H}.values())       # (thinned out: 24 neighbours reach further, ribs and steps even out)
        k = KDTree(len(H)); D = np.array([h[1] for h in H])
        for i, h in enumerate(H): k.insert(Vector(h[0]), i)
        k.balance(); print('FIELD', len(P), 'points,', len(H), 'on it; middle', np.median(D, 0).round(4), 'most', np.abs(D).max(0).round(3))
        def at(q):
            r = np.zeros((len(q), 3))
            for j, x in enumerate(q):
                n = k.find_n(Vector(x), 24); w = np.array([np.exp(-(e[2] / wide) ** 2) + 1e-9 for e in n]); r[j] = (D[[e[1] for e in n]] * w[:, None]).sum(0) / w.sum()
            return r
        return at
    def bend(self, P, Nn, far, deg):
        # The same as one smooth curve (the same both sides): for pieces with steps and ribs, which the neighbours' way crumples.
        H = [(p, self.hit(p, n, far)) for p, n in zip(P, Nn)]; H = [(p, *h) for p, h in H if h]; Q = np.array([h[0] for h in H]); D = np.array([h[1] for h in H]); m = np.array([h[2] for h in H])
        lo, hi = Q.min(0), Q.max(0); lo = np.array([0, lo[1], lo[2]]); E = [(a, b, c) for a in range(deg + 1) for b in range(deg + 1) for c in range(deg + 1) if a + b + c <= deg]
        def base(q): u = q.copy(); u[:, 0] = np.abs(u[:, 0]); u = np.clip((u - lo) / (hi - lo), -.05, 1.05); return np.stack([u[:, 0] ** a * u[:, 1] ** b * u[:, 2] ** c for a, b, c in E], 1)
        side = np.sign(Q[:, 0]); A = base(Q); want = (D * m).sum(1); mm = m.copy(); mm[:, 0] *= side; keep = np.ones(len(Q), bool)
        M = np.hstack([A * mm[:, k:k + 1] for k in range(3)])
        for _ in range(6):
            x = np.linalg.solve(M[keep].T @ M[keep] + np.eye(M.shape[1]) * 1e-2 * keep.sum() / 100, M[keep].T @ want[keep]); e = np.abs(M @ x - want); keep = e < max(.0015, 2.5 * np.median(e[keep]))
        C = x.reshape(3, -1).T; print('FIELD', len(Q), 'on it, left over', np.median(e).round(4), 'most', np.abs(A @ C).max(0).round(3))
        def at(q): r = base(q) @ C; r[:, 0] *= np.sign(q[:, 0]); return r
        return at
def outer(parts):
    return np.vstack([put(v, t)[np.unique(t)][:, :6] for v, t in parts])
JOIN = .87                                              # behind this the '88's own wing (it meets its door, its cowl and its trim); in front of it the SiR's
wing = Skin(('wing_lf', 'wing_rf'))
def flank(v, t):
    c = v[t].mean(1); return (np.abs(c[:, 0]) > .55) & (c[:, 1] > .5)
wo = outer([(v, t[flank(v, t)]) for p, v, t in sir if p['bone'] == 'bodyshell' and p['category'] == 'paint']); wo = wo[(wo[:, 1] > .7) & (wo[:, 1] < 1.5) & (wo[:, 2] > .03)]
wfield = wing.field(wo[:, :3], wo[:, 3:6])
def ease(x): x = np.clip(x, 0, 1); return x * x * (3 - 2 * x)
def settle(w):
    # Onto the '88's wing where they join, back to the SiR's own shape by the lamps.
    k = ease((1.36 - w[:, 1]) / (1.36 - JOIN - .03)); w = w.copy(); w[:, :3] += wfield(w[:, :3]) * k[:, None]
    for i in np.nonzero(w[:, 1] < JOIN + .03)[0]:
        h = wing.hit(w[i, :3], w[i, 3:6], .012)
        if h: w[i, :3] += h[0]; w[i, 3:6] = h[1]
    return w
def bring(which, p, w, t, bone, layer): K[which].append((dict(p, layer=layer, bone=bone, category='paint', shader='vehicle_paint1.sps', material='paint [%s]' % layer), w, t))
for p, v, t in old:
    if p['bone'] in ('wing_lf', 'wing_rf') and p['category'] == 'paint':
        vv, tt = clip(v, t, lambda q: JOIN - q[:, 1])
        if len(tt): bring('front', p, vv, tt, 'part_f', 'ID 61' if p['bone'] == 'wing_lf' else 'ID 62')
# The tail: brought to the size of the '88's opening, then onto the surface of its lamps.
tail = Skin(('taillight_l', 'taillight_r'), ('textured',), lambda p: 'lens' in p['material']); T88 = tail.v[np.unique(tail.t), :3]
SH = [(v, t) for p, v, t in sir if p['bone'] == 'misc_g' and 't orange red' in p['material']]; q = np.vstack([v[np.unique(t), :3] for v, t in SH]) * [WIDE, 1, 1] + SHIFT
T91 = q; lo, hi, l0, h0 = T88.min(0), T88.max(0), T91.min(0), T91.max(0); lo[2] = .181; print('TAIL', l0.round(3), h0.round(3), 'to', lo.round(3), hi.round(3))
def fit(w): w = w.copy(); w[:, :3] = lo + (w[:, :3] - l0) * (hi - lo) / (h0 - l0); return w
so = np.vstack([fit(put(v, t))[np.unique(t)][:, :6] for v, t in SH]); so = so[(so[:, 1] < -1.5)]; tfield = tail.field(so[:, :3], so[:, 3:6], .03, .05, .02)
bump = Skin(('bumper_r',)); bo = outer([(v, t) for p, v, t in sir if p['bone'] == 'bumper_r' and p['category'] == 'paint']); bfield = bump.bend(bo[:, :3], bo[:, 3:6], .03, 2)
# The bonnet: its back edge drawn out to the '88's, then bent onto its surface away from the lamps.
hood = Skin(('bonnet',)); HP = [(v, t) for p, v, t in sir if p['bone'] == 'bonnet' and p['category'] == 'paint']; h88 = hood.v[np.unique(hood.t), :3]; h91 = outer(HP)[:, :3]; hx = np.arange(0, .73, .03)
def edge(P, along, lo, hi, step):
    # One of its outlines as a smooth curve: how far back (by |x|) or how wide (by y) it is.
    a = np.abs(P[:, 0]); k = a if along == 'x' else P[:, 1]; X = []; Y = []
    for c in np.arange(lo, hi, step):
        q = P[np.abs(k - c) < step * .75]
        if len(q) > 5: X.append(c); Y.append(q[:, 1].min() if along == 'x' else np.abs(q[:, 0]).max())
    X, Y = np.array(X), np.array(Y); g = np.ones(len(X), bool); bad = 1 if along == 'x' else -1
    for _ in range(4): f = np.polyfit(X[g], Y[g], 2); g = (Y - np.polyval(f, X)) * bad < .006
    print('HOOD', along, np.polyval(f, [lo, (lo + hi) / 2, hi]).round(3).tolist(), 'off by', np.abs(Y[g] - np.polyval(f, X[g])).max().round(4)); return f
def dots(P, T): q = P[T]; return np.vstack([q.reshape(-1, 3), q.mean(1), q[:, [0, 1]].mean(1), q[:, [1, 2]].mean(1), q[:, [2, 0]].mean(1)])
def top(v, t): n = v[t][:, :, 3:6].mean(1); return t[n[:, 2] > .3]
d88 = dots(hood.v[:, :3], top(hood.v, hood.t)); d91 = np.vstack([dots(put(v, t)[:, :3], top(v, t)) for v, t in HP])
b88, b91 = edge(d88, 'x', 0, .68, .04), edge(d91, 'x', 0, .68, .04)
def back(w): w = w.copy(); a = np.minimum(np.abs(w[:, 0]), .72); e = np.polyval(b91, a); w[:, 1] += (np.polyval(b88, a) - e) * np.clip((1.5 - w[:, 1]) / (1.5 - e), 0, 1.1); return w
s88, s91 = edge(d88, 'y', .85, 1.45, .05), edge(back(d91), 'y', .85, 1.45, .05)
def drawn(w):
    w = back(w); y = np.clip(w[:, 1], .7, 1.45); w[:, 0] *= 1 + ((np.polyval(s88, y) + .003) / np.polyval(s91, y) - 1) * ease((1.55 - w[:, 1]) / .3); return w
ho = outer(HP); hq = drawn(ho[:, :3]); up = ho[:, 5] > .5; hfield = hood.bend(hq[up], ho[up, 3:6], .03, 2)
def seat(which, w):
    if which == 'marker': w = w.copy(); w[:, :3] += wfield(w[:, :3])
    elif which == 'hood': w = drawn(w); w[:, 2] += hfield(w[:, :3])[:, 2] * ease((1.55 - w[:, 1]) / .5)
    elif which == 'tail': w = fit(w); w[:, :3] += tfield(w[:, :3])
    elif which == 'bumper': w = w.copy(); w[:, :3] += bfield(w[:, :3]) * ease((w[:, 2] + .06) / .08)[:, None]
    return w
LAMP = dict(cat='textured', shader='vehicle_lightsemissive.sps'); LENS = dict(cat='textured', shader='vehicle_badges.sps')       # (on the part's own bone: the port gives a see-through cover over a lamp to that lamp)
for p, v, t in sir:
    b, m, paint = p['bone'], p['material'], p['category'] == 'paint'; c = v[t].mean(1)[:, :3] + SHIFT; ax = np.abs(c[:, 0]); dark = m.startswith(TEXT)
    lens = any(q in m for q in ('ridges_002b', 'transp', 'gls_', 'squares_0', 'clear red')); root = {'bumper_r': 'part_r'}.get(b, 'part_f')
    if m.startswith('squares_018 tw'): take('rear', dict(p, material=m + ' [lens]'), v, t, 'part_r', **LENS, out=.002, on='tail'); continue       # (the reverse lamps' clear cover)
    if p['category'] == 'decal' or 'plate' in m: continue
    if b == 'bumper_f' and (paint or dark): take('front', p, v, t, 'part_f', layer='ID 2' if paint else 'ID 65')
    elif b in ('misc_c', 'misc_f') and dark: take('front', p, v, t, 'part_f', layer='ID 65', out=.001)
    elif b in ('bumper_f', 'misc_c', 'misc_f'):
        for s, k in halves(v, t):
            for name, q in (('headlight_%s' % s, ax < .665), ('indicator_%sf' % s, ax >= .665)) if b != 'bumper_f' else (('indicator_%sf' % s, ax > 0),):
                vv, tt = cut(v, t, k & q); take('front', p, vv, tt, 'part_f' if lens else name + '_mod', **(LENS if lens else LAMP))
    elif b == 'bodyshell' and paint:
        for s, k in halves(v, t):
            vv, tt = cut(v, t, k & (ax > .55) & (c[:, 1] > .5))
            if not len(tt): continue
            w = put(vv, tt, out=.0005)
            for f in (lambda q: q[:, 1] - JOIN + .004, lambda q: .352 - q[:, 2], lambda q: q[:, 2] - .028, lambda q: np.abs(q[:, 0]) - .60):
                if len(tt): w, tt = clip(w, tt, f)
            bring('front', p, settle(w), tt, 'part_f', 'ID %d' % (61 if s == 'l' else 62))
    elif b == 'bodyshell':                                # the side markers in the wings
        for s, k in halves(v, t):
            vv, tt = cut(v, t, k & (ax > .79) & (c[:, 1] > .70) & (c[:, 1] < .90) & (c[:, 2] > .10) & (c[:, 2] < .20))
            take('front', p, vv, tt, 'part_f' if lens else 'indicator_%sf_mod' % s, **(LENS if lens else LAMP), out=.001, on='marker')
    elif b == 'bumper_r': take('rear', p, v, t, 'part_r', layer='ID 3' if paint else 'ID 66', on='bumper')
    elif b == 'bonnet': take('hood', p, v, t, 'part_h', layer='ID 1' if paint else 'ID 65' if dark or 'rug' in m else 'ID 1', on='hood')
    elif b in ('misc_e', 'misc_g'):
        # Across the tail, from the middle: dark red panel (.236), grey-white reverse (.336), red brake and tail, amber turn (.615 to .72), red round the corner.
        # ("[lens]": the port makes a cover a lens wherever it is; the panel, far from a lamp, came out as bright mesh. The dark red one is the frame, others the lamps' faces.)
        turn = (ax >= .615) & (ax < .72); rev = (ax >= .236) & (ax < .336)
        if lens:
            vv, tt = cut(v, t, ax > (-1 if 't orange red' in m else .2)); take('rear', dict(p, material=m + ' [lens]'), vv, tt, 'part_r', **LENS, out=.0035 if 'orange' in m and 'red' not in m else .002, on='tail')
            continue
        if dark and 'rgba4d' not in m: take('rear', p, v, t, 'part_r', layer='ID 66', out=.001, on='tail'); continue
        vv, tt = cut(v, t, ax < .236); take('rear', p, vv, tt, 'part_r', layer='ID 66', out=.001, on='tail')
        if 'efd3a7' in m: vv, tt = cut(v, t, rev); take('rear', p, vv, tt, 'part_r', layer='ID 136', out=.002, on='tail')       # (a grey plastic: the part has no shader with a picture, which came out chrome)
        for s, k in halves(v, t):
            vv, tt = cut(v, t, k & turn); take('rear', p, vv, tt, 'part_r', layer='ID 96', out=.002, on='tail')       # (the game's part has four lamps: the turn signal only looks the part)
            for name, q in (('brakelight_%s' % s, (ax >= .336) & (ax < .48)), ('taillight_%s' % s, (ax >= .48) & (ax < .615) | (ax >= .72))): vv, tt = cut(v, t, k & q); take('rear', p, vv, tt, name + '_mod', **LAMP, out=.002, on='tail')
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
for p, v, t in old: obj('old', p, v, t, (.35, .65, .35, 1) if p['category'] == 'paint' else (.2, .45, .75, 1) if 'l' in p['material'][:1] else (.3, .3, .32, 1))
for w, L in K.items():
    for p, v, t in L: obj(w, p, v + np.r_[BONNET, np.zeros(5)] if w == 'hood' else v, t, (.05, .05, .05, 1) if p['layer'] in ('ID 65', 'ID 66') else (.85, .15, .15, 1) if p['category'] == 'paint' else (.95, .55, .1, 1) if 'ind' in p['bone'] else (.6, .8, .95, 1) if 'head' in p['bone'] or 'rev' in p['bone'] else (.75, .1, .5, 1) if 'brake' in p['bone'] else (.5, .1, .75, 1))
F88 = ('bumper_f', 'wing_lf', 'wing_rf'); R88 = ('bumper_r', 'taillight_l', 'taillight_r')
def shot(f, kinds, hide, dr, at, sc):
    for k, b, o in O: o.hide_render = k not in kinds or (k == 'old' and b in hide)
    dr = Vector(dr).normalized(); co.location = Vector(at) + dr * 5; co.rotation_euler = (-dr).to_track_quat('-Z', 'Y').to_euler(); cam.ortho_scale = sc; S.render.filepath = f'{OUT}/{f}.jpg'; bpy.ops.render.render(write_still=True)
shot('a', ('old', 'front'), F88, (-.8, 1.4, .4), (0, 1.4, .1), 2.2); shot('b', ('old', 'front', 'hood'), F88 + ('bonnet',), (-.5, 1.4, .6), (0, 1.4, .1), 2.2)
shot('c', ('old', 'rear'), R88, (-.8, -1.4, .35), (0, -1.5, .15), 2.2); shot('d', ('old', 'front'), F88, (-1, .1, .1), (0, 1.2, .1), 1.7)
