"""recut-picture.py <game's .ttpf> <own-picture.bin> <out>

The game never keeps more than 1024 pages (4 MB) of a texture in one block: none of the 1,014,499 blocks of its 46 files is larger, and the
16 MB level of its own 4096 picture lies in four. OpenSix put ours into one block of 16 MB. This cuts such blocks up. Pictures, names and
index stay as they are; only the blocks and their table change. Only reads the two files; checks its own work, and writes nothing when something is off."""
import struct, sys, zlib
from concurrent.futures import ThreadPoolExecutor
MOST, PAGE = 1024, 4096
U = lambda b, at: struct.unpack_from("<Q", b, at)[0]
offset = lambda r: (r & 0xFFFFFF) * 256
page = lambda r: (r >> 30) & 0x3FFFFF

def table(f):
    return [U(f, 16 + i * 8) for i in range(struct.unpack_from("<I", f, 4)[0])]

def moved(game, by):  # the game's file with everything behind the table `by` bytes further down
    start = offset(U(game, 16))
    return bytearray(game[:start] + game[start:start + by] + game[start:]) if by else bytearray(game)

def apply(game, pic):  # as Set-SqOwnPicture does
    if pic[:6] != b"SQPIC1" or struct.unpack_from("<q", pic, 72)[0] != len(game): raise SystemExit("made for another file")
    runs, at, f = struct.unpack_from("<q", pic, 80)[0], 88, None
    for i in range(runs):
        to, n = struct.unpack_from("<qq", pic, at); at += 16
        if n < 0:
            assert i == 0 and to == offset(U(game, 16)); f = moved(game, -n); continue
        if f is None: f = bytearray(game)
        assert to <= len(f); f[to:to + n] = pic[at:at + n]; at += n
    assert at == len(pic)
    return f

def stored(f, rows, i):
    return bytes(f[offset(rows[i]):offset(rows[i + 1]) - (rows[i] >> 52)])

def recut(game, pic):
    old = apply(game, pic); rows = table(old); pages = [page(r) for r in rows]
    big = {i for i in range(len(rows) - 1) if pages[i + 1] - pages[i] > MOST}
    if not big: return None, "nothing to cut"
    first = min(big); assert offset(rows[first]) >= len(game)  # ours lie behind all of the game's
    def cut(i):
        raw = stored(old, rows, i)
        if i not in big: return [(raw, rows[i] >> 24 & 0x3F, pages[i])]
        data = zlib.decompress(raw); assert len(data) == (pages[i + 1] - pages[i]) * PAGE
        return [(zlib.compress(data[a:a + MOST * PAGE], 9), 0x20, pages[i] + a // PAGE) for a in range(0, len(data), MOST * PAGE)]
    with ThreadPoolExecutor(4) as pool: parts = [p for c in pool.map(cut, range(first, len(rows) - 1)) for p in c]
    start, was, count = offset(U(game, 16)), offset(rows[0]), first + len(parts) + 1
    by = max(0, (16 + count * 8 + 16 - start + 255) // 256 * 256); more = start + by - was
    row = lambda o, codec, p, pad: o // 256 | codec << 24 | p << 30 | pad << 52
    new = [r + more // 256 for r in rows[:first]]; at = offset(rows[first]) + more; tail = bytearray()
    for raw, codec, p in parts:
        pad = -len(raw) % 256; new.append(row(at, codec, p, pad)); tail += raw + bytes(pad); at += len(raw) + pad
    new.append(row(at, 0, pages[-1], 0))
    head = bytes(old[:4]) + struct.pack("<I", count) + bytes(old[8:16]) + struct.pack(f"<{count}Q", *new)
    f = head + bytes(start + by - len(head)) + bytes(old[was:offset(rows[first])]) + bytes(tail)
    base = moved(game, by); mid = len(base); runs = []
    for a in range(0, mid, 1 << 20):
        x, y = base[a:a + (1 << 20)], f[a:min(mid, a + (1 << 20))]
        if x == y: continue
        for k in range(0, len(x), 256):
            if x[k:k + 256] == y[k:k + 256]: continue
            n = len(x[k:k + 256])
            if runs and sum(runs[-1]) == a + k: runs[-1][1] += n
            else: runs.append([a + k, n])
    runs += [[a, min(8 << 20, len(f) - a)] for a in range(mid, len(f), 8 << 20)]
    out = bytearray(pic[:80]) + struct.pack("<q", len(runs) + (by > 0))
    if by: out += struct.pack("<qq", start, -by)
    for a, n in runs: out += struct.pack("<qq", a, n) + f[a:a + n]
    # The checks: put in as the launcher does; the game's blocks byte for byte; ours the same pages; nothing too large.
    back = apply(game, bytes(out)); assert back == f
    r = table(back); p = [page(x) for x in r]
    assert p == sorted(p) and max(b - a for a, b in zip(p, p[1:])) <= MOST and p[-1] == pages[-1] and offset(r[-1]) == len(back)
    assert back[start + by:offset(r[first])] == old[was:offset(rows[first])]
    unpack = lambda g, t, i: zlib.decompress(stored(g, t, i)) if t[i] >> 24 & 0x3F == 0x20 else stored(g, t, i)
    j = first
    for i in range(first, len(rows) - 1):
        got = b""
        while p[j] < pages[i + 1]: got += unpack(back, r, j); j += 1
        assert got == unpack(old, rows, i), i
    return bytes(out), f"{len(big)} blocks cut, {len(rows)} > {count} rows, moved by {by}, picture file {len(pic):,} > {len(out):,}, all pictures the same"

if __name__ == "__main__":
    game, pic = (open(p, "rb").read() for p in sys.argv[1:3])
    out, said = recut(game, pic)
    if out: open(sys.argv[3], "wb").write(out)
    print(said)
