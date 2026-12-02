#!/usr/bin/env python3
"""Filter the FMA metadata dump by open licence, genre and length; rank by listens.

usage: fma_pick.py "Genre1|Genre2" [--n 60] [--min 90] [--max 330] [--any-lic]
"""
import argparse, ast, csv, os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RAW = os.path.join(ROOT, "assets_src/_catalog/fma/x/fma_metadata/raw_tracks.csv")
csv.field_size_limit(10**9)


def lic(u):
    u = (u or "").lower()
    if re.search(r"licenses/by/\d", u): return "BY"
    if re.search(r"licenses/by-sa/\d", u): return "BY-SA"
    if "publicdomain/zero" in u: return "CC0"
    if "publicdomain" in u: return "PD"
    return None


def dur(s):
    try:
        p = [int(x) for x in s.split(":")]
        return sum(v * 60 ** i for i, v in enumerate(reversed(p)))
    except Exception:
        return 0


def load():
    out = []
    with open(RAW, newline="", encoding="utf-8") as f:
        for r in csv.DictReader(f):
            l = lic(r["license_url"])
            if not l: continue
            try:
                g = [x["genre_title"] for x in ast.literal_eval(r["track_genres"])] if r["track_genres"] else []
            except Exception:
                g = []
            r["_lic"], r["_g"], r["_d"] = l, g, dur(r["track_duration"])
            out.append(r)
    return out


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("genres"); ap.add_argument("--n", type=int, default=60)
    ap.add_argument("--min", type=int, default=90); ap.add_argument("--max", type=int, default=330)
    ap.add_argument("--artist")
    a = ap.parse_args()
    want = set(x.strip().lower() for x in a.genres.split("|"))
    rows = load()
    sel = [r for r in rows if (any(x.lower() in want for x in r["_g"]) or a.genres == "*") and a.min <= r["_d"] <= a.max and (not a.artist or a.artist.lower() in r["artist_name"].lower())]
    sel.sort(key=lambda r: -int(r["track_listens"] or 0))
    print(len(rows), "open-licence tracks;", len(sel), "match")
    for r in sel[:a.n]:
        print("%s | %s | %s | %s | %s | %ss %sk | L%s F%s | %s" % (r["track_id"], r["artist_name"][:32], r["track_title"][:44], r["album_title"][:36], r["_lic"], r["_d"], r["track_bit_rate"][:3], r["track_listens"], r["track_favorites"], ",".join(r["_g"])[:60]))
