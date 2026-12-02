#!/bin/zsh
# Paint, export, meshes, light or textures into a frozen copy, then pictures:   tools/art/dress_try.sh OUT STEPS [VIEWS] [TEXTURES]
#   (without a window: --embedded, which wants a debugger to talk to, hence -d)
#   OUT: a folder in work/art/try; STEPS among paint,drifts,puddles,export,tex,mesh,light,shots; VIEWS: some of tools/art/views_dress.json (all); GAME, LIGHT (where relight.py put its files), FILE (another list of views)
cd "${0:A:h}/../.."
out=$PWD/work/art/try/$1; steps=$2; only=$3
export ART_WORK=${ART_WORK:-$PWD/work/art}
G=${GAME:-work/snap/dress}
mkdir -p $out
PY=(.venv/bin/python -W ignore)
gd() { ART_WORK="${W:-$ART_WORK}" timeout 1500 godot --headless --path $G -s "$PWD/tools/art/gd/build.gd" -- "$@" 2>&1 | grep -v "^Godot" | grep -v "^$" | tail -12; }
[[ $steps == *paint* ]] && { echo "paint $(date +%T)"; $PY tools/art/paintwork.py; }
[[ $steps == *drifts* ]] && { echo "drifts $(date +%T)"; $PY tools/art/drifts.py; }
[[ $steps == *puddles* ]] && { echo "puddles $(date +%T)"; $PY tools/art/puddles.py place; }
[[ $steps == *export* ]] && { echo "export $(date +%T)"; $PY tools/art/export.py world; }
[[ $steps == *tex* ]] && { echo "tex $(date +%T)"; gd tex --only ${4:-letters}; }
[[ $steps == *mesh* ]] && { echo "mesh $(date +%T)"; gd meshes; }
[[ $steps == *light* ]] && { echo "light $(date +%T)"; W=${LIGHT:-$ART_WORK} gd light; }
[[ $steps == *shots* ]] && { echo "shots $(date +%T)"; $PY tools/gpu.py run --wait 7200 --what "world: pictures" -- timeout 900 godot --embedded -d --ignore-error-breaks --path $G --resolution ${SIZE:-1280x720} -s res://src/art/shots.gd -- --out $out --views ${FILE:-$PWD/tools/art/views_dress.json} ${=only:+--only $only} < /dev/null 2>&1 | grep -E "ERROR|SCRIPT|dressed" | head; }
echo "end $(date +%T)"
