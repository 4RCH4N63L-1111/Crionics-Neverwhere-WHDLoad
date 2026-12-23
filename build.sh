#!/bin/sh
# Assemble the slave and fill dist/Neverwhere-Install.
# Uses tools/asm68k.py (own assembler for the slave's instruction subset) and
# whdload.i from the WHDLoad developer package (dl/whd/WHDLoad_dev).
set -e
cd "$(dirname "$0")"
INC=${WHDINC:-dl/whd/WHDLoad_dev/WHDLoad/Include/whdload.i}
python3 -I tools/asm68k.py src/Neverwhere.asm "$INC" dist/Neverwhere-Install/Neverwhere.slave
python3 -I tools/mkicon.py dist/Neverwhere-Install/Neverwhere.info WHDLoad SLAVE=Neverwhere.slave PRELOAD
python3 -I tools/mkicon.py dist/Neverwhere-Install/Install.info C:Installer APPNAME=Neverwhere MINUSER=AVERAGE
cp dist/Neverwhere-Install/Neverwhere.slave test/hd/Neverwhere/ 2>/dev/null || true
python3 -I tools/mkicon.py --drawer dist/Neverwhere-Install.info
D=dist/Neverwhere-Install
python3 -I tools/mklha.py dist/Neverwhere-Install.lha dist dist/Neverwhere-Install.info $D/Install $D/Install.info $D/Neverwhere.info $D/Neverwhere.slave $D/ReadMe
ls -l dist/Neverwhere-Install
