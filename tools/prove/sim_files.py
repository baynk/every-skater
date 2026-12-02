#!/usr/bin/env python3
"""Which files make "the simulation" of this proof, and the hash of them: what a later commit to the animation, the camera, the screens or the sound can be shown not to touch.
  sim_files.py WHAT                  the list of files with their md5, the simulation's key (the rows and the first page are named after it), the level's, and a hash of every group
  sim_files.py WHAT OTHER            which files of each group are not the same in the two (exit 1 if the simulation or the level is not)
WHAT: a game folder (game, or the game of a frozen copy: DEST/game), or a commit (commit:HASH, with or without the folder of a repository before it:  DIR@HASH).
Groups (by what the files use, not by a list kept by hand: class names and load()s, strings and comments left out):
  simulation  src/sim/*.gd, src/score/*.gd and whatever they use. This is what A, B, C (edges, lines, windows), D (players) and wild, falls and walls run on.
  level       level/col.bin, edges.json, meta.json, col.json.
  session     what the game's own session (prove_session, where the fallen get up by the body's physics) uses besides: fall.gd, afoot.gd, the rig, the animation. A change of these is
              none of the simulation's, but prove_session has to be run again.
"""
import hashlib
import os
import re
import subprocess
import sys

KEY = ["skater_sim", "world_query", "edge_set"]        # (as the programs take it: the md5 of the md5s of these three, the first eight of it)
LEVEL = ["col.bin", "edges.json", "meta.json", "col.json"]


class Folder:
    def __init__(self, d):
        self.d = d

    def files(self):
        out = []
        for top, _, names in os.walk(os.path.join(self.d, "src")):
            out += [os.path.relpath(os.path.join(top, n), self.d) for n in names if n.endswith(".gd")]
        for f in ("tests/prove/prove_session.gd", "tests/prove/lib/played.gd"):
            if os.path.exists(os.path.join(self.d, f)):
                out.append(f)
        # (a frozen copy has the level beside the game)
        for base in ("level", os.path.join("..", "level")):
            if os.path.exists(os.path.join(self.d, base, "col.bin")):
                self.level = base
                out += [os.path.join("level", f) for f in LEVEL if os.path.exists(os.path.join(self.d, base, f))]
                break
        return out

    def read(self, f):
        p = os.path.join(self.level, f[6:]) if f.startswith("level/") else f
        with open(os.path.join(self.d, p), "rb") as h:
            return h.read()


class Commit:
    def __init__(self, repo, commit):
        self.repo, self.commit = repo, commit

    def git(self, *a):
        return subprocess.run(["git", "-C", self.repo] + list(a), capture_output=True, check=True).stdout

    def files(self):
        out = [x for x in self.git("ls-tree", "-r", "--name-only", self.commit, "--", "game/src", "game/tests/prove", "game/level").decode().split("\n") if x]
        out = [x[5:] for x in out]
        return [x for x in out if x.startswith("src/") and x.endswith(".gd") or x in ("tests/prove/prove_session.gd", "tests/prove/lib/played.gd") or x in ["level/" + f for f in LEVEL]]

    def read(self, f):
        return self.git("show", "%s:game/%s" % (self.commit, f))


def code(text):
    text = re.sub(r'""".*?"""', "", text, flags=re.S)
    text = re.sub(r'"(\\.|[^"\\])*"', '""', text)
    return re.sub(r"#.*", "", text)


def groups(src):
    files = src.files()
    texts = {f: src.read(f).decode("utf-8", "replace") for f in files if f.endswith(".gd")}
    cls = {}
    for f, t in texts.items():
        m = re.search(r"^class_name\s+(\w+)", t, re.M)
        if m:
            cls[m.group(1)] = f
    words = {c: re.compile(r"\b%s\b" % c) for c in cls}

    def uses(f):
        c = code(texts[f])
        out = {p for k, p in cls.items() if p != f and words[k].search(c)}
        for m in re.finditer(r'(?:pre)?load\("res://(src/[\w/]+\.gd)"\)', texts[f]):
            if m.group(1) in texts and m.group(1) != f:
                out.add(m.group(1))
        return out

    def closure(seed):
        got, todo = set(), list(seed)
        while todo:
            f = todo.pop()
            if f not in got and f in texts:
                got.add(f)
                todo += uses(f)
        return got
    core = closure([f for f in texts if re.match(r"src/(sim|score)/", f)])
    own = [f for f in ("tests/prove/prove_session.gd", "tests/prove/lib/played.gd") if f in texts]
    sess = closure([p for f in own for p in uses(f)] + [f for f in texts if re.search(r"src/game/(session|fall|afoot)\.gd$", f)]) - core
    return {"simulation": sorted(core), "level": ["level/" + f for f in LEVEL if "level/" + f in files], "session": sorted(x for x in sess if x.startswith("src/"))}


def md5(b):
    return hashlib.md5(b).hexdigest()


def state(src):
    g = groups(src)
    h = {f: md5(src.read(f)) for fs in g.values() for f in fs}
    s = "".join(h.get("src/sim/%s.gd" % f, "") for f in KEY)
    lv = "".join(h.get("level/" + f, "") for f in LEVEL[:3])
    return {"groups": g, "md5": h, "key": md5(s.encode())[:8], "level_key": md5(lv.encode())[:10] if "level/col.bin" in h else None,
            "sim_hash": md5("".join(h[f] for f in g["simulation"]).encode()), "session_hash": md5("".join(h[f] for f in g["session"]).encode()),
            "level_hash": md5("".join(h[f] for f in g["level"]).encode())}


def compare(a, b):
    out = {}
    for k in a["groups"]:
        names = sorted(set(a["groups"][k]) | set(b["groups"][k]))
        # (col.bin is not in git: in a commit it is not there, and that is no difference)
        if not all("level/col.bin" in x["md5"] for x in (a, b)):
            names = [f for f in names if f != "level/col.bin"]
        out[k] = [f for f in names if a["md5"].get(f) != b["md5"].get(f)]
    return out


def source(what):
    if "@" in what or what.startswith("commit:"):
        repo, c = (what.split("@", 1) if "@" in what else (os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), what[7:]))
        return Commit(repo, c)
    return Folder(what)


def tell(what, s):
    print("%s" % what)
    print("  the simulation's key %s (md5 of skater_sim.gd, world_query.gd, edge_set.gd: rows and first page are named after it), level key %s" % (s["key"], s["level_key"] or "not told: col.bin is made by a script and not in git"))
    for k in ("simulation", "level", "session"):
        n = {"simulation": "sim_hash", "level": "level_hash", "session": "session_hash"}[k]
        print("  %-10s %2d files, all of them together %s" % (k, len(s["groups"][k]), s[n]))
        for f in s["groups"][k]:
            print("      %s  %s" % (s["md5"][f], f))


def main(argv):
    if len(argv) not in (1, 2):
        print(__doc__)
        return 2
    for what in argv:
        if not groups(source(what))["simulation"] or not groups(source(what))["level"]:
            print("%s: no simulation or no level in it (a game folder, or DEST/game of a frozen copy, or commit:HASH)" % what)
            return 2
    a = state(source(argv[0]))
    tell(argv[0], a)
    if len(argv) == 1:
        return 0
    b = state(source(argv[1]))
    tell(argv[1], b)
    c = compare(a, b)
    print("DIFFERENT IN THE TWO")
    for k in ("simulation", "level", "session"):
        print("  %-10s %s" % (k, ", ".join(c[k]) or "nothing"))
    return 1 if c["simulation"] or c["level"] else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
