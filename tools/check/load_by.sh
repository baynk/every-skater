#!/bin/zsh
# Whose load is it: CPU in percent and the number of processes by owner (this run's, other sessions' tests, the rest), and the load.
ps -axo pcpu,nice,command | awk 'NR>1 {c=$1; k="the rest";
  if ($0 ~ /skate-game|work\/snap|work\/bodyb|work\/bodya|work\/prove|work\/n14|hero_r1|work\/ui\/g/) k="this run";
  else if ($0 ~ /pytest|python3\.12|mypy|node .*test|node .*tests|chrome-headless|claude-501/) k="other sessions (tests)";
  else if ($0 ~ /mdworker|mds|spotlight/) k="spotlight";
  s[k]+=c; n[k]++; if (c > 3) b[k]++} END {for (k in s) printf "%7.0f %%  %4d processes (%d over 3 %%)  %s\n", s[k], n[k], b[k], k}'
uptime | sed 's/.*load/load/'
