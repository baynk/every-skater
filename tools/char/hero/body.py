"""Stage 1: the body. MPFB (MakeHuman CC0 data) -> work/hero/<preset>/body.npz

  BLENDER_USER_RESOURCES=$PWD/work/blender_user blender -b --python-exit-code 1 -P tools/char/hero/body.py -- PRESET

Saves the undressed body in its own A pose with joint positions and weights already
merged to Godot humanoid bone names, for use as a cloth collider and for bare skin.
"""
import bpy, os, sys, json
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, HERE)
import presets
name = sys.argv[sys.argv.index("--") + 1]
P = presets.PRESETS[name]
OUT = os.path.join(ROOT, "work/hero", name); os.makedirs(OUT, exist_ok=True)

bpy.ops.wm.read_homefile(use_empty=True)
bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService
from bl_ext.user_default.mpfb.services.locationservice import LocationService


def build(height):
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    mac = TargetService.get_default_macro_info_dict()
    mac.update(P["macro"]); mac["height"] = height; mac["cupsize"] = P["macro"].get("cupsize", .5); mac["firmness"] = .5
    mac["race"] = P["race"]
    bm = HumanService.create_human(macro_detail_dict=mac, mask_helpers=True, detailed_helpers=True, extra_vertex_groups=True)
    tdir = LocationService.get_mpfb_data("targets")
    for t, w in P.get("targets", {}).items():
        f = os.path.join(tdir, t + ".target.gz")
        if not os.path.exists(f):
            f = os.path.join(tdir, t + ".target")
        TargetService.load_target(bm, f, weight=w)
    return bm


def coords(bm):
    dg = bpy.context.evaluated_depsgraph_get()
    masks = [m for m in bm.modifiers if m.type == "MASK"]
    for m in masks:
        m.show_viewport = False
    dg.update()
    me = bm.evaluated_get(dg).to_mesh()
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co)
    for m in masks:
        m.show_viewport = True
    return co.reshape(-1, 3)


lo, hi = 0.0, 1.0
for _ in range(9):           # bisect the MakeHuman height slider to the wanted stature
    h = (lo + hi) / 2
    bm = build(h)
    c = coords(bm)
    body = [v.index for v in bm.data.vertices if any(g.group == bm.vertex_groups["body"].index for g in v.groups)]
    z = c[body][:, 2]; H = z.max() - z.min()
    if H < P["stature"]:
        lo = h
    else:
        hi = h
print("STATURE", H, "slider", h)
rig = HumanService.add_builtin_rig(bm, "default")
bpy.context.view_layer.update()
zmin = z.min()

MAP = {"root": "Hips", "pelvis.L": "Hips", "pelvis.R": "Hips", "spine05": "Spine", "spine04": "Spine", "spine03": "Chest", "spine02": "UpperChest", "spine01": "UpperChest",
       "breast.L": "UpperChest", "breast.R": "UpperChest", "neck01": "Neck", "neck02": "Neck", "neck03": "Neck"}
F = {1: ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"], 2: "Index", 3: "Middle", 4: "Ring", 5: "Little"}
for s, S in ((".L", "Left"), (".R", "Right")):
    MAP.update({"clavicle" + s: S + "Shoulder", "shoulder01" + s: S + "Shoulder", "upperarm01" + s: S + "UpperArm", "upperarm02" + s: S + "UpperArm",
                "lowerarm01" + s: S + "LowerArm", "lowerarm02" + s: S + "LowerArm", "wrist" + s: S + "Hand",
                "upperleg01" + s: S + "UpperLeg", "upperleg02" + s: S + "UpperLeg", "lowerleg01" + s: S + "LowerLeg", "lowerleg02" + s: S + "LowerLeg", "foot" + s: S + "Foot"})
    for k in range(1, 5):
        MAP[f"metacarpal{k}" + s] = S + "Hand"
    for f in range(1, 6):
        for k in range(1, 4):
            n = F[f][k - 1] if f == 1 else F[f] + ("Proximal", "Intermediate", "Distal")[k - 1]
            MAP[f"finger{f}-{k}" + s] = S + n
    for t in range(1, 6):
        for k in range(1, 4):
            MAP[f"toe{t}-{k}" + s] = S + "Toes"
bones = {}
for b in rig.data.bones:
    tgt = MAP.get(b.name, "Head")
    bones.setdefault(tgt, []).append(b.name)
# joint positions (head of the first bone of each chain)
J = {}
W = rig.matrix_world
B = rig.data.bones
hd = lambda n: np.array(W @ B[n].head_local) - [0, 0, zmin]
tl = lambda n: np.array(W @ B[n].tail_local) - [0, 0, zmin]
J["Hips"] = (hd("upperleg01.L") + hd("upperleg01.R")) / 2
J["Hips"][0] = 0
J["Spine"] = hd("spine05"); J["Chest"] = hd("spine03"); J["UpperChest"] = hd("spine02"); J["Neck"] = hd("neck01"); J["Head"] = hd("head"); J["HeadEnd"] = tl("head")
for s, S in ((".L", "Left"), (".R", "Right")):
    J[S + "Shoulder"] = hd("clavicle" + s); J[S + "UpperArm"] = hd("upperarm01" + s); J[S + "LowerArm"] = hd("lowerarm01" + s); J[S + "Hand"] = hd("wrist" + s); J[S + "HandEnd"] = tl("wrist" + s)
    J[S + "UpperLeg"] = hd("upperleg01" + s); J[S + "LowerLeg"] = hd("lowerleg01" + s); J[S + "Foot"] = hd("foot" + s); J[S + "Toes"] = hd("toe2-1" + s); J[S + "ToesEnd"] = tl("toe2-3" + s)
    for f in range(1, 6):
        for k in range(1, 4):
            J[MAP[f"finger{f}-{k}" + s]] = hd(f"finger{f}-{k}" + s)
        J[MAP[f"finger{f}-3" + s] + "End"] = tl(f"finger{f}-3" + s)
    J[S + "Eye"] = hd("eye" + s)

names = [n for n in J if not n.endswith("End") and not n.endswith("Eye")]
c = coords(bm); c[:, 2] -= zmin
bodyset = np.zeros(len(c), bool); bodyset[body] = True
Wt = np.zeros((len(c), len(names)))
gi = {g.index: MAP.get(g.name, "Head") for g in bm.vertex_groups if g.name in rig.data.bones}
for v in bm.data.vertices:
    for g in v.groups:
        if g.group in gi:
            Wt[v.index, names.index(gi[g.group])] += g.weight
# deltoid helper bone: split between clavicle and upper arm
sh = {g.index: g.name for g in bm.vertex_groups if g.name.startswith("shoulder01")}
for v in bm.data.vertices:
    for g in v.groups:
        if g.group in sh:
            S = "Left" if sh[g.group].endswith("L") else "Right"
            Wt[v.index, names.index(S + "Shoulder")] -= g.weight * .5; Wt[v.index, names.index(S + "UpperArm")] += g.weight * .5
s = Wt.sum(1, keepdims=True); s[s == 0] = 1; Wt = Wt / s

me = bm.data
idx = -np.ones(len(c), int); idx[body] = np.arange(len(body))
quads, uvs = [], []
uvl = me.uv_layers[0].data
for p in me.polygons:
    if all(bodyset[v] for v in p.vertices):
        q = [idx[v] for v in p.vertices]; u = [tuple(uvl[l].uv) for l in p.loop_indices]
        if len(q) == 3:
            q.append(q[2]); u.append(u[2])
        quads.append(q); uvs.append(u)
grp = {g.name: np.array([idx[v.index] for v in me.vertices if bodyset[v.index] and any(x.group == g.index for x in v.groups)]) for g in bm.vertex_groups if g.name in ("head", "Left", "Right", "l-hand", "r-hand", "lips", "fingernails", "ears")}
np.savez_compressed(os.path.join(OUT, "body.npz"), v=c[body], quads=np.array(quads), uv=np.array(uvs, np.float32), W=Wt[body], names=np.array(names),
                    jn=np.array(list(J)), jp=np.array([J[k] for k in J]))
json.dump({k: [round(float(x), 4) for x in J[k]] for k in J}, open(os.path.join(OUT, "joints.json"), "w"), indent=1)
print("BODY", len(body), "verts", len(quads), "quads", "unweighted", int((Wt[body].sum(1) < .5).sum()))
for k in ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes", "LeftEye"):
    print(k, np.round(J[k], 3))
