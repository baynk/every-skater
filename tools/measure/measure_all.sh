#!/bin/zsh
# From recordings to the table: our numbers (lot, place, falls, film) and tools/measure/compare_all.py's table of every target.
#   zsh tools/measure/measure_all.sh REC_DIR OUT_DIR [FILM.mp4]        REC_DIR: what record_all.sh made; FILM: a film of the run "film11a" (sound)
HERE=${0:A:h}
ROOT=${ROOT:-.}
PY=${PY:-$ROOT/.venv/bin/python}
W=$1; O=$2; FILM=${3:-$ROOT/rounds/03/film/run.mp4}
mkdir -p $O
$PY $HERE/ours_all.py lot $O/lot.json $W/lot_a $W/lot_b $W/lot_c $W/lot_d > $O/lot.txt || exit 1
H=$($PY -c "import json;print(json.load(open('$O/lot.json'))['meta']['rolling hip height'])")
$PY $HERE/ours_all.py place $O/place.json roll=$H ${$(print $W/run_*.json):r} > $O/place.txt || exit 1
$PY $HERE/ours_all.py falls $O/falls.json roll=$H ${$(print $W/critic_run_*.json):r} > $O/falls.txt || exit 1
$PY $HERE/ours_all.py film $O/film.json $FILM $W/film11a > $O/film.txt || exit 1
$PY $HERE/compare_all.py --out $O --place $O/place.json --falls $O/falls.json --lot $O/lot.json --film $O/film.json
