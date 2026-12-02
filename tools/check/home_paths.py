#!/usr/bin/env python3
"""Every place in this folder that names somebody's home folder by its full path (for a move to another Mac).

  home_paths.py [--home ~] [--root .] [--out FILE]

Text files up to 30 MB outside .git; pictures, sound, film and models are not read. Links are told with what they point at; the Python
environment is told as one line (it is made again, not moved). Order: programs (.py .sh .gd .js .swift .cfg .json .toml .tscn .md .html), then the rest.
"""
import argparse
import os
import sys

SKIP = {".png", ".jpg", ".jpeg", ".wav", ".ogg", ".mp3", ".mp4", ".webm", ".exr", ".hdr", ".glb", ".ctex", ".avi", ".mov", ".m4a", ".flac", ".npy", ".npz", ".onnx", ".safetensors"}
PROGRAM = {".py", ".sh", ".zsh", ".gd", ".js", ".swift", ".cfg", ".toml", ".tscn", ".cpp", ".godot"}
WORDS = {".md", ".html"}


def kind(path):
    e = os.path.splitext(path)[1].lower()
    if e in PROGRAM:
        return "program"
    if e in WORDS:
        return "words"
    try:
        if open(path, "rb").read(2) == b"#!":
            return "program"
    except OSError:
        pass
    return "record"


def scan(root, home):
    """[(kind, path, lines that name it or what a link points at)]"""
    out, needle = [], home.encode()
    for d, dirs, files in os.walk(root):
        rel = os.path.relpath(d, root)
        dirs[:] = [x for x in dirs if not (rel == "." and x in (".git", ".venv"))]
        for x in dirs + files:
            p = os.path.join(d, x)
            if os.path.islink(p):
                t = os.readlink(p)
                if t.startswith("/"):
                    out.append(("link", os.path.relpath(p, root), t))
        for x in files:
            p = os.path.join(d, x)
            if os.path.islink(p) or os.path.splitext(x)[1].lower() in SKIP:
                continue
            try:
                if os.path.getsize(p) > 30e6:
                    continue
                b = open(p, "rb").read()
            except OSError:
                continue
            n = b.count(needle)
            if n and b"\0" not in b[:4096]:
                out.append((kind(p), os.path.relpath(p, root), n))
    return sorted(out, key=lambda r: ({"link": 0, "program": 1, "words": 2, "record": 3}[r[0]], r[1]))


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--home", default="~")
    ap.add_argument("--root", default=os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")))
    ap.add_argument("--out")
    a = ap.parse_args(argv)
    rows = scan(a.root, a.home)
    f = open(a.out, "w") if a.out else sys.stdout
    for k in ("link", "program", "words", "record"):
        r = [x for x in rows if x[0] == k]
        print("## %s: %d" % ({"link": "links with a full path", "program": "programs and settings", "words": "notes and pages", "record": "logs and results (a record only)"}[k], len(r)), file=f)
        for _, p, n in r:
            print("%s\t%s" % (p, n), file=f)
    venv = os.path.join(a.root, ".venv", "bin")
    if os.path.isdir(venv):
        n = 0
        for x in os.listdir(venv):
            p = os.path.join(venv, x)
            if os.path.isfile(p) and a.home.encode() in open(p, "rb").read(4000):
                n += 1
        print("## .venv: %d programs of .venv/bin name it, and .venv/bin/python is a link to %s" % (n, os.readlink(os.path.join(venv, "python"))), file=f)


if __name__ == "__main__":
    main()
