#!/bin/zsh
# Everything heavy this run has started steps back behind whoever sits at the Mac (nice 15): godot, blender, cloth_cpu, our python of this folder.
# Once:  zsh tools/check/nice_ours.sh        from then on start heavy things with: nice -n 15 CMD
n=0
for p in $(ps -axo pid,nice,command | awk '$2 < 15 && ($0 ~ /[g]odot .*(work\/|skate-game)/ || $0 ~ /[B]lender .*(work\/|tools\/)/ || $0 ~ /[c]loth_cpu / || $0 ~ /skate-game\/\.venv\/bin\/[p]ython/) {print $1}'); do
  renice -n 15 -p $p > /dev/null 2>&1 && n=$((n + 1))
done
echo "$n stepped back"
