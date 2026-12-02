#!/bin/zsh
# The runs that are heard in research/listening_round2.md, as sound: tools/audio/render_set.sh GAME OUT [TAPES]
#   GAME   the project (game, or a frozen copy of it, tools/snap.sh)
#   OUT    gets NAME.flac (what is heard), NAME_skate, NAME_place, NAME_music (before the volume settings), NAME.json (events), NAME_played.json
#   TAPES  a folder of tapes of tools/audio/bot_tapes.gd (45 s each, p*.json 30 s); without it only the critic's five tapes of round 1
# What is there already is left alone. About a minute for a minute of sound. LIVE=1 in front of it: no window is needed (render_sound.py --live).
cd "$(dirname "$0")/../.." || exit 1
G=$1; O=$2; T=$3
[ -n "$G" ] && [ -n "$O" ] || { sed -n 2,6p "$0"; exit 1; }
mkdir -p "$O"
one() {  # TAPE NAME SECS
  [ -f "$O/$2_music.flac" ] && return
  .venv/bin/python -I tools/audio/render_sound.py "$1" "$O" --secs $3 --name "$2" --game "$G" ${LIVE:+--live} || return
  for k in "" _skate _place _music; do ffmpeg -y -loglevel error -i "$O/$2$k.wav" -c:a flac "$O/$2$k.flac" && rm "$O/$2$k.wav"; done
}
for q in run_12:48 run_26:35 run_24:61 run_03:106 run_21:114; do one rounds/01/critic/tapes/${q%%:*}.json ${q%%:*} ${q##*:}; done
if [ -n "$T" ]; then
  for f in "$T"/[0-9][0-9]_*.json(N); do n=$(basename "$f" .json); one "$f" "${n%_[0-9]}" 45; done
  for f in "$T"/p[0-9]*.json(N); do one "$f" $(basename "$f" .json) 30; done
fi
echo all done
