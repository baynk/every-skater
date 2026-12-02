#!/usr/bin/env python3
"""Fetch the ten-a-second photo bursts of the 2023 Street World Championships in Tokyo (Wikimedia Commons, RuinDig / Yuki Uchida,
CC BY 4.0), each burst into its own new directory refs/clips/open/KEY/.

  fetch_bursts.py [KEY ...]

Each photo's own page is asked for its licence (anything but CC0, public domain, CC BY, CC BY-SA is refused), its EXIF time and focal
length, and the 1920-pixel copy Commons makes of it is taken (the originals are 3648 x 2736). source.json keeps what the pages said.
Photos already there are skipped. The real time of a photo is its place in the burst, 0.1 s apart (see burst.py)."""
import datetime
import json
import os
import re
import sys
import time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import commons

DEST = os.path.join(commons.ROOT, "refs", "clips", "open")
TITLE = "File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 %05d.jpg"
BURSTS = {"tokyo-burst-nishiya-3": (3820, 3848), "tokyo-burst-nishiya-5": (4475, 4507),
          "tokyo-burst-oda-run": (2925, 3022), "tokyo-burst-russell-run": (5547, 5731),
          # small copies of some of the photographs that the film commons-tokyo-2023-c.webm is made of, to see which photograph is where in it
          "tokyo-burst-c-check": (9889, 9972, 7, 330)}
WIDTH = 1920


def pages(nums, width=WIDTH):
    out = {}
    for i in range(0, len(nums), 25):
        r = commons.api(action="query", titles="|".join(TITLE % n for n in nums[i:i + 25]), prop="imageinfo", iiurlwidth=width,
                        iiprop="url|size|extmetadata|metadata|sha1|user", iiextmetadatafilter="LicenseShortName|LicenseUrl|Artist|ImageDescription")
        for p in r["query"]["pages"]:
            if "imageinfo" not in p:
                continue
            ii = p["imageinfo"][0]
            e = {k: commons.strip(v.get("value", "")) for k, v in ii.get("extmetadata", {}).items()}
            md = {m["name"]: m["value"] for m in ii.get("metadata") or []}
            n = int(re.search(r"(\d{5})\.jpg", p["title"]).group(1))
            f = md.get("FocalLength", "0/1").split("/")
            out[n] = dict(page=ii["descriptionurl"], original=ii["url"].split("?")[0], thumb=ii["thumburl"].split("?")[0], thumb_size=[ii["thumbwidth"], ii["thumbheight"]],
                          sha1_of_original=ii["sha1"], licence=e.get("LicenseShortName", ""), licence_url=e.get("LicenseUrl", ""), author=e.get("Artist", "") or ii["user"],
                          about=e.get("ImageDescription", "")[-260:], taken=md.get("DateTimeOriginal", ""), focal_mm=float(f[0]) / float(f[1]), exposure=md.get("ExposureTime", ""))
    return out


def run(key):
    a, b, step, width = (*BURSTS[key], 1, WIDTH)[:4] if len(BURSTS[key]) == 2 else BURSTS[key]
    P = pages(list(range(a, b + 1, step)), width)
    bad = {n: p["licence"] for n, p in P.items() if not commons.allowed(p["licence"])}
    if bad:
        return f"REFUSED: {bad}"
    d = os.path.join(DEST, key)
    os.makedirs(d, exist_ok=True)
    for n in sorted(P):
        out = os.path.join(d, f"{n:05d}.jpg")
        if not os.path.exists(out):
            commons.fetch(P[n]["thumb"], out)
            time.sleep(2.0)
    every = P if step == 1 else pages(list(range(a, b + 1)))             # the times of all of them, also of those not fetched
    json.dump(dict(site="Wikimedia Commons", page="https://commons.wikimedia.org/wiki/Category:Skateboarding_Street_World_Championship_2023_Tokyo", title=TITLE % a + f" to {b:05d}",
                   file=f"{a:05d}.jpg ... {b:05d}.jpg", author=sorted({p["author"] for p in P.values()}), licence="/".join(sorted({p["licence"] for p in P.values()})),
                   licence_url="/".join(sorted({p["licence_url"] for p in P.values()})), about=P[a]["about"], retrieved=datetime.date.today().isoformat(),
                   note=f"{len(P)} photographs, the {width}-pixel copies Commons serves; each photo's page was asked for its licence",
                   photos={str(n): {k: P[n][k] for k in ("page", "licence", "author", "taken", "focal_mm", "exposure", "thumb_size", "sha1_of_original")} for n in sorted(P)},
                   **({"taken_all": {str(n): every[n]["taken"] for n in sorted(every)}, "focal_mm_all": {str(n): every[n]["focal_mm"] for n in sorted(every)}} if step > 1 else {})),
              open(os.path.join(d, "source.json"), "w"), indent=1, ensure_ascii=False)
    return f"{len(P)} photos, {sum(os.path.getsize(os.path.join(d, f)) for f in os.listdir(d)) / 1e6:.1f} MB"


if __name__ == "__main__":
    for key in sys.argv[1:] or list(BURSTS):
        try:
            print(key, "|", run(key), flush=True)
        except Exception as e:
            print(key, "| FAILED", repr(e)[:300], flush=True)
