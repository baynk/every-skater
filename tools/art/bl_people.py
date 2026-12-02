"""The people of the place, read out of their files (inside Blender): the Rocketbox avatars and what the Rocketbox clips do with their bones.

blender -b --factory-startup --python-exit-code 1 -P tools/art/bl_people.py -- OUTDIR
Reads assets_src/characters/rocketbox/NAME/Export/NAME.fbx and assets_src/mocap/rocketbox_fbx/CLIP.fbx for what tools/art/people.py asks for (CAST, CLIPS), writes OUTDIR/raw_NAME.npz and OUTDIR/clip_CLIP.npz:
metres, y up, facing +z. What is there already is left."""
import glob
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import people  # noqa: E402  (numpy only)

OUT = sys.argv[sys.argv.index("--") + 1]
SRC = people.SRC
# Blender (x right of who faces -y, z up) to ours
TURN = np.array([[1.0, 0, 0, 0], [0, 0, 1.0, 0], [0, -1.0, 0, 0], [0, 0, 0, 1.0]])


def mat(m):
    return np.array([list(r) for r in m], float)


def fresh(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    return next(o for o in bpy.data.objects if o.type == "ARMATURE")


def avatar(name):
    out = os.path.join(OUT, "raw_%s.npz" % name)
    if os.path.exists(out):
        return
    arm = fresh(os.path.join(SRC, "characters/rocketbox", name, "Export", name + ".fbx"))
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()
    W = TURN @ mat(arm.matrix_world)
    bones = list(arm.data.bones)
    at = {b.name: i for i, b in enumerate(bones)}
    rest = np.array([W @ mat(b.matrix_local) for b in bones])
    parent = np.array([at[b.parent.name] if b.parent else -1 for b in bones])
    P, N, UV, M, B, K, T = [], [], [], [], [], [], []
    n0 = 0
    for o in [m for m in bpy.data.objects if m.type == "MESH" and "hipoly" in m.name.lower()]:
        me = o.data
        me.calc_loop_triangles()
        w = TURN @ mat(o.matrix_world)
        nm = np.linalg.inv(w[:3, :3]).T
        vw = []
        names = {g.index: at.get(g.name, -1) for g in o.vertex_groups}
        for v in me.vertices:
            g = sorted(((e.weight, names[e.group]) for e in v.groups if names.get(e.group, -1) >= 0 and e.weight > 1e-4), reverse=True)[:4]
            s = sum(a for a, _ in g) or 1.0
            vw.append(([b for _, b in g] + [0] * 4)[:4] + ([a / s for a, _ in g] + [0.0] * 4)[:4])
        vw = np.array(vw)
        uv = me.uv_layers.active.data
        kind = []
        for s in o.material_slots:
            q = s.material.name.lower()
            kind.append(1 if "head" in q else 2 if "opac" in q else 0)
        for t in me.loop_triangles:
            for li, vi, nn in zip(t.loops, t.vertices, t.split_normals):
                P.append((w @ np.append(np.array(me.vertices[vi].co), 1.0))[:3])
                q = nm @ np.array(nn)
                N.append(q / max(np.linalg.norm(q), 1e-9))
                UV.append((uv[li].uv[0], uv[li].uv[1]))
                M.append(kind[t.material_index])
                B.append(vw[vi, :4])
                K.append(vw[vi, 4:])
    P, N, UV, M, B, K = map(np.array, (P, N, UV, M, B, K))
    key = np.column_stack([np.round(P * 1e5), np.round(N * 500), np.round(UV * 20000), M]).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    T = inv.reshape(-1, 3)
    np.savez_compressed(out, P=P[first], N=N[first], UV=UV[first], M=M[first], B=B[first].astype(int), K=K[first], T=T, names=np.array([b.name for b in bones]), parent=parent, rest=rest)
    print("avatar", name, len(first), "points", len(T), "triangles", len(bones), "bones", "tall %.2f" % np.ptp(P[:, 1]))


def clip(name, t0, secs):
    out = os.path.join(OUT, "clip_%s.npz" % name)
    if os.path.exists(out):
        return
    arm = fresh(os.path.join(SRC, "mocap/rocketbox_fbx", name + ".fbx"))
    sc = bpy.context.scene
    fps = sc.render.fps / sc.render.fps_base
    acts = [a for a in bpy.data.actions if a.frame_range[1] > a.frame_range[0] + 1]
    a0 = min(a.frame_range[0] for a in acts)
    a1 = max(a.frame_range[1] for a in acts)
    n = int(min(secs, (a1 - a0) / fps - t0) * people.FPS)
    names = [b.name for b in arm.pose.bones]
    G = np.zeros((n, len(names), 4, 4))
    for k in range(n):
        f = a0 + (t0 + k / people.FPS) * fps
        sc.frame_set(int(f), subframe=float(f - int(f)))
        W = TURN @ mat(arm.matrix_world)
        for i, b in enumerate(arm.pose.bones):
            G[k, i] = W @ mat(b.matrix)
    np.savez_compressed(out, G=G.astype(np.float32), names=np.array(names))
    print("clip", name, n, "pictures of", round((a1 - a0) / fps, 1), "s")


os.makedirs(OUT, exist_ok=True)
for c in people.CAST:
    avatar(c["who"])
for k, (t0, secs) in people.CLIPS.items():
    clip(k, t0, secs)
