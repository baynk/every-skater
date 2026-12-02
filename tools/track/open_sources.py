#!/usr/bin/env python3
"""Who made the openly licensed footage, and what it may be used under.

  open_sources.py        writes refs/clips/open/README.md (what is there), research/track/OPEN_SOURCES.md (what was taken from it, and whom to credit)
                         and research/track/open_sources.json (what every page said)
"""
import glob
import json
import os
import re
import subprocess
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
CLIPS = os.path.join(ROOT, "refs", "clips")


def words(lic):
    """A licence in the usual words, from its address or as the page writes it."""
    m = re.search(r"creativecommons\.org/(licenses|publicdomain)/([a-z-]+)(?:/([0-9.]+))?", lic)
    if not m:
        return lic
    kind, name, ver = m.groups()
    if name == "zero":
        return "CC0"
    if name == "publicdomain":
        return "Public domain (CC dedication)"
    if name == "mark":
        return "Public domain mark"
    return f"CC {name.upper()} {ver}"


def source(key):
    """What was written down when refs/clips/open/KEY was fetched."""
    with open(os.path.join(CLIPS, "open", key, "source.json")) as f:
        return json.load(f)


def name_of(author):
    """The name to credit, whoever of several spellings the pages give."""
    a = author if isinstance(author, str) else max(author, key=len)
    return re.sub(r"^Sound, photo & video: |^Sound recorder, video recorder, photographer: ", "", a)


def from_probe(j):
    """Size as shown (turned upright, square pixels), rate, length and whether there is sound, from ffprobe's JSON."""
    v = next(x for x in j["streams"] if x.get("codec_type") == "video")
    w, h = v["width"], v["height"]
    a = [float(x) for x in (v.get("sample_aspect_ratio") or "1:1").split(":")]
    if a[0] > 0 and a[1] > 0:
        w = int(round(w * a[0] / a[1]))
    if any(abs(int(d.get("rotation", 0))) % 180 == 90 for d in v.get("side_data_list", [])):
        w, h = h, w
    n, d = next((x for x in ([float(y) for y in v.get(k, "0/0").split("/")] for k in ("avg_frame_rate", "r_frame_rate")) if x[0] and x[1]), (0.0, 0.0))
    secs = j.get("format", {}).get("duration") or v.get("duration") or 0
    return dict(w=w, h=h, fps=n / d if d else 0.0, secs=float(secs), sound=any(x.get("codec_type") == "audio" for x in j["streams"]))


def mean_volume(text):
    m = re.search(r"mean_volume: (-?[0-9.]+) dB", text)
    return float(m.group(1)) if m else None


def tech(t):
    """Size, rate, length, mean volume: the second column of refs/clips/README.md."""
    return f"{t['w']}x{t['h']}, {t['fps']:.0f} fps, {t['secs']:.0f} s, " + ("no sound" if t["db"] is None else f"{t['db']:.1f} dB")


def probe(path):
    j = json.loads(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=codec_type,width,height,sample_aspect_ratio,avg_frame_rate,r_frame_rate,duration:stream_side_data=rotation:format=duration",
                                   "-of", "json", path], capture_output=True, text=True, errors="replace").stdout)
    t = from_probe(j)
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-vn", "-af", "volumedetect", "-f", "null", "-"], capture_output=True, text=True, errors="replace") if t["sound"] else None
    return dict(t, db=mean_volume(r.stderr) if r else None)


_TABLE = {}


def table():
    """Rows of refs/clips/README.md: {file: last column}."""
    if not _TABLE:
        for line in open(os.path.join(CLIPS, "README.md")):
            c = [x.strip() for x in line.strip().strip("|").split("|")]
            if len(c) == 4 and c[0].startswith("`"):
                _TABLE[c[0].strip("`")] = c[3]
    return _TABLE


def credit(file):
    """dict(title, author, licence, licence_url, page) for a clip (path below refs/clips), or None when no open licence is known."""
    if file.startswith("open/"):
        s = source(file.split("/")[1])
        t = re.sub(r"^File:", "", s.get("title") or file)
        return dict(title=t, author=name_of(s["author"]), licence=words(s["licence"]), licence_url=s.get("licence_url") or None, page=s["page"])
    t = table().get(file, "")
    m = re.match(r"\[(.+?)\]\((https?://.+)\), (.+), (CC[^,]+|Public domain[^,]*)$", t)
    if not m:
        return None
    site, page, author, lic = m.groups()
    import urllib.parse
    title = urllib.parse.unquote(page.split("File:")[-1]).replace("_", " ")
    return dict(title=title, author=name_of(author.replace("&amp;", "&")), licence=lic, licence_url=None, page=page)


# What is to be seen, as looked at. Key: directory, or directory/file where one directory holds several films.
WHAT = {
    "backside-flip-gif": "Backside flip over a grate, small and dark; 19 pictures",
    "baker-3-not": "Crew film: gaps and stairs, small pictures, 15 a second. One rider lying on the ground and getting up",
    "belfort-skatepark": "Opening of a skatepark: speeches, crowd, a little riding far off",
    "brc-br4-promo": "Crew promo, street, 320x240. A tumble off a drop, a fall on to both hands, getting up. The copy on the site breaks off after about 66 s, though it says 152",
    "brc-go-film-skate-day": "Crew film of one day: parks and street, fisheye, a wallride",
    "brc-re-bruce": "One rider's clips: park, ledges, a kickflip down stairs",
    "brc-trial": "Colour test, black and white and red: indoors, ollies",
    "cruiser-board-tampere": "Feet on a cruiser board from above; no body in it",
    "da-phat": "Finnish crew's promo, street, fisheye: pushing, a nose manual, a ledge",
    "day-of-town-0022": "Mini ramp and ledges at a city festival, seen over the crowd",
    "day-of-town-0099": "The same festival: a grind along a ledge on a ramp, seen close",
    "dusters-cruiser-gif": "A cruiser board turning round on white; no rider",
    "freeride-slides": "Longboards downhill: powerslides seen from the front, close",
    "frontside-crook-gif": "Frontside crooked grind on a ledge; 31 pictures, 14 a second",
    "game-of-skate": "Two riders' game of SKATE on a flat drive: flips, 180s, shove-its, landings, falls; captions name the tricks",
    "gurl-skater": "Hippie jumps over rails, legs only",
    "high-ollie": "One high ollie over cones, camera turning along; titles before and after",
    "hippy-flip-on-arms": "Hippie jump over two people's arms, slowed down, against the light",
    "ilosaarirock-slalom": "Slalom round a park; riders small",
    "iso-villunen": "Skatepark in Tampere: a push and a carve up a bank, seen from the side",
    "jacky-wacky-flip-gif": "A flip trick over a kerb; 19 pictures shown two a second",
    "maner76-school/maner76-school-MOV-0032.mp4": "Phone film on a terrace: feet, shadows; little to be seen",
    "maner76-school/maner76-school-MOV-0033.mp4": "The same: a try, a step off the board, walking on",
    "maner76-school/maner76-school-MOV-0034.mp4": "The same: a sketchy landing, stepping off",
    "maner76-school/maner76-school-MOV-0035.mp4": "The same: two seconds of a rider standing",
    "maner76-school/maner76-school-MOV-0036-1-.mp4": "The same: standing easy, a try not landed",
    "maner76-school/maner76-school-MOV-0037-1-.mp4": "The same, from the side: a sketchy landing, a foot off",
    "maner76-school/maner76-school-MOV-0038.mp4": "The same, from behind: a varial kickflip landed",
    "mexico-flip-010": "A flip trick on flat as 5 photographs, shown 3 a second",
    "mexico-flip-040": "A flip trick on flat as 5 photographs, shown 3 a second",
    "mexico-flip-060": "A flip trick on flat as 6 photographs, shown 3 a second",
    "mexico-flip-070": "A flip trick on flat as 6 photographs, shown 2 a second",
    "mexico-flip-080": "A flip trick on flat as 6 photographs, shown 3 a second",
    "mexico-flip-090": "A flip trick on flat as 7 photographs, shown 2 a second",
    "mexico-flip-120a": "A flip trick on flat as 6 photographs, shown 3 a second",
    "mexico-ollie-030": "An ollie on flat as 6 photographs, shown 3 a second",
    "ollie-over-rail": "Ollies over a rail, black and white, fisheye, riders small",
    "parcur-mexico": "A bowl from far off; riders very small",
    "paris-electrique": "Electric longboard in Paris: long carves on flat, seen from behind and from the front",
    "polygoon-1978": "Newsreel: first Dutch skateboard track",
    "polygoon-1980-a": "Newsreel: contests, slalom, freestyle, half-pipe",
    "polygoon-1980-b": "The same newsreel, another copy",
    "riding-the-board-gif": "Legs on an electric longboard",
    "scion-skate-park": "Park clips, fisheye, 7 s",
    "skate-la-paz": "Portrait of riders in La Paz; little riding",
    "skate-park-practice-gif": "A jump off a ramp; 20 pictures",
    "skate-pilipinas-park": "Report on a park contest: interviews, some bowl riding at 60 fps",
    "spot-laneta": "Promo by night: ollies, a stair set; dark",
    "tokyo-burst-c-check": "Small copies of photographs that film `real/commons-tokyo-2023-c.webm` is made of, to check their order",
    "tokyo-burst-nishiya-3": "Photo burst, ten a second: Momiji Nishiya, heelflip down the stairs, sits down",
    "tokyo-burst-nishiya-5": "Photo burst, ten a second: Momiji Nishiya, heelflip down the stairs, falls",
    "tokyo-burst-oda-run": "Photo burst, ten a second: Yumeka Oda's run, with pauses: landings, 50-50, crooked grind, hands on her head",
    "tokyo-burst-russell-run": "Photo burst, ten a second: Cordano Russell's run, with pauses: kickflip to 50-50, grinds, 360 shove-it, heelflip, pushes, tailslide",
    "vans-shop-riot-2014": "Teaser: park riding, a boardslide on a rail seen close",
    "weekend-in-oregon": "Snowboarders' weekend: bowls, an air, lip tricks, a grind on coping; the rest is not skating",
}
FILM = (".webm", ".ogv", ".mpg", ".mpeg", ".mp4", ".mov", ".avi", ".gif")

README = """# Openly licensed clips

Collected {day} for tracking (`research/track/`). Motion taken from these may go into the game, only under their
licence, credited in `SOURCES.md` (`research/track/OPEN_SOURCES.md` has the lines to copy). Before each download the
item's own page was asked for its licence; anything but CC0, public domain, CC BY or CC BY-SA was refused. `source.json` in each folder keeps what the page said. `tools/track/fetch_open.py` and `fetch_bursts.py`
fetch everything again, `tools/track/open_sources.py` writes this file.

| File | Size, rate, length, mean volume | What it is | Source and licence |
|---|---|---|---|
{rows}

## Where this is thin

- No openly licensed film was found of: {missing}.
- Music, emblems and people are in these films. Only motion is taken from them; no picture and no sound of theirs is in the tracking files except the check sheets in `research/track/check/`.
- On the Internet Archive the licence is the one the uploader chose, nobody else has checked it. `brc-*` give no creator.
- `skate-pilipinas-park`: a work of the Philippine government; its tag warns that use for profit may need the agency's approval. Nothing was taken from it.
"""

NOTES = """- **BY-SA** (marked in the list of credits) asks that adaptations are shared under the same licence ("share-alike"). Whether a tracked motion curve is an adaptation of a film is a legal question I can't answer. To be safe keep BY-SA motion data under BY-SA and name it, or leave those cuts out: `credit.licence` in `moves.json` is there to filter by.
- **Internet Archive**: the licence is the uploader's own statement (`licenseurl` of the item). `brc-*` give no creator; name the title and the item.
- **PD-PhilippinesGov** (`skate-pilipinas-park`): use for profit may need the agency's approval. Not used.
- **PD-user-de** (`jacky-wacky-flip-gif`) and **PD-self** (`skate-park-practice-gif`): dedications by the makers. Not used.
- YouTube and Vimeo films on Commons carry the tag of somebody on Commons having checked the licence at the source (`LicenseReview`, `VimeoReview`, `YouTube CC-BY` in `licence_on_page` of `source.json`).
- **Names**: the photographer names the riders of the Tokyo pictures. None of this is an endorsement by them; CC BY does not give the right to use their names or likeness in the game.
- `tokyo-burst-c-check` was only used to see which photograph is where in film c."""


def who(c):
    """One line to print in the credits."""
    return f"\"{c['title']}\" by {c['author']}, {c['licence']}{', ' + c['licence_url'] if c['licence_url'] else ''}, {c['page']}"


def main():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import segio
    from poses import MISSING
    keys = sorted(d for d in os.listdir(os.path.join(CLIPS, "open")) if os.path.isdir(os.path.join(CLIPS, "open", d)))
    recs = [json.load(open(p)) for p in sorted(glob.glob(os.path.join(segio.OUT, "*.json")))]
    recs = [r for r in recs if "frames" in r and r["source"]["open_licence"]]
    used = {}
    for r in recs:
        f = r["source"]["file"].replace("refs/clips/", "")
        used.setdefault("open/" + f.split("/")[1] if f.startswith("open/") else f, []).append(r)
    # --- what is there
    rows, size = [], {}
    for k in keys:
        s, d = source(k), os.path.join(CLIPS, "open", k)
        films = sorted(f for f in os.listdir(d) if f.lower().endswith(FILM))
        last = f"[{s['site']}]({s['page']}), {name_of(s['author'])}, {words(s['licence'])}"
        size[k] = sum(os.path.getsize(os.path.join(d, f)) for f in os.listdir(d)) / 1e6
        if not films:
            import cv2
            ph = sorted(f for f in os.listdir(d) if f.endswith(".jpg"))
            h, w = cv2.imread(os.path.join(d, ph[0])).shape[:2]
            rows.append((k + "/", f"{len(ph)} photographs, {w}x{h}, no sound", WHAT[k], last))
        for f in films:
            rows.append((f"{k}/{f}", tech(probe(os.path.join(d, f))), WHAT.get(f"{k}/{f}") or WHAT[k], last))
            print(rows[-1][0], rows[-1][1], flush=True)
    day = max(source(k)["retrieved"] for k in keys)
    with open(os.path.join(CLIPS, "open", "README.md"), "w") as fo:
        fo.write(README.format(day=day, rows="\n".join(f"| `{a}` | {b} | {c} | {e} |" for a, b, c, e in rows), missing="; ".join(MISSING)))
    with open(os.path.join(segio.OUT, "open_sources.json"), "w") as fo:      # git leaves refs/clips out, so what the pages said is kept here too
        fo.write("{\n" + ",\n".join(f"{json.dumps(k)}: {json.dumps(source(k), ensure_ascii=False)}" for k in keys) + "\n}\n")
    # --- what was taken
    out = ["# Openly licensed footage: pages, authors, licences", "",
           f"Written by `tools/track/open_sources.py` from each download's `source.json` (what its page said on {day}; all of them together in `open_sources.json`) and the exported segments. "
           f"{len(recs)} open segments from {len(used)} films and bursts; {len(keys)} downloads, {sum(size.values()) / 1000:.1f} GB, in `refs/clips/open/`.", "",
           "## How the licences were checked", "",
           "- Wikimedia Commons: `tools/track/fetch_open.py` asks the file page itself (licence, author, licence templates in its text) and refuses anything but CC0, public domain, CC BY or CC BY-SA, then checks the file's SHA-1. Photo bursts: every single photograph's page was asked (`fetch_bursts.py`).",
           "- Internet Archive: the item's own record (`licenseurl`), then the file's MD5.",
           "- The films of the first round: rows of `refs/clips/README.md`.",
           "- No account, no YouTube, nothing with NC, ND or an unclear licence.", "",
           "## Whom to credit", "", "Every film or burst a segment was taken from, one line each. `credit` in every segment and in every cut of `moves.json` says the same. CC BY and BY-SA also ask to say what was changed: \"motion tracked from the film\".", ""]
    for f, rs in sorted(used.items()):
        out.append(f"- {who(rs[0]['source']['credit'])}" + (" **(share-alike)**" if "SA" in rs[0]["source"]["credit"]["licence"] else ""))
    out += ["", "## What was taken from what", "", "| footage | page | author | licence | segments (grade) |", "|---|---|---|---|---|"]
    segs = lambda rs: ", ".join(f"`{r['name']}` ({r['grade']})" for r in rs)                                   # noqa: E731
    for f, rs in sorted(used.items()):
        c = rs[0]["source"]["credit"]
        extra = ""
        if "photos" in (source(f.split("/")[1]) if f.startswith("open/") else {}):
            ph = source(f.split("/")[1])["photos"]
            n = sorted(int(x) for x in ph)
            extra = f" (every photograph has its own page, first [{n[0]:05d}]({ph[str(n[0])]['page']}), last [{n[-1]:05d}]({ph[str(n[-1])]['page']}))"
        out.append(f"| `{f}` | {c['page']}{extra} | {c['author']} | {c['licence']} | {segs(rs)} |")
    out += ["", "## Downloaded and looked at, nothing taken", "", "| footage | page | author | licence | what it is |", "|---|---|---|---|---|"]
    for k in keys:
        if "open/" + k not in used:
            s = source(k)
            out.append(f"| `open/{k}` | {s['page']} | {name_of(s['author'])} | {words(s['licence'])} | {WHAT[k]} |")
    out += ["", "## To keep in mind", "", NOTES, "", "## What was not found under an open licence", "", "- " + "\n- ".join(MISSING), ""]
    with open(os.path.join(segio.OUT, "OPEN_SOURCES.md"), "w") as fo:
        fo.write("\n".join(out))
    print(len(rows), "rows;", len(recs), "segments from", len(used), "films;", f"{sum(size.values()):.0f} MB")


if __name__ == "__main__":
    main()
