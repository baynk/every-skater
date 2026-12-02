#!/bin/zsh
# One turn of the gate for the critic's game: begins with the game (or wakes it), ends when nothing has been asked of it for a minute (it is put to sleep, the turn goes back) or when it is gone.
ROOT=${0:A:h}/../..
ROOT=${ROOT:A}
cd $ROOT
D=$CRITIC_DIR
# (a program that is Godot or the app itself, with this port: never a shell that has these words in its command line. The app's path may have blanks in it, but nothing that begins with a hyphen: that is an option of a shell. In the dry launch of Nov 29 it took one for the game)
pid() { pgrep -f -- "^([^ ]*(godot|Godot)[^ ]*|([^ ]| [^-])*/MacOS/(Tailrace|Every Skater)) .*--drive=$PLAY_PORT( |$)" | head -1 }
if [[ -z $(pid) ]]; then
  .venv/bin/python tools/play.py launch --app $CRITIC_APP --embedded --size 1280x720 --port $PLAY_PORT --nosave --state --drive_idle=7200 --tapes=${CRITIC_HOME:-$ROOT/rounds/03/critic}/tapes --log=$D/log.json > $D/launch.txt 2>&1
  echo "launched $? $(pid)" >> $D/launch.txt
  if [[ -z $(pid) ]]; then
    echo "$(date +%H:%M:%S) the game did not come: $(tail -2 $D/launch.txt | tr '\n' ' ')" >> $D/turns.txt
    exit 1
  fi
else
  kill -CONT $(pid)
fi
touch $D/last
echo 1 > $D/held
t0=$(date +%s)
echo "$(date +%H:%M:%S) turn taken" >> $D/turns.txt
why=
while :; do
  sleep 2
  g=$(pid)
  [[ -z $g ]] && { why=gone; break }
  [[ $(cat $D/busy 2> /dev/null) == 1 ]] && continue
  if (( $(date +%s) - $(stat -f %m $D/last) > ${CRITIC_HOLD:-60} )); then
    echo 0 > $D/held
    sleep 0.3
    [[ $(cat $D/busy 2> /dev/null) == 1 ]] && { echo 1 > $D/held; continue }
    # (only a game this wrapper has begun is put to sleep)
    kill -STOP $g
    why=thinks
    break
  fi
done
echo 0 > $D/held
echo "$(date +%H:%M:%S) turn given back ($why) after $(( $(date +%s) - t0 )) s" >> $D/turns.txt
