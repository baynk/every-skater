#!/bin/zsh
# Puts the built hero into the game: copies hero.glb, pulls its pictures out and has Godot compress them for the GPU.
#   tools/char/install_hero.sh [HERO.glb]      (default assets_src/characters/hero/hero.glb, made by tools/char/build_hero.sh)
set -e
cd "$(dirname "$0")/../.."
SRC=${1:-assets_src/characters/hero/hero.glb}
D=game/char/hero
mkdir -p $D
cp "$SRC" $D/hero.glb
cat > $D/hero.glb.import <<'IMP'
[remap]

importer="scene"
importer_version=1
type="PackedScene"

[deps]

source_file="res://char/hero/hero.glb"

[params]

nodes/root_type=""
nodes/root_name=""
nodes/root_script=null
nodes/apply_root_scale=true
nodes/root_scale=1.0
nodes/import_as_skeleton_bones=false
nodes/use_name_suffixes=false
nodes/use_node_type_suffixes=false
meshes/ensure_tangents=true
meshes/generate_lods=false
meshes/create_shadow_meshes=false
meshes/light_baking=0
meshes/lightmap_texel_size=0.2
meshes/force_disable_compression=true
skins/use_named_skins=true
animation/import=false
gltf/naming_version=2
gltf/embedded_image_handling=1
IMP
godot --headless --path game --import > /dev/null 2>&1
for f in $D/hero_*.import; do
  sed -i '' -e 's/compress\/mode=0/compress\/mode=2/' -e 's/compress\/high_quality=false/compress\/high_quality=true/' -e 's/detect_3d\/compress_to=1/detect_3d\/compress_to=0/' $f
  case $f in *_normal*) sed -i '' -e 's/compress\/normal_map=0/compress\/normal_map=1/' $f;; esac
done
godot --headless --path game --import > /dev/null 2>&1
# what the moving clothes need to know about the meshes (game/char/hero/cloth.bin): the engine's vertex order, the poses of the game, the rest
godot --headless --path game -s ../tools/char/godot/dump_engine.gd -- "$PWD/work/hero/hero/engine" > /dev/null 2>&1
mkdir -p work/cloth
godot --headless --fixed-fps 60 --path game -s "$PWD/tools/char/godot/dump_game_poses.gd" -- --out "$PWD/work/cloth/poses.bin" > /dev/null 2>&1
.venv/bin/python -I tools/char/hero/cloth_data.py | tail -1
ls $D | wc -l
