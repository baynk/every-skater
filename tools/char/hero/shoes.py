"""Stage 3b: light game shoe from the scan (keeps the scan's UVs so its own maps fit).

  blender -b --factory-startup --python-exit-code 1 -P tools/char/hero/shoes.py -- PRESET TRIS_PER_SHOE
"""
import bpy, os, sys
import numpy as np
from mathutils.kdtree import KDTree
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
preset, n = sys.argv[sys.argv.index("--") + 1:][:2]
OUT = os.path.join(ROOT, "work/hero", preset)
d = np.load(OUT + "/shoes_fit.npz"); nR = int(d["nR"])
v, uv = d["v"][:nR], d["uv"][:nR]; f = d["f"]; f = f[(f < nR).all(1)]
bpy.ops.wm.read_factory_settings(use_empty=True)
# weld by position so the decimator sees one surface; UVs stay on the corners
tol = 1e-6; _, first, w = np.unique((v / tol).round().astype(np.int64), axis=0, return_index=True, return_inverse=True); w = w.ravel()
me = bpy.data.meshes.new("s"); me.from_pydata(v[first].tolist(), [], w[f].tolist())
ul = me.uv_layers.new(name="UVMap"); ul.data.foreach_set("uv", uv[f].reshape(-1).astype(np.float32))
me.validate(); me.update(); me.shade_smooth()
o = bpy.data.objects.new("s", me); bpy.context.scene.collection.objects.link(o)
m = o.modifiers.new("d", "DECIMATE"); m.ratio = int(n) / len(me.polygons); m.delimit = {"UV"}; m.use_collapse_triangulate = True
e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); e.calc_loop_triangles()
V = np.array([x.co for x in e.vertices]); T = np.array([list(t.vertices) for t in e.loop_triangles]); U = np.array([[tuple(e.uv_layers[0].data[l].uv) for l in t.loops] for t in e.loop_triangles])
# smooth normals of the scan, looked up at the nearest scan vertex
kd = KDTree(len(me.vertices))
for i, x in enumerate(me.vertices):
    kd.insert(x.co, i)
kd.balance()
N = np.array([tuple(me.vertices[kd.find(x.co)[1]].normal) for x in e.vertices])
key = np.c_[T.ravel(), (U.reshape(-1, 2) * 1e5).round().astype(int)]
_, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
vi = T.ravel()[first]
np.savez_compressed(OUT + "/shoe_lo.npz", v=V[vi], n=N[vi], f=inv.ravel().reshape(-1, 3), uv=U.reshape(-1, 2)[first])
print("SHOE", len(T), "tris", len(vi), "verts", V.min(0).round(3), V.max(0).round(3))
