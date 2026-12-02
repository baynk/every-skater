#!/bin/zsh
# window.sh OUT_DIR [GAME]: everything the card's budget wants to know, in one go, when nobody else works on this Mac (about ten minutes; it looks at the load first and writes it down).
#   three places, 3024x1964 as a notebook's whole screen is drawn: four seconds of riding (median, 95 and 99 in 100, most), then what each part of the picture costs; the same ride at 1920x1080.
# Start it alone: python3 tools/heavy.py run --slots 3 --what "world: the window" -- timeout 880 zsh tools/art/window.sh work/world2/gpu/w1
cd ${0:A:h:h:h}
OUT=${1:?where to} GAME=${2:-game}
mkdir -p $OUT
PY=.venv/bin/python
{ date; uptime; sysctl -n machdep.cpu.brand_string; pmset -g batt | head -2; } > $OUT/state.txt
PARTS=props,spruces,trees,shrubs,lamps,shades,leaves,far,people,pigeons,hero,paint,dress,ivy,wear,casters,noshadow,two_splits,far100,noblend,hard,vlow,medium,high,shafts,motes,river,wet,rectifier,glow,fog,grade,sharp,reflect,hud,flat
GPU_WAIT=60 timeout 600 $PY tools/art/gpuparts.py run $OUT/big.json $GAME 3024x1964 --list tools/art/window_places.json --parts $PARTS --rounds 3 --draws 10 > $OUT/big.log 2>&1
$PY tools/art/gpuparts.py show $OUT/big.json > $OUT/big.txt 2>&1
GPU_WAIT=60 timeout 120 $PY tools/art/gpuparts.py run $OUT/hd.json $GAME 1920x1080 --list tools/art/window_places.json --parts medium,high,noshadow --rounds 2 --draws 10 > $OUT/hd.log 2>&1
$PY tools/art/gpuparts.py show $OUT/hd.json > $OUT/hd.txt 2>&1
{ date; uptime; } >> $OUT/state.txt
cat $OUT/state.txt $OUT/big.txt $OUT/hd.txt
