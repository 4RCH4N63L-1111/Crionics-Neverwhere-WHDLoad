;*---------------------------------------------------------------------------
;  :Program.	Neverwhere.asm
;  :Contents.	Slave for "Neverwhere" demo by Crionics (Bounty Copy-Party 1990)
;  :Author.	4RCH4N63L-1111
;  :Version.	1.0
;  :History.	1.0 initial release
;  :Requires.	WHDLoad 10+, disk image "disk.1" (standard AmigaDOS, 901120 bytes)
;  :Copyright.	Public Domain
;  :Language.	68000 Assembler
;  :Translator.	vasmm68k_mot -Fhunkexe -nosym -o Neverwhere.slave Neverwhere.asm
;---------------------------------------------------------------------------*
;
; How the original disk works (all addresses absolute, chip RAM only):
;
;  bootblock	trackdisk reads disk $400-$14000 to $10000, jmp $10024
;  $10024	ByteKiller decrunch -> $20000-$3f5f0, jmp $3c104 (part 1, intro)
;  $38764	intro ends here: ByteKiller decrunch -> $2000-$be9a, jmp $59d8
;  part 2	opens graphics.library (only to restore the copper on exit, which
;		never happens) and uses its own MFM trackloader at $8bf4:
;		a0 = dest, d0 = first track (cyl*2+side), d1 = number of tracks
;		  tracks $2e+$2c -> $1a000, jsr $1a024 -> $1f000-$7ffc0, $521a2
;		  tracks $66+$1e -> $30000, jsr $30024 -> $37000-$7b87a, $72de2
;		  tracks $86+$0c -> $30000, jmp $30024 -> $38400-$80000, $63400
;  part 5	reboots with jmp $fc0000 when its scroll text ends
;
; Under the OS the stack sat in slow/fast memory, because parts 3 and 5
; decrunch right up to $80000. The slave therefore puts the stack in ExpMem.
;
; Patches:
;  - trackloader replaced by resload_DiskLoad
;  - graphics.library access in part 2 skipped
;  - part 3 reads random bytes from the Kickstart ROM ($fd0000), which is not
;    available under WHDLoad: redirected into the demo's own memory
;  - every INTENA write that would switch off PORTS keeps it on, and a level 2
;    handler in the slave acknowledges the keyboard and checks the quit key
;  - reboot at the end of part 5 replaced by a clean exit to WHDLoad
;  - blitter waits added to the unwaited blit loop at $54896 in part 3
;  - the blitter interrupts in the intro ($3cd88) and part 4 ($750fe) assume
;    a6 = $dff000; they now load it (froze the intro under WHDLoad on 68020)
;  - part 5 jumps through a jmp whose operand it has just rewritten ($6c5b6);
;    replaced by push + rts (68020+ prefetch ran the stale jmp $0)
;  - the music players set the volume with a byte write to AUDxVOL, which is
;    0 on 68040/060 (a channel went silent): now a word write
;  - the music players' DMA pause loops (dbra) were far too short on fast
;    CPUs, so notes did not restart properly: now raster-line timed
;  - the loader starfield seeded star positions from the beam position, which
;    on fast CPUs put the stars in diagonal lines: now a random generator
;  - the starfield loader screen before part 3 stays up for 5 s (LOADER_FRAMES)
;    as it would while loading from floppy
;  - main loops synced to a single raster line ran several times per frame
;    on fast CPUs (music and effects sped up): they now wait once per frame
;  - part 3 wrote to $cfff00 (slow RAM, never read): removed (MMU fault on
;    68040/060)
;  - part 3 modifies its own code at $5489e/$548dc: keep the instruction
;    cache off (WHDLoad's default)
;---------------------------------------------------------------------------*

	INCDIR	Includes:
	INCLUDE	whdload.i
	INCLUDE	whdmacros.i

	IFD	BARFLY
	OUTPUT	"Neverwhere.slave"
	BOPT	O+			;enable optimizing
	BOPT	OG+			;enable optimizing
	BOPT	ODd-			;disable mul optimizing
	BOPT	ODe-			;disable mul optimizing
	BOPT	w4-			;disable 64k warnings
	SUPER
	ENDC

CHIPMEMSIZE	= $80000
EXPMEMSIZE	= $2000			;stack only
INTENA_OFF	= $0008			;PORTS bit we must never clear
LOADER_FRAMES	= 250		;show the loader screen before part 3 for 5 s
				;(PAL); on floppy the load and unpack took longer

;============================================================================

_base		SLAVE_HEADER			;ws_Security + ws_ID
		dc.w	10			;ws_Version
		dc.w	WHDLF_Disk|WHDLF_NoError|WHDLF_EmulTrap|WHDLF_ClearMem	;ws_flags
		dc.l	CHIPMEMSIZE		;ws_BaseMemSize
		dc.l	0			;ws_ExecInstall
		dc.w	_start-_base		;ws_GameLoader
		dc.w	0			;ws_CurrentDir
		dc.w	0			;ws_DontCache
_keydebug	dc.b	0			;ws_keydebug
_keyexit	dc.b	$59			;ws_keyexit = F10
_expmem		dc.l	EXPMEMSIZE		;ws_ExpMem
		dc.w	_name-_base		;ws_name
		dc.w	_copy-_base		;ws_copy
		dc.w	_info-_base		;ws_info

;============================================================================

_name		dc.b	"Neverwhere",0
_copy		dc.b	"1990 Crionics",0
_info		dc.b	"installed by 4RCH4N63L-1111",10
		dc.b	"Version 1.0 (22.12.2026)",0
		EVEN

_resload	dc.l	0

;============================================================================
; entry: a0 = resload base, supervisor mode, SR=$2000, SSP = end of BaseMem
; the demo ran in user mode with the CPU interrupt mask at 0 and relies on
; that, so SR stays as WHDLoad sets it

_start		lea	_resload(pc),a1
		move.l	a0,(a1)

	;stack into ExpMem (the demo decrunches up to the end of chip memory)
		move.l	_expmem(pc),a7
		add.l	#EXPMEMSIZE,a7
		lea	-$400(a7),a0
		move.l	a0,usp

	;keyboard: our level 2 handler, CIA-A serial port interrupt on
		lea	_level2(pc),a0
		move.l	a0,$68.w
		lea	$bfe001,a1
		move.b	#$7f,$d00(a1)		;CIA-A ICR: all off
		tst.b	$d00(a1)
		and.b	#$bf,$e00(a1)		;CRA: serial port input
		move.b	#$88,$d00(a1)		;CIA-A ICR: SP on
		move.w	#$7fff,$dff09c
		move.w	#$c000|INTENA_OFF,$dff09a

	;caches off: part 3 modifies its own code
		moveq	#0,d0			;new CACR bits
		move.l	#$101,d1		;mask: CACRF_EnableI|CACRF_EnableD
		move.l	_resload(pc),a2
		jsr	resload_SetCACR(a2)

	;what the bootblock does: $13c00 bytes from offset $400 to $10000
		move.l	#$400,d0
		move.l	#$13c00,d1
		moveq	#1,d2
		lea	$10000,a0
		move.l	_resload(pc),a2
		jsr	resload_DiskLoad(a2)

		cmp.l	#$4ef90003,$100ce	;jmp $3c104 after boot decrunch
		bne	_wrongver
		cmp.w	#$c104,$100d2
		bne	_wrongver
		pea	_patch1(pc)
		move.l	(a7)+,$100d0
		bsr	_flush
		jmp	$10024

;----------------------------------------------------------------------------
; boot program decrunched to $20000-$3f5f0, entry $3c104

_patch1		move.w	#$7fff-INTENA_OFF,$3ec5a	;INTENA at startup
		move.w	#$7fff-INTENA_OFF,$3eca4	;INTENA at (unused) exit
	;the blitter interrupt at $3cd88 uses a6 without loading it; the music
	;player borrows a6, so an interrupt during the music on a fast CPU
	;writes "custom registers" into the music data and never acknowledges
	;INTREQ: endless interrupt, frozen intro. Save a0/a6 instead of a0/a5
	;(a5 is unused there) and load a6 in a slave routine.
		move.w	#$0082,$3cd8a		;movem.l a0/a6,-(a7)
		move.w	#$4eb9,$3cd8c		;movea.l $3ce58,a0 -> jsr _bh1
		pea	_bh1(pc)
		move.l	(a7)+,$3cd8e
		move.w	#$4100,$3cdc6		;movem.l (a7)+,a0/a6
		move.w	#$4100,$3cdd8		;movem.l (a7)+,a0/a6
	;main loops that wait for one raster line run again within the same
	;line on a fast CPU (double speed music and effects): wait for the
	;line to pass first, so they run once per frame on any CPU
		movem.l	d0/a0-a1,-(a7)
		lea	$3c128,a0
		lea	_vw40(pc),a1
		moveq	#2,d0
		bsr	_setwait
		lea	$3c174,a0
		lea	_vw38(pc),a1
		moveq	#2,d0
		bsr	_setwait
		lea	$3c242,a0
		lea	_vw40(pc),a1
		moveq	#1,d0
		bsr	_setwait
	;the music player's "move.w #n,d0 / dbra d0,*" pause between sound DMA
	;off/on and the new sample pointers is ~0 on a fast CPU: notes do not
	;restart properly. Wait the same number of raster lines as at 7 MHz.
		lea	$3e516,a0
		lea	_dw7(pc),a1
		moveq	#1,d0
		bsr	_setwait
		lea	$3e52e,a0
		lea	_dw7(pc),a1
		moveq	#1,d0
		bsr	_setwait
	;"set volume" does move.b $3(a6),$8(a5): a byte write to the even half
	;of AUDxVOL. 68000-030 put the byte on both halves of the bus; 68040/060
	;only on the upper one, so the volume became 0 (a channel went silent).
		lea	$3e800,a0
		lea	_setvol(pc),a1
		moveq	#0,d0
		bsr	_setwait
		movem.l	(a7)+,d0/a0-a1
		pea	_patch2(pc)
		move.l	(a7)+,$38810		;part 2 decruncher: jmp $59d8
		bsr	_flush
		jmp	$3c104

;----------------------------------------------------------------------------
; part 2 decrunched to $2000-$be9a, entry $59d8

_patch2		move.w	#$4ef9,$8bf4		;trackloader -> jmp _loader
		pea	_loader(pc)
		move.l	(a7)+,$8bf6
		move.l	#$60000026,$8de0	;skip graphics.library: bra $8e08
		move.w	#$3fff-INTENA_OFF,$8e20
		move.w	#$7fff-INTENA_OFF,$8e90
	;the loader starfield takes each star's x from the beam position
	;($dff007) with a delay loop in between: random enough at 7 MHz, but on
	;a fast CPU the reads climb steadily and the stars start out in
	;diagonal lines. Use a random number generator instead.
		move.w	#$4eb9,$8b02		;move.b $dff007,d0 -> jsr _random
		pea	_random(pc)
		move.l	(a7)+,$8b04
		move.l	a0,-(a7)
		lea	_seed(pc),a0
		move.w	$dff006,(a0)		;seed from the beam position
		move.l	(a7)+,a0
		bsr	_flush
		jmp	$59d8

; d0.b = random byte (16 bit linear congruential generator, high byte)
_random		move.l	a1,-(a7)
		lea	_seed(pc),a1
		move.w	(a1),d0
		mulu	#25173,d0
		add.w	#13849,d0
		move.w	d0,(a1)
		ror.w	#8,d0
		and.l	#$ff,d0
		move.l	(a7)+,a1
		rts

_seed		dc.w	0

;----------------------------------------------------------------------------
; replacement for the trackloader at $8bf4
; a0 = destination, d0 = first track (cylinder*2+side), d1 = number of tracks

_loader		movem.l	d0-d7/a0-a6,-(a7)
		and.l	#$ffff,d0
		and.l	#$ffff,d1
		mulu	#$1600,d0		;disk offset
		mulu	#$1600,d1		;length
		moveq	#1,d2
		move.l	_resload(pc),a2
		jsr	resload_DiskLoad(a2)

	;each loaded part starts with a decruncher whose last instruction,
	;at +$ce, jumps into the unpacked code: route it through the slave
		movem.l	(a7),d0-d7/a0-a6	;d0 = first track again
		lea	_patch3(pc),a1
		cmp.w	#$2e,d0
		bne.b	.not3
	;first load: from disk this took many seconds with the starfield loader
	;screen up; under WHDLoad it is instant, so keep the screen up a while.
	;Sprite DMA (the stars) is what part 2 switches on right after loading.
		move.w	#$8220,$dff096
		move.w	#LOADER_FRAMES-1,d0
.frame		bsr	_vwff			;once per frame; the level 3
		dbf	d0,.frame		;interrupt keeps stars and music going
		bra.b	.decr
.not3
		lea	_patch4(pc),a1
		cmp.w	#$66,d0
		beq.b	.decr
		lea	_patch5(pc),a1
		cmp.w	#$86,d0
		bne.b	.done
.decr		cmp.w	#$4ef9,$ce(a0)
		bne	_wrongver
		move.l	a1,$d0(a0)
		bsr	_flush
.done		movem.l	(a7)+,d0-d7/a0-a6
		rts

;----------------------------------------------------------------------------
; part 3 at $1f000-$7ffc0, entry $521a2

_patch3		move.l	#$00054000,$52e48	;random source was ROM $fd0000,
						;now part 3's own code
	;$52358 stores a value at $cfff00 (A500 trapdoor slow RAM) that is never
	;read again; on 68040/060 WHDLoad's MMU faults it. Remove the write.
		move.l	#$4e714e71,$52358
		move.l	#$4e714e71,$5235c
		move.w	#$4e71,$52360
	;main loops that wait for one raster line run again within the same
	;line on a fast CPU (double speed music and effects): wait for the
	;line to pass first, so they run once per frame on any CPU
		movem.l	d0/a0-a1,-(a7)
		lea	$52322,a0
		lea	_vwff(pc),a1
		moveq	#2,d0
		bsr	_setwait
		lea	$5414a,a0
		lea	_vw2f(pc),a1
		moveq	#2,d0
		bsr	_setwait
		lea	$6074c,a0
		lea	_vwff(pc),a1
		moveq	#2,d0
		bsr	_setwait
	;the music player's "move.w #n,d0 / dbra d0,*" pause between sound DMA
	;off/on and the new sample pointers is ~0 on a fast CPU: notes do not
	;restart properly. Wait the same number of raster lines as at 7 MHz.
		lea	$537e2,a0
		lea	_dw11(pc),a1
		moveq	#1,d0
		bsr	_setwait
		lea	$54ba4,a0
		lea	_dw11(pc),a1
		moveq	#1,d0
		bsr	_setwait
		lea	$61388,a0
		lea	_dw11(pc),a1
		moveq	#1,d0
		bsr	_setwait
	;"set volume" does move.b $3(a6),$8(a5): a byte write to the even half
	;of AUDxVOL. 68000-030 put the byte on both halves of the bus; 68040/060
	;only on the upper one, so the volume became 0 (a channel went silent).
		lea	$539ac,a0
		lea	_setvol(pc),a1
		moveq	#0,d0
		bsr	_setwait
		lea	$54d6e,a0
		lea	_setvol(pc),a1
		moveq	#0,d0
		bsr	_setwait
		lea	$61552,a0
		lea	_setvol(pc),a1
		moveq	#0,d0
		bsr	_setwait
		movem.l	(a7)+,d0/a0-a1
		move.w	#$7fff-INTENA_OFF,$521c0
		move.w	#$7fff-INTENA_OFF,$52222
	;the loop at $54896 starts two blits per pass without waiting for the
	;previous one; fine at 7 MHz, corrupt on faster CPUs
		move.w	#$4eb9,$548a0		;move.l (a2,d0.w),$44(a6)
		pea	_blit1(pc)
		move.l	(a7)+,$548a2
		move.w	#$4eb9,$548de		;move.l 4(a2,d0.w),$44(a6)
		pea	_blit2(pc)
		move.l	(a7)+,$548e0
		bsr	_flush
		jmp	$521a2

_blit1		bsr.b	_waitblit
		move.l	(a2,d0.w),$44(a6)
		rts

_blit2		bsr.b	_waitblit
		move.l	4(a2,d0.w),$44(a6)
		rts

_waitblit	tst.b	$dff002			;first read can be stale on old Agnus
.wait		btst	#6,$dff002
		bne.b	.wait
		rts

;----------------------------------------------------------------------------
; part 4 at $37000-$7b87a, entry $72de2

_patch4		move.w	#$7fff-INTENA_OFF,$72f5a
		move.w	#$3fff-INTENA_OFF,$790a2
		move.w	#$7fff-INTENA_OFF,$79108
	;same blitter interrupt bug as in the intro, at $750fe
		move.w	#$0082,$75100		;movem.l a0/a6,-(a7)
		move.w	#$4eb9,$75102		;movea.l $751d6,a0 -> jsr _bh2
		pea	_bh2(pc)
		move.l	(a7)+,$75104
		move.w	#$4100,$75144		;movem.l (a7)+,a0/a6
		move.w	#$4100,$75156		;movem.l (a7)+,a0/a6
	;main loops that wait for one raster line run again within the same
	;line on a fast CPU (double speed music and effects): wait for the
	;line to pass first, so they run once per frame on any CPU
		movem.l	d0/a0-a1,-(a7)
		lea	$72df8,a0
		lea	_vwfe(pc),a1
		moveq	#1,d0
		bsr	_setwait
		lea	$72e64,a0
		lea	_vw40(pc),a1
		moveq	#2,d0
		bsr	_setwait
		lea	$72ece,a0
		lea	_vw40(pc),a1
		moveq	#2,d0
		bsr	_setwait
		lea	$72f5e,a0
		lea	_vw38(pc),a1
		moveq	#2,d0
		bsr	_setwait
	;the music player's "move.w #n,d0 / dbra d0,*" pause between sound DMA
	;off/on and the new sample pointers is ~0 on a fast CPU: notes do not
	;restart properly. Wait the same number of raster lines as at 7 MHz.
		lea	$73c40,a0
		lea	_dw7(pc),a1
		moveq	#1,d0
		bsr	_setwait
		lea	$73c58,a0
		lea	_dw7(pc),a1
		moveq	#1,d0
		bsr	_setwait
	;"set volume" does move.b $3(a6),$8(a5): a byte write to the even half
	;of AUDxVOL. 68000-030 put the byte on both halves of the bus; 68040/060
	;only on the upper one, so the volume became 0 (a channel went silent).
		lea	$73f26,a0
		lea	_setvol(pc),a1
		moveq	#0,d0
		bsr	_setwait
		movem.l	(a7)+,d0/a0-a1
		bsr	_flush
		jmp	$72de2

_bh1		lea	$dff000,a6
		move.l	$3ce58,a0		;blit queue pointer (intro)
		rts

_bh2		lea	$dff000,a6
		move.l	$751d6,a0		;blit queue pointer (part 4)
		rts

;----------------------------------------------------------------------------
; part 5 at $38400-$80000, entry $63400

_patch5		move.w	#$3fff-INTENA_OFF,$63406
		pea	_exit(pc)
		move.l	(a7)+,$63c54		;jmp $fc0000 (reboot) -> exit
	;$6c5b6 writes a jump-table entry into the operand of the jmp $0.l
	;straight after it; a 68020+ has already prefetched that operand and
	;jumps to 0. Use the table entry directly instead.
		move.l	#$2f164e75,$6c5b6	;move.l (a6),-(a7) / rts
	;the music player's "move.w #n,d0 / dbra d0,*" pause between sound DMA
	;off/on and the new sample pointers is ~0 on a fast CPU: notes do not
	;restart properly. Wait the same number of raster lines as at 7 MHz.
		movem.l	d0/a0-a1,-(a7)
		lea	$6798c,a0
		lea	_dw11(pc),a1
		moveq	#2,d0
		bsr	_setwait
		movem.l	(a7)+,d0/a0-a1
		bsr	_flush
		jmp	$63400

;============================================================================
; raster waits: replace "cmpi.b #line,$dff006 / bne" loops. Wait until the
; beam has left the line (if a fast CPU is still on it), then until it is on
; it again. Compares all 9 bits of the line number: on PAL line 312 has the
; same low byte as $38.

_setwait	move.w	#$4eb9,(a0)+		;jsr routine
		move.l	a1,(a0)+
		bra.b	.n
.l		move.w	#$4e71,(a0)+		;nop
.n		dbf	d0,.l
		rts

_vw38		move.l	#$3800,-(a7)
		bra.b	_vwait
_vw40		move.l	#$4000,-(a7)
		bra.b	_vwait
_vw2f		move.l	#$2f00,-(a7)
		bra.b	_vwait
_vwfe		move.l	#$fe00,-(a7)
		bra.b	_vwait
_vwff		move.l	#$ff00,-(a7)
_vwait		movem.l	d0/d1,-(a7)
		move.l	8(a7),d1
.leave		move.l	$dff004,d0
		and.l	#$1ff00,d0
		cmp.l	d1,d0
		beq.b	.leave
.wait		move.l	$dff004,d0
		and.l	#$1ff00,d0
		cmp.l	d1,d0
		bne.b	.wait
		movem.l	(a7)+,d0/d1
		addq.l	#4,a7
		rts

; AUDxVOL from the effect byte, written as a word (replaces move.b $3(a6),$8(a5))
_setvol		move.l	d0,-(a7)
		moveq	#0,d0
		move.b	3(a6),d0
		move.w	d0,8(a5)
		move.l	(a7)+,d0
		rts

; sound DMA pauses: wait 7 or 11 raster lines (what the original dbra loops
; took on a 7 MHz 68000); d0.w ends as $ffff like the dbra did
_dw7		moveq	#6,d0
		bra.b	_dwait
_dw11		moveq	#10,d0
_dwait		move.l	d1,-(a7)
.line		move.b	$dff006,d1
.same		cmp.b	$dff006,d1
		beq.b	.same
		dbf	d0,.line
		move.l	(a7)+,d1
		rts

;============================================================================
; level 2 interrupt: keyboard acknowledge and quit key

_level2		movem.l	d0-d2/a0-a1,-(a7)
		lea	$bfe001,a1
		btst	#3,$d00(a1)		;CIA-A ICR SP (reading clears it)
		beq.b	.end
		move.b	$c00(a1),d0		;SDR
		not.b	d0
		ror.b	#1,d0			;raw key code
		or.b	#$40,$e00(a1)		;handshake: SP output, low
		moveq	#3-1,d1			;hold it for 3 raster lines
.line		move.b	$dff006,d2
.wait		cmp.b	$dff006,d2
		beq.b	.wait
		dbf	d1,.line
		and.b	#$bf,$e00(a1)		;SP back to input
		cmp.b	_keyexit(pc),d0
		beq.b	_exit
.end		move.w	#8,$dff09c
		move.w	#8,$dff09c		;twice for fast CPUs / A4000
		movem.l	(a7)+,d0-d2/a0-a1
		rte

;============================================================================

_flush		move.l	a2,-(a7)
		move.l	_resload(pc),a2
		jsr	resload_FlushCache(a2)
		move.l	(a7)+,a2
		rts

_wrongver	pea	TDREASON_WRONGVER
		bra.b	_abort

_exit		pea	TDREASON_OK
_abort		move.l	_resload(pc),-(a7)
		addq.l	#resload_Abort,(a7)
		rts

;============================================================================

		END
