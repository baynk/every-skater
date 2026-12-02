#!/bin/zsh
# What a picture of the filmer costs in Godot's release template (as a player has it), over recorded plays: cam_cost.sh IN[,IN] [MS] [options of cam_see.gd]
# (inside a short slot of the gate; run from the worktree; the copy with the template in it is work/cam2/rel/gamer, its src and tests are made again every time)
cd ${0:h}/../..
IN=$1; MS=${2:-1.5}; shift; [[ $# -gt 0 ]] && shift
D=$PWD/work/cam2/rel
mkdir -p $D
[[ -e $D/game ]] || ln -s $PWD/game $D/game
[[ -e $D/gamer ]] || zsh tools/director/rel.sh make $D/game > /dev/null || exit 2
for e in src tests anim; do rsync -a --delete game/$e/ $D/gamer/$e/; done
cp game/tests/cam_see.gd $D/gamer/tests/director/
exec timeout 145 $D/gamer/godot_rel --headless --fixed-fps 60 -- --prog cam_see --in $IN --cost $MS "$@" < /dev/null
