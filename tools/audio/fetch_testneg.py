#!/usr/bin/env python3
"""Fetch the non-skating real sounds used to test the listening model (FSD50K, CC0 / CC BY only).

Usage: .venv/bin/python -I tools/audio/fetch_testneg.py
Picks clips by their human-checked FSD50K labels (seeded, so the pick is repeatable) plus
near-confusers by title (roller skates, trolleys, suitcases, scooters, bowling, hammering).
Each goes to assets_src/audio/test_fsd50k/<id>/<id>.wav; list in work/audio/testneg.json.
These are for testing the listener only, never for the game.
"""
import csv, json, random, re, time
from pathlib import Path
import requests

ROOT = Path(__file__).resolve().parents[2]
IDX = ROOT / "assets_src/audio/_index_fsd50k"
OUT = ROOT / "assets_src/audio/test_fsd50k"
WANT = {"Hammer": 8, "Knock": 6, "Slam": 8, "Thump_and_thud": 8, "Wood": 8, "Drawer_open_or_close": 5,
        "Cupboard_open_or_close": 4, "Walk_and_footsteps": 8, "Bicycle": 8, "Train": 6, "Subway_and_metro_and_underground": 4,
        "Car_passing_by": 6, "Keys_jangling": 4, "Dishes_and_pots_and_pans": 4, "Applause": 4, "Cheering": 4,
        "Chatter": 4, "Wind": 4, "Rain": 4, "Stream": 4, "Gull_and_seagull": 3, "Sliding_door": 5, "Rattle": 4,
        "Sawing": 4, "Zipper_(clothing)": 3, "Power_tool": 4, "Motorcycle": 3, "Bus": 3, "Tick": 3, "Coin_(dropping)": 3,
        "Cutlery_and_silverware": 3, "Crack": 3, "Squeak": 4, "Run": 4, "Glass": 3, "Mechanical_fan": 2, "Doorbell": 2}
CONF = r"roller.?(skat|blad)|inline|suitcase|luggage|trolley|shopping cart|\bscooter\b|bowling|rolling (chair|office)|office chair|marble|hockey|wheelbarrow|castor|dolly|cart (roll|wheel)|basketball|plank"


def main():
    info = {}
    for s in ("dev", "eval"):
        for k, v in json.load(open(IDX / f"{s}_clips_info_FSD50K.json")).items():
            info[k] = (s, v)
    lab = {}
    for s in ("dev", "eval"):
        for r in csv.DictReader(open(IDX / f"gt_{s}.csv")):
            lab[r["fname"]] = r["labels"].split(",")
    ok = [k for k in lab if k in info and re.search(r"publicdomain/zero|licenses/by/", info[k][1].get("license", ""))
          and "Skateboard" not in lab[k] and not re.search(r"skate|longboard|ollie", json.dumps(info[k][1]), re.I)]
    rng = random.Random(20261125)
    pick = {}
    for L, n in WANT.items():
        c = sorted(k for k in ok if L in lab[k])
        rng.shuffle(c)
        for k in c[:n]:
            pick.setdefault(k, L)
    conf = sorted(k for k in ok if re.search(CONF, info[k][1].get("title", "") + " " + " ".join(info[k][1].get("tags", [])), re.I))
    rng.shuffle(conf)
    for k in conf[:40]:
        pick[k] = "confuser"
    S = requests.Session()
    S.headers["User-Agent"] = "sound-library-research/1.0"
    rows = []
    for i, (k, L) in enumerate(sorted(pick.items())):
        s, v = info[k]
        d = OUT / k
        f = d / f"{k}.wav"
        if not f.exists():
            d.mkdir(parents=True, exist_ok=True)
            u = f"https://huggingface.co/datasets/Fhrozen/FSD50k/resolve/main/clips/{s}/{k}.wav"
            for a in range(4):
                try:
                    r = S.get(u, timeout=60)
                    if r.status_code == 200 and r.content[:4] == b"RIFF":
                        f.write_bytes(r.content)
                        break
                except requests.RequestException:
                    pass
                time.sleep(3 * (a + 1))
            time.sleep(0.2)
        if f.exists():
            rows.append(dict(id=k, file=str(f.relative_to(ROOT)), why=L, labels=lab[k], title=v.get("title"),
                             licence=v.get("license"), user=v.get("uploader")))
        if i % 25 == 0:
            print(i, len(pick), k, L, v.get("title"), flush=True)
    json.dump(rows, open(ROOT / "work/audio/testneg.json", "w"), indent=1)
    print("have", len(rows))


main()
