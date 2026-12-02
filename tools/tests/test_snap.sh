#!/bin/zsh
# tools/snap.sh, in a made-up project: what has no name, or a wrong one, touches nothing.   zsh tools/tests/test_snap.sh
set -e
ROOT=${0:A:h:h:h}
T=$(mktemp -d)
mkdir -p $T/tools $T/game/src $T/game/tests $T/game/anim $T/game/art $T/work/snap/mine/src
cp $ROOT/tools/snap.sh $T/tools/
echo a > $T/game/src/a.gd; echo t > $T/game/tests/t.gd; echo p > $T/game/project.godot; echo k > $T/game/anim/k; echo w > $T/game/art/w; echo x > $T/work/snap/mine/src/x.gd
bad=0
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; bad=1; fi }
for a in "" "''" "/" ".." "../game" "a/b" "'a b'" "src" "drop" "light" "'' drop" "src drop" "'' light mine"; do
  eval "zsh $T/tools/snap.sh $a" > $T/out 2>&1 && r=0 || r=$?
  ok "snap.sh $a: refused, nothing touched" "[[ $r -ne 0 && -f $T/work/snap/mine/src/x.gd && -f $T/game/src/a.gd && ! -e $T/work/snap/project.godot ]]"
done
zsh $T/tools/snap.sh full > /dev/null; ok "a whole copy" "[[ -f $T/work/snap/full/art/w && -f $T/work/snap/full/src/a.gd ]]"
zsh $T/tools/snap.sh li light full > /dev/null; ok "a light copy" "[[ -f $T/work/snap/li/src/a.gd && -L $T/work/snap/li/art ]]"
# (Nov 26 22:24: somebody synced into a light copy's level, which is a link: the base lost its collision file and every copy on it)
echo w2 > $T/work/snap/full/art/w2 2> /dev/null && r=0 || r=$?
ok "nothing can be added to what light copies hang on" "[[ $r -ne 0 ]]"
rm -f $T/work/snap/li/art/w 2> /dev/null && r=0 || r=$?
ok "nothing can be deleted through a light copy's link" "[[ $r -ne 0 && -f $T/work/snap/full/art/w ]]"
{ echo other > $T/work/snap/li/art/w } 2> /dev/null && r=0 || r=$?
ok "nothing can be written over through a light copy's link" "[[ $r -ne 0 && $(cat $T/work/snap/full/art/w) == w ]]"
echo mine > $T/work/snap/li/src/a.gd; ok "its own files can be written" "[[ $(cat $T/work/snap/li/src/a.gd) == mine ]]"
echo q > $T/game/art/q; zsh $T/tools/snap.sh full sync art/q > /dev/null 2>&1; ok "sync brings a file into a base all the same" "[[ -f $T/work/snap/full/art/q ]]"
zsh $T/tools/snap.sh li drop; ok "dropped, and what it hung on is there" "[[ ! -e $T/work/snap/li && -f $T/work/snap/full/art/w && -f $T/work/snap/mine/src/x.gd ]]"
zsh $T/tools/snap.sh full drop; ok "a base can be dropped when nobody hangs on it" "[[ ! -e $T/work/snap/full ]]"
zsh $T/tools/snap.sh full > /dev/null; zsh $T/tools/snap.sh full > /dev/null; zsh $T/tools/snap.sh li light full > /dev/null; zsh $T/tools/snap.sh full > /dev/null
ok "and made again" "[[ -f $T/work/snap/full/art/w ]]"
exit $bad
