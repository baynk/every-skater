#!/usr/bin/env python3
"""The .uid files that are not in git although their script is (Godot makes them). Prints them, one a line."""
import subprocess

out = subprocess.run(["git", "status", "--short", "--untracked-files=all"], capture_output=True, text=True).stdout
tracked = set(subprocess.run(["git", "ls-files"], capture_output=True, text=True).stdout.split("\n"))
for line in out.splitlines():
    if line.startswith("?? ") and line.endswith(".uid"):
        p = line[3:].strip('"')
        if p[:-4] in tracked:
            print(p)
