#!/usr/bin/env python3
"""Cuts a small piece out of a level, so that the proving programs can be tried from end to end in minutes.
   python3 tools/prove/cut_level.py SRC DST X0 X1 Z0 Z1      (metres; triangles by their middle, edges and gaps whole)"""
import json
import os
import struct
import sys


def cut(src, dst, x0, x1, z0, z1):
    os.makedirs(dst, exist_ok=True)
    inside = lambda p: x0 <= p[0] <= x1 and z0 <= p[2] <= z1
    raw = open(os.path.join(src, "col.bin"), "rb").read()
    col = json.load(open(os.path.join(src, "col.json")))
    keep = []                               # old number of every triangle kept
    chunks, surfaces = [], {}
    for c in col["chunks"]:
        start = len(keep)
        for k in range(c["start"], c["start"] + c["count"]):
            v = struct.unpack_from("<9f", raw, 36 * k)
            if inside([(v[i] + v[i + 3] + v[i + 6]) / 3.0 for i in range(3)]):
                keep.append(k)
        if len(keep) > start:
            chunks.append(dict(c, start=start, count=len(keep) - start))
            s = surfaces.setdefault(c["surf"], [start, 0])
            s[1] += len(keep) - start
    new = {k: i for i, k in enumerate(keep)}
    objects = []
    for o in col["objects"]:
        mine = sorted(new[k] for a, n in o["ranges"] for k in range(a, a + n) if k in new)
        ranges = []
        for k in mine:
            if ranges and ranges[-1][0] + ranges[-1][1] == k:
                ranges[-1][1] += 1
            else:
                ranges.append([k, 1])
        if ranges:
            objects.append(dict(o, ranges=ranges, id=len(objects)))
    with open(os.path.join(dst, "col.bin"), "wb") as f:
        for k in keep:
            f.write(raw[36 * k:36 * k + 36])
    json.dump(dict(col, tris=len(keep), surfaces=surfaces, chunks=chunks, objects=objects), open(os.path.join(dst, "col.json"), "w"))
    edges = [e for e in json.load(open(os.path.join(src, "edges.json"))) if all(inside(p) for p in e["pts"])]
    json.dump([dict(e, id=i) for i, e in enumerate(edges)], open(os.path.join(dst, "edges.json"), "w"))
    meta = json.load(open(os.path.join(src, "meta.json")))
    groups = {e["group"] for e in edges} | {o["group"] for o in objects}
    meta["spawns"] = [s for s in meta["spawns"] if inside(s["pos"])]
    meta["gaps"] = [g for g in meta["gaps"] if all(inside(p) for b in ("from_box", "to_box") for p in g.get(b, [])) and all(g[k] in groups for k in ("from_group", "to_group") if k in g)]
    meta["groups"] = {k: v for k, v in meta["groups"].items() if int(k) in groups}
    meta["spots"] = [s for s in meta["spots"] if s["group"] in groups]
    json.dump(meta, open(os.path.join(dst, "meta.json"), "w"))
    return {"triangles": len(keep), "objects": len(objects), "edges": len(edges), "groups": len(meta["groups"]), "gaps": len(meta["gaps"]), "spawns": len(meta["spawns"])}


if __name__ == "__main__":
    print(cut(sys.argv[1], sys.argv[2], *[float(a) for a in sys.argv[3:7]]))
