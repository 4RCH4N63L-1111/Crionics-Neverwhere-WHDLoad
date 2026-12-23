# Neverwhere (Crionics, 1990) – WHDLoad install

A [WHDLoad](https://www.whdload.de) install of **Neverwhere** by Crionics, the
Amiga demo that won the demo competition at the Bounty Copy-Party in August 1990.
It runs the floppy-only demo from hard disk and fixes the bugs that stopped it
working properly on anything faster than a 68000.

[![Crionics - Neverwhere - Amiga Demo (50 FPS)](https://img.youtube.com/vi/WiyjS3BRgGQ/hqdefault.jpg)](https://www.youtube.com/watch?v=WiyjS3BRgGQ)

*Click the picture to watch the demo on YouTube (RetroDemoScene).*

## Installing

Download **[Neverwhere-Install.lha](https://github.com/4RCH4N63L-1111/Neverwhere-WHDLoad/raw/main/dist/Neverwhere-Install.lha)**
(5 KB) and unpack it on your Amiga, for example with `lha x Neverwhere-Install.lha RAM:`.
It contains the drawer [`Neverwhere-Install`](dist/Neverwhere-Install) with the
installer, the slave, the demo icon and the ReadMe. Open the drawer and double-click
**Install**. It installs from the
original disk in DF0: (using DIC from the WHDLoad package) or from an ADF image
(901120 bytes). The demo disk itself is not included.

Requirements:

- WHDLoad 10 or newer and Kickstart 2.0 or newer (needed by WHDLoad)
- 512K chip memory plus about 8K of other memory
- any CPU from 68000 to 68060

F10 quits back to Workbench. When the end scroller finishes, the install returns
to Workbench instead of rebooting.

## What the slave changes

Loading and operating system:

- the boot program and the three later parts load from `disk.1` instead of the
  demo's own MFM trackloader
- a graphics.library call and a read of the Kickstart ROM (used as random data)
  are replaced, as there is no operating system under WHDLoad
- the stack is moved out of chip memory, which the later parts fill completely
- the starfield loader screen before the demo is held for 5 seconds; from floppy
  it stayed up for the whole load, under WHDLoad it would flash past

Fast CPU fixes (the original only works properly on a 68000):

- part 3 started blits without waiting for the blitter: the sine scroller broke
  up into dots
- the intro and part 4 blitter interrupts used a register the music player may
  be borrowing: the intro froze
- part 5 rewrote the address of a jump just before executing it: 68020 and later
  CPUs jumped to the old address and crashed
- main loops synchronised to a single raster line ran several times per frame:
  music and effects sped up
- the music players set a channel's volume with a byte write that only works on
  68000–68030: on 68040/68060 a channel went silent and the chorus of the intro
  melody was lost
- the music players' pauses between stopping and restarting a channel were delay
  loops, far too short on fast CPUs: they are now timed by the beam
- the loader starfield took each star's position from the beam position: on fast
  CPUs the stars started out in diagonal lines
- part 3 wrote to $CFFF00 (A500 slow memory, never read back), which WHDLoad's
  MMU protection stops on 68040/68060: the write is removed
- the caches are switched off, as part 3 modifies its own code

Every patch, and the original bytes it replaces, is documented in the header of
[`src/Neverwhere.asm`](src/Neverwhere.asm).

## Tested

FS-UAE with WHDLoad 20.1 and Kickstart 3.1 on 68020, 68030, 68040 and 68060 with
real blitter timing: the whole demo plays and returns to the shell. The original
disk on an A500 (68000, Kickstart 1.3) was used as the reference, including
recordings of the music. Not yet tested: a 68000 under WHDLoad, and the Install
script itself.

## Building

The slave is assembled with [`tools/asm68k.py`](tools/asm68k.py), a small
assembler for the instructions it uses, against `whdload.i` from the WHDLoad
developer package:

```sh
WHDINC=/path/to/WHDLoad/Include/whdload.i ./build.sh
```

`build.sh` also regenerates the two icons with `tools/mkicon.py` and the
archive with `tools/mklha.py` (an LHA writer: `-lh5-` compression, level 1
headers, as Amiga LhA reads them).

## Tools

| File | Purpose |
|---|---|
| `tools/undms.py` | DMS to ADF converter (none, simple, heavy 1/2 modes) |
| `tools/unbk.py` | ByteKiller decruncher, as used by the demo's boot program and parts |
| `tools/dis68k.py` | 68000 disassembler using the system Capstone library |
| `tools/asm68k.py` | assembler for the slave |
| `tools/mkicon.py` | Workbench 1.3-style icon writer |
| `tools/mklha.py` | LHA archive writer (`-lh5-`), used for the release archive |
| `test/run.sh` | runs FS-UAE and takes screenshots on a headless Hyprland output |
| `test/mkdebugslave.py` | adds a watchdog to the slave that makes WHDLoad write a memory dump |
| `test/mkfixadf.py` | patches an ADF of the original disk with the part 3 blitter fix, for comparison on a real Kickstart boot |

## Credits

Neverwhere is by Crionics. WHDLoad is by Bert Jahn (Wepl). This install is by
4RCH4N63L-1111.
