#!/usr/bin/env python3
"""apply_game.py COPY PATCH...: puts what patches change under game/ into a frozen copy of the game (tools/snap.sh), nothing else of them.
Ends with 1 and says which when a piece does not go in."""
import re, subprocess, sys, tempfile, os

def parts(text):
    out, cur = [], []
    for line in text.splitlines(True):
        if line.startswith("diff --git ") or (line.startswith("--- ") and not (cur and cur[0].startswith("diff --git ") and not any(x.startswith("--- ") for x in cur))):
            if cur:
                out.append(cur)
            cur = []
        cur.append(line)
    if cur:
        out.append(cur)
    return out

def main():
    copy, bad = sys.argv[1], 0
    for name in sys.argv[2:]:
        keep, files = [], []
        for p in parts(open(name, errors="surrogateescape").read()):
            new = [l for l in p if l.startswith("+++ ")]
            old = [l for l in p if l.startswith("--- ")]
            if not new:
                continue
            path = (new[0] if "/dev/null" not in new[0] else old[0])[4:].split("\t")[0].strip()
            if not re.match(r"[ab]/game/", path):
                continue
            keep += p
            files.append(path[2:])
        with tempfile.NamedTemporaryFile("w", suffix=".patch", delete=False, errors="surrogateescape") as f:
            f.write("".join(keep))
        r = subprocess.run(["patch", "-s", "-f", "-p2", "-d", copy, "-i", f.name], capture_output=True, text=True, stdin=subprocess.DEVNULL)
        os.unlink(f.name)
        print(f"{name}: {len(files)} files" + ("" if r.returncode == 0 else "  DOES NOT GO IN\n" + r.stdout + r.stderr))
        bad |= r.returncode != 0
    sys.exit(1 if bad else 0)

main()
