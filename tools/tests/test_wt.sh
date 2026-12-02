#!/bin/zsh
# tools/wt.sh in a made-up project.   zsh tools/tests/test_wt.sh
set -e
SRC=${0:A:h:h:h}; T=$(mktemp -d); T=${T:A}
mkdir -p $T/tools $T/game/src $T/game/art/light $T/game/level $T/work $T/assets_src/x $T/refs/clips/real $T/.venv
cp $SRC/tools/wt.sh $T/tools/; echo a > $T/game/src/a.gd; echo l > $T/game/art/light/l; echo c > $T/game/level/col.bin; echo r > $T/assets_src/README.md; echo big > $T/assets_src/x/big
printf 'work/\n.venv/\ngame/art/light\ngame/level/col.bin\nassets_src/*\n!assets_src/README.md\nrefs/clips/*\n' > $T/.gitignore
cd $T; git init -q -b main .; git add -A; git -c user.name=t -c user.email=t@t commit -qm a
bad=0; ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; bad=1; fi }
for a in "" "a/b" ".." "'a b'" "A"; do eval "zsh tools/wt.sh $a" > out 2>&1 && r=0 || r=$?; ok "wt.sh $a refused" "[[ $r -ne 0 ]]"; done
W=$(zsh tools/wt.sh one)
ok "where it is" "[[ $W == $T/work/wt/one ]]"
ok "the code" "[[ $(cat $W/game/src/a.gd) == a ]]"
ok "what git does not keep, as a copy" "[[ -f $W/game/art/light/l && ! -L $W/game/art/light && -f $W/game/level/col.bin ]]"
echo changed > $W/game/art/light/l
ok "main's own is not touched" "[[ $(cat game/art/light/l) == l ]]"
ok "links" "[[ -L $W/work && -L $W/.venv && -L $W/assets_src/x && -f $W/assets_src/README.md && -d $W/refs/clips/real ]]"
ok "its own branch" "[[ $(git -C $W branch --show-current) == wt/one ]]"
ok "git says nothing is changed there" "[[ -z \"$(git -C $W status --short)\" ]]"
ok "a second time: the same place, nothing copied" "[[ $(zsh tools/wt.sh one) == $W && $(cat $W/game/art/light/l) == changed ]]"
zsh tools/wt.sh one game > /dev/null
ok "asked for, the game's files again" "[[ $(cat $W/game/art/light/l) == l ]]"
ok "from inside a worktree the project's root is meant" "[[ $(cd $W && zsh tools/wt.sh two) == $T/work/wt/two ]]"
exit $bad
