#!/bin/zsh
# battery.sh [PERCENT]: waits until the Mac is on its charger again, or the battery is at PERCENT (12): then it closes the gate (work/heavy/closed: nothing heavy is started any more) so that the Mac falls asleep with little in work; says which.
cd ${0:A:h:h:h}
P=${1:-12}
while true; do
  b=$(pmset -g batt)
  echo $b | grep -q "AC Power" && { echo "on the charger again ($(echo $b | grep -o '[0-9]*%'))"; grep -qs battery work/heavy/closed && rm -f work/heavy/closed; exit 0; }
  n=$(echo $b | grep -o '[0-9]*%' | tr -d %)
  [ ${n:-100} -le $P ] && { echo "battery at $n %: gate closed ($(date +%H:%M))" | tee work/heavy/closed; sleep 120; continue; }
  sleep 60
done
