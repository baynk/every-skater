"""Weld and decimate a scanned GLB (any number of chunks) to a light mesh for fitting.

  blender -b --factory-startup --python-exit-code 1 -P tools/char/hero/scan_decimate.py -- IN.glb OUT.npz TRIS [SCALE]
"""
import bpy, sys, time
import numpy as np
a = sys.argv[sys.argv.index("--") + 1:]
src, out, n = a[0], a[1], int(a[2]); sc = float(a[3]) if len(a) > 3 else 1.0
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
bpy.context.view_layer.update()
V, F, k = [], [], 0
for o in [o for o in bpy.data.objects if o.type == "MESH"]:
    me = o.data; me.calc_loop_triangles()
    co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3).astype(float)
    t = np.empty(len(me.loop_triangles) * 3, np.int32); me.loop_triangles.foreach_get("vertices", t); t = t.reshape(-1, 3)
    M = np.array(o.matrix_world); V.append((co @ M[:3, :3].T + M[:3, 3]) * sc); F.append(t + k); k += len(co)
V, F = np.concatenate(V), np.concatenate(F)
tol = np.ptp(V, axis=0).max() * 1e-5
_, first, w = np.unique((V / tol).round().astype(np.int64), axis=0, return_index=True, return_inverse=True)
w = w.ravel(); V = V[first]; F = w[F]
F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 2] != F[:, 0])]
print("welded", len(V), "verts", len(F), "tris", flush=True)
me = bpy.data.meshes.new("m")
me.vertices.add(len(V)); me.vertices.foreach_set("co", V.astype(np.float32).ravel())
me.loops.add(len(F) * 3); me.loops.foreach_set("vertex_index", F.astype(np.int32).ravel())
me.polygons.add(len(F)); me.polygons.foreach_set("loop_start", np.arange(0, len(F) * 3, 3, dtype=np.int32))
me.update(); me.validate()
o = bpy.data.objects.new("m", me); bpy.context.scene.collection.objects.link(o)
t0 = time.time(); m = o.modifiers.new("d", "DECIMATE"); m.ratio = n / len(me.polygons)
e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); e.calc_loop_triangles()
v = np.array([x.co for x in e.vertices]); f = np.array([list(x.vertices) for x in e.loop_triangles])
np.savez_compressed(out, v=v, f=f)
print("decimated", len(f), "in", round(time.time() - t0, 1), "s; bounds", v.min(0).round(4), v.max(0).round(4))
