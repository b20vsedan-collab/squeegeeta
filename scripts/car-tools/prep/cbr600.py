"""The CBR600RR in the owner's scheme: the flames, the middle fairing and the mechanics fixed black, the rest left to the paint.
The mod's model is opened through Sollumz, its painted faces cut along the design's lines (drawn from the side, y forward and
z up in metres) and given flat materials.   blender -b -P cbr600.py -- <folder with the .yft.xml> <name> <out.blend> <black|white> [picture stem]"""
import bpy, bmesh, sys, os, numpy as np
from mathutils import Vector
A = sys.argv[sys.argv.index('--') + 1:]; src, name, out, lines = A[:4]
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
bpy.ops.sollumz.import_assets(directory=os.path.abspath(src) + os.sep, files=[{'name': name + '.yft.xml'}])
S = bpy.context.scene; bpy.context.view_layer.update()
def flat(n, c):
    i = bpy.data.images.get(n) or bpy.data.images.new(n, 16, 16, alpha=True); i.pixels.foreach_set(np.tile(np.array((*c, 1), np.float32), 256)); i.update(); i.pack(); return i
def material(n, shader, colour, spec):
    k = bpy.data.materials.new(n); k.use_nodes = True; k.shader_properties.filename = shader; t = k.node_tree; b = next(x for x in t.nodes if x.type == 'BSDF_PRINCIPLED')
    d = t.nodes.new('ShaderNodeTexImage'); d.name = 'DiffuseSampler'; d.image = flat('c_' + n, colour); t.links.new(d.outputs[0], b.inputs['Base Color'])
    s = t.nodes.new('ShaderNodeTexImage'); s.name = 'SpecSampler'; s.image = flat('s_' + n, (*spec, 0)); s.image.colorspace_settings.name = 'Non-Color'; t.nodes.active = d; return k
g = lambda v: (v / 255,) * 3
graphic = material('graphic [ID 112]', 'vehicle_paint1.sps', g(6), (.6, .9)) if lines == 'black' else material('graphic', 'vehicle_mesh.sps', g(235), (.6, .9)); matte = material('matte [ID 126]', 'vehicle_paint1.sps', g(13), (.25, .35)); metal = material('metal', 'vehicle_mesh.sps', g(12), (.4, .6))
px = lambda pts: [((x - 750) / 638.3, 0.12 - (y - 450) / 638.3) for x, y in pts]
D = runpy = None
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'cbr600-design.py')).read())   # SHAPES: (material, objects or None, points)
SHAPES = [(m, objs, px(p)) for m, objs, p in SHAPES]
def inside(p, poly):
    c = False; y, z = p
    for (y1, z1), (y2, z2) in zip(poly, poly[1:] + poly[:1]):
        if (z1 > z) != (z2 > z) and y < (y2 - y1) * (z - z1) / (z2 - z1) + y1: c = not c
    return c
def is_paint(m): return m is not None and '[PRIMARY]' in m.name
for o in [o for o in bpy.data.objects if o.type == 'MESH' and any(is_paint(m) for m in o.data.materials)]:
    full = o.copy(); full.data = o.data.copy(); bpy.context.collection.objects.link(full)
    W = o.matrix_world; slots = {i for i, m in enumerate(o.data.materials) if is_paint(m)}; bm = bmesh.new(); bm.from_mesh(o.data); bm.transform(W); before = len(bm.faces)
    for _, objs, poly in SHAPES:
        if objs and o.name.split('.')[0] not in objs: continue
        for a, b in zip(poly, poly[1:] + poly[:1]):
            lo, hi = np.minimum(a, b) - 1e-4, np.maximum(a, b) + 1e-4; n = Vector((0, b[1] - a[1], a[0] - b[0])).normalized(); co = Vector((0, *a)); f = []
            for q in bm.faces:
                if q.material_index not in slots: continue
                ys = [v.co.y for v in q.verts]; zs = [v.co.z for v in q.verts]
                if max(ys) < lo[0] or min(ys) > hi[0] or max(zs) < lo[1] or min(zs) > hi[1]: continue
                d = [(v.co - co).dot(n) for v in q.verts]
                if min(d) < -1e-5 and max(d) > 1e-5: f.append(q)
            if f: bmesh.ops.bisect_plane(bm, geom=list({*f, *(e for q in f for e in q.edges), *(v for q in f for v in q.verts)}), dist=1e-5, plane_co=co, plane_no=n)
    at = {}
    for m in (graphic, matte): o.data.materials.append(m); at[m.name.split(' ')[0]] = len(o.data.materials) - 1
    count = {}
    for q in bm.faces:
        if q.material_index not in slots: continue
        c = q.calc_center_median(); hit = None
        for m, objs, poly in SHAPES:
            if (not objs or o.name.split('.')[0] in objs) and inside((c.y, c.z), poly): hit = m
        if hit: q.material_index = at[hit]; count[hit] = count.get(hit, 0) + 1
    bmesh.ops.triangulate(bm, faces=[q for q in bm.faces if len(q.verts) > 3]); bm.transform(W.inverted()); bm.to_mesh(o.data); bm.free()
    n = o.modifiers.new('n', 'DATA_TRANSFER'); n.object = full; n.use_loop_data = True; n.data_types_loops = {'CUSTOM_NORMAL'}; n.loop_mapping = 'POLYINTERP_LNORPROJ'
    fresh = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.remove(n); o.data = fresh; bpy.data.objects.remove(full); print('CUT', o.name, before, '->', len(fresh.polygons), count)
# The paint areas: each piece of the bike on the donor's own material ID ("[ID n]", see LayerId in the converter), which the shop's
# paint zones list: 0 nose, 110 sides, 111 belly, 4 tank, 1 tail, 2 front fender (all follow the main respray), 6 main frame,
# 113 subframe, 61 swingarm, 59 forks, 46 seat. 126 (matte black plastic) is in no zone: no paint reaches it.
ids = {}
def painted(n):
    if n not in ids:
        k = material('area%d [ID %d]' % (n, n), 'vehicle_paint1.sps', g(120), (.5, .5)); ids[n] = k
    return ids[n]
AREAS = [  # object, material, lowest and highest corner (either side of the bike), ID
 ('bodyshell', 'paint', (-.26, .43, .35), (.25, .86, .75), 0), ('bodyshell', 'paint', (-.22, -.18, .42), (.22, .40, .65), 4), ('bodyshell', 'paint', (-.23, -.16, -.13), (.13, .24, .44), 6),
 ('bodyshell', 'paint', (.06, .06, .25), (.28, .85, .50), 110), ('carenagem', 'paint', None, None, 111), ('rabeta', 'paint', None, None, 1), ('forks_l', 'paint', None, None, 2),
 ('bodyshell', 'preto fosco', (-.23, -.18, -.13), (.23, .24, .44), 6), ('partes', 'preto fosco', (.12, -.38, .07), (.18, -.19, .32), 113), ('partes', 'chrome_lake', (-.18, -.56, .25), (.17, -.21, .44), 113),
 ('partes', 'chrome_lake', (-.23, -.55, .24), (-.16, -.32, .39), 113), ('forks_rear', 'preto fosco', (-.19, -.80, -.09), (.15, -.14, .20), 61), ('forks_u', 'preto fosco', (.09, .51, .03), (.16, .74, .49), 59),
 ('forks_u', 'preto fosco', (.09, .46, .14), (.16, .70, .60), 59), ('banco', 'preto fosco', None, None, 46), ('bodyshell', 'preto fosco', (-.22, -.43, .25), (.21, .19, .50), 126), ('carenagem', 'preto fosco', None, None, 126)]
def pieces(me, M):
    n = len(me.vertices); v = np.empty(n * 3); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
    _, w = np.unique(np.round(v, 5), axis=0, return_inverse=True); w = w.ravel(); first = np.array([w[p.vertices[0]] for p in me.polygons]); E = np.empty(len(me.edges) * 2, int); me.edges.foreach_get('vertices', E); e = w[E].reshape(-1, 2); p = np.arange(w.max() + 1)
    while True:
        q = p.copy(); m = np.minimum(p[e[:, 0]], p[e[:, 1]]); np.minimum.at(q, e[:, 0], m); np.minimum.at(q, e[:, 1], m); q = q[q]
        if (q == p).all(): return v, p[first]
        p = q
used = set()
for o in [o for o in bpy.data.objects if o.type == 'MESH' and o.name.split('.')[0] in {a[0] for a in AREAS}]:
    me = o.data; v, comp = pieces(me, np.array(o.matrix_world)); mi = np.empty(len(me.polygons), np.int32); me.polygons.foreach_get('material_index', mi); names = ['paint' if is_paint(m) else m.name.split('.')[0] for m in me.materials]; slot = {}
    corners = [np.array(p.vertices[:]) for p in me.polygons]; out_ = mi.copy()
    mt_ = [i for i, n in enumerate(names) if n == 'matte [ID 126]']   # a panel mostly matte is matte to its edges
    area = np.empty(len(me.polygons)); me.polygons.foreach_get('area', area)
    for c in np.unique(comp[np.isin(mi, mt_)]):
        if area[(comp == c) & np.isin(mi, mt_)].sum() > .5 * area[comp == c].sum(): f = (comp == c) & np.array([names[i] == 'paint' for i in mi]); mi[f] = out_[f] = mt_[0]
    for mt in np.unique(mi):
        rules = [(k, a) for k, a in enumerate(AREAS) if a[0] == o.name.split('.')[0] and a[1] == names[mt]]
        for c in np.unique(comp[mi == mt]) if rules else ():
            f = np.where((comp == c) & (mi == mt))[0]; x = v[np.concatenate([corners[i] for i in f])]; lo, hi = x.min(0), x.max(0)
            for k, (_, _, l, h, n) in rules:
                if l is not None:
                    sides = [(l, h), ((-h[0], *l[1:]), (-l[0], *h[1:]))]
                    if not any(np.abs(lo - a_).max() < .02 and np.abs(hi - b_).max() < .02 for a_, b_ in sides): continue
                if n not in slot: me.materials.append(painted(n)); slot[n] = len(me.materials) - 1
                out_[f] = slot[n]; used.add(k); break
    me.polygons.foreach_set('material_index', out_); me.update()
print('AREAS not found', [AREAS[k] for k in range(len(AREAS)) if k not in used])
# What stays black is black (the mod's is a dark gray), and nothing on the bike is chrome but the lamps' reflectors and the mirrors.
for m in bpy.data.materials:
    if m.name.split('.')[0] == 'preto fosco' and m.use_nodes:
        for n in m.node_tree.nodes:
            if n.type == 'TEX_IMAGE' and n.name.startswith('DiffuseSampler'): n.image = flat('c_fosco', g(13))
silver = material('silver', 'vehicle_mesh.sps', g(150), (.35, .4))
for o in bpy.data.objects:
    if o.type != 'MESH': continue
    for s in o.material_slots:
        n = s.material.name.split('.')[0] if s.material else ''
        if n == 'dourado' or n == 'chrome_lake' and o.name.split('.')[0] in ('partes', 'escape', 'forks_rear'): s.material = metal
        elif n == 'chrome_lake' and o.name.split('.')[0] in ('forks_l', 'handlebars'): s.material = silver
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(out), compress=True); open(os.path.splitext(out)[0] + '.yft', 'wb').close(); print('SAVED', out)
if len(A) > 4:
    for m in bpy.data.materials:
        i = next((n.image for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.name.startswith('DiffuseSampler') and n.image), None) if m.use_nodes else None
        R = (.62, .008, .008); PIC = {0: R, 110: R, 111: R, 4: R, 1: R, 2: R, 6: (.012,) * 3, 113: (.3, .31, .32), 61: (.012,) * 3, 59: (.02,) * 3, 46: (.015,) * 3, 126: (.015,) * 3, 112: (0, 0, 0)}; idn = int(m.name.split('[ID ')[1].split(']')[0]) if '[ID ' in m.name else -1
        c = PIC[idn] if idn >= 0 else (.75, .01, .01) if is_paint(m) else (.02, .03, .04) if 'glass' in m.name else (.02,) * 3 if 'tyre' in m.name else tuple(i.pixels[:3]) if i and len(i.pixels) else (.3,) * 3
        m.diffuse_color = (*[(x if is_paint(m) or idn >= 0 else x ** 2.2) for x in c], 1); m.roughness = .35
    for o in bpy.data.objects:
        if o.type == 'EMPTY' or '.col' in o.name or 'BOUND' in str(getattr(o, 'sollum_type', '')).upper(): o.hide_render = True
    S.render.engine = 'BLENDER_WORKBENCH'; S.display.shading.light = 'STUDIO'; S.display.shading.color_type = 'MATERIAL'; S.display.shading.show_specular_highlight = True; S.render.resolution_x, S.render.resolution_y = 1500, 900
    S.world = S.world or bpy.data.worlds.new('w'); S.world.color = (.35, .38, .42); S.render.film_transparent = False
    co = bpy.data.cameras.new('c'); cam = bpy.data.objects.new('c', co); bpy.context.collection.objects.link(cam); S.camera = cam; co.type = 'ORTHO'; co.ortho_scale = 2.35; S.render.image_settings.file_format = 'JPEG'
    for n, d in (('r', (5, 0, .12)), ('l', (-5, 0, .12)), ('q', (3.6, 4, 1.6)), ('b', (3.5, -4, 2.2))):
        cam.location = d; cam.rotation_euler = (Vector((0, 0, .12)) - Vector(d)).to_track_quat('-Z', 'Y').to_euler(); S.render.filepath = A[4] + '_' + n + '.jpg'; bpy.ops.render.render(write_still=True)
