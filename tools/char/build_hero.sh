#!/bin/zsh
# Build a skater from the downloaded sources, start to finish.
#
#   tools/char/build_hero.sh PRESET OUT.glb [FIRST_STAGE]
#
# Presets are in tools/char/hero/presets.py. Work files and one log per stage go to work/hero/PRESET.
# Sources (see research/sources_characters.md) must be there first: tools/char/fetch_hero_sources.sh
# Run one at a time: later stages read files lazily that earlier stages write.
set -e
cd "${0:A:h}/../.."
P="$1"; OUT="$2"; FROM="${3:-1}"
[[ -n "$P" && -n "$OUT" ]] || { echo "usage: $0 PRESET OUT.glb [FIRST_STAGE]"; exit 2; }
W="work/hero/$P"; mkdir -p "$W/logs" "$W/tex"
PY=(.venv/bin/python -I); BL=(blender -b --factory-startup --python-exit-code 1 -P); H=tools/char/hero
export BLENDER_USER_RESOURCES="$PWD/work/blender_user"
AVATAR=$($PY -c "import sys; sys.path.insert(0,'$H'); import presets; print(presets.PRESETS['$P']['head']['avatar'])")
LIGHT=$($PY -c "import sys; sys.path.insert(0,'$H'); import presets; h=presets.PRESETS['$P']['hat']; print(h['light'])")
SCAN=$($PY -c "import sys; sys.path.insert(0,'$H'); import presets; h=presets.PRESETS['$P']['hat']; print(h['scan'])")
n=0
stage() {            # stage NAME command...
  n=$((n+1)); local name="$1"; shift
  if (( n < FROM )); then echo "skip $n $name"; return; fi
  local t0=$SECONDS
  "$@" > "$W/logs/$(printf %02d $n)_$name.log" 2>&1 || { echo "FAILED stage $n $name, see $W/logs"; tail -5 "$W/logs/$(printf %02d $n)_$name.log"; exit 1; }
  echo "done $n $name $((SECONDS-t0)) s"
}
# MPFB needs its extension, so this one runs without --factory-startup
stage body        blender -b --python-exit-code 1 -P $H/body.py -- $P
stage shoes_fit   $PY $H/fit_shoes.py $P
stage rb_head     $BL $H/rbhead.py -- $AVATAR $W/rbhead.npz
stage rb_face     $BL $H/rbface.py -- $AVATAR $W/rbhead.npz $W/rbface.npz
stage head        $PY $H/head.py $P
stage drape_jeans $PY $H/drape.py $P trousers
stage drape_tee   $PY $H/drape.py $P tshirt
if [[ -s "$LIGHT" ]]; then n=$((n+1)); echo "have $n beanie_light $LIGHT"; else stage beanie_light $BL $H/scan_decimate.py -- $SCAN $LIGHT 30000 .001; fi
stage shoes       $BL $H/shoes.py -- $P 2600
stage hat_fit     $PY $H/hatfit.py $P
stage hat_bake    $BL $H/hat_bake.py -- $P 2600 1024
stage compose     $PY $H/compose.py $P
stage paint       $PY $H/paint.py $P
stage skinpaint   $PY $H/skinpaint.py $P
stage glb         $PY $H/glb.py $P "$OUT"
stage test_glb    $PY tools/char/tests/test_hero_glb.py "$OUT"
stage test_layers $PY tools/char/tests/test_layers.py $P
stage test_normals $PY tools/char/tests/test_normals.py $P
echo "built $OUT"; tail -1 "$W"/logs/*_glb.log | tail -1
