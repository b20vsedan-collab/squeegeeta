"""Where a motorcycle's seats and tank are, for scripts/mods/stuntzmode/bike_seats.luau (the wheelie poses).

python seat-shape.py <the body's full-detail level, exported as for the other tools here (streams.py)> [...]

Metres in the bike's space, +Y forward, +Z up

The seat bones do not say it: against the cushion they are 7 cm high on one bike and 4 cm low on another.
Prints the profile over the middle of the bike as well: check the four numbers against it before using them."""
import sys, numpy as np

def tops(t, ys, xs):
    """The highest surface over each place."""
    a, b, c = t[:, 0], t[:, 1], t[:, 2]
    d = (b[:, 0]-a[:, 0])*(c[:, 1]-a[:, 1]) - (c[:, 0]-a[:, 0])*(b[:, 1]-a[:, 1])
    flat = abs(d) > 1e-12; a, b, c, d = a[flat], b[flat], c[flat], d[flat]
    out = np.full((len(ys), len(xs)), np.nan)
    for i, y in enumerate(ys):
        for j, x in enumerate(xs):
            u = ((x-a[:, 0])*(c[:, 1]-a[:, 1]) - (c[:, 0]-a[:, 0])*(y-a[:, 1]))/d
            v = ((b[:, 0]-a[:, 0])*(y-a[:, 1]) - (x-a[:, 0])*(b[:, 1]-a[:, 1]))/d
            m = (u >= 0) & (v >= 0) & (u+v <= 1)
            if m.any(): out[i, j] = (a[m, 2] + u[m]*(b[m, 2]-a[m, 2]) + v[m]*(c[m, 2]-a[m, 2])).max()
    return out

def shape(t):
    ys = np.round(np.arange(-.90, .401, .025), 3); z = np.nanmedian(tops(t, ys, (-.05, -.025, 0, .025, .05)), 1)
    at = lambda lo, hi: np.where((ys >= lo) & (ys <= hi) & ~np.isnan(z))[0]
    rise = [(z[i]-z[i+1], i) for i in at(-.70, -.32)[:-1]]          # the back seat's front edge: the steepest step
    s = max(rise)[1]; step = (ys[s]+ys[s+1])/2
    front = at(step+.05, step+.20); back = at(step-.16, step-.06); tank = at(0, .22)
    top = z[tank].max(); near = tank[z[tank] > top-.006]
    return ys, z, dict(step=step, seat=np.median(z[front]), pad=np.median(z[back]), tank=(ys[near[0]], top))

if __name__ == '__main__':
    from streams import load
    for f in sys.argv[1:]:
        t = np.concatenate([np.asarray(x['p'], float)[np.asarray(x['t'], int).reshape(-1, 3)] for x in load(f)])
        ys, z, r = shape(t)
        print(f); print(' '.join('%+.2f:%.3f' % q for q in zip(ys, z)))
        print('{step=%.3f,seat=%.3f,pad=%.3f,tank={%.2f,%.3f}}' % (r['step'], r['seat'], r['pad'], *r['tank']))
