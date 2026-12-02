#!/bin/zsh
# The game's big files for this commit (assets.lock), from the repository's Release. After it: godot --headless --path game --import
exec python3 ${0:A:h}/assets/assets.py fetch "$@"
