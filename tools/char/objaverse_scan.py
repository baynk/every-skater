#!/usr/bin/env python3
"""Stream Objaverse 1.0 metadata (open, no account) and keep only CC0 / CC-BY
objects whose name or tags mention clothing, shoes, hair, hats or humans.

  python3 -I tools/char/objaverse_scan.py OUTDIR

Writes OUTDIR/hits.jsonl (one compact record per hit) and OUTDIR/done.txt so it
can be resumed. Nothing else is stored.
"""
import gzip, io, json, os, re, ssl, sys, time, urllib.request

try:
    import certifi
    CTX = ssl.create_default_context(cafile=certifi.where())
except ImportError:
    CTX = ssl.create_default_context(cafile="/etc/ssl/cert.pem")

BASE = "https://huggingface.co/datasets/allenai/objaverse/resolve/main/metadata/000-%03d.json.gz"
KEY = re.compile(
    r"(shoe|sneaker|trainer|skate|jean|denim|cargo|pants|trouser|baggy|hoodie|hooded|sweat ?shirt|sweater|"
    r"t-?shirt|tshirt|tee\b|jersey|beanie|knit (cap|hat)|baseball cap|snapback|\bcap\b|bucket hat|"
    r"marvelous|clothing|clothes|garment|outfit|apparel|\bcloth\b|jacket|windbreaker|flannel|"
    r"hair ?cards?|hairstyle|haircut|\bhair\b|dreadlock|braids|afro|buzz|eyebrow|eyelash|"
    r"rigged (human|man|woman|male|female|character|body)|realistic (human|man|woman|male|female|character)|"
    r"human (scan|body|male|female)|body ?scan|3d ?scan(ned)? (man|woman|person|people|human)|photogrammetry (man|woman|person|human)|"
    r"basemesh|base mesh|male body|female body|teenager|backpack)", re.I)


def main(outdir):
    os.makedirs(outdir, exist_ok=True)
    donef = os.path.join(outdir, "done.txt")
    done = set(open(donef).read().split()) if os.path.exists(donef) else set()
    out = open(os.path.join(outdir, "hits.jsonl"), "a")
    for i in range(160):
        if str(i) in done:
            continue
        for attempt in range(4):
            try:
                req = urllib.request.Request(BASE % i, headers={"User-Agent": "asset-scan/1.0"})
                raw = urllib.request.urlopen(req, timeout=120, context=CTX).read()
                break
            except Exception as e:
                print("retry", i, e, flush=True)
                time.sleep(5 * (attempt + 1))
        else:
            continue
        d = json.load(io.TextIOWrapper(gzip.GzipFile(fileobj=io.BytesIO(raw)), "utf-8"))
        n = 0
        for uid, m in d.items():
            lic = m.get("license")
            if lic not in ("by", "cc0"):
                continue
            tags = [t.get("name", "") for t in m.get("tags", [])]
            text = (m.get("name") or "") + " | " + " ".join(tags)
            if not KEY.search(text):
                continue
            u = m.get("user") or {}
            rec = dict(uid=uid, name=m.get("name"), lic=lic, user=u.get("username"), disp=u.get("displayName"),
                       prof=u.get("profileUrl"), tags=tags, cats=[c.get("name") for c in m.get("categories", [])],
                       faces=m.get("faceCount"), verts=m.get("vertexCount"), views=m.get("viewCount"),
                       likes=m.get("likeCount"), anim=m.get("animationCount"), url=m.get("viewerUrl"),
                       pub=(m.get("publishedAt") or "")[:10], desc=(m.get("description") or "")[:600],
                       thumb=(sorted((m.get("thumbnails") or {}).get("images", []), key=lambda x: -x.get("width", 0)) or [{}])[0].get("url"))
            out.write(json.dumps(rec) + "\n")
            n += 1
        out.flush()
        with open(donef, "a") as f:
            f.write("%d\n" % i)
        print(i, len(d), n, flush=True)


main(sys.argv[1])
