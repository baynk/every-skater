#!/bin/zsh
# Does the hero work in Godot? Imports it into a scratch project, checks bones, rest pose and shape drivers against the
# Python rig, plays test clips on it, and takes pictures in the engine.
#
#   tools/char/godot/run_check.sh PRESET HERO.glb [CLIP.glb:CLIP.npz ...]
#
# Results: work/godot_check/check.json, work/godot_check/shots/*.png (a window opens for about 10 s for the pictures).
set -e
cd "${0:A:h}/../../.."
P="$1"; G="$2"; shift 2
D=work/godot_check; mkdir -p $D
cp "$G" $D/hero.glb; cp tools/char/godot/*.gd $D/
[[ -s $D/project.godot ]] || printf 'config_version=5\n[application]\nconfig/name="hero check"\nrun/main_scene="res://shot.tscn"\n[rendering]\nrenderer/rendering_method="forward_plus"\n' > $D/project.godot
printf '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://shot.gd" id="1"]\n[node name="Shot" type="Node3D"]\nscript = ExtResource("1")\n' > $D/shot.tscn
.venv/bin/python -I tools/char/godot/export_poses.py $P "$G" $D/poses.json
n=0
for c in "$@"; do
  cp "${c%%:*}" $D/clip$n.glb; .venv/bin/python -I tools/char/godot/export_clip.py "${c##*:}" $D/clip$n.json; n=$((n+1))
done
godot --headless --path $D --import > $D/import.log 2>&1
godot --headless --path $D -s res://check.gd -- "$PWD/$D/check.json" 2>&1 | grep -E "driver|failed|missing|worst|tris"
for ((k=0;k<n;k++)); do godot --headless --path $D -s res://clip_check.gd -- clip$k.glb clip$k.json 2>&1 | grep "clip "; done
godot --path $D --resolution 620x900 res://shot.tscn -- "$PWD/assets_src/characters/polyhaven_hdri/autumn_park_2k.hdr" > $D/shot.log 2>&1
ls $D/shots | wc -l
