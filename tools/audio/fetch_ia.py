#!/usr/bin/env python3
"""Fetch Internet Archive items (permitted licences only) into assets_src/audio/ia_<id>/.

Usage: .venv/bin/python -I tools/audio/fetch_ia.py IDS.txt [--max-mb 300] [--video] [--again]
--again also fetches ids whose media prune.py deleted.
Takes original audio files (wav/flac/mp3/ogg/aiff); with --video, the smallest original or
derivative video that still holds the soundtrack. Writes source.json per item.
"""
import datetime, hashlib, json, re, subprocess, sys, time
from pathlib import Path
import requests

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets_src/audio"
S = requests.Session()
S.headers["User-Agent"] = "sound-library-research/1.0"
AUD = (".wav", ".flac", ".mp3", ".ogg", ".aif", ".aiff", ".m4a", ".opus")
VID = (".mp4", ".webm", ".ogv", ".mov", ".avi", ".mpg", ".mpeg", ".wmv", ".mkv", ".m4v", ".3gp", ".flv")


def permitted(u):
    u = u or ""
    if "-nc" in u or "-nd" in u:
        return None
    for k, v in (("publicdomain/zero", "CC0 1.0"), ("publicdomain/mark", "Public Domain Mark 1.0"),
                 ("licenses/publicdomain", "Public domain (CC dedication)"), ("licenses/by-sa/", "CC BY-SA"),
                 ("licenses/by/", "CC BY")):
        if k in u:
            m = re.search(r"/(\d\.\d)(/[a-z]{2})?", u)
            return v + (f" {m.group(1)}{(m.group(2) or '').upper().replace('/', ' ')}" if m and v.startswith("CC BY") else "")
    return None


def main():
    args = sys.argv[1:]
    maxmb = 300
    video = "--video" in args
    if "--max-mb" in args:
        maxmb = float(args[args.index("--max-mb") + 1])
    ids = [l.split("#")[0].strip() for l in open(args[0])]
    ids = [i for i in ids if i]
    for n, i in enumerate(ids):
        d = OUT / f"ia_{i}"
        if (d / "source.json").exists() and not ("--again" in args and json.load(open(d / "source.json")).get("pruned")):
            continue
        for a in range(4):
            try:
                md = S.get(f"https://archive.org/metadata/{i}", timeout=60).json()
                break
            except Exception as e:
                print("  retry meta", i, e)
                time.sleep(5)
        else:
            continue
        m = md.get("metadata", {})
        lic = permitted(m.get("licenseurl"))
        desc = m.get("description")
        if isinstance(desc, list):
            desc = " ".join(desc)
        rec = dict(source_id=f"ia_{i}", site="archive.org", page=f"https://archive.org/details/{i}",
                   author=m.get("creator"), title=m.get("title"),
                   description=re.sub(r"<[^>]+>", " ", desc or "")[:800], licence=lic,
                   licence_url=m.get("licenseurl"), retrieved=datetime.date.today().isoformat(),
                   uploader_collection=m.get("collection"), date=m.get("date"))
        d.mkdir(parents=True, exist_ok=True)
        if not lic:
            rec["refused"] = "licence not permitted"
            json.dump(rec, open(d / "source.json", "w"), indent=1, ensure_ascii=False)
            print(i, "REFUSED", m.get("licenseurl"), flush=True)
            continue
        fs = md.get("files", [])
        exts = VID if video else AUD
        cand = [f for f in fs if f["name"].lower().endswith(exts)]
        orig = [f for f in cand if f.get("source") == "original"] or cand
        if video and orig:
            # smallest file that still carries sound; prefer original if under the cap
            orig = sorted(orig, key=lambda f: float(f.get("size") or 9e12))
            o = [f for f in orig if float(f.get("size") or 0) < maxmb * 1e6]
            if not o:
                o = sorted(cand, key=lambda f: float(f.get("size") or 9e12))[:1]
            orig = o[-1:]
        files = []
        for f in orig:
            size = float(f.get("size") or 0)
            g = f
            if size > maxmb * 1e6:
                base = f["name"].rsplit(".", 1)[0]
                alt = [x for x in fs if x["name"].rsplit(".", 1)[0] == base and
                       x["name"].lower().endswith((".flac", ".mp3", ".ogg")) and
                       float(x.get("size") or 9e12) <= maxmb * 1e6]
                alt.sort(key=lambda x: -float(x["size"]))
                if not alt:
                    print("  too big", f["name"], size / 1e6)
                    continue
                g = alt[0]
            name = re.sub(r"[^A-Za-z0-9._-]+", "_", g["name"])[-120:]
            url = f"https://archive.org/download/{i}/" + requests.utils.quote(g["name"])
            p = d / name
            ok = False
            for a in range(3):
                try:
                    with S.get(url, stream=True, timeout=120) as r:
                        r.raise_for_status()
                        h = hashlib.sha256()
                        with open(p, "wb") as fo:
                            for b in r.iter_content(1 << 20):
                                fo.write(b)
                                h.update(b)
                    ok = True
                    break
                except Exception as e:
                    print("  retry", g["name"], e)
                    time.sleep(6)
            if not ok:
                continue
            q = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries",
                                "stream=codec_name,sample_rate,channels,bit_rate:format=duration",
                                "-of", "json", str(p)], capture_output=True, text=True)
            try:
                j = json.loads(q.stdout)
                pr = dict(j["streams"][0], duration=float(j["format"]["duration"]))
            except Exception:
                pr = q.stderr[-200:] or "no audio stream"
            files.append(dict(file=name, url=url, sha256=h.hexdigest(), kind=g.get("format"), probe=pr))
        rec["files"] = files
        json.dump(rec, open(d / "source.json", "w"), indent=1, ensure_ascii=False)
        print(f"[{n+1}/{len(ids)}]", i, lic, "|", str(m.get("title"))[:70], "|",
              [(f["kind"], f["probe"] if isinstance(f["probe"], str) else
                (f["probe"].get("codec_name"), f["probe"].get("sample_rate"), f["probe"].get("channels"), round(f["probe"]["duration"])))
               for f in files], flush=True)
        time.sleep(0.8)


if __name__ == "__main__":
    main()
