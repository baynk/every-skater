#!/usr/bin/env python3
"""Search the cached Objaverse 1.0 metadata for props with CC0 / CC-BY licences.

usage: objaverse_search.py META_DIR OUT.json "label=regex" ["label=regex" ...]
Keeps name/tag matches with a texture-scan flavour (likes, views, faces 200-400k), prints the best per label.
"""
import glob, gzip, json, re, sys
d, out = sys.argv[1], sys.argv[2]
Q = [(a.split("=", 1)[0], re.compile(a.split("=", 1)[1], re.I)) for a in sys.argv[3:]]
hits = {q[0]: [] for q in Q}
for f in sorted(glob.glob(d + "/000-*.json.gz")):
    for uid, m in json.load(gzip.open(f, "rt")).items():
        if m.get("license") not in ("by", "cc0"): continue
        fc = m.get("faceCount") or 0
        if fc < 60 or fc > 600000: continue
        nm = m.get("name", ""); tags = " ".join(t["name"] for t in m.get("tags", []))
        for lab, rx in Q:
            if rx.search(nm):
                hits[lab].append(dict(uid=uid, name=nm, lic=m["license"], faces=fc, likes=m.get("likeCount", 0), views=m.get("viewCount", 0), user=m["user"]["username"],
                                      url=m["viewerUrl"], tags=tags[:160], anim=m.get("animationCount", 0), thumb=max((t for t in m["thumbnails"]["images"]), key=lambda t: -abs(t["width"] - 448))["url"] if m.get("thumbnails", {}).get("images") else None,
                                      desc=(m.get("description") or "")[:300]))
for lab in hits:
    hits[lab].sort(key=lambda h: -(h["likes"] * 10 + h["views"] / 100 + (60 if re.search(r"scan|photogram|realistic|pbr|game.?ready", h["tags"] + h["name"] + h["desc"], re.I) else 0)))
json.dump(hits, open(out, "w"), indent=0)
for lab in hits:
    print("##", lab, len(hits[lab]))
    for h in hits[lab][:14]:
        print("  ", h["uid"], h["lic"], h["faces"], "L%d" % h["likes"], "V%d" % h["views"], "|", h["name"][:60], "|", h["user"], "|", h["tags"][:70])
