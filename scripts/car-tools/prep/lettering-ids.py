"""A design's lettering as part of the model: its own faces get paint IDs the shop never repaints (docs/motorcycle-modding.md, "A third bike").
python lettering-ids.py <in.o6veh> <out.o6veh> <design.rgba, square, alpha 0 = the sprayed colour> [paint ID 4] [light ID 200] [grey ID 201]
The model needs its design sheet in texture slot 30 (OPENSIX_PAINT_SHEET). The IDs' colours: livery-records.cs, id200=1 id201=3."""
import json
import struct
import sys
import zipfile

import numpy as np

import damagewrap as w


def geometries(b):
    seen = set()
    for lod in range(4):
        h = w.ptr(b, w.ptr(b, 24) + 80 + 8 * lod)
        for m in w.array(b, h) if h else []:
            for x in w.array(b, m + 8):
                if x not in seen:
                    seen.add(x)
                    yield x


src, dst, design, *ids = sys.argv[1:]
PAINT, LIGHT, GREY = [int(x) for x in ids] + [4, 200, 201][len(ids):]
W = np.fromfile(design, 'u1')
S = int((len(W) // 4) ** .5)
W = W.reshape(S, S, 4)
z = zipfile.ZipFile(src)
new = {}
for e in json.loads(z.read('manifest.json'))['entries']:
    b, g = bytearray(z.read(e['file'])), e['flags']
    for x in geometries(b):
        vb = w.ptr(b, x + 8)
        decl = w.ptr(b, vb + 64)
        off = w.ptr(b, vb + 24) + (g & 0xfffffff0)
        n = struct.unpack_from('<I', b, decl + 312)[0] >> 10
        at = lambda i: off + struct.unpack_from('<I', b, decl + 4 * i)[0]
        if b[decl + 208 + 24] != 4 or b[decl + 208 + 30] != 4:
            continue
        look = np.frombuffer(bytes(b[at(24):at(24) + 4 * n]), 'u1').reshape(n, 4).copy()
        t = w.triangles(b, g, x)
        t = t[look[t[:, 0], 3] == PAINT]
        if not len(t):
            continue
        if np.isin(look[:, 3], [LIGHT, GREY]).any():
            sys.exit('%s already uses ID %d or %d' % (e['entry'], LIGHT, GREY))
        uv = np.frombuffer(bytes(b[at(30):at(30) + 4 * n]), '<i2').reshape(n, 2)[t] / 8192.
        mid = uv.mean(1)[:, None]
        q = np.clip((np.concatenate([mid, uv * .6 + mid * .4], 1) * S).astype(int), 0, S - 1)
        c = W[q[..., 1], q[..., 0]]
        on = (c[..., 3] > 0).all(1)
        light = c[:, 0, 0] > 200
        a, d, rest = [np.unique(t[k]) for k in (on & light, on & ~light, ~on)]
        if len(np.intersect1d(np.r_[a, d], rest)) or len(np.intersect1d(a, d)):
            sys.exit('%s: the lettering shares corners with the panel' % e['entry'])
        look[a, 3], look[d, 3] = LIGHT, GREY
        b[at(24):at(24) + 4 * n] = look.tobytes()
        print(e['entry'], 'faces', len(t), 'light', (on & light).sum(), 'grey', (on & ~light).sum())
    new[e['file']] = bytes(b)
with zipfile.ZipFile(dst, 'w', zipfile.ZIP_DEFLATED) as o:
    for i in z.infolist():
        o.writestr(i.filename, new.get(i.filename) or z.read(i.filename))
