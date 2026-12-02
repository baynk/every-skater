#!/bin/zsh
# quiet_half_hour.sh ROUND APP ZIP FPS_TAPE KEYS [RUN1.json RUN2.json]: everything of the evidence that opens a window, one after the other, in the half hour that Ryan agreed to (Nov 30, about 21:00): the gate is closed, what
# runs ends, nobody has touched the Mac for 15 minutes (IDLE, seconds), the load is under 4: the frame times of a whole run in full screen (twice), ten starts with exits, the zip unpacked and three whole runs with key
# events in its window with its sound, two of the ten runs in a window. The gate is opened at the end whatever happens. DRY=1 says what it would do. What somebody who comes back to the Mac stops: nothing new is begun
# once the keyboard has been touched (said in the log). EXTRA: options of the game for the two of the ten (since final12: --turn=quick, the rates they were searched with).
cd ${0:A:h:h:h}
R=$PWD; OUT=rounds/${1:?round}; APP=${2:?app}; ZIP=${3:?zip}; TAPE=${4:?tape}; KEYS=${5:?keys}; R1=$6; R2=$7; NEED=${IDLE:-900}
[ -n "$DRY" ] && OUT=work/quiet_dry
mkdir -p $OUT/fps; LOG=$OUT/fps/quiet.log
say_() { echo "$(date '+%m-%d %H:%M:%S') $*" | tee -a $LOG; }
idle() { ioreg -c IOHIDSystem -d 4 | awk '/HIDIdleTime/ {print int($NF/1000000000); exit}'; }
do_() { if [ -n "$DRY" ]; then echo "would: $*"; return 0; fi; "$@"; }
free_() { [ -n "$DRY" ] && return 0; [ $(idle) -ge 60 ] || { say_ "somebody is at the Mac: not begun: $1"; return 1; }; }
for f in "$APP" "$ZIP" $TAPE $KEYS $R1 $R2; do [ -e "$f" ] || { echo "there is no $f"; exit 2; }; done
open_() { grep -q "quiet half hour" $R/work/heavy/closed 2>/dev/null && rm -f $R/work/heavy/closed; say_ "the gate is open again"; }
if [ -z "$DRY" ]; then
  for i in {1..180}; do [ $(idle) -ge $NEED ] && break; sleep 60; done
  [ $(idle) -ge $NEED ] || { say_ "somebody has been at the Mac for three hours: nothing measured"; exit 3; }
  echo "quiet half hour: the frame rate and what opens a window (main, since $(date +%H:%M), about 30 minutes)" > work/heavy/closed
  say_ "gate closed; waiting for what runs"
  for i in {1..120}; do python3 tools/heavy.py who | grep -q '^slot' || break; sleep 20; done
  python3 tools/heavy.py who | grep '^slot' && { say_ "something heavy still runs after 40 minutes: nothing measured"; open_; exit 3; }
  [ $(idle) -lt 600 ] && { say_ "somebody came to the Mac: nothing measured"; open_; exit 4; }
  caffeinate -d -i -u -t 3600 &
  for i in {1..60}; do [ $(sysctl -n vm.loadavg | awk '{print ($2<3.5)}') = 1 ] && break; sleep 10; done
  say_ "nothing heavy runs; load $(uptime | sed 's/.*averages: //')"
fi
for n in 1 2; do
  free_ "frame times $n" && { do_ timeout 420 .venv/bin/python -I tools/measure/fps.py $TAPE $OUT/fps/run_$n.json --app "$APP" --wait 5 > $OUT/fps/run_$n.txt 2>&1; say_ "frame times $n: exit $?"; }
done
free_ "ten starts" && { do_ .venv/bin/python -I tools/build/start_quit.py "$APP" 10 $OUT/start_quit/start_quit.json > $OUT/start_quit.txt 2>&1; say_ "ten starts: exit $?"; }
free_ "three whole runs" && { do_ .venv/bin/python -I tools/build/whole_run.py "$ZIP" $KEYS $OUT/whole_run --times 3 > $OUT/whole_run.txt 2>&1; say_ "three whole runs: exit $?"; }
if [ -n "$R1" ]; then
  free_ "two of the ten runs in a window" && { HEAVY_HELD=1 do_ python3 tools/director/ten_runs.py $OUT/ten_runs/window $R1 $R2 --app "$APP" --fps 60 --menus keys --aids on --window ${EXTRA:+--extra=$EXTRA} --check-game work/snap/final${1#0} > $OUT/ten_runs_window.txt 2>&1; say_ "two of the ten in a window: exit $?"; }
fi
free_ "a first start (shaders not there yet)" && { do_ timeout 880 zsh tools/art/first_window.sh work/world2/firsts/r${1#0} work/snap/final${1#0} > $OUT/first_window.txt 2>&1; say_ "a first start: exit $?"; mkdir -p $OUT/first; cp work/world2/firsts/r${1#0}/summary.txt $OUT/first/summary.txt 2> /dev/null; }
[ -n "$DRY" ] || { say_ "done; load $(uptime | sed 's/.*averages: //')"; open_; }
