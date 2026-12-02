#!/usr/bin/env python3
"""The big files of the game that git does not keep (art, recordings, the hero, the level's shapes), as one bundle beside the repository: a file of a Release of the private repository names it, assets.lock in the
repository says which bundle belongs to this commit, with a checksum of it and of every file in it.

    tools/assets/assets.py verify            are the files here the ones assets.lock says?   (ends with 1 and names them if not)
    tools/assets/assets.py fetch [--from F]  gets the bundle (from the Release of the repository; or from the file F), checks it, unpacks it, verifies
    tools/assets/assets.py pack OUT TAG      makes the bundle from the files here and writes assets.lock (then: tools/assets/release.sh TAG)
A fetch writes over files that differ: they are the bundle's files; nothing else is touched.
"""
import hashlib
import json
import os
import subprocess
import sys
import tarfile
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
REPO = "baynk/every-skater"
LEFT_OUT = ("game/.godot/", "game/tests/_")


def sha(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 22), b""):
            h.update(b)
    return h.hexdigest()


def files(root):
    r = subprocess.run(["git", "-C", root, "ls-files", "-z", "--others", "--ignored", "--exclude-standard", "game"], capture_output=True, text=True, check=True).stdout
    return sorted(p for p in r.split("\0") if p and not p.startswith(LEFT_OUT) and not p.endswith(".DS_Store") and os.path.isfile(os.path.join(root, p)))


def lock_of(root, names):
    return {"files": {p: sha(os.path.join(root, p)) for p in names}}


def differs(root, lock, extra=True):
    out = []
    for p, s in sorted(lock["files"].items()):
        f = os.path.join(root, p)
        if not os.path.exists(f):
            out.append(("missing", p))
        elif sha(f) != s:
            out.append(("changed", p))
    if extra:
        out += [("not in the bundle", p) for p in files(root) if p not in lock["files"]]
    return out


def pack(root, out, tag):
    names = files(root)
    lock = lock_of(root, names)
    with tarfile.open(out, "w", format=tarfile.PAX_FORMAT) as t:
        for p in names:
            t.add(os.path.join(root, p), arcname=p, recursive=False)
    lock["bundle"] = {"repo": REPO, "tag": tag, "name": os.path.basename(out), "bytes": os.path.getsize(out), "sha256": sha(out), "files": len(names)}
    return lock


def unpack(bundle, root, lock):
    if sha(bundle) != lock["bundle"]["sha256"]:
        raise SystemExit("this is not the bundle that assets.lock names: " + bundle)
    with tarfile.open(bundle) as t:
        for m in t.getmembers():
            p = os.path.normpath(m.name)
            if not m.isfile() or p.startswith(("..", "/")) or m.name not in lock["files"]:
                raise SystemExit("not a file of the bundle: " + m.name)
        for m in t.getmembers():
            t.extract(m, root, filter="data")


def fetch(root, src=None):
    lock = json.load(open(os.path.join(root, "assets.lock")))
    b = lock["bundle"]
    with tempfile.TemporaryDirectory() as d:
        if src is None:
            src = os.path.join(d, b["name"])
            # (the repository is public: the Release's file is fetched as it is; `gh` only if that fails)
            url = "https://github.com/%s/releases/download/%s/%s" % (b["repo"], b["tag"], b["name"])
            try:
                import urllib.request
                print("fetching", url)
                urllib.request.urlretrieve(url, src)
            except Exception as e:
                print("not fetched (%s): trying gh" % e)
                subprocess.run(["gh", "release", "download", b["tag"], "--repo", b["repo"], "--pattern", b["name"], "--dir", d], check=True)
        unpack(src, root, lock)
    bad = differs(root, lock, extra=False)
    for w, p in bad:
        print(w, p)
    print("%d files of %s (%s), %d wrong" % (len(lock["files"]), b["name"], b["tag"], len(bad)))
    return 1 if bad else 0


def main(a):
    if a and a[0] == "verify":
        lock = json.load(open(os.path.join(ROOT, "assets.lock")))
        bad = differs(ROOT, lock)
        for w, p in bad[:40]:
            print(w, p)
        print("%d files in assets.lock, %d differ" % (len(lock["files"]), len(bad)))
        return 1 if bad else 0
    if a and a[0] == "fetch":
        return fetch(ROOT, a[a.index("--from") + 1] if "--from" in a else None)
    if a and a[0] == "pack" and len(a) == 3:
        lock = pack(ROOT, os.path.abspath(a[1]), a[2])
        json.dump(lock, open(os.path.join(ROOT, "assets.lock"), "w"), indent=0, sort_keys=True)
        print(json.dumps(lock["bundle"]))
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
