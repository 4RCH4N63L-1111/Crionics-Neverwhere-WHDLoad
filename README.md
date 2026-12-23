# Neverwhere (Crionics, 1990) – WHDLoad install

A [WHDLoad](https://www.whdload.de) install of **Neverwhere** by Crionics, the
Amiga demo that won the demo competition at the Bounty Copy-Party in August 1990.
It runs the floppy-only demo from hard disk and fixes the bugs that stopped it
working properly on anything faster than a 68000.

[![Neverwhere running under WHDLoad: the pyramid intro, the title and part 3](media/neverwhere.gif)](https://www.youtube.com/watch?v=WiyjS3BRgGQ)

*Neverwhere running from this install in FS-UAE (A1200, 68020). Click the clip
to watch the whole demo with sound on YouTube (RetroDemoScene,
"Crionics - Neverwhere - Amiga Demo (50 FPS)").*

## Installing

You need the original Neverwhere disk; it is not included here.

1. **Download** [Neverwhere-Install.lha](https://github.com/4RCH4N63L-1111/Crionics-Neverwhere-WHDLoad/raw/main/dist/Neverwhere-Install.lha)
   (5 KB) and copy it to your Amiga.
2. **Unpack** it, for example in a Shell:

   ```
   lha x Neverwhere-Install.lha RAM:
   ```

   This creates the drawer `Neverwhere-Install`, with its own icon, holding the
   installer, the slave, the demo icon and the ReadMe.
3. **Start the installer**: open the `Neverwhere-Install` drawer and double-click
   **Install**. Choose where the demo should go; a drawer called `Neverwhere` is
   created there.
4. **Insert the original disk** when the installer asks which source to use: pick
   *Original floppy disk in DF0:*, put the Neverwhere disk into DF0: and continue.
   DIC (from the WHDLoad package) copies the whole disk to the file `disk.1`.
   Workbench shows the disk as `DF0:????` or *NDOS*, which is normal: it is not an
   AmigaDOS disk.
5. **Run the demo** by opening the new `Neverwhere` drawer (the installer gives it
   a drawer icon) and double-clicking the `Neverwhere` icon.
   Press **F10** to quit back to Workbench (see [Quitting the demo](#quitting-the-demo)).

Already have the disk as an ADF image (901120 bytes, not DMS)? Pick *ADF disk image
file* in step 4 instead and select the file.

Requirements:

- WHDLoad 10 or newer, with DIC, in `C:` or the path
- Installer 43.3 or newer
- Kickstart 2.0 or newer (needed by WHDLoad)
- 512K chip memory plus at least 512K of other memory: a trapdoor slow-RAM
  expansion (a standard 1 MB A500) or fast RAM; a bare 512K Amiga is not enough
- any CPU from 68000 to 68060

## Quitting the demo

Press **F10** at any time to quit the demo and return to Workbench. When the end
scroller finishes, the original demo reboots the Amiga; this install returns to
Workbench instead.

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

FS-UAE with WHDLoad 20.1, real blitter timing, the whole demo played through:

| Machine | CPU | Kickstart | Memory | Result |
|---|---|---|---|---|
| A500 (cycle-exact) | 68000 | 2.04 | 512K chip + 512K fast | plays and returns to the shell |
| A500 (cycle-exact) | 68000 | 2.04 | 512K chip + 1 MB fast | plays every part, with and without `PRELOAD` |
| A500 (cycle-exact) | 68000 | 2.04 | 512K chip + 512K slow | starts normally |
| A500 (cycle-exact) | 68000 | 2.04 | 512K chip only | WHDLoad stops: not enough memory |
| A1200 (cycle-exact) | 68020 | 3.1 | 2 MB chip + 8 MB fast | plays and returns to the shell |
| A1200 | 68030, 68040, 68060 | 3.1 | 2 MB chip + 8 MB fast | plays and returns to the shell |

The original disk on an A500 (68000, Kickstart 1.3) was used as the reference,
including recordings of the music.

The whole installation was also run under emulation on Workbench 3.1 (A1200,
Kickstart 3.1, Commodore Installer 43.3, WHDLoad 19.1), following the steps
above: the archive unpacked with LhA 2.15 ("all files OK"), the
`Neverwhere-Install` drawer showed with its icon, Install copied the files,
DIC read the original disk in DF0: into an image identical to the original,
the new `Neverwhere` drawer got its icon, the demo started from its icon and
**F10** returned to Workbench. The *ADF disk image file* choice was tested
the same way: a DMS file is refused with a message to unpack it first, the
plain ADF is copied to `disk.1` unchanged, re-installing over an existing
drawer asks before replacing it, and the demo runs from the ADF install.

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
| `test/click.asm` | small Amiga tool that sends mouse clicks and keys through input.device, used to drive Workbench and the installer in emulation |
| `test/run.sh` | runs FS-UAE and takes screenshots on a headless Hyprland output |
| `test/mkdebugslave.py` | adds a watchdog to the slave that makes WHDLoad write a memory dump |
| `test/mkfixadf.py` | patches an ADF of the original disk with the part 3 blitter fix, for comparison on a real Kickstart boot |

## Credits

Neverwhere is by Crionics. WHDLoad is by Bert Jahn (Wepl). This install is by
4RCH4N63L-1111.
