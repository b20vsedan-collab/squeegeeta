"""Doors with an inside, for a car whose doors never open where it comes from (Forza Motorsport: an outer skin and an inner card, and
nothing between them). Run on the port's own files (<car>.json and <car>.bin), before vehicle-port; needs numpy.

    python forza-doors.py car.json car.bin out.json out.bin [door_dside_f door_pside_f]

For each door it adds
  - the door's edge: a band of sheet metal in the body's colour from the skin's outline, in, and round to the card's outline
  - the window frame's inside: the frame's faces again, turned over (the game draws a mesh from its front only)
"""
import json
import sys

import numpy as np

norm = np.linalg.norm


def load(b, p):
    v = np.frombuffer(b, '<f4', p['vertices'] * 8, p['at']).reshape(-1, 8)
    t = np.frombuffer(b, '<u4', p['indices'], p['at'] + p['vertices'] * 32).reshape(-1, 3).astype(int)
    return v, t


def normals(x):
    n = np.cross(x[:, 1] - x[:, 0], x[:, 2] - x[:, 0])
    return n / np.maximum(norm(n, axis=1), 1e-12)[:, None]


def corners(tris):
    """The corners of the triangles' hull, seen from the side."""
    p = sorted(set(map(tuple, tris.reshape(-1, 3)[:, 1:].round(4))))

    def half(q):
        h = []
        for c in q:
            while len(h) > 1 and (h[-1][0] - h[-2][0]) * (c[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (c[0] - h[-2][0]) <= 0:
                h.pop()
            h.append(c)
        return h[:-1]
    return np.array(half(p) + half(p[::-1]))


def outline(tris, mid, angles):
    """Where a ray from the middle leaves the triangles for good, seen from the side: the place in space."""
    a, b = tris.reshape(-1, 3), tris[:, [1, 2, 0]].reshape(-1, 3)
    out = []
    for w in angles:
        d = np.array([np.cos(w), np.sin(w)])
        u, v = a[:, 1:] - mid, b[:, 1:] - mid
        s, r = u[:, 0] * d[1] - u[:, 1] * d[0], v[:, 0] * d[1] - v[:, 1] * d[0]
        k = np.flatnonzero((s * r <= 0) & (abs(s - r) > 1e-9))
        f = s[k] / (s[k] - r[k])
        p = a[k] + (b[k] - a[k]) * f[:, None]
        far = (p[:, 1:] - mid) @ d
        q = p[far > far.max() - .006]
        # of a rolled edge, the inmost place
        out.append([q[abs(q[:, 0]).argmin(), 0], *(mid + d * far.max())])
    # mouldings and pockets that reach the edge must not notch it
    out = np.array(out)
    near = np.stack([np.roll(out[:, 0], k) for k in range(-4, 5)])
    out[:, 0] = np.median(near, 0)
    return out


def band(rings, mid, flip):
    """Quads between rings of as many points each, with normals away from the middle and kept sharp at corners."""
    v, t = [], []
    for a, b in zip(rings, rings[1:]):
        n = len(a)
        c, d = np.roll(a, -1, 0), np.roll(b, -1, 0)
        m = np.cross(c - a, b - a) + np.cross(d - c, b - c)
        m /= np.maximum(norm(m, axis=1), 1e-9)[:, None]
        away = np.concatenate([np.zeros((n, 1)), (a + c)[:, 1:] / 2 - mid], 1)
        turn = np.median(np.sign((m * away).sum(1))) < 0
        m = -m if turn else m
        for i in range(n):
            if norm(a[i] - c[i]) < 1e-5 and norm(b[i] - d[i]) < 1e-5:
                continue
            ends = []
            for j in (i - 1, (i + 1) % n):
                s = m[i] + m[j] if m[i] @ m[j] > .8 else m[i]
                ends.append(s / norm(s))
            k = len(v)
            for p, e in ((a[i], ends[0]), (c[i], ends[1]), (d[i], ends[1]), (b[i], ends[0])):
                v.append([*p, *e, 0, 0])
            q = ((0, 1, 2), (0, 2, 3)) if not turn else ((0, 2, 1), (0, 3, 2))
            t += [[k + x for x in y] for y in q]
    v, t = np.array(v, 'f4'), np.array(t)
    x = v[t][:, :, :3]
    keep = norm(np.cross(x[:, 1] - x[:, 0], x[:, 2] - x[:, 0]), axis=1) > 1e-9
    return v, t[keep]


def door(b, parts, side, say=print):
    """side: +1 when the car's outside is +x here."""
    paint = [p for p in parts if p['material'].startswith('paint')]
    pv, pt = load(b, max(paint, key=lambda p: p['indices']))
    belt = pv[pt][:, :, 2].max() + .005
    top = pv[pt].reshape(-1, 8)
    shoulder = abs(top[top[:, 2] > belt - .03, 0]).max()
    skin, card, frame = [], [], []
    for p in parts:
        if p['category'] == 'glass':
            continue
        v, t = load(b, p)
        x = v[t][:, :, :3].astype('f8')
        n = normals(x)
        out = n[:, 0] * side
        if p['category'] == 'paint' and p not in paint:
            low = x[:, :, 2].max(1) < belt
        else:
            low = x[:, :, 2].max(1) < belt + .035
        size = np.ptp(x.reshape(-1, 3)[:, 1])
        if size > .8 and (out[low] > .5).sum() > (out[low] < -.5).sum() and p['category'] == 'paint':
            skin.append(x[low])
        elif size > .5 and (out[low] < -.3).sum() > 20 and p['category'] in ('paint', 'textured') and low.mean() > .5:
            card.append(x[low & (out < .3)])
        if size > .8 and p['category'] != 'paint' and x[:, :, 2].max() > belt + .2:
            # not the mirror, which stands out from the door
            frame.append((p, v, t[(out > .1) & (x[:, :, 2].mean(1) > belt) & (abs(x[:, :, 0]).max(1) < shoulder + .03)]))
    skin, card = np.concatenate(skin), np.concatenate(card)
    both = np.concatenate([skin, card]).reshape(-1, 3)[:, 1:]
    mid = (both.min(0) + both.max(0)) / 2
    angles = np.concatenate([np.linspace(-np.pi, np.pi, 160, endpoint=False)]
                            + [np.arctan2(q[:, 1], q[:, 0]) for q in (corners(skin) - mid, corners(card) - mid)])
    angles = np.unique(angles.round(4))
    s, c = outline(skin, mid, angles), outline(card, mid, angles)
    # no wider than the skin
    over = norm(c[:, 1:] - mid, axis=1) > norm(s[:, 1:] - mid, axis=1)
    c[over, 1:] = s[over, 1:]
    step = s + (c - s) * [[.65, .2, .2]]
    v, t = band([s, step, c], mid, side)
    say(f'skin {len(skin)} card {len(card)} triangles, belt {belt:.2f}; edge {len(t)} triangles, {norm(c - s, axis=1).mean() * 100:.1f} cm wide on average')
    yield dict(max(paint, key=lambda p: p['indices'])), v, t
    for p, w, k in frame:
        w = w.copy()
        w[:, 3:6] *= -1
        w[:, :3] += w[:, 3:6] * .002
        say(f'  frame inside from {p["material"]}: {len(k)} triangles')
        yield dict(p), w, k[:, ::-1]


def run(source, data, target, out, bones):
    d = json.load(open(source))
    b = bytearray(open(data, 'rb').read())
    whole = bytes(b)
    for bone in bones:
        parts = [p for p in d['parts'] if p['bone'] == bone]
        if not parts:
            raise SystemExit(f'nothing on {bone}')
        x = np.concatenate([load(whole, p)[0][:, 0] for p in parts])
        print(bone)
        for p, v, t in list(door(whole, parts, 1 if x.mean() > 0 else -1)):
            ix, f = np.unique(t.ravel(), return_inverse=True)
            p.update(at=len(b), vertices=len(ix), indices=len(f))
            b += v[ix].astype('<f4').tobytes() + f.astype('<u4').tobytes()
            d['parts'].append(p)
    json.dump(d, open(target, 'w'))
    open(out, 'wb').write(b)


if __name__ == '__main__':
    if len(sys.argv) < 5:
        raise SystemExit(__doc__)
    run(*sys.argv[1:5], sys.argv[5:] or ['door_dside_f', 'door_pside_f'])
