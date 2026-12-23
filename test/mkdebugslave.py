#!/usr/bin/env python3
"""Make a debug copy of the slave source with a CIA-B (level 6) watchdog that
quits via TDREASON_DEBUG after ~60 s, so WHDLoad writes a dump with the PC
where the demo was.  mkdebugslave.py in.asm out.asm [ticks]"""
import sys
src, dst = sys.argv[1:3]; ticks = int(sys.argv[3]) if len(sys.argv) > 3 else 650
s = open(src).read()
s = s.replace('INTENA_OFF\t= $0008', 'INTENA_OFF\t= $2008\t\t;debug: keep EXTER for the watchdog too')
hook = '''	;DEBUG watchdog: CIA-B timer A -> level 6 every ~92 ms
		lea	_level6(pc),a0
		move.l	a0,$78.w
		lea	$bfd000,a1
		move.b	#$7f,$d00(a1)
		tst.b	$d00(a1)
		move.b	#$ff,$400(a1)
		move.b	#$ff,$500(a1)
		move.b	#$11,$e00(a1)
		move.b	#$81,$d00(a1)
		move.w	#$a000,$dff09a

	;caches off: part 3 modifies its own code'''
s = s.replace('\t;caches off: part 3 modifies its own code', hook, 1)
handler = '''_level6		movem.l	d0/a0,-(a7)
		tst.b	$bfdd00
		move.w	#$2000,$dff09c
		move.w	#$2000,$dff09c
		lea	_wdcount(pc),a0
		addq.l	#1,(a0)
		cmp.l	#%d,(a0)
		beq.b	.dump
		movem.l	(a7)+,d0/a0
		rte
.dump		move.l	10(a7),d0
		lea	_wdsave(pc),a0
		move.l	d0,(a0)
		move.w	8(a7),6(a0)
		move.l	4(a0),-(a7)
		move.l	(a0),-(a7)
		pea	TDREASON_DEBUG
		bra	_abort

_wdcount	dc.l	0
_wdsave		dc.l	0,0

;============================================================================

_flush''' % ticks
s = s.replace('\n_flush\t', '\n' + handler + '\t', 1)
s = s.replace('beq.b\t_exit', 'beq\t_exit')
open(dst, 'w').write(s)
