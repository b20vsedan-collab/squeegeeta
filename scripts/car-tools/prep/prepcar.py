"""Makes a car model of any origin (FBX, GLB) into what OpenSix's vehicle port reads: <out>.blend, laid out as Sollumz lays
out a GTA V car (an armature with GTA V's bones, one mesh a bone, materials with a GTA V shader, collision bounds).
What only a person can tell (which piece is what) is in the car's own file (fk8.py ...): it gives a dict CAR and rule().

    blender -b -P prepcar.py -- <car.py> <model> <out.blend> [picture stem]
"""
import bpy, json, sys, os, math, runpy, colorsys
import numpy as np
from mathutils import Matrix, Vector
A = sys.argv[sys.argv.index('--') + 1:]
cfg = runpy.run_path(A[0]); CAR, rule = cfg['CAR'], cfg['rule']; src, out = A[1], A[2]
bpy.ops.wm.read_homefile(use_empty=True)
# 'also': more models put into this one (a cabin from another car), each a dict of file, scale, turn, move, stretch, skip, crease, decimate, cut and rule.
old = []
for job in [dict(CAR, file=src, rule=rule, cut=cfg.get('cut'))] + CAR.get('also', []):
    was = set(bpy.data.objects); f = job['file']
    (bpy.ops.import_scene.fbx if f.lower().endswith('fbx') else bpy.ops.import_scene.gltf)(filepath=f)
    T = Matrix.Translation(job.get('move', (0, 0, 0))) @ Matrix.Diagonal((*job.get('stretch', (1, 1, 1)), 1)) @ (Matrix.Rotation(math.pi, 4, 'Z') if job['turn'] else Matrix()) @ Matrix.Scale(job['scale'], 4)
    old += [(o, T, job) for o in bpy.data.objects if o not in was and o.type == 'MESH' and len(o.data.polygons)]
def named(d, name): return d.get(next((k for k in d if name.startswith(k)), None))
def lighter(o, ratio):
    """The mesh with fewer triangles, its corner normals taken from the full one."""
    import bmesh
    full = o.copy(); full.data = o.data.copy(); bpy.context.scene.collection.objects.link(full); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4 / max(o.matrix_world.to_scale())); bm.to_mesh(o.data); bm.free()
    d = o.modifiers.new('d', 'DECIMATE'); d.ratio = ratio
    n = o.modifiers.new('n', 'DATA_TRANSFER'); n.object = full; n.use_loop_data = True; n.data_types_loops = {'CUSTOM_NORMAL'}; n.loop_mapping = 'POLYINTERP_LNORPROJ'
    o.data = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); bpy.data.objects.remove(full)
texdir = CAR['textures']

def image(name, build):
    """A picture built from the model's own ones, packed into the .blend: build() gives h x w x 4 stored values, 0 to 1."""
    if name in bpy.data.images: return bpy.data.images[name]
    p = build().astype(np.float32); i = bpy.data.images.new(name, p.shape[1], p.shape[0], alpha=True)
    i.pixels.foreach_set(p.ravel()); i.update(); i.pack(); return i
def load(f):
    i = bpy.data.images.load(os.path.join(texdir, f), check_existing=True); i.colorspace_settings.name = 'Non-Color'
    p = np.empty(i.size[0] * i.size[1] * 4, np.float32); i.pixels.foreach_get(p); return p.reshape(i.size[1], i.size[0], 4).copy()
def size_to(p, h, w): return p[(np.arange(h) * p.shape[0] // h)][:, (np.arange(w) * p.shape[1] // w)]
def flat(rgba): return lambda: np.tile(np.array(rgba, np.float32), (16, 16, 1))
def colour_of(m):
    def build():
        p = load(m['image'])
        if 'glow' in m: e = load(m['glow']); p[:, :, :3] = np.maximum(p[:, :, :3], size_to(e, *p.shape[:2])[:, :, :3])
        if m.get('own alpha'): return p
        p[:, :, 3] = size_to(load(m['alpha']), *p.shape[:2])[:, :, 2] if 'alpha' in m else 1
        return p
    return image('c_' + m['image'], build) if 'image' in m else image('c_%s_%02X' % ('_'.join('%02X' % round(c * 255) for c in m['flat']), round(m.get('see', 1) * 255)), flat((*m['flat'], m.get('see', 1))))
def spec_of(m):
    def build():                                        # metalness R, roughness G -> GTA V's strength R, gloss G
        p = load(m['mr']); q = np.ones_like(p); metal = p[:, :, 0]; gloss = 1 - p[:, :, 1]
        q[:, :, 0] = np.maximum(metal, 0.3); q[:, :, 1] = np.maximum(gloss, metal * 0.9); q[:, :, 2] = 0; return q
    if 'mr' in m: i = image('s_' + m['mr'], build)
    else: r, g = m.get('spec', (0.3, 0.4)); i = image('s_%02d_%02d' % (r * 100, g * 100), flat((r, g, 0, 1)))
    i.colorspace_settings.name = 'Non-Color'; return i
made = {}
def material(name):
    if name in made: return made[name]
    m = CAR['materials'][name]; k = bpy.data.materials.new(name + (' [ID %d]' % m['id'] if 'id' in m else ' [PRIMARY]' if m['shader'].startswith('vehicle_paint') else '')); k.use_nodes = True
    k.shader_properties.filename = m['shader'] + '.sps'; t = k.node_tree; b = next(n for n in t.nodes if n.type == 'BSDF_PRINCIPLED')
    d = t.nodes.new('ShaderNodeTexImage'); d.name = 'DiffuseSampler'; d.image = colour_of(m); t.links.new(d.outputs[0], b.inputs['Base Color'])
    s = t.nodes.new('ShaderNodeTexImage'); s.name = 'SpecSampler'; s.image = spec_of(m)
    b.inputs['Roughness'].default_value = 0.5; made[name] = k; return k

def segments(P, faces, normals, crease):
    """Faces joined over shared edges (corners within 0.2 mm are one), not over edges sharper than crease; crease None: over corners."""
    key = {}; ids = np.array([key.setdefault(tuple(q), len(key)) for q in np.round(P / 0.0002).astype(np.int64).tolist()])
    up = list(range(len(faces)))
    def find(a):
        while up[a] != a: up[a] = up[up[a]]; a = up[a]
        return a
    seen = {}
    limit = math.cos(math.radians(crease)) if crease else None
    for f, vs in enumerate(faces):
        v = [ids[i] for i in vs]
        for a in range(len(v)):
            keys = [v[a]] if limit is None else [(min(v[a], v[a - 1]), max(v[a], v[a - 1]))]
            for e in keys:
                if limit is None:
                    if e in seen: up[find(f)] = find(seen[e])
                    else: seen[e] = f
                else:
                    for g in seen.setdefault(e, []):
                        if float(normals[f] @ normals[g]) > limit: up[find(f)] = find(g)
                    seen[e].append(f)
    return [find(f) for f in range(len(faces))]

G = {}   # bone -> [positions, normals, uvs, faces (corner counts), materials]
unknown = {}
for o, T, job in old:
    if any(o.name.startswith(s) for s in job['skip']): continue
    ratio = named(job.get('decimate', {}), o.name); was = len(o.data.polygons)
    if ratio: lighter(o, ratio); print('LIGHTER', o.name, was, len(o.data.polygons))
    me = o.data; M = T @ o.matrix_world; N = M.to_3x3().inverted().transposed(); flipped = M.determinant() < 0
    P = np.array([M @ v.co for v in me.vertices]); Q = np.array([(N @ n.vector).normalized() for n in me.corner_normals])
    P[:, 2] += named(job.get('lower', {}), o.name) or 0
    q = named(job.get('squash', {}), o.name)            # (height, share): what lies over the height comes down to that share of it
    if q: P[:, 2] = np.where(P[:, 2] > q[0], q[0] + (P[:, 2] - q[0]) * q[1], P[:, 2])
    faces = [list(p.vertices) for p in me.polygons]; loops = [list(p.loop_indices) for p in me.polygons]
    fn = np.array([(N @ p.normal).normalized() for p in me.polygons]); uv = me.uv_layers.active
    seg = segments(P, faces, fn, named(job['crease'], o.name))
    by = {}
    for f, s in enumerate(seg): by.setdefault((s, me.polygons[f].material_index), []).append(f)
    boxes = {}
    for f, s in enumerate(seg): boxes.setdefault(s, []).extend(faces[f])
    boxes = {s: (P[v].min(0), P[v].max(0)) for s, v in boxes.items()}
    for (s, mi), fs in by.items():
        mat = me.materials[mi].name if mi < len(me.materials) and me.materials[mi] else ''
        lo, hi = boxes[s]; found = job['rule'](o.name, mat, lo, hi, len(fs))
        if found is None: continue
        bone, m = found
        if m is None: unknown[(o.name, mat)] = unknown.get((o.name, mat), 0) + len(fs); m = 'black'
        for f in fs:
            other = job['cut'](o.name, P[faces[f]].mean(0), fn[f], np.mean([uv.data[l].uv for l in loops[f]], 0) if uv else (0, 0)) if job.get('cut') else None      # a face off its piece, onto another bone
            own = m
            if isinstance(other, tuple): other, own = other      # ... or in another material too
            g = G.setdefault(other or bone, [[], [], [], [], []])
            L = loops[f]; V = faces[f]
            if flipped: L = L[::-1]; V = V[::-1]
            for l, v in zip(L, V): g[0].append(P[v]); g[1].append(Q[l]); g[2].append(tuple(uv.data[l].uv) if uv else (0, 0))
            g[3].append(len(L)); g[4].append(own)
print('NO MATERIAL', unknown) if unknown else None
for o in list(bpy.data.objects): bpy.data.objects.remove(o)

bones = dict(CAR['bones'])
def middle(b, k=0): p = np.array(G[b][0]); return tuple((p.min(0) + p.max(0)) / 2)
for b in G:
    if b not in bones: bones[b] = middle(b); print('BONE AT ITS MIDDLE', b)
arm = bpy.data.armatures.new('car'); ao = bpy.data.objects.new('car', arm); S = bpy.context.scene; S.collection.objects.link(ao)
bpy.context.view_layer.objects.active = ao; bpy.ops.object.mode_set(mode='EDIT')
for b, p in bones.items(): e = arm.edit_bones.new(b); e.head = p; e.tail = Vector(p) + Vector((0, 0.1, 0)); e.roll = 0
for b in bones:
    if b != 'chassis': arm.edit_bones[b].parent = arm.edit_bones[CAR['parents'].get(b, 'chassis')]
bpy.ops.object.mode_set(mode='OBJECT')
for b, (axis, low, high) in CAR['hinges'].items():
    c = ao.pose.bones[b].constraints.new('LIMIT_ROTATION'); setattr(c, 'use_limit_' + axis, True); setattr(c, 'min_' + axis, low); setattr(c, 'max_' + axis, high)
def add(name, bone, mesh):
    o = bpy.data.objects.new(name, mesh); S.collection.objects.link(o); o.parent = ao; o.parent_type = 'BONE'; o.parent_bone = bone
    pb = arm.bones[bone]; o.matrix_parent_inverse = (pb.matrix_local @ Matrix.Translation((0, pb.length, 0))).inverted(); return o
total = 0
for b, (P, Q, U, C, M) in G.items():
    key = {}; vi = [key.setdefault(tuple(np.round(p, 6)), len(key)) for p in P]
    F, NN, UU, MM, at = [], [], [], [], 0
    for c, m in zip(C, M):
        v = vi[at:at + c]
        if len(set(v)) == c: F.append(v); NN += Q[at:at + c]; UU += U[at:at + c]; MM.append(m)
        at += c
    # (Two faces on the same corners, back to back, stay two: corners of the second are its own.)
    used, V = set(), [list(k) for k in key]
    for f in F:
        k = tuple(sorted(f))
        if k in used:
            for i in range(len(f)): V.append(V[f[i]]); f[i] = len(V) - 1
        used.add(k)
    me = bpy.data.meshes.new(b); me.from_pydata(V, [], F); names = sorted(set(MM))
    for n in names: me.materials.append(material(n))
    me.polygons.foreach_set('material_index', [names.index(m) for m in MM]); me.polygons.foreach_set('use_smooth', [True] * len(F))
    l = me.uv_layers.new(name='UVMap'); l.data.foreach_set('uv', np.array(UU, np.float32).ravel()); me.normals_split_custom_set([tuple(n) for n in NN]); me.update()
    add(b, b, me); t = sum(len(f) - 2 for f in F); total += t; p = np.array(V); print('PART', b, t, 'box', *('%.2f..%.2f' % z for z in zip(p.min(0), p.max(0))), names)
print('TRIANGLES', total)

# Collision: the body as one closed shell, each panel and pane as the hull of its outside.
import bmesh
def bound(name, bone, bm, count):
    me = bpy.data.meshes.new(name + '.col'); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free(); o = add(name + '.col', bone, me)
    if len(me.polygons) > count:
        d = o.modifiers.new('d', 'DECIMATE'); d.ratio = count / len(me.polygons); dg = bpy.context.evaluated_depsgraph_get()
        o.modifiers.clear() if False else None; m2 = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data = m2
    o.sollum_type = 'sollumz_bound_geometry'; o.hide_render = True; print('BOUND', name, len(o.data.polygons)); return o
own = json.load(open(CAR['collision']['file']))['bounds'] if 'collision' in CAR else []
for d in own:                                           # another model's bounds (a sister car's), moved onto this one
    p = np.array(d['positions']).reshape(-1, 3) + np.array(CAR['collision']['move']); f, k = CAR['collision'].get('nose', (99, 1)); p[:, 1] = np.where(p[:, 1] > f, f + (p[:, 1] - f) * k, p[:, 1])
    if d['bone'] not in bones: continue
    me = bpy.data.meshes.new(d['bound']); me.from_pydata([tuple(q) for q in p], [], np.array(d['indices']).reshape(-1, 3).tolist()); o = add(d['bound'], d['bone'], me); o.sollum_type = d['type']; o.hide_render = True; print('BOUND', d['bone'], p.min(0).round(2), p.max(0).round(2))
for b in () if own else CAR['panels']:
    if b not in G: continue
    bm = bmesh.new(); [bm.verts.new(p) for p in {tuple(np.round(p, 3)) for p in G[b][0]}]
    r = bmesh.ops.convex_hull(bm, input=bm.verts); bmesh.ops.delete(bm, geom=list({g for g in r['geom_interior'] + r['geom_unused'] if isinstance(g, bmesh.types.BMVert)}), context='VERTS'); bound(b, b, bm, 60)
me = bpy.data.meshes.new('shell'); V, F = [], []
for b, (P, Q, U, C, M) in G.items():
    if b in ('steeringwheel',): continue
    at = 0
    for c, m in zip(C, M):
        if m not in CAR.get('no shell', ()): F.append(list(range(len(V) + at, len(V) + at + c)))
        at += c
    V += [tuple(p) for p in P]
me.from_pydata(V, [], F); o = bpy.data.objects.new('shell', me); S.collection.objects.link(o)
r = o.modifiers.new('r', 'REMESH'); r.mode = 'VOXEL'; r.voxel_size = 0.07; m2 = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o)
bm = bmesh.new(); bm.from_mesh(m2)
islands, seen = [], set()
for v in bm.verts:
    if v in seen: continue
    st, isl = [v], []; seen.add(v)
    while st:
        a = st.pop(); isl.append(a)
        for e in a.link_edges:
            w = e.other_vert(a)
            if w not in seen: seen.add(w); st.append(w)
    islands.append(isl)
def size(i): p = np.array([v.co for v in i]); return float(np.prod(p.max(0) - p.min(0)))
keep = set(max(islands, key=size)); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v not in keep], context='VERTS')
if own: bm.free()
else:
    bound('chassis', 'chassis', bm, 500)
    # The vehicle's box (GTA V's chassis_dummy). Without one the donor's kept its own length: 30 cm past the CR-X's nose, and
    # every bump, even a door shut, damaged the front (2026-12-26).
    p = np.vstack([np.array(G[b][0]) for b in G if not b.startswith(('door', 'wheel', 'steering'))]); lo, hi = p.min(0), p.max(0); lo, hi = lo + (.015, .02, .03), hi - (.015, .02, .02)
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=hi - lo, verts=bm.verts); bmesh.ops.translate(bm, vec=(lo + hi) / 2, verts=bm.verts); o = bound('chassis_dummy', 'chassis', bm, 99); o.sollum_type = 'sollumz_bound_box'
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True); open(out[:-6] + '.yft', 'wb').close(); print('SAVED', out)

if len(A) > 3:
    # Each bone's part in its own colour, then as it looks with the panels opened.
    S.render.engine = 'BLENDER_WORKBENCH'; S.render.resolution_x, S.render.resolution_y = 1300, 800; sh = S.display.shading; sh.light = 'STUDIO'; sh.color_type = 'OBJECT'
    for i, o in enumerate(o for o in bpy.data.objects if o.type == 'MESH' and not o.hide_render): o.color = (*colorsys.hsv_to_rgb(i * 0.381 % 1, 0.75, 0.9), 1) if o.name not in ('chassis', 'bodyshell') else (0.75, 0.75, 0.75, 1)
    c = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', c); S.collection.objects.link(co); S.camera = co; c.lens = 55
    def shot(n, d, r=7.5):
        v = Vector(d).normalized(); co.location = Vector((0, 0, 0.7)) + v * r; co.rotation_euler = (-v).to_track_quat('-Z', 'Y').to_euler(); S.render.filepath = A[3] + '_' + n + '.png'; bpy.ops.render.render(write_still=True)
    shot('1', (-1, 1.2, .5)); shot('2', (1, -1.2, .5))
    ao.data.pose_position = 'POSE'
    for b, (axis, low, high) in CAR['hinges'].items():
        pb = ao.pose.bones[b]; pb.rotation_mode = 'XYZ'; setattr(pb.rotation_euler, axis, (low if abs(low) > high else high) * 0.8)
    sh.color_type = 'TEXTURE'; shot('3', (-1, 1.2, .5)); shot('4', (1, -1.2, .5))
