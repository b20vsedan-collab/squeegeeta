"""The damage cage of a converted car, made for the car's own shape. The last step of a conversion, after everything that moves solids
or bones, on the plain (far) body file: only that one has a cage (bikes have none).

    python damagecage.py stock.bin converted.bin out.bin      (three body files; needs numpy)

A car is bent by a coarse cage of eight-cornered cells (fragment +A0). At the first damage, however small, the game places every solid
and every bone tied to the cage from its cell and weights, and pulls the cage's corners to the lengths, areas and folds stored beside
them. A body that was resized or reshaped but kept the donor's numbers therefore springs to the donor's shape at the first curb.
All of it was read from stock cars, where every rule below gives the stored numbers back; run on the stock file it changes nothing beyond 1.4 mm.

  +20 bones, 0x30 each: +00 flags (bit 0: tied), +04 u16 the part, +08 cell and three weights (u16), +10 place, +20 turn
  +30 parts, 0x16 each: [2] how many nodes, [3] first node, [4] how many cells, [5] first cell
  +40 nodes, 3 floats; the first ones are the master cage's corners, the others hang from it by +70
  +60 cells, 0x20 each: eight corners (corner k: bit 2, 1, 0 = which end along weight 1, 2, 3), then the neighbours
  +70 a node's master cell and weights, +A0 each solid's points (solid after solid), +B0 the same for their shrunk copies: cell, 3 weights / 65535
  +D0 each cell's box, x again as w     +100 the corners again, crushed further and further     fragment +E8 a copy of the nodes
  +F0 solids bent, 0x168 each: +00 corners (w: 1/mass); +30 panels, 0x24: four corners, the sum of their four triangles' areas;
      +50 cells, 0x2C: eight corners, +10 volume; +70 panels again, 0x18: that area, -det/area; +80 folds, 0x28: three rows of two
      corners, 2 / mean span, -.3561 x (how the two normals differ) along the span; +130 skins, 0x20: offset in the panel's axes,
      then corner, panel, and the two nodes the corner lies half way between
"""
import itertools
import struct
import sys

import numpy as np

norm = np.linalg.norm


def unit(v):
    return v / norm(v)


def ptr(f, a):
    return struct.unpack_from('<Q', f, a)[0] & 0xFFFFFFF


def floats(f, a, n):
    return np.frombuffer(f, '<f4', n, a)


def shorts(f, a, n):
    return np.frombuffer(bytes(f[a:a + 2 * n]), '<u2').astype(int)


def one(f, a):
    return struct.unpack_from('<f', f, a)[0]


def array(f, a):
    return (ptr(f, a), struct.unpack_from('<H', f, a + 8)[0]) if struct.unpack_from('<Q', f, a)[0] else (0, 0)


# ------------------------------------------------------------------ what is in the file
class Cage:
    def __init__(self, f):
        m = ptr(f, 0xA0)
        if not m:
            raise SystemExit('no damage cage in this file (it is in the plain body file, not _mid or _hi, and bikes have none)')
        a, n = array(f, m + 0x40)
        self.nodes = floats(f, a, 3 * n).reshape(-1, 3).astype('f8')
        a, n = array(f, m + 0x60)
        self.cells = shorts(f, a, 16 * n).reshape(-1, 16)[:, :8]
        a, n = array(f, m + 0x30)
        self.parts = [(p[4], p[5]) for p in shorts(f, a, 11 * n).reshape(-1, 11)]
        self.ties = {o: array(f, m + o) for o in (0x70, 0xA0, 0xB0)}
        self.base = m

    def tie(self, f, o):
        a, n = self.ties[o]
        t = shorts(f, a, 4 * n).reshape(-1, 4)
        return t[:, 0], t[:, 1:]

    def place(self, cell, weights):
        return value(self.nodes[self.cells[cell]], weights / 65535.)

    def bent(self, f):
        a, n = array(f, self.base + 0xF0)
        return [a + 0x168 * k for k in range(n)]


def solids(f):
    """Every polygon solid's points and shrunk points, in the car's space."""
    c = ptr(f, ptr(f, 0x10) + 0x20)
    out = {}
    for i in range(struct.unpack_from('<H', f, c + 0x98)[0]):
        h = ptr(f, ptr(f, c + 0x70) + 8 * i)
        if not h or f[h + 0x10] != 4:
            continue
        m = floats(f, ptr(f, c + 0x78) + 64 * i, 16).reshape(4, 4)[:, :3]
        n = struct.unpack_from('<I', f, h + 0xD0)[0]

        def points(a):
            return ((np.frombuffer(f, '<i2', 3 * n, a).reshape(-1, 3) * floats(f, h + 0x90, 3) + floats(f, h + 0xA0, 3)) @ m[:3] + m[3]).astype('f8')
        out[i] = (points(ptr(f, h + 0xB0)), points(ptr(f, h + 0x78)) if struct.unpack_from('<Q', f, h + 0x78)[0] else None)
    return out


def bones(f):
    """Names and places in the car's space."""
    h = ptr(f, ptr(f, 0x18) + 0x18)
    at = ptr(f, h + 0x28)
    names, place, turn = [], [], []
    for i in range(struct.unpack_from('<H', f, h + 0x6C)[0]):
        b = at + 0x50 * i
        s = ptr(f, b + 0x30)
        names.append(bytes(f[s:f.index(b'\0', s)]).decode())
        q, t = np.array(struct.unpack_from('<4f', f, b), 'f8'), np.array(struct.unpack_from('<3f', f, b + 0x10), 'f8')
        p = struct.unpack_from('<h', f, b + 0x46)[0]
        if p >= 0:
            r, x = turn[p], turn[p][:3]
            t = place[p] + t + 2 * np.cross(x, np.cross(x, t) + r[3] * t)
            q = np.append(r[3] * q[:3] + q[3] * x + np.cross(x, q[:3]), r[3] * q[3] - x @ q[:3])
        place.append(t)
        turn.append(q)
    return names, np.array(place)


def bone_table(f, cage):
    a, n = array(f, cage.base + 0x20)
    t = shorts(f, a, 24 * n).reshape(n, 24)
    return a, t[:, 4], t[:, 5:8], np.array([floats(f, a + 48 * i + 16, 3) for i in range(n)]).astype('f8')


# ------------------------------------------------------------------ a cell and its weights
ENDS = np.array([[(k >> 2) & 1, (k >> 1) & 1, k & 1] for k in range(8)])


def value(q, x):
    return (np.prod(np.where(ENDS[None], x[:, None], 1 - x[:, None]), 2)[..., None] * q).sum(1)


def solve(q, p):
    """The weights (0 to 1) that come nearest to p in each cell, and how far off they stay."""
    x = np.full((len(p), 3), .5)
    for _ in range(40):
        r = value(q, x) - p
        jac = np.zeros((len(p), 3, 3))
        for j in range(3):
            o = [k for k in range(3) if k != j]
            w = np.prod(np.where(ENDS[None][..., o], x[:, None][..., o], 1 - x[:, None][..., o]), 2) * np.where(ENDS[:, j] == 1, 1, -1)[None]
            jac[:, :, j] = (w[..., None] * q).sum(1)
        h = np.einsum('nki,nkj->nij', jac, jac) + 1e-9 * np.eye(3)
        x = np.clip(x - np.linalg.solve(h, np.einsum('nki,nk->ni', jac, r)[..., None])[..., 0], 0, 1)
    return x, norm(value(q, x) - p, axis=1)


def best_cells(cage, first, others, p):
    """The donor's own cell where it still holds the point, or the best of the others."""
    x, off = solve(cage.nodes[cage.cells[first]], p)
    cell = first.copy()
    for q in others:
        y, r = solve(cage.nodes[cage.cells[np.full(len(p), q)]], p)
        b = r < off - 2e-4
        off[b], x[b], cell[b] = r[b], y[b], q
    return cell, np.rint(x * 65535).astype(int), off


def volume(e):
    g, v = (.5 - .5 / 3 ** .5, .5 + .5 / 3 ** .5), 0
    for t in itertools.product(g, g, g):
        t, jac = np.array(t), []
        for j in range(3):
            o = [k for k in range(3) if k != j]
            jac.append(np.einsum('k,nkd->nd', np.prod(np.where(ENDS[:, o], t[o], 1 - t[o]), 1) * np.where(ENDS[:, j] == 1, 1, -1), e))
        v = v + np.linalg.det(np.stack(jac, 1)) / 8
    return v


# ------------------------------------------------------------------ the shapes at rest
def area(p):
    return sum(norm(np.cross(p[b] - p[a], p[c] - p[a])) / 2 for a, b, c in itertools.combinations(range(4), 3))


def flat(p):
    return -np.linalg.det(np.stack([p[1] - p[0], p[2] - p[0], p[3] - p[0]])) / area(p)


def span(p):
    return (norm(p[2] - p[0]) + norm(p[3] - p[1]) + norm(p[4] - p[2]) + norm(p[5] - p[3])) / 2


def fold(p):
    a, b = (p[2] + p[3] - p[0] - p[1]) / 2, (p[4] + p[5] - p[2] - p[3]) / 2
    n, m = unit(np.cross(p[1] - p[0] + p[3] - p[2], a)), unit(np.cross(p[3] - p[2] + p[5] - p[4], b))
    return -.3561 * (m - n) @ unit(a + b)


def axes(p):
    z = unit(np.cross(p[3] - p[0], p[2] - p[1]))
    x = p[3] - p[0]
    x = unit(x - z * (x @ z))
    return np.stack([x, np.cross(z, x), z])


def corners(f, s):
    a, n = array(f, s)
    return floats(f, a, 4 * n).reshape(-1, 4)[:, :3].astype('f8')


def skins(f, s):
    a, n = array(f, s + 0x130)
    return a, [shorts(f, a + 0x20 * i + 16, 4) for i in range(n)]


def rest(f, stock, cage, was):
    for s, t in zip(cage.bent(f), was.bent(stock)):
        now, old = corners(f, s), corners(stock, t)

        def put(a, b, rule, q, times):
            v = one(stock, b)
            struct.pack_into('<f', f, a, v * rule(now[q]) / rule(old[q]) if times else v + rule(now[q]) - rule(old[q]))
        panels, n = array(f, s + 0x30)
        b = array(stock, t + 0x30)[0]
        for i in range(n):
            put(panels + 0x24 * i + 8, b + 0x24 * i + 8, area, shorts(f, panels + 0x24 * i, 4), True)
        (a, n), b = array(f, s + 0x70), array(stock, t + 0x70)[0]
        for i in range(n):
            q = shorts(f, a + 0x18 * i, 4)
            put(a + 0x18 * i + 8, b + 0x18 * i + 8, area, q, True)
            put(a + 0x18 * i + 12, b + 0x18 * i + 12, flat, q, False)
        (a, n), b = array(f, s + 0x80), array(stock, t + 0x80)[0]
        for i in range(n):
            q = shorts(f, a + 0x28 * i, 6)
            put(a + 0x28 * i + 12, b + 0x28 * i + 12, lambda p: 1 / span(p), q, True)
            put(a + 0x28 * i + 16, b + 0x28 * i + 16, fold, q, False)
        a, rows = skins(f, s)
        b = skins(stock, t)[0]
        for i, (c, panel, _, node) in enumerate(rows):
            # the stored axes are turned about the panel's normal against axes(): by how much, from the stock car
            q = shorts(f, panels + 0x24 * panel, 4)
            v, w = floats(stock, b + 0x20 * i, 3).astype('f8'), axes(old[q]) @ (was.nodes[node] - old[c])
            up = 1. if abs(w[2] - v[2]) <= abs(w[2] + v[2]) else -1.
            if abs(w[2] * up - v[2]) > 1e-3 or abs(norm(w[:2]) - norm(v[:2])) > 1e-3:
                raise SystemExit(f'a skin of the stock car is not where it says: {v} {w}')
            by = np.arctan2(v[1], v[0]) - np.arctan2(up * w[1], w[0])
            w = axes(now[q]) @ (cage.nodes[node] - now[c])
            x, y = w[0], up * w[1]
            struct.pack_into('<3f', f, a + 0x20 * i, x * np.cos(by) - y * np.sin(by), x * np.sin(by) + y * np.cos(by), up * w[2])


# ------------------------------------------------------------------ the whole
def pull(x, at, by, reach):
    out = np.zeros_like(x)
    for s in range(0, len(x), 200):
        r = norm(x[s:s + 200][:, None] - at[None], axis=2)
        w = np.exp(-(r / reach) ** 2) + 1e-7 * np.exp(-r)
        out[s:s + 200] = (w @ by) / w.sum(1)[:, None]
    return out


def reshape(f, stock, say=print):
    was, cage = Cage(stock), Cage(f)
    before, cells = cage.nodes.copy(), cage.cells
    old, new = solids(stock), solids(f)
    # which solid each run of points belongs to
    cell, w = was.tie(stock, 0xA0)
    p, order, e = was.place(cell, w), [], 0
    while e < len(p):
        fits = [(len(v), i) for i, (v, _) in old.items() if e + len(v) <= len(p) and norm(p[e:e + len(v)] - v, axis=1).max() < .006]
        if not fits:
            raise SystemExit(f'point {e} of the stock cage belongs to no solid')
        n, i = max(fits)
        order.append((e, i, n))
        e += n
    # the cage follows the solids and the bones tied to it, smoothly (finer than 0.2 m it starts to fold)
    names, home = bones(stock)
    names2, to = bones(f)
    if names != names2:
        raise SystemExit('the two files have different bones')
    at, bcell, bw, bplace = bone_table(stock, was)
    at = bone_table(f, cage)[0]
    tied = np.flatnonzero((bcell != 0xFFFF) & (bcell < len(cells)))
    scell, sw = was.tie(stock, 0xB0)
    shrunk = [i for _, i, _ in order]
    if any(old[i][1] is None or new[i][1] is None or len(new[i][0]) != len(old[i][0]) for i in shrunk):
        raise SystemExit('a solid in the cage has other points than the donor')
    want = np.concatenate([new[i][0] for i in shrunk] + [new[i][1] for i in shrunk] + [to[tied]])
    have = np.concatenate([old[i][0] for i in shrunk] + [old[i][1] for i in shrunk] + [bplace[tied]])
    c, x = np.concatenate([cell, scell, bcell[tied]]), np.concatenate([w, sw, bw[tied]]) / 65535.
    ok = norm(value(was.nodes[cells[c]], x) - have, axis=1) < .01
    ok[-len(tied):] = True
    n, steps = before.copy(), []
    for reach in (.6, .45, .35, .3, .25, .22, .2):
        here = value(n[cells[c]], x)[ok]
        steps.append((here, want[ok] - here, reach))
        n = n + pull(n, *steps[-1])

    def follow(p):
        for s in steps:
            p = p + pull(p, *s)
        return p
    # the master corners as they are now, the other nodes tied to them again
    cage.nodes = n
    a, count = cage.ties[0x70]
    master, first = len(n) - count, cage.tie(f, 0x70)[0]
    mc, mw, off = best_cells(cage, first, range(was.parts[0][1], was.parts[0][1] + was.parts[0][0]), n[master:])
    f[a:a + 8 * count] = np.concatenate([mc[:, None], mw], 1).astype('<u2').tobytes()
    n[master:] = value(n[cells[mc]], mw / 65535.)
    size, size0 = volume(n[cells]), volume(before[cells])
    say(f'cage moved up to {norm(n - before, axis=1).max():.3f} m, cells {(size / size0).min():.2f} to {(size / size0).max():.2f} of their volume')
    if (size * size0 <= 0).any():
        raise SystemExit('a cell of the cage turned over')
    mid = {(s, r[0]): (n[r[2]] + n[r[3]]) / 2 for s in cage.bent(f) for r in skins(f, s)[1]}
    a, count = array(f, cage.base + 0x40)
    f[a:a + 12 * count] = n.astype('<f4').tobytes()
    a, count = array(f, cage.base + 0xD0)
    q = n[cells]
    d = np.stack([q.min(1), q.max(1)], 1)
    f[a:a + 32 * count] = np.concatenate([d, d[..., :1]], 2).astype('<f4').tobytes()
    for s in cage.bent(f):
        (a, count), (b, blocks) = array(f, s), array(f, s + 0x50)
        if not count:
            continue
        y = floats(f, a, 4 * count).reshape(-1, 4).copy()
        o = y[:, :3].astype('f8')
        r = norm(o[:, None] - before[None], axis=2)
        near, own = r.argmin(1), r.min(1) < 1e-4
        y[:, :3] = [mid[s, i] if (s, i) in mid else n[near[i]] if own[i] else follow(o[i:i + 1])[0] for i in range(count)]
        f[a:a + 16 * count] = y.astype('<f4').tobytes()
        for i in range(blocks):
            k = shorts(f, b + 0x2C * i, 8)
            v = one(f, b + 0x2C * i + 16) * volume(y[k][None, :, :3].astype('f8'))[0] / volume(o[k][None])[0]
            struct.pack_into('<f', f, b + 0x2C * i + 16, float(v))
    z = ptr(f, ptr(f, 0xE8) + 0x10)
    head = struct.unpack_from('<5I', f, z)
    if head[2] != len(n):
        raise SystemExit('the copy of the nodes (+E8) has another length')
    f[z + 16 * head[4]:z + 16 * (head[4] + len(n))] = np.concatenate([n, n[:, :1]], 1).astype('<f4').tobytes()
    b = ptr(f, cage.base + 0x100)
    for k in (0x48, 0x58, 0x68, 0x78):
        a, count = ptr(f, b + k), struct.unpack_from('<I', f, b + k - 8)[0]
        y = floats(f, a, 4 * count).reshape(-1, 4).copy()
        y[:, :3] = follow(y[:, :3].astype('f8'))
        y[:, 3] = y[:, 0]
        f[a:a + 16 * count] = y.astype('<f4').tobytes()
    rest(f, stock, cage, was)
    # every solid's points, among the cells of the parts it is tied to
    for o, which in ((0xA0, 0), (0xB0, 1)):
        a = cage.ties[o][0]
        first, left = was.tie(stock, o)[0], []
        for e, i, count in order:
            use = {q for k, s in was.parts for q in range(s, s + k) if np.isin(first[e:e + count], range(s, s + k)).any()}
            u, v, off = best_cells(cage, first[e:e + count], sorted(use), new[i][which])
            f[a + 8 * e:a + 8 * (e + count)] = np.concatenate([u[:, None], v], 1).astype('<u2').tobytes()
            left.append(off)
        left = np.concatenate(left)
        say(f'+{o:X}: {len(left)} points, 99 % within {np.percentile(left, 99):.4f} m, the worst {left.max():.4f}')
    # the bones; what the cage cannot reach is untied, as many are in the stock car (no part, no cell): it stays with its parent
    loose = []
    done = np.zeros(len(tied), bool)
    for k, s in [(0, 0)] + was.parts:
        t = np.flatnonzero((bcell[tied] >= s) & (bcell[tied] < s + k) & ~done)
        if not len(t):
            continue
        done[t] = True
        u, v, off = best_cells(cage, bcell[tied[t]], range(s, s + k), to[tied[t]])
        for i, c, x, r in zip(tied[t], u, v, off):
            struct.pack_into('<4H', f, at + 48 * i + 8, int(c), *map(int, x))
            if r > .03:
                b = at + 48 * i
                struct.pack_into('<I2H4H', f, b, struct.unpack_from('<I', f, b)[0] & ~1, 0xFFFF, struct.unpack_from('<H', f, b + 6)[0], 0xFFFF, 0, 0, 0)
                loose.append(names[i])
    say('out of its reach, untied: ' + (', '.join(sorted(loose)) or 'none'))
    # their places, where the stock table has the skeleton's. Not the seats: the driver's head went through the roof (CR-X V13)
    for i, name in enumerate(names):
        if norm(home[i] - bplace[i]) < 1e-3 and not name.startswith('seat_'):
            f[at + 48 * i + 16:at + 48 * i + 28] = to[i].astype('<f4').tobytes()


if __name__ == '__main__':
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    stock, body = open(sys.argv[1], 'rb').read(), bytearray(open(sys.argv[2], 'rb').read())
    reshape(body, stock)
    open(sys.argv[3], 'wb').write(body)
