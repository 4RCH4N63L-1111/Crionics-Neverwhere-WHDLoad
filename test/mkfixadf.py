#!/usr/bin/env python3
"""Build a test ADF that applies the slave's part 3 blitter-wait fix on a real
Kickstart boot (no WHDLoad). A new bootblock does the original trackdisk load,
copies a patch stub to slow RAM at $c40000 and chains the same hooks the slave
uses.  mkfixadf.py in.adf out.adf"""
import struct, sys
STUB = 0xc40000
W = lambda *v: b''.join(struct.pack('>H', x) for x in v)
L = lambda v: struct.pack('>I', v & 0xffffffff)

def stub():
    s = bytearray(); lab = {}; fix = []
    def movel_imm_abs(name, addr):          # move.l #STUB+name,addr.l
        s.extend(W(0x23fc)); fix.append((len(s), name)); s.extend(L(0)); s.extend(L(addr))
    def jmp(addr): s.extend(W(0x4ef9) + L(addr))
    lab['P1'] = len(s); movel_imm_abs('P2', 0x38810); jmp(0x3c104)
    lab['P2'] = len(s); movel_imm_abs('P3', 0x5a0c);  jmp(0x59d8)
    lab['P3'] = len(s); movel_imm_abs('P4', 0x1a0d0); jmp(0x1a024)
    lab['P4'] = len(s)
    for site, name in ((0x548a0, 'B1'), (0x548de, 'B2')):
        s.extend(W(0x23fc) + L(0x4eb90000 | (STUB >> 16)) + L(site))       # move.l #$4eb900c4,site
        s.extend(W(0x33fc)); fix.append((len(s), name + '.w')); s.extend(W(0)); s.extend(L(site + 4))
    jmp(0x521a2)
    for name, disp in (('B1', 0), ('B2', 4)):
        lab[name] = len(s)
        s.extend(W(0x4a39) + L(0xdff002))                    # tst.b $dff002
        s.extend(W(0x0839, 6) + L(0xdff002))                 # btst #6,$dff002
        s.extend(W(0x66f6))                                  # bne.b back to btst
        s.extend(W(0x2d72, disp, 0x0044))                    # move.l disp(a2,d0.w),$44(a6)
        s.extend(W(0x4e75))                                  # rts
    for off, name in fix:
        if name.endswith('.w'): s[off:off+2] = W((STUB + lab[name[:-2]]) & 0xffff)
        else: s[off:off+4] = L(STUB + lab[name])
    return bytes(s), lab

def bootblock(st, lab):
    c = bytearray()
    c += W(0x337c, 2, 0x1c) + W(0x237c) + L(0x10000) + W(0x28)    # CMD_READ, io_Data
    c += W(0x237c) + L(0x400) + W(0x2c) + W(0x237c) + L(0x13c00) + W(0x24)
    c += W(0x4eae, 0xfe38)                                       # DoIO
    c += W(0x337c, 9, 0x1c) + W(0x42a9, 0x24) + W(0x4eae, 0xfe38)  # TD_MOTOR off
    lea_at = len(c); c += W(0x41fa, 0)                           # lea stub(pc),a0
    c += W(0x45f9) + L(STUB) + W(0x303c, len(st) // 2 - 1)       # lea STUB,a2 ; move.w #n,d0
    c += W(0x34d8, 0x51c8, 0xfffc)                               # copy loop
    c += W(0x23fc) + L(STUB + lab['P1']) + L(0x100d0)            # boot decruncher exit -> P1
    c += W(0x4ef9) + L(0x10024)
    stub_at = len(c)
    c[lea_at+2:lea_at+4] = W(stub_at - (lea_at + 2))
    c += st
    bb = bytearray(1024); bb[0:4] = b'DOS\0'; bb[8:12] = L(880); bb[12:12+len(c)] = c
    ck = 0
    for i in range(0, 1024, 4):
        ck += struct.unpack('>I', bb[i:i+4])[0]
        if ck > 0xffffffff: ck = (ck & 0xffffffff) + 1
    bb[4:8] = L(~ck)
    return bytes(bb), 12 + stub_at

if __name__ == '__main__':
    d = bytearray(open(sys.argv[1], 'rb').read())
    st, lab = stub(); bb, so = bootblock(st, lab)
    d[0:1024] = bb; open(sys.argv[2], 'wb').write(d)
    print('stub %d bytes, labels %s, stub in bootblock at +$%x' % (len(st), {k: hex(STUB+v) for k, v in lab.items()}, so))
