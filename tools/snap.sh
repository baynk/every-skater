#!/bin/zsh
# A frozen copy of the game folder to film and test from while others work on the files: work/snap/NAME
#   tools/snap.sh NAME            make it (takes no room on the disk: APFS clones; but `du` counts 1 GB)
#   tools/snap.sh NAME light BASE make it from game's src, tests and anim; everything else is a link to the copy BASE (4 MB; keep BASE while it lives)
#                                 (BASE's level, art, audio ... are write-protected by it)
#   tools/snap.sh NAME sync F...  bring single files up to date (paths under game/)
#   tools/snap.sh NAME drop       throw it away
cd ${0:h}/..
# (Nov 26 21:53: called without a name it threw away all of work/snap, everybody's copies)
[[ $1 == [A-Za-z0-9_]* && $1 != */* && $1 != *..* && $1 != *[[:space:]]* ]] || { sed -n 2,7p $0 >&2; exit 1 }
case $1 in anim|art|assets|audio|char|fonts|icon|level|plan|src|tests|drop|light|sync) echo "not a name for a copy: $1" >&2; exit 1 ;; esac
D=work/snap/$1
gone() { [ -d $D ] && [ ! -L $D ] && chmod -R u+w $D; rm -rf $D }
case $2 in
  sync) for f in ${@:3}; do chmod u+w $D/${f:h}(N) $D/$f(N) 2> /dev/null; cp -c game/$f $D/$f; done ;;
  drop) gone ;;
  light)
    [ -n "$3" -a -d work/snap/$3 ] || { echo "no such copy: $3" >&2; exit 1; }
    gone; mkdir -p $D
    for e in work/snap/$3/*(D); do
      n=${e:t}
      case $n in
        src|tests|anim|project.godot) cp -Rc game/$n $D/ ;;
        .*) ln -s ../$3/$n $D/$n ;;
        # (Nov 26 22:24: somebody synced into a light copy's level and emptied the base's: what light copies hang on is not written to)
        *) ln -s ../$3/$n $D/$n; [ -L $e ] || chmod -R a-w $e ;;
      esac
    done
    echo $D ;;
  *) mkdir -p work/snap; gone; cp -Rc game $D; echo $D ;;
esac
