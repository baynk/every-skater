#!/bin/zsh
# first_window.sh OUT_DIR [GAME]: in a quiet window, about five minutes: what a first start takes (an engine the system has never seen, an empty home), twice to the title and the place,
# once with half a minute of a run, a second start in the same home, and the seconds before the first script. Through the gate and with the card's turns like everything:
#   python3 tools/heavy.py run --slots 3 --what "world: a first start, quiet" -- timeout 880 zsh tools/art/first_window.sh work/world2/firsts/q1
cd ${0:A:h:h:h}
O=${1:?where to}; G=${2:-game}
mkdir -p $O
{ date; uptime; pmset -g batt | head -1; } > $O/summary.txt
for n in q1 q2; do
  timeout 150 python3 tools/art/cold.py $n --game $G --fresh --there --after 1200 --wait 60 --timeout 120 > $O/$n.txt 2>&1
  cp work/world2/firsts/$n.json $O/ 2>/dev/null
  { echo; echo "$n: a first start, title first (loading.py)"; grep -E "boot|title|place is there|over 100" $O/$n.txt; } >> $O/summary.txt
done
timeout 170 python3 tools/art/cold.py q3 --game $G --fresh --secs 30 --late 25 --wait 60 --timeout 140 > $O/q3.txt 2>&1
cp work/world2/firsts/q3.json $O/ 2>/dev/null
{ echo; echo "q3: a first start and half a minute of its run (firsts.py)"; grep -E "made before|over 25|late" $O/q3.txt | head -20; } >> $O/summary.txt
.venv/bin/python - $O/q3.json >> $O/summary.txt 2>&1 <<'P'
import json, sys
d = json.load(open(sys.argv[1])); c = {k: i for i, k in enumerate(d["columns"])}; R = d["rows"]
s = [i for i, r in enumerate(R) if r[c["mode"]] == "run"][0]
print("the run begins %.1f s after the engine's clock" % (R[s][0] / 1e6))
for t in range(0, 30, 2):
    ms = sorted(r[c["ms"]] for r in R[s:] if t <= (r[0] - R[s][0]) / 1e6 < t + 2)
    if ms:
        print("run %2d-%2d s: %d pictures median %.1f p95 %.1f worst %.1f ms" % (t, t + 2, len(ms), ms[len(ms) // 2], ms[int(len(ms) * 0.95)], ms[-1]))
P
# the second start
H=$PWD/work/world2/firsts/home_q; rm -rf $H; mkdir -p $H
for k in a b; do
  env GODOT_MTL_SHADER_LOAD_STRATEGY=lazy HOME=$H python3 tools/gpu.py run --wait 60 --what "world: a second start" -- timeout 60 godot --embedded -d --ignore-error-breaks --audio-driver Dummy --fixed-fps 60 --disable-vsync --path $G --resolution 1920x1080 -s $PWD/tools/art/gd/firsts.gd -- --there --nosave=1 --firsts=$PWD/$O/w$k.json < /dev/null > $O/w$k.log 2>&1
  { echo; echo "w$k: $([ $k = a ] && echo 'a first start on a Mac that knows the shaders' || echo 'the second start in the same home')"; python3 tools/art/loading.py $O/w$k.json | grep -E "boot|title|place is there|over 100"; } >> $O/summary.txt
done
rm -rf $H
timeout 140 python3 tools/gpu.py run --wait 60 --what "world: the engine's start" -- python3 tools/art/boot_time.py $O/boot_time.txt > /dev/null 2>&1
{ echo; echo "before the first script"; cat $O/boot_time.txt; echo; uptime; } >> $O/summary.txt
cat $O/summary.txt
