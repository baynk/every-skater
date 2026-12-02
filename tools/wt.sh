#!/bin/zsh
# A helper's own place: a git worktree on its own branch, with the game's files that git does not keep (APFS clones: no room on the disk).
#   tools/wt.sh NAME          work/wt/NAME on branch wt/NAME, made from main's HEAD (or what is there already)
#   tools/wt.sh NAME game     clones the game's files that git does not keep once more (after main has new ones: light, hero, sounds, level)
# `work`, `.venv`, `assets_src/*`, `refs/clips/*` and `handoff-claude` are links to the project's own. Never writes into main's files.
set -e
cd ${0:h}/..
ROOT=$(git worktree list --porcelain | head -1 | sed 's/^worktree //')
[[ $1 == [a-z0-9_]* && $1 != *[^a-z0-9_]* ]] || { sed -n 2,6p $0 >&2; exit 1 }
W=$ROOT/work/wt/$1
if [[ ! -e $W ]]; then
  mkdir -p $ROOT/work/wt
  if git -C $ROOT show-ref -q --verify refs/heads/wt/$1; then git -C $ROOT worktree add -q $W wt/$1; else git -C $ROOT worktree add -q -b wt/$1 $W main; fi
  # (.gitignore's `work/` means a folder, not a link)
  X=$(git -C $ROOT rev-parse --path-format=absolute --git-common-dir)/info/exclude
  for e in /work /.venv /handoff-claude; do grep -qxF $e $X 2> /dev/null || { mkdir -p ${X:h}; echo $e >> $X }; done
  ln -s $ROOT/work $W/work
  for e in .venv handoff-claude; do [[ -e $ROOT/$e ]] && ln -s $ROOT/$e $W/$e; done
  for d in assets_src refs/clips; do
    mkdir -p $W/$d
    for e in $ROOT/$d/*(N); do [[ -e $W/$d/${e:t} ]] || ln -s $e $W/$d/${e:t}; done
  done
elif [[ $2 != game ]]; then echo $W; exit 0
fi
for e in .godot char art/light art/props art/sky art/tex art/world audio/sfx audio/amb audio/room audio/music level/vis level/col.bin; do
  [[ -e $ROOT/game/$e ]] || continue
  if [[ -d $ROOT/game/$e ]]; then
    mkdir -p $W/game/$e
    cp -Rc $ROOT/game/$e/. $W/game/$e/
  else
    mkdir -p $W/game/${e:h}
    cp -c $ROOT/game/$e $W/game/$e
  fi
done
echo $W
