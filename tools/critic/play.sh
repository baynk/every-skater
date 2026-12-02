#!/bin/zsh
# The wrapper a critic plays with (rounds/NN/critic/play, rounds/NN/player/play): only launch, do, step, shot, strip, save, quit. CRITIC_HOME is the folder of that round and that agent (pictures go to its shots/, the runs the game keeps to its
# tapes/; without it the critic's of round 3), CRITIC_APP the app (without it round 3's, rounds/03/build/Tailrace.app), drawn without a
# window (its pack, by this Mac's Godot: tools/play.py). One heavy slot and the card's turn are held while somebody plays, and given back after a minute without a command (the game is put to sleep,
# the next command waits for a turn and wakes it: tools/critic/hold.sh; CRITIC_FIRST=1: before everybody else who waits, for main only). What it does is kept in CRITIC_DIR (work/critic03): log.json (the game's own log), lines.jsonl, commands.txt, turns.txt.
# What it did, counted from the game's log: python3 tools/ui/person_count.py work/critic03
ROOT=${0:A:h}/../..
ROOT=${ROOT:A}
cd $ROOT
export CRITIC_APP=${CRITIC_APP:-$ROOT/rounds/03/build/Tailrace.app}
export CRITIC_DIR=${CRITIC_DIR:-$ROOT/work/critic03}
export CRITIC_HOME=${CRITIC_HOME:-$ROOT/rounds/03/critic}
export PLAY_PORT=${CRITIC_PORT:-7871}
D=$CRITIC_DIR
mkdir -p $D $CRITIC_HOME/shots $CRITIC_HOME/tapes
case $1 in
  launch|do|step|shot|strip|save|quit) ;;
  *) echo "only: launch, do, step, shot, strip, save, quit (HOW_TO.md)"; exit 2 ;;
esac
[[ -e $D/quit && $1 != launch ]] && { echo "the game has been left: play launch begins it anew"; exit 2 }
[[ $1 == launch ]] && rm -f $D/quit
[[ -e $CRITIC_APP ]] || { echo "the game is not there: $CRITIC_APP"; exit 2 }
echo 1 > $D/busy
n=0
while [[ $(cat $D/held 2> /dev/null) != 1 ]]; do
  if [[ $(cat $D/asked 2> /dev/null) != 1 ]]; then
    echo 1 > $D/asked
    ( nohup python3 tools/heavy.py run ${CRITIC_FIRST:+--first} --what "${CRITIC_HOME:t} of round ${CRITIC_HOME:h:t} plays (a turn ends after a minute without a command)" -- zsh $ROOT/tools/critic/hold.sh > $D/hold.log 2>&1; echo 0 > $D/asked ) &!
  fi
  sleep 1
  n=$((n+1))
  (( n > 95 )) && { echo "the game waits for its turn on this Mac: run the same command again"; echo 0 > $D/busy; exit 3 }
done
touch $D/last
if [[ $1 == launch ]]; then
  echo "the game is there"
  c=0
else
  out=$(.venv/bin/python tools/play.py "$@")
  c=$?
  print -r -- $out
  f=$(print -r -- $out | grep -o '"frame": *[0-9]*' | tail -1 | grep -o '[0-9]*$')
fi
if [[ $1 == quit ]]; then
  touch $D/quit
elif [[ $1 == do || $1 == step || $1 == strip || $1 == shot ]]; then
  .venv/bin/python tools/play.py call _write_log > /dev/null 2>&1
  python3 tools/critic/lines.py $D $f 2> /dev/null
fi
echo "$(date +%H:%M:%S) $*" >> $D/commands.txt
touch $D/last
echo 0 > $D/busy
exit $c
