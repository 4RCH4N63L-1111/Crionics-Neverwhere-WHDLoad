#!/usr/bin/env python3
"""ByteKiller decruncher mirroring the Neverwhere boot decruncher.
unbk.py file offset_of_header out   (header = packedlen, unpackedlen, checksum)"""
import struct, sys
M = 0xffffffff
def unbk(d, hoff):
    plen, ulen, csum = struct.unpack('>III', d[hoff:hoff+12])
    a0 = hoff + 12 + plen; out = bytearray(ulen); a2 = ulen
    def rd():
        nonlocal a0; a0 -= 4; return struct.unpack('>I', d[a0:a0+4])[0]
    st = {'d0': rd()}; st['d5'] = csum ^ st['d0']
    def bit():
        d0 = st['d0']; c = d0 & 1; d0 >>= 1
        if d0 == 0:
            d0 = rd(); st['d5'] ^= d0
            c = d0 & 1; d0 = (d0 >> 1) | 0x80000000
        st['d0'] = d0; return c
    def bits(n):
        v = 0
        for _ in range(n): v = (v << 1) | bit()
        return v
    while a2 > 0:
        if not bit():
            if not bit():                       # literal run, 3 bits +1
                n = bits(3) + 1
                for _ in range(n): a2 -= 1; out[a2] = bits(8)
                continue
            off = bits(8); n = 2                # copy 2 bytes, 8-bit offset
        else:
            t = bits(2)
            if t < 2: off = bits(9 + t); n = t + 3
            elif t == 3: n = bits(8) + 9        # literal run, 8 bits +9
            else: n = bits(8) + 1; off = bits(12)
            if t == 3:
                for _ in range(n): a2 -= 1; out[a2] = bits(8)
                continue
        for _ in range(n): a2 -= 1; out[a2] = out[a2 + off]
    return bytes(out), st['d5']
if __name__ == '__main__':
    d = open(sys.argv[1], 'rb').read()
    o, ck = unbk(d, int(sys.argv[2], 0))
    open(sys.argv[3], 'wb').write(o); print('unpacked %d bytes, checksum %s' % (len(o), 'OK' if ck == 0 else 'BAD %08x' % ck))
