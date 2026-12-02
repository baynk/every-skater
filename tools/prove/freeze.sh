#!/bin/zsh
# A copy of the simulation, the proving programs and the level as they are now, so that a run of half an hour is not
# mixed by edits made meanwhile.   tools/prove/freeze.sh DEST [LEVEL_FOLDER]     (game/level unless another one is named)
# Then:  godot --headless --path DEST/game -s res://tests/prove/X.gd -- --level DEST/level/ ...
set -e
ROOT=${0:A:h:h:h}
source $ROOT/tools/prove/lib.sh
DEST=${1:?where to}
FROM=${${2:-$ROOT/game/level}:A}
[[ -e $DEST/game ]] && { echo "$DEST is there already"; exit 1 }
for f in col.bin col.json edges.json meta.json; do [[ -f $FROM/$f ]] || { echo "no $f in $FROM"; exit 1 }; done
# (a class that Godot has not read yet is unknown to the copy)
CACHE=${FREEZE_CACHE:-$ROOT/game/.godot/global_script_class_cache.cfg}
for c in $(grep -rhoE "^class_name [A-Za-z0-9_]+" $ROOT/game/src --include='*.gd' | awk '{print $2}'); do
	grep -q "&\"$c\"" $CACHE || { echo "Godot has not read $c yet: godot --headless --path game --import"; exit 3 }
done
mkdir -p $DEST/game/.godot $DEST/game/tests $DEST/level
for f in col.bin col.json edges.json meta.json; do cp $FROM/$f $DEST/level/; done
# still the same after the copy? (the level may be being rebuilt)
for f in col.bin col.json edges.json meta.json; do cmp -s $FROM/$f $DEST/level/$f || { echo "the level changed while it was copied: run again"; exit 2 }; done
cp -R $ROOT/game/src $DEST/game/src
cp -R $ROOT/game/tests/prove $DEST/game/tests/prove
for f in test_case.gd kit.gd; do cp $ROOT/game/tests/$f $DEST/game/tests/; done
cp $CACHE $DEST/game/.godot/global_script_class_cache.cfg
# for the game's own session (prove_session.gd): how the body moves; the figure itself is 350 MB with what the engine has made of it, and
# only its bones are used: pointed at
cp -R $ROOT/game/anim $DEST/game/anim
mkdir -p $DEST/game/art
cp -R $ROOT/game/art/shaders $DEST/game/art/shaders
ln -s $ROOT/game/char $DEST/game/char
ln -s $ROOT/game/.godot/imported $DEST/game/.godot/imported
# no autoloads, no sound buses: nothing of that is used here
awk '/^\[/{skip = ($0 == "[autoload]" || $0 == "[audio]")} !skip' $ROOT/game/project.godot > $DEST/game/project.godot
SIM=$(git -C $ROOT diff --quiet HEAD -- game/src/sim game/src/score && echo 'sim and score as committed' || echo 'sim or score with edits')
if [[ $FROM == $ROOT/game/level ]]; then
	LEVEL=$(git -C $ROOT diff --quiet HEAD -- game/level/col.json game/level/edges.json game/level/meta.json game/level/col.bin && echo 'level as committed' || echo 'level with edits')
else
	LEVEL="level $(level_key $DEST/level) of ${FROM#$ROOT/}"
fi
echo "commit $(git -C $ROOT rev-parse --short HEAD) ($SIM, $LEVEL) frozen $(date '+%Y-%m-%d %H:%M')" > $DEST/what.txt
cat $DEST/what.txt
