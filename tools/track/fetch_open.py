#!/usr/bin/env python3
"""Fetch openly licensed skateboarding footage, each item into its own new directory refs/clips/open/KEY/.

  fetch_open.py [KEY ...]      all, or the named ones. Files already there (and whole) are skipped.

Before anything is downloaded the item's own page is asked for its licence; anything but CC0, public domain, CC BY or CC BY-SA
is refused. What the page said is kept in source.json beside the file, with the checksum the site gives, which must match."""
import datetime
import hashlib
import html
import json
import os
import re
import sys
import time
import urllib.parse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import commons

ROOT = commons.ROOT
DEST = os.path.join(ROOT, "refs", "clips", "open")
IA_OK = re.compile(r"creativecommons\.org/(licenses/by(-sa)?/|publicdomain/(zero|mark)/|licenses/publicdomain/)")


def C(title, **k):
    return dict(site="commons", title="File:" + title, **k)


def A(item, *files, **k):
    return dict(site="archive", item=item, files=list(files), **k)


SOURCES = {
    # --- Wikimedia Commons, single films
    "mexico-flip-010": C("Skateboarding at Mexico City - Flip - 010.webm"),
    "mexico-flip-040": C("Skateboarding at Mexico City - Flip - 040.webm"),
    "mexico-flip-060": C("Skateboarding at Mexico City - Flip - 060.webm"),
    "mexico-flip-070": C("Skateboarding at Mexico City - Flip - 070.webm"),
    "mexico-flip-080": C("Skateboarding at Mexico City - Flip - 080.webm"),
    "mexico-flip-090": C("Skateboarding at Mexico City - Flip - 090.webm"),
    "mexico-flip-120a": C("Skateboarding at Mexico City - Flip - 120a.webm"),
    "mexico-ollie-030": C("Skateboarding at Mexico City - Ollie - 030.webm"),
    "freeride-slides": C("Freeride Skateboarding & Downhill Slides.webm"),
    "weekend-in-oregon": C("A Weekend In Oregon.webm"),
    "gurl-skater": C("Gurl skater.webm"),
    "hippy-flip-on-arms": C("Hippy Flip on arms.webm"),
    "cruiser-board-tampere": C("Cruiser Board, Santaharjuntie 38, Tampere, in April 27, 2018.webm"),
    "iso-villunen": C("Iso-Villunen Skatepark, Tampere, Finland.webm"),
    "day-of-town-0022": C("Day of the Town (2017-09-09) - Skateboarding - 0022.webm"),
    "day-of-town-0099": C("Day of the Town (2017-09-09) - Skateboarding - 0099.webm"),
    "ilosaarirock-slalom": C("Ilosaarirock Skateboarding Competition- Slalom.webm"),
    "skate-la-paz": C("Skate la paz.webm"),
    "parcur-mexico": C("Personas patinando en PARCUR.webm"),
    "vans-shop-riot-2014": C("Vans Shop Riot 2014 - Czech Rep. & Slovakia - Teaser.webm"),
    "ollie-over-rail": C("Ollie over rail, by Mark Donoher.ogv"),
    "scion-skate-park": C("A day skating at Scion Skate Park in Lewisville, Texas.ogv"),
    "polygoon-1980-a": C("Skateboard-wedstrijden-527161.ogv"),
    "polygoon-1980-b": C("Skateboardwedstrijden Weeknummer 80-21 - Open Beelden - 55958.ogv"),
    "polygoon-1978": C("Eerste Nederlandse skateboardbaan geopend-32750.ogv"),
    "paris-electrique": C("Paris en skateboard électrique - Vimeo.webm"),
    "skate-pilipinas-park": C("Skate Pilipinas’ National Park Competition - 24 August 2024.webm"),
    "backside-flip-gif": C("Backsideflip.gif"),
    "frontside-crook-gif": C("Frontside crook.gif"),
    "jacky-wacky-flip-gif": C("Thomas Dreschler - Jacky Wacky Flip.gif"),
    "skate-park-practice-gif": C("Skate-Park-Practice.gif"),
    "riding-the-board-gif": C("Riding the board.gif"),
    "dusters-cruiser-gif": C("Dusters Endless Summer cruiser.gif"),
    # --- Internet Archive, put there by the people who made them
    "belfort-skatepark": A("2025-03-15-inaug-skatepark-belfort", "2025-03-15_InaugSkatepark-Belfort.mp4"),
    "game-of-skate": A("DanCallahanAGameofSKATE", "Game_of_Skate.mpg"),
    "da-phat": A("daphatdaphatpromoDaPhat05mpeg", "DaPhat05.mpeg"),
    "brc-go-film-skate-day": A("BRCGoFilmSkateDay", "Go_Film_Skate_Day_07.mov"),
    "brc-re-bruce": A("ReBruce", "ReBruce_Streaming.mov"),
    "brc-br4-promo": A("theotherbrcBR4PROMO", "PROMO.mov"),
    "brc-trial": A("trialskatecolourcorrection", "trial_colour_correct.mov"),
    "high-ollie": A("SamuelWaltonMypullingoffmyhighestollie", "Highest_ollie_fin.avi"),
    "baker-3-not": A("HalfInfamousBaker3Not", "bakernot1.mov"),
    "spot-laneta": A("polpenasSpotlaneta", "MASTERFINALhdskateMPEG4.mp4"),
    "maner76-school": A("mov-0036-1"),
}


def clean(h):
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", str(h or "")))).strip()


def from_commons(key, s):
    i = commons.info([s["title"]])[s["title"]]
    if not commons.allowed(i["licence"]):
        return f"REFUSED, the page says {i['licence']!r}"
    d = os.path.join(DEST, key)
    out = os.path.join(d, key + os.path.splitext(urllib.parse.unquote(i["url"]))[1].lower())
    os.makedirs(d, exist_ok=True)
    if not os.path.exists(out):
        commons.fetch(i["url"], out)
        time.sleep(commons.GAP)
    if hashlib.sha1(open(out, "rb").read()).hexdigest() != i["sha1"]:
        return "BAD CHECKSUM"
    text, cats = commons.wikitext(s["title"])
    tags = sorted(set(re.findall(r"\{\{\s*((?:self\|)?(?:cc-|PD-|cc0|LicenseReview|license ?review|YouTube CC|FlickrVerified|Vimeo|VimeoReview|Open ?Beelden|PermissionOTRS|PermissionTicket)[^{}]*)\}\}", text, re.I)))
    json.dump(dict(site="Wikimedia Commons", page=i["page"], title=s["title"], file=os.path.basename(out), author=i["user"] if i["author"].lower() in ("", "own work") else i["author"],
                   licence=i["licence"], licence_url=i["licence_url"], licence_on_page=tags, date=i["date"], about=i["about"], size=i["size"], sha1=i["sha1"],
                   retrieved=datetime.date.today().isoformat()), open(os.path.join(d, "source.json"), "w"), indent=1, ensure_ascii=False)
    return f"{i['size'] / 1e6:.1f} MB, {i['licence']}"


def from_archive(key, s):
    m = json.loads(commons.fetch("https://archive.org/metadata/" + s["item"]))
    time.sleep(2)
    md = m["metadata"]
    lic = md.get("licenseurl", "")
    if not IA_OK.search(lic):
        return f"REFUSED, the page says {lic!r}"
    d = os.path.join(DEST, key)
    os.makedirs(d, exist_ok=True)
    byname = {f["name"]: f for f in m["files"]}
    names = s["files"] or [n for n, f in byname.items() if f.get("source") == "original" and re.search(r"\.(mp4|mov|avi|mpg|mpeg|m4v)$", n, re.I)]
    got = []
    for n in names:
        f = byname[n]
        out = os.path.join(d, key + ("" if len(names) == 1 else "-" + re.sub(r"[^A-Za-z0-9]+", "-", os.path.splitext(n)[0])) + os.path.splitext(n)[1].lower())
        if not os.path.exists(out):
            commons.fetch(f"https://archive.org/download/{s['item']}/{urllib.parse.quote(n)}", out)
            time.sleep(2)
        if hashlib.md5(open(out, "rb").read()).hexdigest() != f["md5"]:
            return f"BAD CHECKSUM {n}"
        got.append(dict(file=os.path.basename(out), original_name=n, size=int(f["size"]), md5=f["md5"]))
    json.dump(dict(site="Internet Archive", page="https://archive.org/details/" + s["item"], title=clean(md.get("title")), files=got,
                   author=clean(md.get("creator")) or "(no creator given; see the item page)", uploader_is_author=s.get("own", None), licence=re.sub(r"^https?://", "", lic), licence_url=lic, date=md.get("date") or md.get("publicdate"),
                   about=clean(md.get("description"))[:500], retrieved=datetime.date.today().isoformat()), open(os.path.join(d, "source.json"), "w"), indent=1, ensure_ascii=False)
    return f"{sum(g['size'] for g in got) / 1e6:.1f} MB, {lic}"


if __name__ == "__main__":
    for key in sys.argv[1:] or list(SOURCES):
        s = SOURCES[key]
        try:
            print(key, "|", (from_commons if s["site"] == "commons" else from_archive)(key, s), flush=True)
        except Exception as e:
            print(key, "| FAILED", repr(e)[:200], flush=True)
