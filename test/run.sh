#!/bin/bash
# run.sh NAME SECONDS INTERVAL [fs-uae options...]
# Boots the original ADF (or $ADF, or nothing if ADF="") in FS-UAE and screenshots its window every INTERVAL s.
set -u
name=$1 secs=$2 step=$3; shift 3
here=$(cd "$(dirname "$0")/.." && pwd)
out=${OUT:-${TMPDIR:-/tmp}/nwtest/shots}/$name
base=${BASE:-${TMPDIR:-/tmp}/nwtest/fsuae}
mkdir -p "$out" "$base"; rm -f "$out"/*.png
# ADF unset: original disk in DF0:; ADF set but empty: no floppy (boot from a hard drive in "$@")
floppy=${ADF-"$here/dl/disk/Neverwhere.adf"}
fargs=(); [ -n "$floppy" ] && fargs=(--floppy_drive_0="$floppy")
fs-uae --base_dir="$base" "${fargs[@]}" \
  --fullscreen=0 --window_width=760 --window_height=580 --automatic_input_grab=0 \
  --initial_input_grab=0 --keep_aspect=1 --video_sync=auto "$@" >"$out/fs-uae.out" 2>&1 &
pid=$!
# move the window to the headless test monitor (hyprctl output create headless NWTEST)
for i in $(seq 40); do
  sleep 0.25
  hyprctl clients -j | grep -q "\"pid\": $pid" && break
done
ws=$(hyprctl monitors -j | python3 -I -c "import json,sys;print([m for m in json.load(sys.stdin) if m['name']=='NWTEST'][0]['activeWorkspace']['id'])")
hyprctl dispatch "hl.dsp.window.move({ workspace = \"$ws\", follow = false, window = \"pid:$pid\" })" >/dev/null
hyprctl dispatch "hl.dsp.window.fullscreen({ mode = \"fullscreen\", action = \"set\", window = \"pid:$pid\" })" >/dev/null
t=0
while [ $t -lt "$secs" ]; do
  sleep "$step"; t=$((t+step))
  kill -0 $pid 2>/dev/null || { echo "fs-uae exited at ${t}s"; break; }
  grim -o NWTEST "$out/$(printf %04d $t).png"
done
kill $pid 2>/dev/null; wait $pid 2>/dev/null
ls "$out" | wc -l
