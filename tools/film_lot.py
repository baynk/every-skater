#!/usr/bin/env python3
"""Film one move in the empty lot as a contact sheet.
  film_lot.py OUT.jpg --move ollie|kickflip|...|push --orbit 90 --frames 60 --every 2 --cols 6 --width 480 [--pre 0]
Needs a lot started with: play.py launch --godot --scene res://src/lot.tscn --state
"""
import argparse, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import play

MOVES = {
    # name: (place args, [(frame, key, down)...], first filmed frame)
    "ollie": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (86, "space", 0)]),
    "ollie_small": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (66, "space", 0)]),
    "kickflip": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (84, "space", 0), (87, "j", 1), (95, "j", 0)]),
    "heelflip": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (84, "space", 0), (86, "d", 1), (87, "j", 1), (95, "j", 0), (97, "d", 0)]),
    "treflip": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (84, "space", 0), (86, "a", 1), (86, "s", 1), (87, "j", 1), (95, "j", 0), (97, "a", 0), (97, "s", 0)]),
    "shove": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (84, "space", 0), (86, "s", 1), (87, "j", 1), (95, "j", 0), (97, "s", 0)]),
    "push": (("place", [6.0, 20.0, 2.0]), [(60, "w", 1)]),
    "manual": (("place", [6.0, 20.0, 6.0]), [(60, "l", 1), (120, "l", 0)]),
    "indy": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (86, "space", 0), (91, "k", 1), (118, "k", 0)]),
    "melon": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (86, "space", 0), (91, "a", 1), (93, "k", 1), (97, "a", 0), (122, "k", 0)]),
    "nosegrab": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (86, "space", 0), (91, "w", 1), (93, "k", 1), (97, "w", 0), (122, "k", 0)]),
    "tailgrab": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (86, "space", 0), (91, "s", 1), (93, "k", 1), (97, "s", 0), (122, "k", 0)]),
    "mute": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (86, "space", 0), (91, "d", 1), (91, "w", 1), (93, "k", 1), (97, "d", 0), (97, "w", 0), (122, "k", 0)]),
    "crail": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (86, "space", 0), (91, "a", 1), (91, "w", 1), (93, "k", 1), (97, "a", 0), (97, "w", 0), (122, "k", 0)]),
    "stale": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (86, "space", 0), (91, "a", 1), (91, "s", 1), (93, "k", 1), (97, "a", 0), (97, "s", 0), (122, "k", 0)]),
    "method": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (86, "space", 0), (91, "d", 1), (91, "s", 1), (93, "k", 1), (97, "d", 0), (97, "s", 0), (122, "k", 0)]),
    "fs180": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (86, "space", 0), (89, "e", 1), (112, "e", 0)]),
    "bs180": (("place", [6.0, 20.0, 6.0]), [(60, "space", 1), (86, "space", 0), (89, "q", 1), (112, "q", 0)]),
    "powerslide": (("place", [6.0, 20.0, 7.0]), [(60, "q", 1), (110, "q", 0)]),
    "revert": (("place", [6.0, 20.0, 7.0]), [(60, "q", 1), (65, "q", 0)]),
    "revert_r": (("place", [6.0, 20.0, 7.0]), [(60, "e", 1), (65, "e", 0)]),
    "carve": (("place", [6.0, 20.0, 6.0]), [(60, "d", 1), (110, "d", 0), (110, "a", 1), (170, "a", 0)]),
    "brake": (("place", [6.0, 20.0, 6.0]), [(60, "s", 1), (120, "s", 0)]),
    "grind": (("place_dir", [0.15, 4.0, 5.0, 6.0]), [(50, "space", 1), (72, "space", 0), (78, "l", 1), (200, "l", 0)]),
    "crook": (("place_dir", [0.15, 4.0, 5.0, 6.0]), [(50, "space", 1), (72, "space", 0), (78, "l", 1), (90, "w", 1), (90, "a", 1), (140, "w", 0), (140, "a", 0), (200, "l", 0)]),
    "smith": (("place_dir", [0.15, 4.0, 5.0, 6.0]), [(50, "space", 1), (72, "space", 0), (78, "l", 1), (90, "s", 1), (90, "d", 1), (140, "s", 0), (140, "d", 0), (200, "l", 0)]),
    "boardslide": (("place_dir", [0.15, 4.0, 5.0, 6.0]), [(50, "space", 1), (72, "space", 0), (78, "l", 1), (90, "d", 1), (140, "d", 0), (200, "l", 0)]),
    "tailslide": (("place_dir", [0.15, 4.0, 5.0, 6.0]), [(50, "space", 1), (72, "space", 0), (78, "l", 1), (90, "s", 1), (90, "a", 1), (140, "s", 0), (140, "a", 0), (200, "l", 0)]),
    "noseslide": (("place_dir", [0.15, 4.0, 5.0, 6.0]), [(50, "space", 1), (72, "space", 0), (78, "l", 1), (90, "w", 1), (90, "d", 1), (140, "w", 0), (140, "d", 0), (200, "l", 0)]),
    "nosegrind": (("place_dir", [0.15, 4.0, 5.0, 6.0]), [(50, "space", 1), (72, "space", 0), (78, "l", 1), (90, "w", 1), (140, "w", 0), (200, "l", 0)]),
    "five0": (("place_dir", [0.15, 4.0, 5.0, 6.0]), [(50, "space", 1), (72, "space", 0), (78, "l", 1), (90, "s", 1), (140, "s", 0), (200, "l", 0)]),
    "quarter": (("place", [4.0, -18.0, 8.5]), [(40, "w", 1), (60, "w", 0)]),
    "bail": (("place_dir", [0.15, 4.0, 5.0, 6.0]), []),
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--move", required=True)
    ap.add_argument("--orbit", type=float, default=90)
    ap.add_argument("--game", action="store_true")
    ap.add_argument("--dist", type=float, default=2.6)
    ap.add_argument("--height", type=float, default=0.6)
    ap.add_argument("--look", type=float, default=0.75)
    ap.add_argument("--fov", type=float, default=45)
    ap.add_argument("--start", type=int, default=84)
    ap.add_argument("--frames", type=int, default=72)
    ap.add_argument("--every", type=int, default=3)
    ap.add_argument("--cols", type=int, default=6)
    ap.add_argument("--width", type=int, default=480)
    a = ap.parse_args()
    g = play.Game()
    (meth, args), keys = MOVES[a.move]
    for k in ("space", "j", "k", "l", "q", "e", "w", "a", "s", "d", "shift"):
        g.key(k, False)
    if a.game:
        g.cmd(cmd="call", method="game_cam", args=[])
    else:
        g.cmd(cmd="call", method="orbit", args=[a.orbit, a.dist, a.height, a.look, a.fov])
    g.cmd(cmd="call", method=meth, args=args)
    f = 0
    ev = sorted(keys)
    # keys during the strip are not possible in one strip command, so film in pieces when needed
    cuts = [e for e in ev if e[0] >= a.start]
    for e in [x for x in ev if x[0] < a.start]:
        if e[0] > f:
            g.step(e[0] - f)
            f = e[0]
        g.key(e[1], bool(e[2]))
    if a.start > f:
        g.step(a.start - f)
        f = a.start
    g.cmd(cmd="filmkeys", keys=[[e[0] - a.start, e[1], bool(e[2])] for e in cuts])
    g.strip(a.out, a.frames, a.every, a.cols, a.width)
    for k in ("space", "j", "k", "l", "q", "e", "w", "a", "s", "d"):
        g.key(k, False)
    s = g.cmd(cmd="state")["state"]
    print([(e["e"], round(e["t"], 2)) for e in s["events"]][-8:])


main()
