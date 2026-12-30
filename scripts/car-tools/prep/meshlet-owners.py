"""Each triangle's bits 21 to 31 = the number of its meshlet, in a pack's bodies and in its shop parts. Without them a model draws
perfectly and casts no shadow. The last step, after everything that writes triangles.

    python meshlet-owners.py check|mend <bike.o6veh> [list.txt]     (list: name, file, flags of each part, as for reshape-parts.cs)
"""
import json
import struct
import sys
import zipfile

import numpy as np

import damagewrap


def geometries(b, flags):
    """Where each geometry's triangle words start, how many there are, and the meshlet of each."""
    p, array = damagewrap.ptr, damagewrap.array
    heads = [h for lod in range(4) if (h := p(b, p(b, 24) + 80 + 8 * lod))]
    for x in dict.fromkeys(x for h in heads for m in array(b, h) for x in array(b, m + 8)):
        a = p(b, p(b, p(b, x + 64)) + 24) + (flags & 0xFFFFFFF0)
        lets, count = struct.unpack_from('<II', b, a)
        lets &= 131071
        r = np.frombuffer(bytes(b[a + 12:a + 12 + 16 * lets]), '<u4').reshape(-1, 4)
        owner = np.repeat(np.arange(lets), (r[:, 0] >> 7 & 127) + 1)
        if len(owner) != count or lets > 2048:
            raise SystemExit(f'{lets} meshlets with {len(owner)} triangles, the file says {count}')
        yield a + 12 + 16 * lets, count, owner.astype('<u4')


def run(b, flags, mend):
    b, bad, total = bytearray(b), 0, 0
    for at, n, owner in geometries(bytes(b), flags):
        t = np.frombuffer(bytes(b[at:at + 4 * n]), '<u4')
        bad, total = bad + int((t >> 21 != owner).sum()), total + n
        if mend:
            b[at:at + 4 * n] = (t & 0x1FFFFF | owner << 21).astype('<u4').tobytes()
    return bytes(b), bad, total


if __name__ == '__main__':
    mend = sys.argv[1] == 'mend'
    with zipfile.ZipFile(sys.argv[2]) as z:
        files = {i.filename: z.read(i.filename) for i in z.infolist()}
    for e in json.loads(files['manifest.json'])['entries']:
        files[e['file']], bad, total = run(files[e['file']], e['flags'], mend)
        print(e['entry'], bad, 'of', total)
    if mend:
        with zipfile.ZipFile(sys.argv[2], 'w', zipfile.ZIP_DEFLATED) as z:
            for name, data in files.items():
                z.writestr(name, data)
    for line in open(sys.argv[3]) if len(sys.argv) > 3 else []:
        name, file, flags = line.split()[:3]
        with open(file, 'rb') as f:
            out, bad, total = run(f.read(), int(flags, 16), mend)
        if bad:
            print(name, bad, 'of', total)
        if mend and bad:
            with open(file, 'wb') as f:
                f.write(out)
