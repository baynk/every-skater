"""Names and places: spawns, zone areas, named gaps, and the lines the smoke test skates. Plan space in, Godot space out."""
import numpy as np

import export
import geo
from layout import *
from zones.fishladder import PAR_N, SET_Y, SRUN, ZS
from zones.haulroad import GAPS as HAUL_GAPS
from zones.spillway import GATE_Y, SILL_Z


def gd(p):
    return [round(float(v), 4) for v in export.gd(np.array(p, float))]


def spawn(w, name, zone, x, y, z, dx, dy, speed=4.6, sid=None):
    """Somewhere to start from. A few millimetres off round numbers, so that no ray starts on the line two triangles share."""
    d = geo.unit((dx, dy))
    sid = sid or name.lower().replace(" ", "_")
    w.meta["spawns"].append({"id": sid, "name": name, "zone": zone, "pos": gd((x + 0.0137, y + 0.0093, z)), "dir": gd((d[0], d[1], 0.0)), "speed": speed})


def way(deg):
    """A heading as (dx, dy): 0 is east, 90 north."""
    return np.cos(np.radians(deg)), np.sin(np.radians(deg))


def box(x0, y0, z0, x1, y1, z1):
    return ((x0, y0, z0), (x1, y1, z1))


def gid(w, name):
    """Number of an obstacle by name; a name nobody built is a mistake, unless only some zones were built."""
    for g in w.groups:
        if g["name"] == name:
            return g["id"]
    if len(w.zones) >= 14:
        raise KeyError("no obstacle called %r" % name)
    return None


def add(w):
    # Every start leads somewhere: whoever only pushes meets the first thing within five seconds and no wall for ten (smoke.gd, "Starts lead somewhere").
    # straight on from here: beside Planter One, up and over the Weighbridge, off the rim and down the Slip
    spawn(w, "Headworks", "plaza", -34.0, 36.95, ZP, 1, 0, sid="start")
    spawn(w, "Head of the steps", "plaza", -22.0, 33.0, ZP, 0, -1)
    spawn(w, "The Wave", "plaza", -34.0, 47.6, ZP, 1, 0)
    spawn(w, "Basin rim", "basin", 29.0, 53.4, ZP, 0, -1)
    spawn(w, "Basin floor", "basin", 17.0, 42.5, ZB, 0, -1)
    # in by the west portal and over the rim of Pit One; the second from inside
    spawn(w, "West door", "forecourt", -10.0, -0.6, ZF, *way(18))
    spawn(w, "Turbine hall", "hall", 8.0, 2.0, ZF, *way(34))
    # down the roll-in, past Marble One, out by the west portal, over the terrace and down the draft bank
    spawn(w, "Control balcony", "hall", -2.5, 18.6, ZP, 0.2756, -0.9613)
    # down the middle draft bank into the channel, up the levee bank, and back up the draft bank into the hall
    spawn(w, "Terrace", "terrace", 17.0, -6.6, ZF, *way(-94))
    # between the pads and the stairs' foot to the retaining bank
    spawn(w, "Forecourt", "forecourt", -17.0, 6.5, ZF, *way(-174.5))
    # up the end of the Outfall South Wall, the levee bank and the river's parapet beyond it, and back into the channel
    spawn(w, "Outfall", "channel", 55.0, -28.7, ZC, *way(-159))
    # by the foot of the Landing Stage to the levee bank and over the first pier's foot
    spawn(w, "Channel west", "channel", -44.0, -26.9, ZC, *way(-17))
    spawn(w, "Crest", "spillway", 56.0, 51.0, ZP, 0, -1)
    # over the Outfall Hip (up the road there is nothing for 18 s but what stands beside it)
    spawn(w, "Foot of the haul road", "haulroad", 62.2, -10.5, ZC, *way(-114))
    spawn(w, "Head of the fish ladder", "fishladder", EEL_SPAWN[0], EEL_SPAWN[1], ZP, 0, -1)
    # up on to the Landing Stage, off it into the channel
    spawn(w, "Foot of the towpath", "fishladder", -49.0, -23.5, ZC, *way(-27.5))
    # out between the columns and down into the channel, to the pier
    spawn(w, "Undercroft", "terrace", 24.8, -2.6, Z_UC, *way(-89))
    # down the levee bank and over the pier, the works in front
    spawn(w, "Levee path", "outfall", 50.0, -34.6, ZL, *way(110))

    w.meta["zone_area"] = {
        "plaza": [(-36, 24), (-4, 24), (-4, 20), (10, 20), (10, 55), (0, 55), (0, 50.4), (-36, 50.4)],
        "doubleset": [(-36, SET_FOOT), (-4, SET_FOOT), (-4, 24), (-36, 24)],
        "forecourt": [(-37, FC_S), (-4, FC_S), (-4, SET_FOOT), (-37, SET_FOOT)],
        "basin": [(10, 27), (44, 27), (44, 22), (47, 22), (47, 55), (10, 55)],
        "penstocks": [(10, 20), (44, 20), (44, 27), (10, 27)],
        "hall": [(-4, -4), (44, -4), (44, 20), (-4, 20)],
        "terrace": [(-8, -10), (47, -10), (47, 22), (44, 22), (44, -4), (-8, -4)],
        "elbow": [(-36, -20), (-33, -20), (-33, -15.5), (-29, -12.9), (-8, -12.9), (-8, FC_S), (-36, FC_S)],
        "channel": [(X_W, EMB_FOOT), (60, EMB_FOOT), (60, -10), (-8, -10), (-8, FC_S), (-36, FC_S), (-36, -20), (X_W, -20)],
        "spillway": [(47, -10), (60, -10), (60, HAUL_N), (67, HAUL_N), (67, GATE_Y), (47, GATE_Y)],        # (as far as the gates)
        "haulroad": [(60, -14.3), (67, -14.3), (67, HAUL_N), (60, HAUL_N)],
        "outfall": [(X_W, LEVEE_S), (67, LEVEE_S), (67, -14.3), (60, -14.3), (60, EMB_FOOT), (X_W, EMB_FOOT)],
        "fishladder": [(X_W, -20), (-36, -20), (-36, 50), (X_W, 50)],
    }
    gaps(w)
    w.meta["gaps"] = [q for q in w.meta["gaps"] if None not in (q["from"] if isinstance(q["from"], list) else [q["from"]]) + (q["to"] if isinstance(q["to"], list) else [q["to"]])]
    zone_boxes(w)
    cameras(w)


def gaps(w):
    """Jumps with names. A landing reaches as far as a clean flight comes down (gaps.gd flies them all); a lip is an obstacle's
    number and not a box, because he leaves it anywhere along it. Stairs: the gap stands for the obstacle ("group")."""
    g = lambda n: gid(w, n)
    sx0, sx1 = SET_X0 + 0.5, SET_X1 - 0.5
    up = box(sx0, SET_TOP - 0.1, ZP - 0.2, sx1, SET_TOP + 3.0, ZP + 1.6)
    edge2 = box(sx0, LAND_Y1 - 0.1, ZLAND - 0.2, sx1, LAND_Y1 + 3.0, ZLAND + 1.6)
    w.gap("Upper Eight", up, box(sx0, LAND_Y1, ZLAND - 0.2, sx1, LAND_Y0 + 0.1, ZLAND + 1.2), g("Upper Eight"))
    w.gap("Lower Eight", edge2, box(sx0 - 3.0, 1.0, ZF - 0.2, sx1 + 3.0, SET_FOOT + 0.1, ZF + 1.2), g("Lower Eight"))
    for i, nm in enumerate(("One", "Two", "Three", "Four", "Five", "Six")):
        y, z0, z1 = SET_Y[i], ZS[i], ZS[i + 1]
        w.gap("Fish Steps " + nm, box(STEP_X0 + 0.2, y - 0.1, z0 - 0.2, STEP_X1, y + 3.0, z0 + 1.6),
              box(STEP_X0 + 0.2, y - SRUN - 7.0, z1 - 0.2, STEP_X1, y - SRUN + 0.1, z1 + 1.2), g("Fish Steps " + nm))
    # off the slip's rim past the middle of its slope: a tap comes down on the slope before that
    w.gap("Off the Slip", box(6.6, 34.6, ZP - 0.2, 8.4, 37.5, ZP + 1.6), box(14.8, 33.5, ZB - 0.2, 24.0, 38.6, ZB + 1.2))
    w.gap("Basin Seventeen", box(6.5, 38.0, ZP - 0.2, 10.1, 40.6, ZP + 1.6), box(14.6, 34.0, ZB - 0.2, 24.5, 43.5, ZB + 1.2), g("Basin Stairs"))
    w.gap("Balcony Sixteen", box(0.5, 13.0, ZP - 0.2, 4.1, 16.5, ZP + 1.6), box(8.2, 8.5, ZF - 0.2, 16.5, 19.4, ZF + 1.2), g("Balcony Sixteen"))
    w.gap("Balcony Drop", box(1.0, 10.8, ZP - 0.2, 4.1, 13.0, ZP + 1.6), box(1.0, 2.5, ZF - 0.2, 14.0, 12.9, ZF + 1.2))
    # from the ramp against the gauge pool's kerb to the other side of it
    w.gap("Over the Pool", box(-1.7, 41.6, ZP - 0.1, 0.6, 46.3, ZP + 1.6), box(6.1, 41.5, ZP - 0.1, 10.0, 47.0, ZP + 1.0))
    # off the crest's sill, far down the chute: whoever rolls off it is on the chute two metres before that, whoever taps at 6.6 m/s half a metre
    w.gap("Off the Sill", box(52.6, SILL_Y - 0.2, SILL_Z - 0.2, 59.4, 46.5, SILL_Z + 1.9), box(SP_X0 + 5.5, 26.0, ZC - 0.2, SP_X1, 36.2, 4.0))
    w.gap("Flip Gap", g("Flip Bucket"), [g("Flip Landing"), box(52.0, -12.0, ZC - 0.2, 61.2, -1.1, LIP_Z + 1.0)])
    # out of the pit by its spout, and 1.2 m of floor beyond the rim at least (a hop along the rim, out of a grind of its kerb, is none)
    w.gap("Spout Gap", g("Pit One Spout"), box(4.0, -9.8, ZF - 0.2, 30.0, 2.6, ZF + 0.8))
    e = box(12.15, -25.4, ZC - 0.2, 17.0, -17.2, ZC + 1.4)
    x = box(5.0, -25.4, ZC - 0.2, 9.85, -17.2, ZC + 1.4)
    weir = g("The Weir")
    w.gap("Over the Weir", e, box(1.5, -26.5, ZC - 0.2, 10.75, -16.2, ZC + 1.2), weir, over=weir)
    w.gap("Over the Weir", x, box(11.25, -26.5, ZC - 0.2, 20.5, -16.2, ZC + 1.2), weir, over=weir)
    w.gap("Basin Hip Transfer", g("Basin Shoulder"), [g("Basin Hip"), box(22.2, 44.0, ZB - 0.2, 34.0, 51.0, ZP - 0.1)], steep=True)
    w.gap("Basin Hip Transfer", g("Basin Hip"), [g("Basin Shoulder"), box(13.0, 40.0, ZB - 0.2, 21.2, 47.2, ZP - 0.1)], steep=True)
    w.gap("Outfall Hip Transfer", g("Outfall North Wall"), [g("Outfall East Wall"), box(50.0, -24.0, ZC - 0.2, 59.4, -15.9, ZL - 0.1)], steep=True)
    w.gap("Outfall Hip Transfer", g("Outfall East Wall"), [g("Outfall North Wall"), box(56.0, -16.9, ZC - 0.2, 66.0, -8.0, ZL - 0.1)], steep=True)
    for nm, x0 in (("West Headwall", PIPES[0]), ("East Headwall", PIPES[1])):
        w.gap("Headwall Drop", g(nm), box(x0 - 6.5, 27.0, ZB - 0.2, x0 + 6.5, 38.0, ZP - 0.4))
    w.gap("Parapet Drop", box(-37.0, 24.0, ZP - 0.2, -35.0, PAR_N - 0.1, ZP + 1.6), box(X_W + 0.1, -20.0, -0.2, STEP_X1, 33.4, 4.6))
    # a whole pop at the crest: over the bank and well out on the channel's floor (rolled, the bank takes him; a tap at 6.5 m/s falls half a metre short, the whole pop at 7 clears it by as much)
    w.gap("Off the Forecourt", box(-24.0, FC_S - 0.1, ZF - 0.2, -8.6, FC_S + 3.0, ZF + 1.6), box(-28.0, -26.0, -0.9, -5.6, -14.9, ZC + 1.5))
    w.gap("Elbow to the Steps", g("Elbow Deck"), box(X_W + 0.1, -20.4, -0.2, STEP_X1 - 0.02, 3.0, ZF - 0.4))
    for x0, x1 in ((SPLAY_X + 0.1, 8.2), (8.2, 20.2), (20.2, 32.2), (32.2, WALK_X1)):
        w.gap("Off the Terrace", box(x0, TER_S - 0.1, ZF - 0.2, x1, TER_S + 3.0, ZF + 1.6), box(x0 - 5.0, -26.0, -0.9, x1 + 5.0, TER_S - 0.3, ZC + 1.5))
    w.gap("Haul Road Drop", box(60.0, HAUL_GAPS[0][1], 3.6, 67.0, HAUL_GAPS[0][0], 6.6), [g("Spillway Chute"), box(SP_X0, 24.0, ZC - 0.2, SP_X1, SILL_Y - 0.2, ZP + 0.2)])
    w.gap("Haul Road Drop", box(60.0, HAUL_GAPS[1][1], 1.4, 67.0, HAUL_GAPS[1][0], 4.0), box(SP_X0, LIP_Y + 0.1, ZC - 0.2, SP_X1, 29.4, ZC + 1.5))


# what the sound and the score need to know about a place: how it echoes, and heights (plan z) it covers
ROOMS = {
    "plaza": ("yard", 4.0, 16.0), "doubleset": ("yard", 2.0, 12.0), "forecourt": ("yard", 1.8, 12.0), "basin": ("bowl", 2.0, 12.0), "penstocks": ("pipe", 2.0, 5.2),
    "hall": ("hall", -0.4, 17.5), "terrace": ("open", 2.2, 8.0), "channel": ("channel", -0.8, 12.0), "spillway": ("channel", -0.8, 12.0), "haulroad": ("open", -0.4, 12.0),
    "outfall": ("channel", -0.4, 12.0), "fishladder": ("yard", -0.4, 12.0), "elbow": ("channel", -0.4, 8.0), "bounds": ("open", -4.0, 30.0),
}


def zone_boxes(w):
    """Closed rooms as boxes (asked first, so that the undercroft is not the terrace above it), and a box and an echo for every zone."""
    def gbox(x0, y0, z0, x1, y1, z1):
        a, b = np.array(gd((x0, y0, z0))), np.array(gd((x1, y1, z1)))
        return [np.minimum(a, b).round(3).tolist(), np.maximum(a, b).round(3).tolist()]
    rooms = [("penstocks", "West penstock", "pipe", PIPES[0] - 1.7, 20.0, 2.0, PIPES[0] + 1.7, 27.0, 5.6),
             ("penstocks", "East penstock", "pipe", PIPES[1] - 1.7, 20.0, 2.0, PIPES[1] + 1.7, 27.0, 5.6),
             ("terrace", "Undercroft", "tunnel", UC_W, UC_S, -1.0, WALK_X1, UC_N, SOFFIT),
             ("hall", "Draft trench", "tunnel", P2[0] - 3.5, UC_N, -1.0, P2[0] + 3.5, 4.4, SOFFIT),
             ("hall", "Turbine hall", "hall", HX0, HY0, -0.4, HX1, HY1, 17.6)]
    w.meta["volumes"] = [{"zone": r[0], "name": r[1], "reverb": r[2], "box": gbox(*r[3:])} for r in rooms]
    w.meta["zone_info"] = {}
    for zone, (rev, z0, z1) in ROOMS.items():
        d = {"reverb": rev}
        if zone in w.meta["zone_area"]:
            P = np.array(w.meta["zone_area"][zone], float)
            d["box"] = gbox(P[:, 0].min(), P[:, 1].min(), z0, P[:, 0].max(), P[:, 1].max(), z1)
        w.meta["zone_info"][zone] = d


def cameras(w):
    """Slow moves for the title screen (plan space in, Godot space out)."""
    def cam(a, b, la, lb, secs=12.0, fov=48.0):
        w.meta.setdefault("title_cams", []).append({"pos": gd(a), "to": gd(b), "look": gd(la), "look_to": gd(lb), "secs": secs, "fov": fov})
    cam((-31.0, 28.5, 7.4), (-24.0, 30.0, 6.9), (-8.0, 43.0, 4.8), (-3.0, 43.0, 4.8))
    cam((12.5, 36.0, 3.7), (18.0, 35.0, 4.0), (33.0, 45.0, 3.0), (36.0, 42.0, 3.0))
    cam((1.5, -1.0, 4.2), (6.5, -1.6, 4.2), (29.0, 9.0, 3.2), (31.0, 8.0, 3.2))
    cam((-22.0, -18.5, 1.6), (-15.0, -17.0, 1.7), (18.0, -20.5, 1.8), (22.0, -20.0, 1.9))
    cam((54.5, -12.5, 2.2), (53.0, -15.0, 2.0), (54.5, 30.0, 3.2), (54.5, 32.0, 3.2))
    cam((-45.5, -25.0, 1.5), (-44.5, -22.5, 1.6), (-39.5, 10.0, 3.0), (-39.5, 14.0, 3.2))


EEL_SPAWN = (-39.22, 44.0)          # beside the rail: an ollie reaches it, and whoever does nothing rolls past
