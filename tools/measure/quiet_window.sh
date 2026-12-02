#!/bin/zsh
# quiet_window.sh OUT_DIR APP TAPE [HH:MM not before]: closes the gate (work/heavy/closed), waits until nothing heavy of this run works, nobody has touched the Mac for 15 minutes and the one-minute load
# is under 4, and then measures: the app's own frame times over a whole run in full screen (tools/measure/fps.py), what the parts of the picture cost (tools/art/window.sh), the run again. Opens the gate at the end
# whatever happens. One program at a time. Gives up at 05:00 (or when it cannot get quiet in 40 minutes) and says why.
cd ${0:A:h:h:h}
R=$PWD; OUT=${1:?where to}; APP=${2:?app}; TAPE=${3:?tape}; AT=${4:-}
mkdir -p $OUT; LOG=$OUT/quiet.log
say_() { echo "$(date '+%m-%d %H:%M:%S') $*" | tee -a $LOG; }
idle() { ioreg -c IOHIDSystem -d 4 | awk '/HIDIdleTime/ {print int($NF/1000000000); exit}'; }
if [ -n "$AT" ]; then while [[ $(date +%H:%M) < $AT || $(date +%H) -ge 12 ]]; do sleep 30; done; fi
while [ $(idle) -lt 900 ]; do [[ $(date +%H:%M) > 05:00 && $(date +%H) -lt 12 ]] && { say_ "somebody works at the Mac: not measured"; exit 3; }; sleep 60; done
# (a TRAPEXIT here ran in every $( ) as well and opened the gate at once: Nov 27 23:34)
open_() { grep -q "quiet window" $R/work/heavy/closed 2>/dev/null && rm -f $R/work/heavy/closed; say_ "the gate is open again"; }
echo "quiet window: the frame rate is measured (main, since $(date +%H:%M), about 25 minutes)" > work/heavy/closed
say_ "gate closed; waiting for what runs"
for i in {1..120}; do python3 tools/heavy.py who | grep -q '^slot' || break; sleep 20; done
python3 tools/heavy.py who | grep '^slot' && { say_ "something heavy still runs after 40 minutes: not measured"; open_; exit 3; }
[ $(idle) -lt 600 ] && { say_ "somebody came to the Mac: not measured"; open_; exit 4; }
caffeinate -d -i -u -t 3600 &
say_ "nothing heavy runs; load $(uptime | sed 's/.*averages: //'); idle $(idle) s"
for i in {1..60}; do [ $(sysctl -n vm.loadavg | awk '{print ($2<3.5)}') = 1 ] && break; sleep 10; done
say_ "load $(uptime | sed 's/.*averages: //')"
timeout 420 .venv/bin/python -I tools/measure/fps.py $TAPE $OUT/run_1.json --app "$APP" --wait 5 > $OUT/run_1.txt 2>&1; say_ "run 1: exit $?"
HEAVY_HELD=1 timeout 880 zsh tools/art/window.sh $OUT/parts > $OUT/parts.txt 2>&1; say_ "parts: exit $?"
timeout 420 .venv/bin/python -I tools/measure/fps.py $TAPE $OUT/run_2.json --app "$APP" --wait 5 > $OUT/run_2.txt 2>&1; say_ "run 2: exit $?"
say_ "done; load $(uptime | sed 's/.*averages: //')"
open_
