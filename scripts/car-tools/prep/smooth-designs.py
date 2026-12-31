"""Edges of baked designs without steps, bumps or specks (raw 4096 x 4096 RGBA; needs numpy).

smooth-designs.py <folder> <out folder> <name>...

Finished designs: specks out, then an edge one dot wide. Index pictures (.idx, written as .idx4): the borders of the
numbers smoothed, a mix only between neighbouring numbers."""
import sys

import numpy as np

S = 4096


def blur(a, s):
    r = int(3 * s + .5)
    w = np.exp(-.5 * (np.arange(-r, r + 1) / s) ** 2)
    w = (w / w.sum()).astype('f4')
    for axis in (0, 1):
        o = a * w[r]
        for d in range(1, r + 1):
            o += w[r + d] * (np.roll(a, d, axis) + np.roll(a, -d, axis))
        a = o
    return a


def around(a, f):
    """f (np.maximum, np.minimum) over each dot and its eight neighbours"""
    for axis in (0, 1):
        a = f(a, f(np.roll(a, 1, axis), np.roll(a, -1, axis)))
    return a


def middle(a):
    return np.median(np.stack([np.roll(a, (y, x), (0, 1)) for y in (-1, 0, 1) for x in (-1, 0, 1)]), 0)


def numbers(c, s=1.4):
    """each dot gets the number that is strongest around it"""
    best = None
    for v in np.unique(c):
        q = blur((c == v).astype('f4'), s)
        if best is None:
            best, o = q, np.full(c.shape, v, c.dtype)
        else:
            o[q > best] = v
            best = np.maximum(best, q)
    return o


def finished(a, s=.8):
    o = a.astype('f4')
    for _ in range(2):
        m = np.stack([middle(o[..., i]) for i in range(4)], -1)
        alike = sum((np.abs(np.roll(o, d, x) - o).max(-1) < 40).astype('u1') for d in (-1, 1) for x in (0, 1))
        speck = (np.abs(o - m).max(-1) > 60) & (alike <= 1)
        o[speck] = m[speck]
    # colours weighted by what is painted, so see-through lettering gets no dark rim
    alpha = o[..., 3] / 255
    weight = np.maximum(blur(alpha, s), 1e-3)
    b = np.stack([blur(o[..., i] * alpha, s) / weight for i in range(3)] + [blur(o[..., 3], s)], -1)
    return np.clip(b + .5, 0, 255).astype('u1')


def index(a):
    c = numbers(a[..., 2] // 16)
    v = (c * 16 + 8).astype('f4')
    near = around(c, np.maximum).astype(int) - around(c, np.minimum) == 1
    b = a.copy()
    b[..., 2] = np.where(near, blur(v, .6) + .5, v).astype('u1')
    return b


if __name__ == '__main__':
    source, out = sys.argv[1:3]
    for n in sys.argv[3:]:
        a = np.fromfile(f'{source}/{n}', 'u1').reshape(S, S, 4)
        b = index(a) if n.endswith('.idx') else finished(a)
        b.tofile(f"{out}/{n + '4' if n.endswith('.idx') else n}")
        print(n, 'changed', round(float((a != b).any(-1).mean()), 4), flush=True)
