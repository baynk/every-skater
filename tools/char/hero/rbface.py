"""Pull the face shapes of a Rocketbox avatar (MIT) out of its second FBX, for the head of rbhead.py.

  blender -b --factory-startup --python-exit-code 1 -P tools/char/hero/rbface.py -- AVATAR RBHEAD.npz OUT.npz

Saves, for the shapes named below, how far each vertex of head_v moves (metres, the frame of rbhead.npz). Stops if the
two files' meshes are not the same one.
"""
import bpy, math, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, os.path.join(HERE, ".."))
import evalrig as E
from mathutils import Matrix
av, head, out = sys.argv[sys.argv.index("--") + 1:][:3]
H = np.load(head)
E.reset()
bpy.ops.import_scene.fbx(filepath=os.path.join(ROOT, "assets_src/characters/rocketbox", av, "Export", av + "_facial.fbx"))
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
d = E.arm_world(arm, "Bip01 LEye") - E.arm_world(arm, "Bip01 REye")
arm.matrix_world = Matrix.Rotation(-math.atan2(d.y, d.x), 4, "Z") @ arm.matrix_world
bpy.context.view_layer.update()
m = (E.arm_world(arm, "Bip01 LEye") + E.arm_world(arm, "Bip01 REye")) / 2
arm.matrix_world = Matrix.Translation((-m.x, 0, 0)) @ arm.matrix_world
bpy.context.view_layer.update()
o = next(o for o in bpy.data.objects if o.type == "MESH" and o.data.shape_keys)
mw = np.array(o.matrix_world); kb = o.data.shape_keys.key_blocks
co = lambda k: np.array([v.co for v in kb[k].data]) @ mw[:3, :3].T + mw[:3, 3]
base = co(0); v = H["head_v"]; used = np.unique(H["head_f"])
print("verts here", len(base), "there", len(v))
if len(base) == len(v):
    far = np.linalg.norm(base[used] - v[used], axis=1); print("same order: furthest %.6f m, mean %.6f" % (far.max(), far.mean()))
    at = np.arange(len(v))
else:
    far = np.full(1, 9.0)
if far.max() > 2e-4:                                           # not in the same order, or turned: match the places
    from mathutils.kdtree import KDTree
    t = KDTree(len(base))
    for i, p in enumerate(base):
        t.insert(p, i)
    t.balance()
    hit = [t.find(p) for p in v]; at = np.array([h[1] for h in hit]); far = np.array([h[2] for h in hit])[used]
    print("matched by place: furthest %.6f m" % far.max())
assert far.max() < 2e-4, "not the same head"
res = {}
for k in kb.keys()[1:]:
    if k.startswith("AK_"):
        res[k] = (co(k) - base)[at].astype(np.float32)
np.savez_compressed(out, names=np.array(sorted(res)), **res)
print("shapes", len(res), {k: round(float(np.linalg.norm(x, axis=1).max()) * 1000, 1) for k, x in res.items()})
