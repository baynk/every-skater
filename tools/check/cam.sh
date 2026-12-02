#!/bin/zsh
# cam.sh NAME [SNAP]: the camera on the critic's five tapes and on twelve bots, from a frozen copy (default pay); work/cam/NAME_t.txt and _b.txt
cd "$(dirname "$0")/../.."
N=$1; SNAP=${2:-pay}; T=$PWD/rounds/01/critic/tapes; mkdir -p work/cam
cp game/src/cam/filmer_cam.gd work/snap/$SNAP/src/cam/; cp game/tests/camera_lines.gd work/snap/$SNAP/tests/
godot --headless --fixed-fps 60 --path work/snap/$SNAP -s res://tests/camera_lines.gd -- --tapes $T/run_03.json,$T/run_12.json,$T/run_21.json,$T/run_24.json,$T/run_26.json --secs 118 --show 14 --json $PWD/work/cam/${N}_t.json > work/cam/${N}_t.txt 2>&1 &
godot --headless --fixed-fps 60 --path work/snap/$SNAP -s res://tests/camera_lines.gd -- --bots 12 --secs 45 --show 14 --json $PWD/work/cam/${N}_b.json > work/cam/${N}_b.txt 2>&1 &
wait
for f in work/cam/${N}_t.txt work/cam/${N}_b.txt; do echo $f; grep "ok  \|FAIL\|step \|angle \|drop \|cut \|SCRIPT\|rror" $f | cut -c1-200; done
