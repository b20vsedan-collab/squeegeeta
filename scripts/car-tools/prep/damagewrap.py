"""Damage coordinates that ran over the edge of their patch and came back on its other side (vertex slot 33 of a drawable).

    python damagewrap.py [--fix] file=flags ...        (flags: the resource's, hex, as in the .parts file; needs numpy)

Slot 33 is a patch, two coordinates on it (0 to 65535) and a depth. The game bends a triangle by where its corners lie on the patch. With
one corner at 65,400 and the next, a centimetre on, at 300 instead of 65,836, the triangle spans the whole patch: nothing to see on a
whole car, and strips of trim pulled across the door after a knock. Stock doors have no such triangle. The coordinates belong at the edge.
Without --fix it counts them: a stock car has under 2 in 1,000, all of them truly large faces.
"""
import struct
import sys

import numpy as np


def ptr(b, a):
    return struct.unpack_from('<Q', b, a)[0] & 0xFFFFFFF


def array(b, a):
    return [ptr(b, ptr(b, a) + 8 * i) for i in range(struct.unpack_from('<H', b, a + 8)[0])] if ptr(b, a) else []


def geometries(b, flags):
    seen = set()
    for lod in range(4):
        h = ptr(b, ptr(b, 24) + 80 + 8 * lod)
        for m in array(b, h) if h else []:
            for x in array(b, m + 8):
                vb = ptr(b, x + 8)
                decl = ptr(b, vb + 64)
                if decl in seen or b[decl + 208 + 33] != 8:
                    continue
                seen.add(decl)
                at = ptr(b, vb + 24) + (flags & 0xFFFFFFF0) + struct.unpack_from('<I', b, decl + 4 * 33)[0]
                n = struct.unpack_from('<I', b, decl + 312)[0] >> 10
                yield at, n, triangles(b, flags, x)


def triangles(b, flags, x):
    a = ptr(b, ptr(b, ptr(b, x + 64)) + 24) + (flags & 0xFFFFFFF0)
    lets, nt, nr = struct.unpack_from('<III', b, a)
    lets &= 131071
    r = np.frombuffer(b, '<I', lets * 4, a + 12).reshape(-1, 4)
    base, count = ((r[:, 0] >> 14 & 1) << 16) | (r[:, 1] & 65535), (r[:, 0] >> 7 & 127) + 1
    a += 12 + lets * 16
    t = np.frombuffer(b, '<I', nt, a)
    refs = np.frombuffer(b, '<H', nr, a + 4 * nt)
    return refs[np.repeat(base, count)[:, None] + (t[:, None] >> [0, 7, 14] & 127)].astype(int)


def on_patch(d, t):
    p = d[t][:, :, 0]
    return t[(p < 32768).all(1) & (p == p[:, :1]).all(1)]


def wrapped(d, t):
    return (np.ptp(d[t][:, :, 1:3].astype(int), axis=1) > 32768).any(1) if len(t) else np.zeros(0, bool)


def unwrap(d, t):
    """Each connected piece on one patch laid out without jumps, most of it where it was, the rest held at the patch's edge."""
    near = {}
    for a, b, c in t.tolist():
        for i, j in ((a, b), (b, c), (c, a)):
            near.setdefault(i, []).append(j)
            near.setdefault(j, []).append(i)
    full, done = d[:, 1:3].astype(int), set()
    for s in near:
        if s in done:
            continue
        done.add(s)
        piece = [s]
        for i in piece:
            for j in near[i]:
                if j not in done:
                    done.add(j)
                    full[j] = full[i] + (full[j] - full[i] + 32768) % 65536 - 32768
                    piece.append(j)
        for k in (0, 1):
            turn, many = np.unique(full[piece, k] // 65536, return_counts=True)
            full[piece, k] = np.clip(full[piece, k] - 65536 * turn[many.argmax()], 0, 65535)
    d[:, 1:3] = full


def run(b, flags, fix):
    bad = left = total = 0
    for at, n, t in list(geometries(b, flags)):
        d = np.frombuffer(bytes(b[at:at + 8 * n]), '<u2').reshape(n, 4).copy()
        t = on_patch(d, t)
        k = wrapped(d, t)
        bad += int(k.sum())
        total += len(t)
        # a stock mesh's few are truly large faces: leave those alone
        if fix and k.sum() > .003 * len(t):
            unwrap(d, t)
            b[at:at + 8 * n] = d.astype('<u2').tobytes()
        left += int(wrapped(d, t).sum())
    return bad, left, total


if __name__ == '__main__':
    fix, rows = '--fix' in sys.argv, [a for a in sys.argv[1:] if a != '--fix']
    if not rows:
        raise SystemExit(__doc__)
    everything = np.zeros(3, int)
    for a in rows:
        path, flags = a.rsplit('=', 1)
        data = bytearray(open(path, 'rb').read())
        r = run(data, int(flags, 16), fix)
        everything += r
        if fix and r[0] != r[1]:
            open(path, 'wb').write(data)
        print(path, 'wrapped', r[0], 'left', r[1], 'of', r[2])
    print('all: wrapped', everything[0], 'left', everything[1], 'of', everything[2])
