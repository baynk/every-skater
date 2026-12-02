#!/bin/zsh
# a light copy of the worktree's game under work/falls2/g/NAME to measure while the files are being edited: src, tests and anim are copied,
# everything else is a link to the worktree's game: snap.sh NAME
cd ${0:h}/../..
R=$PWD; D=work/falls2/g/$1
mkdir -p $D
for e in game/*(DN); do
  n=${e:t}
  case $n in
    src|tests|anim) mkdir -p $D/$n; cp -Rc $e/ $D/$n/ ;;
    project.godot) cp $e $D/ ;;
    *) [[ -e $D/$n ]] || ln -s $R/game/$n $D/$n ;;
  esac
done
echo $D
