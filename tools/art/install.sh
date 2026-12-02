#!/bin/zsh
# Puts a built world into a game folder:   tools/art/install.sh FROM TO [--level] [--dry]
#   FROM, TO    game folders (work/snap/NAME, game)
#   What the art pipeline builds goes over (art/{light,props,sky,tex,world}/*.res), its two scripts (src/art/{look,materials}.gd) and its two
#   shader files (art/shaders/{mark.gdshader,world.gdshaderinc}); --level: the level as built too (col.bin, col.json, edges.json, meta.json,
#   vis/*.glb; not its scripts). World, light and level belong together: one build's light does not fit another's world.
#   Only what differs is copied (APFS clones), everything else of TO stays as it is; nothing is taken away. --dry: only say what would go over.
FROM=${1:A}; TO=${2:A}
[[ -d $FROM/art/world && -d $TO/art/world ]] || { echo "not two game folders: $1 $2" >&2; exit 1 }
cd $FROM || exit 1
setopt null_glob
what=(art/light/*.res art/props/*.res art/sky/*.res art/tex/*.res art/world/*.res art/shaders/mark.gdshader art/shaders/world.gdshaderinc src/art/look.gd src/art/materials.gd)
[[ " $* " == *" --level "* ]] && what+=(level/col.bin level/col.json level/edges.json level/meta.json level/vis/*.glb)
n=0
for f in $what; do
  [[ -f $f ]] || continue
  cmp -s $f $TO/$f && continue
  echo "$f  $(stat -f %z $f) bytes"
  n=$((n + 1))
  [[ " $* " == *" --dry "* ]] && continue
  mkdir -p $TO/${f:h}
  cp -c $f $TO/$f 2>/dev/null || cp $f $TO/$f || exit 1
done
echo "$n files"
