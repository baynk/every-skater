"""Levels of detail for the props (inside Blender): work/art/geo/raw/*.npz -> work/art/geo/lod/*.npz
blender -b --factory-startup -P tools/art/bl_decimate.py -- [names]"""
import os
import sys

import bpy
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
WORK = os.environ.get("ART_WORK") or os.path.join(ROOT, "work", "art")
RAW = os.path.join(WORK, "geo", "raw")
OUT = os.path.join(WORK, "geo", "lod")


def reduce(V, N, UV, T, want):
    if want >= len(T):
        return V, N, UV, T
    u, inv = np.unique(np.round(V * 20000).astype(np.int64), axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    P = np.zeros((len(u), 3)); P[inv] = V
    Tw = inv[T]
    ok = (Tw[:, 0] != Tw[:, 1]) & (Tw[:, 1] != Tw[:, 2]) & (Tw[:, 0] != Tw[:, 2])
    T, Tw = T[ok], Tw[ok]
    me = bpy.data.meshes.new("m")
    me.vertices.add(len(P)); me.vertices.foreach_set("co", P.astype(np.float32).ravel())
    me.loops.add(len(Tw) * 3); me.loops.foreach_set("vertex_index", Tw.ravel().astype(np.int32))
    me.polygons.add(len(Tw)); me.polygons.foreach_set("loop_start", (np.arange(len(Tw)) * 3).astype(np.int32))
    l = me.uv_layers.new(name="u")
    l.data.foreach_set("uv", UV[T.ravel()].astype(np.float32).ravel())
    me.update(calc_edges=True)
    me.validate(verbose=False)
    o = bpy.data.objects.new("m", me)
    bpy.context.scene.collection.objects.link(o)
    m = o.modifiers.new("d", "DECIMATE")
    m.ratio = want / len(T)
    m.use_collapse_triangulate = True
    dg = bpy.context.evaluated_depsgraph_get()
    e = o.evaluated_get(dg)
    r = bpy.data.meshes.new_from_object(e)
    r.polygons.foreach_set("use_smooth", np.ones(len(r.polygons), bool))
    r.set_sharp_from_angle(angle=np.radians(42))
    r.calc_loop_triangles()
    nl = len(r.loops)
    vi = np.empty(nl, np.int32); r.loops.foreach_get("vertex_index", vi)
    co = np.empty(len(r.vertices) * 3, np.float32); r.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    uv = np.empty(nl * 2, np.float32); r.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    cn = np.empty(nl * 3, np.float32); r.corner_normals.foreach_get("vector", cn); cn = cn.reshape(-1, 3)
    lt = np.empty(len(r.loop_triangles) * 3, np.int32); r.loop_triangles.foreach_get("loops", lt); lt = lt.reshape(-1, 3)
    key = np.column_stack([vi, np.round(uv * 4096).astype(np.int64), np.round(cn * 50).astype(np.int64)])
    k, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    back = back.reshape(-1)
    bpy.data.objects.remove(o); bpy.data.meshes.remove(me); bpy.data.meshes.remove(r)
    return co[vi[first]].astype(float), cn[first].astype(float), uv[first].astype(float), back[lt]


def one(name):
    z = np.load(os.path.join(RAW, name + ".npz"))
    out = {}
    slots = [str(s) for s in z["slots"]]
    cut = bool(z["cut"])
    total = sum(len(z["%d_T" % k]) for k in range(len(slots)))
    cap = int(z["tris"]) or total
    meshes = {}
    for k, slot in enumerate(slots):
        V, N, UV, T, B = (z["%d_%s" % (k, a)] for a in ("V", "N", "UV", "T", "B"))
        groups = sorted(set(B.tolist())) if cut else [None]
        for g in groups:
            t = T if g is None else T[B[T[:, 0]] == g]
            used, inv = np.unique(t, return_inverse=True)
            part = (V[used], N[used], UV[used], inv.reshape(-1, 3))
            meshes.setdefault("0" if g is None else str(z["%d_nodes" % k][g]), []).append((slot, part))
    names = []
    for j, (g, parts) in enumerate(meshes.items()):
        nt = sum(len(p[3]) for _, p in parts)
        allv = np.vstack([p[0] for _, p in parts])
        if cut:                                                    # each plant on its own root
            lo = allv[:, 1].min()
            base = allv[allv[:, 1] < lo + 0.12 * max(np.ptp(allv[:, 1]), 1e-3)]
            c = np.array([base[:, 0].mean(), lo, base[:, 2].mean()])
        else:
            c = np.zeros(3)
        mname = "%s_%d" % (name, j)
        names.append(mname)
        f0 = min(1.0, cap / total)
        for lv, f in enumerate((f0, f0 * 0.38, f0 * 0.12)):
            for si, (slot, (V, N, UV, T)) in enumerate(parts):
                want = max(int(len(T) * f), 8)
                a = reduce(V - c, N, UV, T, want)
                for key, arr in zip(("V", "N", "UV", "T"), a):
                    out["%s|%d|%s|%s" % (mname, lv, slot, key)] = arr
        tri = [sum(len(out["%s|%d|%s|T" % (mname, lv, s)]) for s, _ in parts) for lv in range(3)]
        print("lod", mname, nt, "->", tri, "size", np.ptp(allv, axis=0).round(2), flush=True)
    np.savez(os.path.join(OUT, name + ".npz"), names=np.array(names), cut=cut, **out)


os.makedirs(OUT, exist_ok=True)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for n in want or sorted(f[:-4] for f in os.listdir(RAW) if f.endswith(".npz")):
    one(n)
