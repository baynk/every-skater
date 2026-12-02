#!/bin/zsh
# The skateboard: textures and model, from nothing but these scripts.
cd "$(dirname "$0")/../.." || exit 1
.venv/bin/python -I tools/board/textures.py game/assets/board || exit 1
/opt/homebrew/bin/blender -b --python tools/board/make_board.py -- "$PWD/game/assets/board/board.glb" 2>&1 | grep -E "BOARD|Error|Traceback"
godot --headless --path game --import 2>&1 | grep -iE "error" | head -5
