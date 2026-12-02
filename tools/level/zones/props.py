"""Things that stand about: pallets, drums, baulks, a hut, a van. Each is a solid box or cylinder in the material slot `prop`, listed in meta.json under
`props`; the art leaves these faces out and puts a model of the same size there (tools/art/things.py). Each belongs to the zone it stands in.

at: middle of the foot (plan x, y, and the height it stands on). size: width, height, depth as the game has them (x, up, z), before the turn by yaw.
spot: what may be skated on it has a number; the rest has only a name. They stand a little way into the ground.
Drums that touch are drawn one by one, but are solid as if a band went round them all: no wheel gets between two of them.
What stands at the boundary wall stands against it or a metre and a half off it: no slot that a board fits in and a man does not."""
import math

import export
import geo
from layout import *

IN = 0.06
BARRIER_Y = (-8.4, -10.4, -12.4)                # end to end: six metres of one ledge
DRUM = (0.58, 0.88, 0.58)


def things():
    out = []

    def put(name, kind, zone, at, size, yaw=0, shape="box", axis=None, spot=None, surf="wood", edge=False, named=None):
        out.append(dict(name=name, kind=kind, zone=zone, at=at, size=size, yaw=yaw, shape=shape, axis=axis, spot=spot, surf=surf, edge=edge, named=named or name))
    put("Pallets", "pallets", "forecourt", (-35.2, 7.5, ZF), (1.20, 0.43, 0.80), spot="pad", edge=True)
    a = DRUM[0] / 2 - 0.002                     # they touch: no slit between them, and half a metre and more to the walls
    for n, (x, y) in zip(("One", "Two", "Three", "Four"), ((-a, a), (a, a), (-a, -a), (a, -a))):
        put("Yard Drum " + n, "drums", "forecourt", (-5.15 + x, 4.4 + y, ZF), DRUM, shape="cyl", surf="steel", named="Yard Drums")
    put("Cable Drum", "cable_drum", "forecourt", (-34.6, -6.9, ZF), (1.00, 1.80, 1.80), shape="cyl", axis="x")
    put("Timber Stack", "timber", "basin", (16.0, 54.45, ZP), (1.10, 0.70, 3.60), yaw=90, spot="ledge", edge=True)
    put("Works Hut", "hut", "plaza", (1.2, 53.0, ZP), (2.40, 2.60, 4.00), surf="steel")
    for n, y in zip(("One", "Two", "Three"), BARRIER_Y):
        put("Barrier " + n, "barrier", "haulroad", (65.2, y, ZC), (2.00, 0.82, 0.60), yaw=90, spot="ledge", surf="concrete", edge=True, named="Road Barriers")
    for n, y, h in (("One", 45.0, 0.0), ("Two", 46.0, 0.0), ("Three", 45.5, math.sqrt(0.75))):
        put("Pipe " + n, "pipes", "fishladder", (-50.6, y, ZP + h), (1.80, 1.00, 1.00), shape="cyl", axis="x", surf="concrete", named="Pipe Stack")
    put("Stoplogs", "stoplogs", "terrace", (-7.2, -5.4, Z_UC), (0.60, 0.44, 3.00), spot="ledge", edge=True)          # (2.41 m of air over its edge)
    put("Bin West", "bin", "plaza", (-31.9, 32.4, ZP), (0.50, 0.80, 0.50), shape="cyl", surf="steel")
    put("Bin East", "bin", "plaza", (6.2, 30.6, ZP), (0.50, 0.80, 0.50), shape="cyl", surf="steel")
    put("Works Van", "van", "fishladder", (-49.2, 49.05, ZP), (4.60, 2.10, 1.90), surf="steel")                  # in the corner, against both walls
    put("Crates", "crates", "hall", (42.6, 18.2, ZF), (1.80, 0.43, 0.90), spot="pad", edge=True)          # (they were 0.90 m high: in 264 hours of skating nobody landed on them)
    for n, (x, y) in zip(("One", "Two", "Three"), ((-a, -a / math.sqrt(3)), (a, -a / math.sqrt(3)), (0.0, 2 * a / math.sqrt(3)))):
        put("Hall Drum " + n, "drums", "hall", (42.3 + x, -2.4 + y, ZF), DRUM, shape="cyl", surf="steel", named="Hall Drums")
    put("Switch Cabinet", "cabinet", "hall", (34.4, 19.175, ZF), (1.20, 1.60, 0.45), surf="steel")
    return out


def build(w):
    w.meta["props"] = []
    groups = {}
    for q in things():
        if q["kind"] == "drums":
            groups.setdefault((q["zone"], q["named"]), []).append(q)
    for (zone, named), qs in groups.items():
        if zone in w.zones:
            x = np.array([q["at"][:2] for q in qs])
            with w.zones[zone].named(named):
                w.zones[zone].prism(band(x, DRUM[0] / 2), qs[0]["at"][2] - IN, qs[0]["at"][2] + DRUM[1], "prop", bevel=0.0, corner_r=0.0, surf=qs[0]["surf"], noedge=True, vis=False)
    for q in things():
        if q["zone"] not in w.zones:                                 # (only some zones are being built)
            continue
        z = w.zones[q["zone"]]
        with (z.spot(q["named"], q["spot"]) if q["spot"] else z.named(q["named"])):
            solid(z, q)
        d = {"name": q["name"], "kind": q["kind"], "shape": q["shape"], "pos": [round(float(v), 4) for v in export.gd(np.array(q["at"], float))], "yaw": q["yaw"], "size": list(q["size"])}
        if q["axis"]:
            d["axis"] = q["axis"]
        w.meta["props"].append(d)


def band(centres, r, n=24):
    """What a band round upright drums of radius r encloses: the corners of their rounds that nothing lies outside of, counter-clockwise."""
    P = sorted({(round(float(x), 6), round(float(y), 6)) for c in centres for x, y in geo.circle(c[0], c[1], r, n)})
    out = []
    for pts in (P, P[::-1]):
        side = []
        for p in pts:
            while len(side) > 1 and (side[-1][0] - side[-2][0]) * (p[1] - side[-2][1]) - (side[-1][1] - side[-2][1]) * (p[0] - side[-2][0]) <= 1e-9:
                side.pop()
            side.append(p)
        out += side[:-1]
    return out


def solid(z, q):
    x, y, zz = q["at"]
    w, h, d = q["size"]
    if q["yaw"] % 180 == 90:
        w, d = d, w
    kw = dict(surf=q["surf"], noedge=not q["edge"])
    if q["shape"] == "cyl" and q["axis"]:                            # lying
        z.tube([(x - w / 2, y, zz + h / 2), (x + w / 2, y, zz + h / 2)], h / 2, "prop", sides=32, col_sides=32, **kw)
    elif q["shape"] == "cyl":
        z.cyl(x, y, w / 2, zz - IN, zz + h, "prop", n=24, bevel=0.0, col=q["kind"] != "drums", **kw)
    elif q["kind"] == "van":                                         # its bonnet looks east: the body behind it is set back from the front and from the side that can be seen
        z.box(x - w / 2, y - d / 2, x + w / 2, y + d / 2, zz - IN, zz + 1.10, "prop", **kw)
        z.box(x - w / 2, y - 0.90, x - w / 2 + 3.35, y + d / 2, zz + 1.10 - 0.01, zz + h, "prop", **kw)
    else:
        z.box(x - w / 2, y - d / 2, x + w / 2, y + d / 2, zz - IN, zz + h, "prop", **kw)
