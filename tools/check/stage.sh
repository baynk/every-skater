#!/bin/zsh
# stage.sh NAME RUN [PART...]: merges branch wt/NAME (several with commas: body,tricks; NAME@HASH: that commit of it) into the staging worktree work/wt/stage (which first becomes main's HEAD),
# and runs the suite and the named parts of allcheck (default: motion flow camtest testlevel smoke) on it. What went in, what was said: work/stage/RUN.txt.
# Nothing of it touches main: when it is good, `git merge --ff-only wt/stage` does. Through the gate: 3 slots (SLOTS=5 for five of the eight).
cd "$(dirname "$0")/../.."
R=$PWD; W=$R/work/wt/stage; NAME=$1; RUN=$2; shift 2
[ $# -eq 0 ] && set -- motion flow camtest testlevel smoke
[ -e work/stage/$RUN.txt ] && { echo "there already: $RUN"; exit 1; }
mkdir -p work/stage
{
  date
  git -C $W merge --abort 2> /dev/null
  git -C $W reset -q --hard main || exit 1
  git -C $W clean -fdq game                   # (Godot's .uid files of the run before: a branch that brings its own could not be merged over them)
  for n in ${(s:,:)NAME}; do
    ref=wt/$n; [[ $n == *@* ]] && ref=${n#*@}
    git -C $W merge --no-edit -q $ref || {
      # what a program writes is written again below
      for f in SOURCES.md game/LICENSES.txt game/CREDITS.txt; do git -C $W diff --name-only --diff-filter=U | grep -qx $f && git -C $W checkout -q --theirs -- $f && git -C $W add $f; done
      # Godot's own ids of scripts: any one will do (main's is kept)
      for f in $(git -C $W diff --name-only --diff-filter=U | grep '\.uid$'); do git -C $W checkout -q --ours -- $f && git -C $W add $f; done
      [ -z "$(git -C $W diff --name-only --diff-filter=U)" ] && git -C $W commit -q --no-edit || { echo "CONFLICT with $n:"; git -C $W diff --name-only --diff-filter=U; exit 1; }
    }
    echo "merged $n $(git -C $W log -1 --format=%h $ref)"
  done
  # work/stage/RUN.pre.sh: copies of files that git does not keep
  [ -f work/stage/$RUN.pre.sh ] && { zsh work/stage/$RUN.pre.sh || exit 1; }
  timeout 600 godot --headless --path $W/game --import > work/stage/${RUN}_import.txt 2>&1
  (cd $W && .venv/bin/python tools/build/sources.py > $R/work/stage/${RUN}_sources.txt 2>&1)
  git -C $W diff --quiet -- SOURCES.md game/LICENSES.txt game/CREDITS.txt || git -C $W commit -q -m "SOURCES.md, CREDITS and LICENSES as sources.py writes them

Co-Authored-By: Claude Code <noreply@anthropic.com>" -- SOURCES.md game/LICENSES.txt game/CREDITS.txt
  python3 tools/heavy.py run --first --slots ${SLOTS:-3} --least 1 --what "stage $RUN" -- zsh -c "JOBS=\$HEAVY_SLOTS zsh $W/tools/check/suite.sh wt_stage st_$RUN; JOBS=\$HEAVY_SLOTS zsh $W/tools/check/allcheck.sh wt_stage st_$RUN $*" > work/stage/${RUN}_all.txt 2>&1
  python3 $W/tools/check/suite_total.py work/suite "st_${RUN}_"
  sed -n '/^== /,$p' work/stage/${RUN}_all.txt
  date
} > work/stage/$RUN.txt 2>&1
cat work/stage/$RUN.txt
