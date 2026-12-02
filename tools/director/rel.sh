#!/bin/zsh
# A copy of a snap that Godot's release template runs (GDScript about 1.8 times as fast as in the editor's build): for searching.
#   tools/director/rel.sh make SNAP           -> SNAPr (src, tests, anim of SNAP copied, the rest links to it; the template's program in it)
#   tools/director/rel.sh run SNAPr [engine options] -- --prog find_runs --routes ...
# The template (no path may be given to it) takes the project of the folder it lies in; its main scene there is tests/director/rel_main.tscn.
# What it finds is played again by the editor's build (film_check.gd) before it counts.
set -e
cd ${0:h}/../..
ROOT=$PWD
case $1 in
  make)
    S=${2:a}; R=${S}r
    BIN=work/director/rel/godot_rel
    if [ ! -x $BIN ]; then
      mkdir -p work/director/rel
      V=$(godot --version | sed 's/\.official.*//')
      unzip -o -q -j "$HOME/Library/Application Support/Godot/export_templates/$V/macos.zip" 'macos_template.app/Contents/MacOS/godot_macos_release.universal' -d work/director/rel
      lipo -thin arm64 work/director/rel/godot_macos_release.universal -output $BIN
      rm work/director/rel/godot_macos_release.universal
    fi
    [ ! -e $R ] || { echo "$R is there already" >&2; exit 1 }
    mkdir -p $R
    for e in $S/*(D); do
      n=${e:t}
      case $n in
        src|tests|anim) cp -Rc $e $R/ ;;
        project.godot) sed -e 's#^run/main_scene=.*#run/main_scene="res://tests/director/rel_main.tscn"\
run/flush_stdout_on_print=true#' $e > $R/project.godot ;;
        *) ln -s ../${S:t}/$n $R/$n ;;
      esac
    done
    cp -c $BIN $R/godot_rel
    echo $R ;;
  run)
    R=${2:a}; shift 2
    exec nice -n ${NICE:-10} $R/godot_rel --headless "$@" ;;
esac
