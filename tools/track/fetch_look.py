#!/usr/bin/env python3
"""Fetch again the small copies of Internet Archive films that were looked through for tricks, into work/track/look/ITEM/.

  fetch_look.py [ITEM ...]     all, or the named ones (661 MB in all). Only for looking: what is used is fetched by fetch_open.py.

The films are thrown away to save disk. The file of the item with the checksum noted here is taken, so it is the very same picture."""
import hashlib
import json
import os
import sys
import time
import urllib.parse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import commons

DEST = os.path.join(commons.ROOT, "work", "track", "look")
LOOK = {                                        # item: (name it had here, md5)
    "3ollie": ("a.avi", "4952a36a6f38d0770aaa1c53544cb1c4"),
    "3set": ("a.mp4", "13b0e3ce0b224169426fc5af85e69696"),
    "A2D2Skate": ("a.mp4", "d7ac7974906262945a9178ccf06a3240"),
    "A2D2Skate_0": ("a.mp4", "abf583fc87a0e499c2c73066826768f3"),
    "BRCGoFilmSkateDay": ("a.mp4", "57078fa8ab74cf4ec8fe6271faa34701"),
    "BrianBourgeois_JustinHaworth_SeanMackenziePathfinders_0": ("a.mp4", "62e40b2bac5e999862a57862d9b2bbf9"),
    "ClementeSkateParkPsa": ("a.mp4", "cbdcf826fe05a5ac9b87bd329719008b"),
    "DanCallahanAGameofSKATE": ("a.mp4", "d9ef6dcf5b70f0387254cec32c22989b"),
    "DanHaukSkateboarding": ("a.mp4", "fe9ad18e5df22eb1400f88e3926507be"),
    "DustinWrightIOSS": ("a.mov", "92954c5a7cd0b2417bb6f20f81a89c31"),
    "Everyone_Does_Dallas": ("a.ogv", "9f00d91b73a363f3b53af6fb83099a78"),
    "HalfInfamousBaker3Not": ("a.mp4", "8c63934b5ea359a449510dade7f2f7f8"),
    "JonathanHarmsBablerdownhill_December2_2006": ("a.mp4", "145a3cc005a27098c446036769330415"),
    "JonathanHarmsCatYounggarageriding_May28_2007": ("a.mp4", "e291eda5eb72ce5f4f7dc3d8c0e16be1"),
    "KurabySkateScooterChampionship2011": ("a.ogv", "f37e50c91fc9162ffdaf54fbeee2644b"),
    "MOVE-SOUTHSECTIONquicktime": ("a.mp4", "37eb245ed1f6e45cd3422068a969f6d9"),
    "ReBruce": ("a.mp4", "b6f12ab8e2188ac8285bae922f4a4184"),
    "SamuelWaltonMypullingoffmyhighestollie": ("a.mp4", "08b66215a0533fa11b41145d6b81dfd4"),
    "TheNewflipcompanyIt_sTimeToSkate": ("a.ogv", "bda023b8ac02a976bc98c5002d262840"),
    "benandjoeskateordie___": ("a.m4v", "98ba51c8110a8641f04c4973fd808464"),
    "burden-of-dreams-remaster": ("a.mp4", "d8ecc54d71d04831327b00e457d91b11"),
    "curved-universe": ("a.mp4", "87adbdecd2fe8289cad31d9418a379da"),
    "daphatdaphatpromoDaPhat05mpeg": ("a.mp4", "845fa4071abcae9b7e339ad604696259"),
    "end-of-the-world_2020": ("a.mp4", "d741d9e25f36560ab651ebb30c464524"),
    "gagepresidioskate1": ("a.mp4", "d793571fe31bde22b2757b5d779d9ebf"),
    "newbskaters": ("a.mp4", "9c062dfc14f1f88c27bc7a583e914927"),
    "own-little-world-remaster": ("a.mp4", "133ca91f8a24406406146f4d2f7f9737"),
    "polpenasSpotlaneta": ("a.mp4", "5e71cd5440db3a0444a3196636eac292"),
    "skate-and-scoot-duo-ec3r": ("a.ogv", "5a15dba64a8db094b6d5dd8dc94e6fe4"),
    "skateboard_sense": ("a.mp4", "f6c1d67a26225cdd13e68f2185429e80"),
    "the-saudade-express": ("a.mp4", "ecaabd06049fec71cede04eed5388dd5"),
    "theotherbrcBR4PROMO": ("a.mp4", "c5b1c76faf41fe9248eb4ee0447c84da"),
    "tpdv0001": ("a.mov", "2cb85f423121fa98756a15a0aeb6a7b4"),
    "trialskatecolourcorrection": ("a.mov", "953fff4bb5dfab5118a7ac3c7a9858a7"),
}


def pick(files, md5):
    """Name of the item's file with that checksum, None if it has gone."""
    return next((f["name"] for f in files if f.get("md5") == md5), None)


def get(item):
    name, md5 = LOOK[item]
    out = os.path.join(DEST, item, name)
    if os.path.exists(out):
        return "there"
    n = pick(json.loads(commons.fetch("https://archive.org/metadata/" + item))["files"], md5)
    time.sleep(2)
    if n is None:
        return "GONE, no file of the item has that checksum"
    os.makedirs(os.path.dirname(out), exist_ok=True)
    size = commons.fetch(f"https://archive.org/download/{item}/{urllib.parse.quote(n)}", out)
    time.sleep(2)
    return f"{size / 1e6:.1f} MB" if hashlib.md5(open(out, "rb").read()).hexdigest() == md5 else "BAD CHECKSUM"


if __name__ == "__main__":
    for item in sys.argv[1:] or list(LOOK):
        try:
            print(item, "|", get(item), flush=True)
        except Exception as e:
            print(item, "| FAILED", repr(e)[:200], flush=True)
