"""Pull the head of a Rocketbox avatar (MIT) out of its FBX.

  blender -b --factory-startup --python-exit-code 1 -P tools/char/hero/rbhead.py -- AVATAR OUT.npz

Saves head and hair-card triangles with loop UVs, per-vertex weights on the avatar's own bones, and joint positions.
Character is turned to face -Y with its left side on +X, metres.
"""
import bpy, glob, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(HERE, ".."))
import evalrig as E
from mathutils import Matrix
av, out = sys.argv[sys.argv.index("--") + 1:][:2]
E.reset()
bpy.ops.import_scene.fbx(filepath=os.path.join(ROOT, "assets_src/characters/rocketbox", av, "Export", av + ".fbx"))
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
print("MESHES", [(o.name, len(o.data.vertices), [m.name for m in o.data.materials]) for o in meshes])
d = E.arm_world(arm, "Bip01 LEye") - E.arm_world(arm, "Bip01 REye")          # right eye -> left eye becomes +X
arm.matrix_world = Matrix.Rotation(-math.atan2(d.y, d.x), 4, "Z") @ arm.matrix_world
bpy.context.view_layer.update()
m = (E.arm_world(arm, "Bip01 LEye") + E.arm_world(arm, "Bip01 REye")) / 2
arm.matrix_world = Matrix.Translation((-m.x, 0, 0)) @ arm.matrix_world
bpy.context.view_layer.update()
hp = [m for m in meshes if "hipoly" in m.name.lower()] or meshes
dat = {}
for o in hp:
    me = o.data; mw = np.array(o.matrix_world)
    co = np.array([v.co for v in me.vertices]); co = co @ mw[:3, :3].T + mw[:3, 3]
    me.calc_loop_triangles()
    uvl = me.uv_layers[0].data
    T, U, M = [], [], []
    for t in me.loop_triangles:
        T.append(list(t.vertices)); U.append([tuple(uvl[l].uv) for l in t.loops]); M.append(t.material_index)
    T, U, M = np.array(T), np.array(U, np.float32), np.array(M)
    gn = [g.name for g in o.vertex_groups]
    W = np.zeros((len(co), len(gn)), np.float32)
    for v in me.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    # normals from the file (custom split normals) averaged per corner
    N = np.array([[tuple(me.corner_normals[l].vector) for l in t.loops] for t in me.loop_triangles]) @ np.linalg.inv(mw[:3, :3])
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    for mi, mat in enumerate(me.materials):
        part = "head" if "head" in mat.name else "opacity" if "opac" in mat.name else "body"
        sel = M == mi
        dat[part + "_v"] = co; dat[part + "_f"] = T[sel]; dat[part + "_uv"] = U[sel]; dat[part + "_n"] = N[sel]; dat[part + "_W"] = W; dat[part + "_g"] = np.array(gn)
        u = np.unique(T[sel])
        print(part, "tris", sel.sum(), "verts", len(u), "z", co[u][:, 2].min().round(3), co[u][:, 2].max().round(3), "groups", [gn[k] for k in np.where(W[u].sum(0) > .01)[0]])
jn = [b.name for b in arm.data.bones]
jp = np.array([tuple(arm.matrix_world @ b.head_local) for b in arm.data.bones])
np.savez_compressed(out, jn=np.array(jn), jp=jp, **dat)
print("JOINTS", {n: p.round(3).tolist() for n, p in zip(jn, jp) if any(k in n for k in ("Neck", "Head", "Eye", "Jaw", "Clav", "UpperArm", "Forearm", "Hand"))})
