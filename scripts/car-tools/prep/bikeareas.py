"""A GTA V bike's parts on the paint shop's areas: every loose piece gets the material ID ("[ID n]") its rule gives.
blender -b -P bikeareas.py -- <folder with the .yft.xml> <name> <out.blend> <rules: fireblade|cbr1000|glide>
All bikes: 0 nose or fairing, 110 sides, 111 belly, 4 tank, 1 tail, 2 front fender, 46 seat (0 to 5, 107 to 111 follow the main
respray). Which other IDs look right unpainted is each donor's own table: chrome is material 0x42725904, black plastic 0x5015ED7C."""
import bpy, sys, os, numpy as np
src, name, out, which = sys.argv[sys.argv.index('--') + 1:][:4]
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
bpy.ops.sollumz.import_assets(directory=os.path.abspath(src) + os.sep, files=[{'name': name + '.yft.xml'}]); bpy.context.view_layer.update()
def body(lo, hi):   # a sport bike's painted panels
    c = (lo + hi) / 2; wide = lo[0] < -.03 and hi[0] > .03
    if c[1] < -.25: return 1
    if hi[2] < .1 or lo[2] < -.15 and hi[2] < .16: return 0
    if wide and c[1] < .32 and c[2] > .2: return 4
    if wide and c[1] > .45 and lo[2] > .1: return 0
    return 0   # (110 and 111 only follow the main respray: a fairing in one piece is all 0, which has an area of its own)
def fireblade(o, m, paint, lo, hi):
    if o == 'forks_l' and paint: return 2
    if paint: return body(lo, hi)
    if o == 'bodyshell' and m == 'plastic_d8' and hi[1] < .05 and lo[2] > .15: return 46
    if o == 'chassis' and m == 'plastic_d8.001': return 6
    if o == 'swingarm' and m == 'plastic_d8.002': return 7
def cbr1000(o, m, paint, lo, hi):
    if o == 'misc_a' and paint: return 2
    if paint: return body(lo - (0, 0, .15), hi - (0, 0, .15))
    if o == 'misc_c': return 46
    if o == 'chassis' and m == 'blackmttt.001' or o == 'chassis' and m == 'blackmttt': return 6
    if o == 'misc_h' and m == 'cbr2020swingarmblack': return 7
def glide(o, m, paint, lo, hi):
    c = (lo + hi) / 2; n = m.split('.')[0]
    if m == 'black.002':
        return {'forks_l': 2, 'misc_c': 4, 'misc_d': 0, 'extra_3': 107 if c[0] < 0 else 108}.get(o, 3 if c[1] < -.75 or lo[1] < -.9 else 5)
    if o == 'misc_e' and m == 'roof.001': return 46
    if not paint: return None
    if n == 'brons': return 22
    if n in ('dmetal', 'med'): return None if n == 'med' else 126
    if o == 'misc_a': return 126
    if o in ('misc_e', 'misc_d', 'handlebars', 'kicksstand') or o == 'bodyshell' and lo[2] > .3: return 127
    if o in ('forks_l', 'forks_u'): return 128
    return 80
rule = globals()[which]
def flat(n, c):
    i = bpy.data.images.new(n, 16, 16, alpha=True); i.pixels.foreach_set(np.tile(np.array((*c, 1), np.float32), 256)); i.update(); i.pack(); return i
made = {}
def painted(k, n):   # a wrap's own paint (vehicle_paint3 on the Fireblade) keeps its material, else its second map would go
    keep = k.shader_properties.filename.startswith('vehicle_paint3'); key = (k.name if keep else '', n)
    if key not in made:
        if keep: a = k.copy(); a.name = '%s [ID %d]' % (k.name.split(' [')[0], n)
        else:
            a = bpy.data.materials.new('area%d [ID %d]' % (n, n)); a.use_nodes = True; a.shader_properties.filename = 'vehicle_paint1.sps'; t = a.node_tree; b = next(x for x in t.nodes if x.type == 'BSDF_PRINCIPLED')
            d = t.nodes.new('ShaderNodeTexImage'); d.name = 'DiffuseSampler'; d.image = flat('c%d' % n, (.47,) * 3); t.links.new(d.outputs[0], b.inputs['Base Color'])
            s = t.nodes.new('ShaderNodeTexImage'); s.name = 'SpecSampler'; s.image = flat('s%d' % n, (.5, .5, 0)); s.image.colorspace_settings.name = 'Non-Color'; t.nodes.active = d
        made[key] = a
    return made[key]
def pieces(me, M):
    v = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
    _, w = np.unique(np.round(v, 4), axis=0, return_inverse=True); w = w.ravel(); first = np.array([w[p.vertices[0]] for p in me.polygons]); E = np.empty(len(me.edges) * 2, int); me.edges.foreach_get('vertices', E); e = w[E].reshape(-1, 2); p = np.arange(w.max() + 1)
    while True:
        q = p.copy(); m = np.minimum(p[e[:, 0]], p[e[:, 1]]); np.minimum.at(q, e[:, 0], m); np.minimum.at(q, e[:, 1], m); q = q[q]
        if (q == p).all(): return v, p[first]
        p = q
for o in [o for o in bpy.data.objects if o.type == 'MESH' and '.col' not in o.name and 'wheel' not in o.name and 'disc' not in o.name and o.data.polygons]:
    me = o.data; v, comp = pieces(me, np.array(o.matrix_world)); mi = np.empty(len(me.polygons), np.int32); me.polygons.foreach_get('material_index', mi); new = mi.copy(); slot = {}; mats = list(me.materials); area = np.empty(len(me.polygons)); me.polygons.foreach_get('area', area)
    corners = [np.array(p.vertices[:]) for p in me.polygons]; tell = {}
    for k in np.unique(mi):
        m = mats[k]; paint = m.shader_properties.filename.startswith('vehicle_paint'); mn = m.name.replace(' [PRIMARY]', '').replace(' [SECONDARY]', '')
        for c in np.unique(comp[mi == k]):
            f = np.where((comp == c) & (mi == k))[0]; x = v[np.concatenate([corners[i] for i in f])]; lo, hi = x.min(0), x.max(0); n = rule(o.name.split('.')[0], mn, paint, lo, hi)
            if n is None: continue
            a = painted(m, n)
            if a.name not in slot: me.materials.append(a); slot[a.name] = len(me.materials) - 1
            new[f] = slot[a.name]; tell[n] = tell.get(n, 0) + area[f].sum()
            if area[f].sum() > .05 and which != 'glide' and paint: print('PIECE', o.name, n, '%.2f' % area[f].sum(), lo.round(2), hi.round(2))
    me.polygons.foreach_set('material_index', new); me.update()
    if tell: print('AREAS', o.name, {k: round(float(a), 2) for k, a in tell.items()})
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(out), compress=True); open(os.path.splitext(out)[0] + '.yft', 'wb').close(); print('SAVED', out)
