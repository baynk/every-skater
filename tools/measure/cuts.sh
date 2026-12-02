#!/bin/zsh
# Hard picture changes (cuts, flashes) in the THPS clips: prints frame number, time and scene score above 0.30.
#   cuts.sh > work/measure_games/cuts.log
# A cut, a full-screen flash or a menu all show up; look at the frames before calling something a cut.
cd "$(dirname "$0")/../.."
for c in thps34-pc-a thps34-pc-b thps34-pc-c thps12-pc-a thps12-pc-b; do
  nice -n 8 ffmpeg -v error -hwaccel videotoolbox -threads 2 -i refs/clips/games/$c.mp4 -an -vf "scale=192:108,select='gt(scene,0.30)',metadata=print:file=-" -f null - 2>/dev/null |
    awk -v c=$c '/^frame:/ {split($3,a,":"); t=a[2]} /scene_score/ {split($0,b,"="); printf "%s %.3f s  score %.2f\n", c, t, b[2]}'
done
echo CUTSDONE
