#!/usr/bin/env python3
"""Filter the local Freesound metadata indexes for a regex; print id|licence|user|title|desc.

Usage: .venv/bin/python -I tools/audio/index_freesound.py 'regex' [--all-licences]
Sources: assets_src/audio/_index_freesound_meta/freesound_meta.csv (LAION, to 2022)
         assets_src/audio/_index_fsd50k/{dev,eval}_clips_info_FSD50K.json
The first (105 MB) was deleted after the search to save disk; fetch it again with
  curl -L -o assets_src/audio/_index_freesound_meta/freesound_meta.csv \\
       https://huggingface.co/datasets/Meranti/CLAP_freesound/resolve/main/freesound_meta.csv
"""
import csv, json, re, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
csv.field_size_limit(10**9)


def lic(u):
    u = u or ""
    for k, v in (("zero", "CC0"), ("by-nc", "BY-NC"), ("sampling+", "Sampling+"),
                 ("/by/4", "BY4"), ("/by/3", "BY3"), ("publicdomain", "PD")):
        if k in u:
            return v
    return u


def load():
    out = {}
    p = ROOT / "assets_src/audio/_index_freesound_meta/freesound_meta.csv"
    with open(p, newline="", encoding="utf-8", errors="replace") as f:
        for r in csv.DictReader(f):
            out[r["freesound_id"]] = dict(id=r["freesound_id"], user=r["username"],
                                          title=r["caption1"], desc=r["caption2"],
                                          lic=lic(r["license"]), src="laion")
    for n in ("dev", "eval"):
        d = json.load(open(ROOT / f"assets_src/audio/_index_fsd50k/{n}_clips_info_FSD50K.json"))
        for k, v in d.items():
            e = out.get(k, {})
            out[k] = dict(id=k, user=v["uploader"], title=v["title"], desc=v["description"],
                          tags=v.get("tags"), lic=lic(v["license"]), src="fsd50k-" + n)
    return out


if __name__ == "__main__":
    rx = re.compile(sys.argv[1], re.I)
    alll = "--all-licences" in sys.argv
    n = 0
    for v in load().values():
        text = " ".join(str(v.get(k) or "") for k in ("title", "desc", "tags"))
        if rx.search(text):
            if not alll and v["lic"] not in ("CC0", "BY4", "BY3", "PD"):
                continue
            n += 1
            print(v["id"], v["lic"], v["src"], v["user"], "|", v["title"][:80], "|",
                  re.sub(r"\s+", " ", v["desc"] or "")[:160], "|", ",".join(v.get("tags") or [])[:100])
    print("n =", n)
