"""Write what the game reads: col.bin + col.json, edges.json, meta.json and vis/<zone>.glb.

Godot space is (x, z, -y) of plan space; that is a rotation, so windings stay as they are.
"""
import json
import math
import os
import struct

import numpy as np

import bark
import geo
import mesh
from kit import MATS

CHUNK = 20.0
VCHUNK = 24.0


def put_file(fn, data):
    """Write beside the old file, then swap: the game may be reading it."""
    tmp = fn + ".tmp"
    with open(tmp, "wb") as f:
        f.write(data)
    os.replace(tmp, fn)


def put_json(fn, obj, **kw):
    put_file(fn, json.dumps(obj, **kw).encode())


def gd(p):
    p = np.asarray(p, float)
    return np.stack([p[..., 0], p[..., 2], -p[..., 1]], -1)


def collect(world, split=True):
    """All collision as one welded mesh without T-junctions: v, t, part index, surface name per triangle."""
    vs, ts, part, surf, b, k = [], [], [], [], 0, 0
    for z in world.zones.values():
        for p in z.col:
            vs.append(p["v"])
            ts.append(p["t"] + b)
            part.append(np.full(len(p["t"]), k))
            surf.append(np.array(p["surfs"], object)[p["ts"]])
            b += len(p["v"])
            k += 1
    v, t = np.vstack(vs), np.vstack(ts)
    part, surf = np.concatenate(part), np.concatenate(surf)
    if split:
        src, v, t = mesh.split_t_junctions(v, t)
        part, surf = part[src], surf[src]
    ok = mesh.tri_area(v, t) > 1e-8
    return v, t[ok], part[ok], surf[ok]


def collision(world, out, data=None):
    v, t, part, surf = data if data is not None else collect(world)
    parts = [(z, p) for z in world.zones.values() for p in z.col]
    c = gd(v[t]).mean(1)
    cx = np.floor(c[:, 0] / CHUNK).astype(int)
    cz = np.floor(c[:, 2] / CHUNK).astype(int)
    names = sorted(set(surf))
    si = np.array([names.index(s) for s in surf])
    grp = np.array([p["group"] for _, p in parts], int)[part]
    late = np.array([p.get("late", False) for _, p in parts], bool)[part]
    cx, cz = np.where(late, 0, cx), np.where(late, 0, cz)                  # (one body for each surface and obstacle: the fewer there are, the less the engine's tree of bodies is another)
    order = np.lexsort((part, cz, cx, grp, si, late))
    v32 = gd(v[t[order]]).astype("<f4")
    os.makedirs(out, exist_ok=True)
    put_file(os.path.join(out, "col.bin"), v32.tobytes())
    si, cx, cz, pt, grp, late = si[order], cx[order], cz[order], part[order], grp[order], late[order]
    surfaces, chunks = {}, []
    for i, n in enumerate(names):
        k = np.flatnonzero((si == i) & ~late)                                   # (what came after all is not in here, but for a surface that only that has)
        k = k if len(k) else np.flatnonzero(si == i)
        surfaces[n] = [int(k[0]), len(k)]
    key = np.stack([late.astype(int), si, grp, cx, cz], 1)
    cut = np.flatnonzero(np.r_[True, (key[1:] != key[:-1]).any(1)])
    ends = np.r_[cut[1:], len(key)]
    for a, b in zip(cut, ends):
        chunks.append({"surf": names[si[a]], "group": int(grp[a]), "cx": int(cx[a]), "cz": int(cz[a]), "start": int(a), "count": int(b - a)})
    objects = []
    key2 = np.column_stack([pt, si])
    obj = {}
    cut = np.flatnonzero(np.r_[True, (key2[1:] != key2[:-1]).any(1)])
    ends = np.r_[cut[1:], len(key2)]
    for a, b in zip(cut, ends):
        z, p = parts[pt[a]]
        k = (z.name, p["name"], p["group"], names[si[a]])
        if k not in obj:
            obj[k] = {"name": p["name"], "zone": z.name, "group": p["group"], "surf": names[si[a]], "ranges": []}
        r = obj[k]["ranges"]
        if r and r[-1][0] + r[-1][1] == int(a):
            r[-1][1] += int(b - a)
        else:
            r.append([int(a), int(b - a)])
    objects = list(obj.values())
    for i, o in enumerate(objects):
        o["id"] = i
    bark.own(chunks, objects)        # (the trees are a ground of their own, in the place they have as wood)
    put_json(os.path.join(out, "col.json"), {"version": 1, "tris": len(t), "chunk": CHUNK, "surfaces": surfaces, "chunks": chunks, "objects": objects},
             separators=(",", ":"))
    return len(t)


def _r(a, n=5):
    return [round(float(x), n) for x in a]


def joins(es, near=0.06, turn=38.0):
    """For every edge, what it carries on into at its start and at its end: [other edge, 0 for its start or 1 for its end] or None.

    A ledge or a coping that is cut into several obstacles is several edges end to end; a grind should go on from one to
    the next. Only where the ends are less than 6 cm apart and the line turns by less than 38 degrees (the simulation's own limits).
    """
    ends = []                                # (edge, end, point, direction in which it leaves the edge)
    for i, e in enumerate(es):
        if e.closed:
            continue
        for k in (0, 1):
            p = e.pts[0] if k == 0 else e.pts[-1]
            q = e.pts[1] if k == 0 else e.pts[-2]
            ends.append((i, k, p, geo.unit(p - q)))
    P = np.array([q[2] for q in ends]) if ends else np.zeros((0, 3))
    out = [[None, None] for _ in es]
    for i, k, p, d in ends:
        best = None
        for j in np.flatnonzero(np.linalg.norm(P - p, axis=1) < near):
            i2, k2, _, d2 = ends[j]
            c = float(-(d @ d2))
            if i2 != i and c > math.cos(math.radians(turn)) and (best is None or c > best[0]):
                best = (c, i2, k2)
        if best:
            out[i][k] = [best[1], best[2]]
    for i, o in enumerate(out):              # both must agree
        for k in (0, 1):
            if o[k] is not None and out[o[k][0]][o[k][1]] != [i, k]:
                o[k] = None
    return out


def edges(world, es, out):
    data = []
    jn = joins(es)
    for i, e in enumerate(es):
        d = {"id": i, "pts": [_r(p) for p in gd(e.pts)], "kind": e.kind, "surf": e.surf, "out": _r(gd(e.out)), "up": _r(gd(e.up)), "width": round(e.width, 4),
             "closed": bool(e.closed), "group": e.group, "name": e.name, "zone": e.zone}
        if e.outs is not None:
            d["outs"] = [_r(p, 4) for p in gd(e.outs)]
        if jn[i] != [None, None]:
            d["joins"] = jn[i]
        data.append(d)
    put_json(os.path.join(out, "edges.json"), data, separators=(",", ":"))
    return data


def outside(areas, rooms, pts):
    """Numbers of the points (plan x, y, z) that lie in none of the areas {name: polygon} and none of the rooms (name, (x0, y0, z0, x1, y1, z1))."""
    P = np.asarray(pts, float)
    ok = np.zeros(len(P), bool)
    for _, (x0, y0, z0, x1, y1, z1) in rooms:
        ok |= (P >= (x0, y0, z0)).all(1) & (P <= (x1, y1, z1)).all(1)
    for poly in areas.values():
        q = np.asarray(poly, float)
        near = ~ok & (P[:, :2] >= q.min(0) - 1e-9).all(1) & (P[:, :2] <= q.max(0) + 1e-9).all(1)
        for i in np.flatnonzero(near):
            ok[i] = geo.inside(poly, P[i, :2])
    return np.flatnonzero(~ok).tolist()


def meta(world, out, es):
    m = dict(world.meta)
    m["groups"] = {str(g["id"]): {"name": g["name"], "zone": g["zone"], "kind": g["kind"]} for g in world.groups}
    m["gaps"] = []
    for g in world.meta["gaps"]:
        d = {"name": g["name"]}
        for k in ("from", "to"):
            for q in g[k] if isinstance(g[k], list) else [g[k]]:
                if isinstance(q, int):
                    d[k + "_group"] = q
                elif q is not None:
                    a, b = gd(np.array(q[0], float)), gd(np.array(q[1], float))
                    d[k + "_box"] = [_r(np.minimum(a, b), 3), _r(np.maximum(a, b), 3)]
            if k + "_group" not in d and k + "_box" not in d:
                raise ValueError("gap %r has no %s" % (g["name"], k))
        for k in ("group", "over", "steep"):
            if g.get(k):
                d[k] = g[k]
        m["gaps"].append(d)
    spots = []
    for g in world.groups:
        mine = [e for e in es if e.group == g["id"]]
        tri = [p["v"][p["t"]] for z in world.zones.values() for p in z.col if p["group"] == g["id"] and len(p["t"])]
        if tri:                              # the facet nearest the middle of its own upward faces
            q = np.vstack(tri)
            n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
            up = n[:, 2] > 0.2 * np.linalg.norm(n, axis=1)
            q, n = (q[up], n[up]) if up.any() else (q, n)
            mid, a = q.mean(1), np.linalg.norm(n, axis=1) + 1e-12
            c = mid[np.argmin(np.linalg.norm(mid - (mid * a[:, None]).sum(0) / a.sum(), axis=1))]
        elif mine:
            e = max(mine, key=lambda e: e.length())
            c = e.pts[len(e.pts) // 2]
        else:
            continue
        spots.append({"group": g["id"], "name": g["name"], "zone": g["zone"], "kind": g["kind"], "pos": _r(gd(c), 3), "edges": len(mine),
                      "length": round(sum(e.length() for e in mine), 2)})
    m["spots"] = spots
    m["zones"] = []
    for z in world.zones.values():
        if not z.col:
            continue
        q = np.vstack([p["v"] for p in z.col])
        a, b = gd(q.min(0)), gd(q.max(0))
        m["zones"].append({"name": z.name, "display": z.display, "min": _r(np.minimum(a, b), 3), "max": _r(np.maximum(a, b), 3),
                           "area": [[round(float(x), 3), round(float(-y), 3)] for x, y in world.meta.get("zone_area", {}).get(z.name, [])]})
    for z in m["zones"]:
        z.update(world.meta.get("zone_info", {}).get(z["name"], {}))
    m.pop("zone_info", None)
    m.pop("zone_area", None)
    m["sun"] = world.meta.get("sun", {"azimuth": 232.0, "elevation": 23.0})
    m["materials"] = {k: {"surf": s[0], "color": list(s[1]), "roughness": s[2], "metallic": s[3]} for k, s in MATS.items()}
    put_json(os.path.join(out, "meta.json"), m, indent=1)
    return m


# ---- visuals ----------------------------------------------------------------------------------

def flatten_vis(zone, normals=True):
    """Corner arrays for one zone: pos (m,3,3), nrm, uv, material index, names."""
    P, N, U, M, names = [], [], [], [], []
    for p in zone.vis:
        ok = mesh.tri_area(p["v"], p["t"]) > 1e-9
        t = p["t"][ok]
        if not len(t):
            continue
        P.append(p["v"][t])
        if normals:
            N.append(mesh.corner_normals(p["v"], t, p["crease"]) if p.get("n") is None else p["n"][ok])
        U.append(p["uv"][ok])
        ix = []
        for m in p["mats"]:
            if m not in names:
                names.append(m)
            ix.append(names.index(m))
        M.append(np.array(ix)[p["tm"][ok]])
    if not P:
        return None
    return np.concatenate(P), (np.concatenate(N) if normals else None), np.concatenate(U), np.concatenate(M), names


def flatten(world, normals=True, only=None):
    """{zone name: corner arrays} of all zones that have a picture, sealed."""
    fl = {z.name: flatten_vis(z, normals) for z in world.zones.values() if not only or z.name in only}
    return seal({k: f for k, f in fl.items() if f is not None})


def seal(fl):
    """Where a corner of one piece lies on the border of another, that border gets the corner too: otherwise pinholes flicker along it."""
    if not fl:
        return fl
    P = np.concatenate([f[0] for f in fl.values()])
    src, v, new = mesh.split_t_junctions(P.reshape(-1, 3), np.arange(3 * len(P)).reshape(-1, 3))
    Q, cut = v[new], np.bincount(src, minlength=len(P))[src] > 1
    out, off = {}, 0
    for k, (p, n, u, m, names) in fl.items():
        j = np.flatnonzero((src >= off) & (src < off + len(p)))
        s = src[j] - off
        nn, uu = None if n is None else n[s].copy(), u[s].copy()
        for i in np.flatnonzero(cut[j]):
            for c in range(3):
                a, b, t = on_border(p[s[i]], Q[j[i], c])
                uu[i, c] = u[s[i], a] * (1 - t) + u[s[i], b] * t
                if n is not None:
                    q = n[s[i], a] * (1 - t) + n[s[i], b] * t
                    nn[i, c] = q / max(np.linalg.norm(q), 1e-12)
        out[k] = (Q[j], nn, uu, m[s], names)
        off += len(p)
    return out


def on_border(tri, q):
    """The side (two corners of it) of a triangle that q lies on, and how far along."""
    best = None
    for a in range(3):
        b = (a + 1) % 3
        e = tri[b] - tri[a]
        t = float(np.clip((q - tri[a]) @ e / max(e @ e, 1e-18), 0, 1))
        d = float(np.linalg.norm(tri[a] + e * t - q))
        if best is None or d < best[0]:
            best = (d, a, b, t)
    return best[1:]


def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def visuals(world, out, only=None, flat=None):
    os.makedirs(os.path.join(out, "vis"), exist_ok=True)
    stats = {}
    for k, f in (flat or flatten(world, only=only)).items():
        stats[k] = write_glb(os.path.join(out, "vis", k + ".glb"), k, *f)
    return stats


def write_glb(fn, name, P, N, U, M, names):
    c = gd(P).mean(1)
    cell = np.stack([np.floor(c[:, 0] / VCHUNK), np.floor(c[:, 2] / VCHUNK)], 1).astype(int)
    blobs, views, acc, meshes, nodes = [], [], [], [], []
    off = 0

    def put(arr, target):
        nonlocal off
        b = arr.tobytes()
        pad = (-len(b)) % 4
        views.append({"buffer": 0, "byteOffset": off, "byteLength": len(b), "target": target})
        blobs.append(b + b"\0" * pad)
        off += len(b) + pad
        return len(views) - 1

    used = sorted(set(M.tolist()))
    mat_ids = {m: i for i, m in enumerate(used)}
    verts = 0
    for cx, cz in sorted(set(map(tuple, cell.tolist()))):
        sel = (cell[:, 0] == cx) & (cell[:, 1] == cz)
        prims = []
        for m in sorted(set(M[sel].tolist())):
            k = sel & (M == m)
            pos = gd(P[k]).reshape(-1, 3).astype("<f4")
            nrm = gd(N[k]).reshape(-1, 3).astype("<f4")
            uv = U[k].reshape(-1, 2).astype("<f4").copy()
            uv[:, 1] *= -1.0
            key = np.concatenate([np.round(pos * 2000).astype(np.int32), np.round(nrm * 200).astype(np.int32), np.round(uv * 1000).astype(np.int32)], 1)
            _, idx, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
            inv = inv.reshape(-1)
            pos, nrm, uv = pos[idx], nrm[idx], uv[idx]
            l = np.linalg.norm(nrm, axis=1)
            l[l < 1e-9] = 1.0
            nrm = (nrm / l[:, None]).astype("<f4")
            verts += len(pos)
            a = len(acc)
            acc.append({"bufferView": put(pos, 34962), "componentType": 5126, "count": len(pos), "type": "VEC3", "min": pos.min(0).tolist(), "max": pos.max(0).tolist()})
            acc.append({"bufferView": put(nrm, 34962), "componentType": 5126, "count": len(pos), "type": "VEC3"})
            acc.append({"bufferView": put(uv, 34962), "componentType": 5126, "count": len(pos), "type": "VEC2"})
            ind = inv.astype("<u4")
            acc.append({"bufferView": put(ind, 34963), "componentType": 5125, "count": len(ind), "type": "SCALAR"})
            prims.append({"attributes": {"POSITION": a, "NORMAL": a + 1, "TEXCOORD_0": a + 2}, "indices": a + 3, "material": mat_ids[m]})
        meshes.append({"name": "%s_%d_%d" % (name, cx, cz), "primitives": prims})
        nodes.append({"name": "%s_%d_%d" % (name, cx, cz), "mesh": len(meshes) - 1})
    mats = []
    for m in used:
        s, col, ro, me = MATS[names[m]]
        mats.append({"name": names[m], "pbrMetallicRoughness": {"baseColorFactor": [srgb_to_lin(x) for x in col] + [1.0], "roughnessFactor": ro, "metallicFactor": me},
                     "doubleSided": names[m] in ("ivy", "glass")})
    js = {"asset": {"version": "2.0", "generator": "tools/level"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes))), "name": name}], "nodes": nodes, "meshes": meshes,
          "materials": mats, "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": off}]}
    jb = json.dumps(js, separators=(",", ":")).encode()
    jb += b" " * ((-len(jb)) % 4)
    bb = b"".join(blobs)
    total = 12 + 8 + len(jb) + 8 + len(bb)
    put_file(fn, struct.pack("<4sII", b"glTF", 2, total) + struct.pack("<I4s", len(jb), b"JSON") + jb + struct.pack("<I4s", len(bb), b"BIN\0") + bb)
    return {"tris": int(len(P)), "verts": int(verts), "bytes": total}


def dump(world, data, es, fn, flat=None):
    """Everything check.py and plan.py need, in plan space."""
    v, t, part, surf = data
    parts = [(z, p) for z in world.zones.values() for p in z.col]
    names = sorted(set(surf))
    P, M, Z, mats = [], [], [], []
    flat = flat or flatten(world, normals=False)
    for zi, z in enumerate(world.zones.values()):
        if z.name not in flat:
            continue
        f = flat[z.name]
        ix = []
        for m in f[4]:
            if m not in mats:
                mats.append(m)
            ix.append(mats.index(m))
        P.append(f[0].astype(np.float32))
        M.append(np.array(ix)[f[3]])
        Z.append(np.full(len(f[0]), zi))
    ep = np.vstack([e.pts for e in es]) if es else np.zeros((0, 3))
    en = np.array([len(e.pts) for e in es], int)
    np.savez(fn, v=v, t=t, part=part, surf=np.array([names.index(s) for s in surf]), surfs=np.array(names),
             part_zone=np.array([z.name for z, _ in parts]), part_name=np.array([p["name"] for _, p in parts]), part_group=np.array([p["group"] for _, p in parts]),
             part_ride=np.array([p["ride"] for _, p in parts]), part_hidden=np.array([p["hidden"] for _, p in parts]),
             vis=np.concatenate(P), vis_mat=np.concatenate(M), vis_zone=np.concatenate(Z), mats=np.array(mats), zones=np.array(list(world.zones)),
             edge_pts=ep, edge_n=en, edge_kind=np.array([e.kind for e in es]), edge_name=np.array([e.name for e in es]), edge_group=np.array([e.group for e in es]),
             edge_out=np.array([e.out for e in es]).reshape(-1, 3), edge_surf=np.array([e.surf for e in es]), edge_zone=np.array([e.zone for e in es]),
             edge_closed=np.array([e.closed for e in es]))
