#!/bin/bash
# Build, sign (ad hoc) and zip the Mac app.  [GAME=work/snap/NAME] tools/build/export_mac.sh OUTDIR
# GAME: a frozen copy (tools/snap.sh) instead of game/, so that work on the files does not get into the build half done.
# Leaves OUTDIR/NAME.app and OUTDIR/NAME.zip (blanks in the zip's name are hyphens): NAME is config/name of that game's project.godot, "Every Skater" (tools/build/names.py; until round 3 it was Tailrace)
set -e
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${1:?output directory}"
GAME="${GAME:-$ROOT/game}"
case "$GAME" in /*) ;; *) GAME="$ROOT/$GAME" ;; esac
NAME="$(python3 "$ROOT/tools/build/names.py" name "$GAME")"
ZIP="$(python3 "$ROOT/tools/build/names.py" zip "$GAME")"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
rm -rf "$OUT/$NAME.app" "$OUT/$ZIP"
godot --headless --path "$GAME" --import > "$OUT/import.log" 2>&1 || true
# (what the engine makes of our shaders, so that a first start has not to: game/src/art/made.gd; half a minute with the card when a shader has changed)
GAME="$GAME" "$ROOT/.venv/bin/python" "$ROOT/tools/build/shaders.py" --if-needed || echo "no box of shaders: a first start translates them itself"
godot --headless --path "$GAME" --export-release "Mac" "$OUT/$NAME.app" > "$OUT/export.log" 2>&1
test -d "$OUT/$NAME.app" || { echo "no app was made"; tail -20 "$OUT/export.log"; exit 1; }
# what has to be shown: where anybody can open it, not only inside the game's own file
for f in CREDITS.txt LICENSES.txt fonts/DINish-OFL.txt; do cp "$GAME/$f" "$OUT/$NAME.app/Contents/Resources/"; done
codesign --force --deep --sign - "$OUT/$NAME.app" >> "$OUT/export.log" 2>&1
codesign --verify --deep --strict "$OUT/$NAME.app"
# the switch that halves the very first start (tools/ui/first_app.py) has to be in it
plutil -extract LSEnvironment.GODOT_MTL_SHADER_LOAD_STRATEGY raw "$OUT/$NAME.app/Contents/Info.plist" | grep -qx lazy || { echo "the app does not say how its shaders are loaded"; exit 1; }
(cd "$OUT" && ditto -c -k --sequesterRsrc --keepParent "$NAME.app" "$ZIP")
ls -la "$OUT/$ZIP"
grep -i "error" "$OUT/export.log" | head -20 || true
