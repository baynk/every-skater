#!/bin/zsh
# The art pipeline. Run from anywhere; every stage can be run alone.
#   tools/art/build.sh all            everything, after the level has changed
#   tools/art/build.sh geo light game only these groups
# Groups: snapshot tex plants sky geo bake light game   (bake takes QUALITY=lo or hi, lo by default)
# Single steps: any name in the case list below. Logs go to work/art/log/build.log
# ART_WORK=/full/path: another work folder (a rehearsal on another level); LEVELDIR: the level that "snapshot" takes; GAME: the copy of the game that is built into
set -e
cd "${0:A:h}/../.."
export ART_WORK=${ART_WORK:-$PWD/work/art}
W=$ART_WORK
L=${LEVELDIR:-game/level}
PY=$PWD/tools/art/py            # (writes down what every step takes of memory: $ART_WORK/log/peaks.txt)
ISO="$PY -I tools/art/iso.py"
Q=${QUALITY:-lo}
if [[ $Q == hi ]]; then RES=2048; SPP=384; SPPV=48; SPPM=64; SPPP=512; else RES=1024; SPP=96; SPPV=24; SPPM=24; SPPP=192; fi
OUT=$W/bake/$Q
mkdir -p $W/log $OUT
# whatever gives the graphics card work takes one of two turns (tools/gpu.py)
gpu() { $PY tools/gpu.py run --wait 14400 --what "world: $1" -- tools/art/peak "${@:2}"; }
bake() { gpu "bake $1 $Q" blender -b --factory-startup -P tools/art/bl_bake.py -- --job $1 --res $RES --spp $2 --out $OUT ${BOUNCES:+--bounces $BOUNCES} | grep -E "^job|scene|rror"; }
# a Godot that draws without a window or anybody logged in (the display the editor uses for its own view of the game; it crashes without a debugger to talk to)
EMB="--embedded -d --ignore-error-breaks"
# GAME=work/snap/NAME: into a frozen copy of the game instead (tools/snap.sh)
gd() { godot --headless --path ${GAME:-game} -s "$PWD/tools/art/gd/build.gd" -- "$@" 2>&1 | grep -v "^Godot" | grep -v "^$" || true; }
# what takes more than 2 GB wants all three slots of the gate (tools/heavy.py run --slots 3): the Mac has 18 GB for everybody
big() { if [[ ${HEAVY_SLOTS:-0} -lt 3 && -z $ART_BIG ]]; then echo "$1 takes more than 2 GB: run it by itself with tools/heavy.py run --slots 3 -- tools/art/build.sh $1"; return 3; fi; }
step() {
  echo "--- $1 $(date +%H:%M:%S)"
  case $1 in
    snapshot) mkdir -p $W/level; rsync -a --delete --exclude '*.import' $L/vis $L/col.bin $L/col.json $L/edges.json $L/meta.json $W/level/ ;;
    textures) ${=ISO} textures.py ;;
    foliage) ${=ISO} foliage.py ;;
    leaf_atlas) ${=ISO} leaves.py atlas ;;
    skies) ${=ISO} sky.py ;;
    geometry) $PY tools/art/geometry.py ;;
    windows) $PY tools/art/windows.py ;;
    signs) ${=ISO} signs.py ;;
    decals) ${=ISO} decals.py ;;
    text) blender -b --factory-startup -P tools/art/bl_text.py -- $W/geo/text.npz | grep -E "rror|letters" || true ;;
    spruce) $PY tools/art/spruce.py ;;
    models) ${=ISO} props_read.py && blender -b --factory-startup -P tools/art/bl_decimate.py | grep -E "rror|lod" || true ;;
    land) $PY tools/art/land.py ;;
    impostor) ${=ISO} impostor.py ;;
    dress) for f in things wear dress cuts ivy props; do $PY tools/art/$f.py; done; $PY tools/art/zfight.py --settle ;;
    outside) $PY tools/art/outside.py ;;
    tiles) $PY tools/art/tiles.py ;;
    letters) $PY tools/art/letters.py ;;
    paint) $PY tools/art/paintwork.py ;;
    drifts) $PY tools/art/drifts.py ;;
    puddles) $PY tools/art/puddles.py place ;;
    place) $PY tools/art/probes.py place ;;
    albedo) $PY tools/art/export.py albedo ;;
    bakeA) bake A $SPP ;;
    bakeB) bake B $SPP ;;
    bakeV) bake V $SPPV ;;
    bakeL) bake L $SPP ;;
    bakeM) bake M $SPPM ;;
    bakePA) bake PA $SPPP ;;
    bakePB) bake PB $SPPP ;;
    bakePV) bake PV $SPPV ;;
    bakePL) bake PL $SPPP ;;
    lights) big lights && $PY tools/art/light.py --bake $OUT ;;
    masks) $PY tools/art/masks.py --bake $OUT ;;
    volume) $PY tools/art/probes.py pack $OUT ;;
    shafts) $PY tools/art/shafts.py ;;
    scatter) ${=ISO} leaves.py scatter ;;
    air) $PY tools/art/air.py ;;
    casters) $PY tools/art/casters.py ;;
    traffic) $PY tools/art/traffic.py ;;
    export) $PY tools/art/export.py ;;
    look) $PY tools/art/export.py albedo look ;;
    gd_tex) gd tex ;;
    gd_sky) gd sky ;;
    gd_light) gd light shafts ;;
    gd_mesh) gd meshes casters props leaves far air traffic ;;
    gd_casters) gd casters ;;
    gd_props) gd props leaves far ;;
    mirror) mkdir -p $W/wet; gpu mirrors timeout 900 godot ${=EMB} --path ${GAME:-game} --resolution 320x320 -s "$PWD/tools/art/gd/mirror.gd" < /dev/null | grep mirrors; $PY tools/art/puddles.py pack; gd wet ;;          # photographed, without a window
    tex) step textures; step leaf_atlas; step signs; step decals; step text; step spruce; step models ;;
    plants) step foliage; step impostor; step land; step foliage ;;
    sky) step skies ;;
    geo) step geometry; step windows; step land; step foliage; step traffic; step dress; step outside; step tiles; step letters; step paint; step drifts; step puddles; step place ;;
    bake) step albedo; for j in A B L V M PA PB PL PV; do step bake$j; done ;;
    light) step lights; step masks; step volume; step shafts ;;
    game) step scatter; step air; step casters; step export; step gd_mesh; step gd_light; step gd_sky; step gd_tex; step mirror ;;
    resky) step skies; step albedo; step bakeA; step bakePA; step lights; step volume; step scatter; step air; step traffic; step casters; step export; step gd_light; step gd_sky; step gd_mesh ;;
    all) step snapshot; step tex; step sky; step geometry; step plants; step geo; step bake; step light; step game ;;
    *) echo "no such step: $1"; exit 2 ;;
  esac
}
for s in ${@:-all}; do step $s; done
echo "done $(date +%H:%M:%S)"
