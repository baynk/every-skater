#!/usr/bin/env python3
"""beside.py OURS.json OUT.jpg MOVE[:SEGMENT] ...   our trick and a tracked person's, one under the other, at the same moments.

OURS.json: what game's stick dump wrote (tests/_stick2.gd; joints in the tracked people's frame: the deck's middle, X travel, Y up, Z right of it).
A row of the picture is one body seen from one side: `side` (from his toe side: travel to the right) or `ahead` (from in front of him).
The moments: the person's own events (pop, catch, touchdown ...) and the same events of ours; between them the same share of the time.
"""
import json
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TRACK = os.path.join(ROOT, "research", "track")
S, W, H = 92, 138, 205
OURS = [("HIPS", "NECK", (60, 60, 60), 7), ("LUL", "LLL", (40, 70, 140), 6), ("LLL", "LF", (40, 70, 140), 6), ("RUL", "RLL", (90, 130, 200), 6), ("RLL", "RF", (90, 130, 200), 6),
        ("LUA", "LLA", (190, 60, 40), 5), ("LLA", "LH", (230, 120, 40), 5), ("RUA", "RLA", (120, 40, 120), 5), ("RLA", "RH", (190, 90, 190), 5), ("LUA", "RUA", (60, 60, 60), 4),
        ("LUL", "RUL", (60, 60, 60), 4), ("B0", "B1", (0, 0, 0), 5)]
NAMES = {"HIPS": "pelvis", "NECK": "neck", "HEAD": "head", "LUA": "shoulder_l", "LLA": "elbow_l", "LH": "wrist_l", "RUA": "shoulder_r", "RLA": "elbow_r", "RH": "wrist_r",
         "LUL": "hip_l", "LLL": "knee_l", "LF": "ankle_l", "RUL": "hip_r", "RLL": "knee_r", "RF": "ankle_r"}
# our move: the tracked move, and which of our events answer which of theirs
MOVES = {
    "kickflip": ("kickflip", "kickflip_c"), "heelflip": ("heelflip", "pa2_flip"), "treflip": ("tre_flip", "gos_tre"), "shove": ("shoveit", "shoveit_c"), "indy flat": ("grab", "gos_indy"),
    "ollie 0.40": ("ollie", "ollie_c2"), "5050": ("fifty_fifty", "ele_rail_ollie"), "5-0": ("five_o", "ore_red"), "nose": ("nosegrind", "tok_c_grind"), "crook": ("crooked", "oda_crook"),
    "feeble": ("feeble", "tok_a"), "board": ("boardslide", "may_boardslide"), "tailslide": ("tailslide", "ele_tailslide"), "noseslide": ("noseslide", "pa2_fsnose"), "smith": ("five_o", "ore_red"),
    "lip": ("boardslide", "may_boardslide2"),
}
AIR = ["crouch", "pop", "pop+.33", "apex", "pop+.75", "touch", "touch+.12", "touch+.30", "touch+.50"]
GRIND = ["pop", "apex", "lock", "lock+.15", "lock+.35", "mid", "off-.10", "off", "touch"]


def person(move, seg):
    cuts = json.load(open(os.path.join(TRACK, "moves.json")))["moves"][move]
    c = [x for x in cuts if x["segment"] == seg][0]
    s = json.load(open(os.path.join(TRACK, seg + ".json")))
    fr = []
    for f in s["frames"]:
        d = {"t": f["t"] - c["t0"]}
        for a, b in NAMES.items():
            d[a] = f["joints"][b]
        if f.get("board"):
            d["B0"], d["B1"] = f["board"]["tail"], f["board"]["nose"]
        fr.append(d)
    return fr, c["events"], bool(c.get("open"))


def near(fr, t):
    return min(fr, key=lambda f: abs(f["t"] - t))


def when(tag, ev):
    """The time of a moment in these events, or None."""
    p, d = ev.get("pop"), ev.get("touchdown", ev.get("touch"))
    lock = ev.get("lock_in", ev.get("coping", ev.get("slide")))
    off = ev.get("off")
    if tag == "crouch":
        return ev.get("crouch_low", None if p is None else p - 0.15) if p is not None else None
    if tag == "pop":
        return p
    if tag == "apex":
        return ev.get("apex", (p + (d if lock is None else lock)) / 2.0 if p is not None and (d or lock) else None)
    if tag.startswith("pop+") and p is not None and d is not None:
        return p + float(tag[4:]) * (d - p)
    if tag.startswith("touch"):
        return None if d is None else d + float(tag[5:] or 0)
    if tag == "mid" and lock is not None and off is not None:
        return (lock + off) / 2.0
    if tag.startswith("lock") and lock is not None:
        return lock + float(tag[4:] or 0)
    if tag.startswith("off") and off is not None:
        return off + float(tag[3:] or 0)
    return None


def draw(d, f, i, j, view, tag):
    hy = f["HIPS"][1]
    cx = f["HIPS"][0] if view == 0 else f["HIPS"][2]

    def P(q):
        # side: from his toe side (a regular rider's chest), travel to the right; ahead: from in front of him, his toe side to the left
        x = (q[0] if view == 0 else -q[2]) - (cx if view == 0 else -f["HIPS"][2])
        return (i * W + W / 2 + x * S, j * H + 100 - (q[1] - hy) * S)
    for a, b, c, w in OURS:
        if a in f and b in f:
            d.line([P(f[a]), P(f[b])], fill=c, width=w)
    h = P(f["HEAD"])
    d.ellipse([h[0] - 9, h[1] - 17, h[0] + 9, h[1] + 3], outline=(0, 0, 0), width=2)
    d.text((i * W + 4, j * H + 2), tag, fill=(0, 0, 0))


def main(a):
    ours = json.load(open(a[0]))
    rows = []
    for m in a[2:]:
        m, _, seg = m.partition(":")
        tr, s = MOVES[m]
        s = seg or s
        fr, ev, _o = person(tr, s)
        mine = ours[m]
        tags = GRIND if "lock_in" in mine["ev"] else AIR
        e2 = dict(mine["ev"])
        e2["touchdown"] = e2.get("touch")
        for view in (0, 1):
            for who, f, e in (("ours " + m, mine["fr"], e2), (s, fr, ev)):
                r = []
                for t in tags:
                    w = when(t, e)
                    if w is None or w < f[0]["t"] - 0.08 or w > f[-1]["t"] + 0.08:
                        r.append(None)
                    else:
                        r.append((near(f, w), "%s" % t))
                rows.append((who, view, r))
    n = max(len(r[2]) for r in rows)
    im = Image.new("RGB", (n * W, len(rows) * H), (226, 229, 233))
    d = ImageDraw.Draw(im)
    for j, (who, view, r) in enumerate(rows):
        if who.startswith("ours"):
            d.rectangle([0, j * H, n * W, j * H + H - 1], fill=(214, 226, 214))
        for i, x in enumerate(r):
            if x:
                draw(d, x[0], i, j, view, x[1])
        d.text((4, j * H + H - 14), "%s, %s" % (who, ("side", "ahead")[view]), fill=(160, 0, 0))
    im.save(a[1], quality=88)


if __name__ == "__main__":
    main(sys.argv[1:])
