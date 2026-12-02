#!/bin/zsh
# allcheck.sh SNAP NAME [PART...]: every check there is besides the proving programs, on a frozen copy (tools/snap.sh SNAP), JOBS at a
# time (default 3); what each said is in work/check/NAME/PART.txt (and .json), and one table of all at the end.
# Parts (default all): suite motion fuzz touch wall fall roll feet stance air cloth posture flow replay first camtest camtight camlines
# camlinest testlevel smoke roam ends walls getout gaps measure sources levelkit tools
#   JOBS=2 zsh tools/check/allcheck.sh m2 round2 motion touch
# A part that is there already (its .txt ends in "exit") is not run again: delete it, or take another NAME.
cd "$(dirname "$0")/../.."
SNAP=$1; NAME=$2; shift 2
R=$PWD; G=work/snap/$SNAP; D=$R/work/check/$NAME; T=$R/rounds/01/critic/tapes
TAPES=$T/run_03.json,$T/run_12.json,$T/run_21.json,$T/run_24.json,$T/run_26.json
mkdir -p $D
H="godot --headless --fixed-fps 60 --path $G -s"
typeset -A C
C[suite]="JOBS=2 zsh tools/check/suite.sh $SNAP ck_$NAME"
C[motion]="$H res://tests/motion_audit.gd -- --json $D/motion.json"
C[fuzz]="$H res://tests/motion_audit.gd -- --fuzz 12 --level --json $D/fuzz.json"
C[touch]="$H res://tests/touch_audit.gd -- --json $D/touch.json"
C[wall]="$H res://tests/wall_audit.gd -- --json $D/wall.json"
C[fall]="$H res://tests/fall_audit.gd -- --json $D/fall.json"
C[roll]="$H res://tests/roll_audit.gd -- --json $D/roll.json"
C[feet]="$H res://tests/feet_on_deck.gd -- --json $D/feet.json"
C[stance]="$H res://tests/stance_audit.gd -- --json $D/stance.json"
C[air]="$H res://tests/air_audit.gd -- --json $D/air.json"
C[cloth]="$H res://tests/cloth_audit.gd -- --json $D/cloth.json"
C[posture]="$H res://tests/posture.gd -- --json $D/posture.json"
C[flow]="$H res://tests/flow_test.gd -- --json $D/flow.json"
C[replay]="$H res://tests/replay_test.gd -- --json $D/replay.json"
C[first]="$H res://tests/first_ten.gd -- --nosave --json $D/first.json"
C[camtest]="$H res://tests/camera_test.gd -- --secs 12 --seeds 1 --json $D/camtest.json"
C[camtight]="$H res://tests/camera_tight.gd -- --json $D/camtight.json"
C[camlines]="$H res://tests/camera_lines.gd -- --bots 12 --secs 45 --show 14 --json $D/camlines.json"
C[camlinest]="$H res://tests/camera_lines.gd -- --tapes $TAPES --secs 118 --show 14 --json $D/camlinest.json"
C[testlevel]="$H res://level/test_level.gd"
C[smoke]="$H res://level/smoke.gd"
C[roam]="$H res://level/smoke.gd -- --roam=120"
C[ends]="$H res://level/ends.gd"
C[walls]="$H res://level/walls.gd"
C[getout]="$H res://level/getout.gd"
C[gaps]="$H res://level/gaps.gd"
C[measure]="$H res://tests/measure_ours.gd -- --json $D/measure.json"
C[sources]=".venv/bin/python tools/build/sources.py && .venv/bin/python tools/build/test_sources.py"
C[levelkit]="blender -b --factory-startup -P tools/level/tests/run.py"
C[tools]=".venv/bin/python -m unittest discover -s tools/audio/tests"
ALL=(testlevel smoke flow motion touch suite feet stance air wall fall roll replay first camtest camlines camlinest camtight gaps ends walls getout roam fuzz cloth posture measure sources levelkit tools)
[ $# -eq 0 ] && set -- $ALL
typeset -a todo
for p in "$@"; do
  [ -z "${C[$p]}" ] && { echo "no such part: $p"; exit 1; }
  if [ -f $D/$p.txt ] && tail -1 $D/$p.txt | grep -q "^exit"; then echo "there already: $p"; continue; fi
  todo+=($p)
  print -r -- "cd $R; date > $D/$p.txt; { ${C[$p]} } >> $D/$p.txt 2>&1; echo \"exit \$? \$(date)\" >> $D/$p.txt" > $D/$p.cmd
done
[ ${#todo} -gt 0 ] && printf '%s\n' $todo | xargs -P ${JOBS:-3} -I{} zsh $D/{}.cmd
echo "== $NAME ($SNAP) $(date)"
for p in $ALL; do
  [ -f $D/$p.txt ] || continue
  printf '%-10s %s | %s\n' $p "$(tail -1 $D/$p.txt | cut -c1-60)" "$(grep -v '^exit\|^WARNING\|^ERROR\|^   at:\|^$' $D/$p.txt | tail -1 | cut -c1-170)"
  n=$(grep -c 'SCRIPT ERROR\|Parse Error' $D/$p.txt); [ $n -gt 0 ] && echo "           $n script errors"
done
