"""How a board lies on an edge, from its own measures (tools/board/make_board.py): the tip with which the truck that went over stands on
the top, where the other end hangs, the roll of a 50-50, where nose and tail can lie. No game, no engine: geometry.

    .venv/bin/python tools/measure/board_lie.py            writes rounds/01/slides/real_lie.txt
"""
import math
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = (ROOT / "tools/board/make_board.py").read_text()


def const(name, default):
    m = re.search(r"^%s\s*=\s*([-+0-9.eE]+)" % name, SRC, re.M)
    return float(m.group(1)) if m else default


L2 = const("L2", 0.4075)
W2 = const("W2", 0.103)
TH = const("TH", 0.0105)
TOP = const("TOP", 0.100)
AXLE_Z = const("AXLE_Z", 0.19)
WR = const("WR", 0.027)
KICK0 = const("KICK0", 0.232)
KICK1 = const("KICK1", 0.272)
SLOPE = math.tan(math.radians(17.5))
UNDER = TOP - TH                   # underside of the deck over the wheels' bottoms
WX0, WX1 = 0.0705, 0.1025          # a wheel from its inner to its outer face
HANGER = [(0.0, 0.0173), (0.028, 0.0170), (0.045, 0.0187), (0.060, 0.0197), (0.0665, 0.0220)]
BASE = (0.1505, 0.2295, 0.0785)    # baseplate: from, to along the board, its underside
CUP = (0.2275, 0.0645)             # pivot cup: furthest out, lowest


def rise(z):
    w = KICK1 - KICK0
    t = min(max((abs(z) - KICK0) / w, 0.0), 1.0)
    return SLOPE * (w * t ** 3 * (1 - 0.5 * t) + max(abs(z) - KICK1, 0.0))


def solve(f, a, b):
    fa = f(a)
    for _ in range(80):
        m = 0.5 * (a + b)
        fm = f(m)
        if (fm > 0) == (fa > 0):
            a, fa = m, fm
        else:
            b = m
    return 0.5 * (a + b)


def across(c):
    """Deck across a wide ledge, the corner c from the middle towards the truck outside: (tip in degrees, how high the outer wheels'
    bottoms, the outer axle and the outer end hang under the edge)."""
    f = lambda th: (AXLE_Z + c) * math.sin(th) - (UNDER - WR) * math.cos(th) - WR
    th = solve(f, 0.0, 1.2)
    low = -(AXLE_Z - c) * math.sin(th) - (UNDER - WR) * math.cos(th) - WR
    axle = low + WR
    end = -(L2 - c) * math.sin(th) + rise(L2) * math.cos(th)
    return math.degrees(th), low, axle, end


def hanger_bottom(x):
    x = abs(x)
    for (a, ya), (b, yb) in zip(HANGER, HANGER[1:]):
        if x <= b:
            return ya + (yb - ya) * (x - a) / (b - a)
    return HANGER[-1][1]


def roll5050(d):
    """Roll with the inner wheels on the top and the hanger on the corner, the corner d from the truck's middle to the outside."""
    best = 0.0
    for wx, wy in ((WX0, 0.0022), (WX0 + 0.0055 + 0.0025, 0.0)):      # (the wheel's rounded inner edge)
        best = max(best, math.degrees(math.atan2(hanger_bottom(d) - wy, d + wx)))
    return best


def main(out):
    p = []
    p.append("HOW THE BOARD LIES, from its measures (tools/measure/board_lie.py). Metres and degrees.")
    p.append("underside of the deck over the wheels' bottoms %.4f, hanger %.4f (middle) to %.4f (at the wheel)" % (UNDER, HANGER[0][1], HANGER[-1][1]))
    p.append("")
    p.append("DECK ACROSS A WIDE LEDGE (boardslide, lipslide): underside on the corner, the wheels that went over on the top")
    p.append("  corner from the middle   tip      outer wheels under the edge   outer axle   outer end")
    for c in (0.0, 0.02, 0.04, 0.06, 0.08, 0.10, 0.12, 0.14):
        t, low, axle, end = across(c)
        p.append("  %.2f                     %4.1f     %.3f                         %.3f        %.3f" % (c, t, -low, -axle, -end))
    p.append("  (turned less than square the wheels' width counts too; the numbers are for the middle of the wheel)")
    p.append("")
    p.append("DECK ACROSS A BAR OR A THIN WALL: flat, both trucks hang; room between the baseplates %.3f, between the wheels %.3f, between the" % (2 * BASE[0], 2 * (AXLE_Z - WR)))
    p.append("  hangers' fronts about %.3f. A wall wider than that takes the truck's plates on its top: from %.2f m on it is a ledge." % (2 * (AXLE_Z - 0.018), 2 * BASE[0]))
    p.append("")
    p.append("50-50 ON A LEDGE: inner wheels on the top, hanger on the corner")
    p.append("  corner outside the truck's middle   roll   outer wheels under the edge   inner face of the outer wheel outside the face")
    for d in (0.0, 0.02, 0.03, 0.04, 0.05, 0.06):
        r = roll5050(d)
        a = math.radians(r)
        low = -(WX1 - d) * math.sin(a) - hanger_bottom(d) * math.cos(a)
        p.append("  %.2f                                %4.1f   %.3f                         %.3f" % (d, r, -low, (WX0 - d) * math.cos(a)))
    p.append("")
    p.append("NOSE AND TAIL ON THE TOP: the truck outside against the face")
    p.append("  the baseplate ends %.4f from the middle, the kick begins at %.3f: a corner can lie at %.3f to %.3f with the deck level" % (BASE[1], KICK0, BASE[1] + 0.003, KICK0 + 0.012))
    for z in (0.235, 0.245, 0.258, 0.272, 0.31, 0.36):
        a = math.atan(SLOPE * min(max((z - KICK0) / (KICK1 - KICK0), 0), 1) ** 2 * (3 - 2 * min(max((z - KICK0) / (KICK1 - KICK0), 0), 1)))
        p.append("  at %.3f the underside is %.4f over the wheels' bottoms, %.4f higher than in the middle, and rises at %4.1f degrees" % (z, UNDER + rise(z), rise(z), math.degrees(a)))
    p.append("")
    p.append("ONE TRUCK BESIDE THE EDGE (smith: outside; feeble: over the far side), the other on it")
    for name, half in (("ledge, corner 0.02 from the back truck's middle", 0.0), ("round bar 0.056", 0.028), ("flat bar 0.09", 0.045)):
        back = 0.02 if half == 0.0 else 0.0
        need = WX1 + 0.002 + half + (back if half == 0.0 else 0.0)
        p.append("  %-50s the front truck's middle %.3f m outside the back one's: yaw at least %4.1f degrees" % (name, need, math.degrees(math.asin(need / (2 * AXLE_Z)))))
    p.append("")
    p.append("CROOK: front truck on the corner, nose over the top: the tip of the nose touches the top at a pitch of")
    for z in (0.30, 0.36, L2):
        p.append("  %4.1f degrees (at %.3f)" % (math.degrees(math.atan2(UNDER + rise(z) - 0.0175, z - AXLE_Z)), z))
    txt = "\n".join(p) + "\n"
    pathlib.Path(out).write_text(txt)
    print(txt)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ROOT / "rounds/01/slides/real_lie.txt")
