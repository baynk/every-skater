#!/bin/zsh
# What a light for him costs the card (tools/art/gd/light_time.gd), at full size: light_time.sh OUT_DIR NAME=TAPE.json:SECONDS[:WHAT] ...      (inside: tools/heavy.py run -- ...; the card's turn is taken here)
# zsh tools/art/light_time.sh work/world2/lt m01=work/pairs2/tapes/m01_vert.json:5.9,8.7:bounce m07=work/pairs2/tapes/m07_light.json:9.4,10.3:event
cd ${0:A:h}/../..
O=${1:A}; mkdir -p $O; shift
for q in $@; do
  n=${q%%=*}; r=${q#*=}; t=${r%%:*}; r=${r#*:}; at=${r%%:*}; of=${r#*:}; [[ $of == $at ]] && of=bounce
  uptime > $O/$n.load
  .venv/bin/python tools/gpu.py run --wait 60 --what "world: what a light costs" -- timeout 80 env GODOT_MTL_SHADER_LOAD_STRATEGY=lazy HOME=$PWD/work/world2/firsts/home_tapes godot --embedded -d --ignore-error-breaks --audio-driver Dummy --fixed-fps 60 --disable-vsync --resolution ${SIZE:-3024x1964} --path ${GAME:-game} -s $PWD/tools/art/gd/light_time.gd -- --nosave=1 --tape=${t:A} --tape_tail=1.0 --at=$at --of=$of --times=$O/$n.json < /dev/null > $O/$n.log 2>&1
  echo $? >> $O/$n.load
  uptime >> $O/$n.load
done
