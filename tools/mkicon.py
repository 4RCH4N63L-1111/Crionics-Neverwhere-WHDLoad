#!/usr/bin/env python3
"""Write a Workbench 1.3-compatible project icon for the WHDLoad install.
mkicon.py out.info defaulttool [tooltype ...]"""
import struct, sys

W, H = 48, 22
# 2 bitplanes, palette: 0 grey, 1 black, 2 white, 3 blue
FONT = {  # 5x7
    'N': ["1...1", "11..1", "1.1.1", "1..11", "1...1", "1...1", "1...1"],
    'E': ["11111", "1....", "1....", "1111.", "1....", "1....", "11111"],
    'V': ["1...1", "1...1", "1...1", "1...1", ".1.1.", ".1.1.", "..1.."],
    'R': ["1111.", "1...1", "1...1", "1111.", "1.1..", "1..1.", "1...1"],
    'W': ["1...1", "1...1", "1...1", "1.1.1", "1.1.1", "11.11", "1...1"],
    'H': ["1...1", "1...1", "1...1", "11111", "1...1", "1...1", "1...1"],
}

def picture(inverse):
    px = [[0] * W for _ in range(H)]
    for y in range(H):                        # frame + blue panel
        for x in range(W):
            edge = x in (0, W - 1) or y in (0, H - 1)
            px[y][x] = 1 if edge else (3 if not inverse else 2)
    def text(s, x0, y0, col):
        for ch in s:
            for dy, row in enumerate(FONT[ch]):
                for dx, c in enumerate(row):
                    if c == '1': px[y0 + dy][x0 + dx] = col
            x0 += 6
    fg = 2 if not inverse else 1
    text('NEVER', 9, 2, fg)
    text('WHERE', 9, 12, fg)
    return px

def planes(px):
    out = b''
    rowbytes = (W + 15) // 16 * 2
    for bit in (1, 2):
        for row in px:
            v = 0
            for x in range(rowbytes * 8):
                v = (v << 1) | (1 if x < W and row[x] & bit else 0)
            out += v.to_bytes(rowbytes, 'big')
    return out

def image(px):
    return struct.pack('>hhhhhIBBI', 0, 0, W, H, 2, 1, 3, 0, 0) + planes(px)

def string(s):
    b = s.encode('latin-1') + b'\0'
    return struct.pack('>I', len(b)) + b

def main(out, tool, *tooltypes):
    gadget = struct.pack('>IhhhhHHHIIIIIHI',
                         0, 0, 0, W, H + 1,
                         0x0006,          # GADGIMAGE | GADGHIMAGE (second image when selected)
                         0x0003,          # RELVERIFY | GADGIMMEDIATE
                         0x0001,          # BOOLGADGET
                         1, 1, 0, 0, 0,   # GadgetRender, SelectRender present
                         0, 1)            # GadgetID, UserData = WB_DISKREVISION
    do = struct.pack('>HH', 0xE310, 1) + gadget + struct.pack('>BBIIIIIII',
                         4, 0,            # WBPROJECT
                         1, 1,            # DefaultTool, ToolTypes present
                         0x80000000, 0x80000000,   # NO_ICON_POSITION
                         0, 0, 8192)      # DrawerData, ToolWindow, StackSize
    assert len(do) == 78
    data = do + image(picture(False)) + image(picture(True)) + string(tool)
    data += struct.pack('>I', (len(tooltypes) + 1) * 4) + b''.join(string(t) for t in tooltypes)
    open(out, 'wb').write(data)
    print('wrote', out, len(data), 'bytes')

if __name__ == '__main__': main(*sys.argv[1:])
