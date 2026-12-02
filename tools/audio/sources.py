"""Registry of downloaded sources: reads every assets_src/audio/<name>/source.json and picks the best file.

all_sources() -> {source_id: dict(path, author, title, licence, licence_url, page, desc, dur, codec, lossless, retrieved, dir)}
Refused items and index/test folders are left out. Run it to print a table.
Share-alike recordings may be kept for research and for testing the listening model (permitted), never for the game (for_game).
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "assets_src/audio"
LOSSLESS = {"pcm_s16le", "pcm_s24le", "pcm_f32le", "flac", "pcm_s16be", "pcm_s24be", "pcm_s32le", "alac"}
OK_LIC = ("CC0", "CC BY 2", "CC BY 3", "CC BY 4", "CC BY 1", "CC BY-SA", "Public Domain", "Public domain", "PDM")


def permitted(l):
    l = l or ""
    return l.startswith(OK_LIC) and "NC" not in l and "ND" not in l


def for_game(l):
    """May a recording under this licence be in the game? CC0, CC BY and public domain only: a film of a run syncs the
    recordings to pictures, which the share-alike licences count as an adaptation that has to be share-alike too."""
    return permitted(l) and "SA" not in l


def all_sources():
    out = {}
    for d in sorted(BASE.iterdir()):
        sj = d / "source.json"
        if not sj.exists() or d.name.startswith("_"):
            continue
        s = json.load(open(sj))
        if s.get("refused") or not permitted(s.get("licence")):
            continue
        best, key = None, None
        for f in s.get("files", []):
            p = f.get("probe")
            path = d / f["file"]
            if not isinstance(p, dict) or not path.exists():
                fl = path.with_suffix(".flac")  # large originals re-packed to FLAC (bit-exact) by pack_audio.py
                if isinstance(p, dict) and fl.exists():
                    path = fl
                else:
                    continue
            k = (p["codec_name"] in LOSSLESS or path.suffix == ".flac", int(p.get("sample_rate", 0)), int(p.get("bit_rate") or 0))
            if best is None or k > key:
                best, key = (f, p, path), k
        if not best:
            continue
        f, p, path = best
        out[s["source_id"]] = dict(path=str(path), author=s.get("author") or s.get("credit") or "unknown", title=s.get("title"),
                                   licence=s["licence"], licence_url=s.get("licence_url"), page=s.get("page"),
                                   desc=s.get("description") or "", dur=float(p.get("duration") or 0), codec=p["codec_name"],
                                   lossless=key[0], sr=int(p.get("sample_rate", 0)), ch=int(p.get("channels", 1)),
                                   retrieved=s.get("retrieved"), site=s.get("site"), dir=d.name, url=f.get("url"))
    return out


if __name__ == "__main__":
    S = all_sources()
    for k, v in S.items():
        print(f"{k:34s} {v['dur']:8.1f}s {v['codec']:10s} {v['sr']:6d} {v['ch']}ch {v['licence'][:16]:16s} {str(v['title'])[:80]}")
    print(len(S), "sources", round(sum(v["dur"] for v in S.values()) / 60), "min")
