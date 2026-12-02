"""List the Rocketbox FBX animation clips: frame rate, length and how the hips and head move.

  blender -b --factory-startup --python-exit-code 1 -P tools/char/mocap_fbx_index.py -- OUT.tsv

Reads assets_src/mocap/rocketbox_fbx/*.fbx. Heights are in metres above the lowest foot point of the clip.
"""
import bpy, glob, os, sys
import numpy as np
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
out = sys.argv[sys.argv.index("--") + 1]
rows = ["file\tframes\tfps\tseconds\thip_start\thip_low\thip_high\thead_low\thips_travel_m"]
for p in sorted(glob.glob(os.path.join(ROOT, "assets_src/mocap/rocketbox_fbx/*.fbx"))):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=p)
    sc = bpy.context.scene; fps = sc.render.fps / sc.render.fps_base
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    acts = [a for a in bpy.data.actions if a.frame_range[1] > a.frame_range[0] + 1]
    a0 = min(int(a.frame_range[0]) for a in acts); a1 = max(int(a.frame_range[1]) for a in acts)
    names = {b.name.lower(): b.name for b in arm.pose.bones}
    pick = lambda *c: next(names[k] for k in names if any(k.endswith(x) for x in c))
    hip, head = pick("pelvis"), pick("bip01 head"); feet = [names[k] for k in names if k.endswith(("l toe0", "r toe0", "l foot", "r foot"))]
    H, D, F = [], [], []
    for f in np.unique(np.linspace(a0, a1, min(a1 - a0 + 1, 80)).astype(int)):
        sc.frame_set(int(f)); M = arm.matrix_world
        H.append(np.array(M @ arm.pose.bones[hip].head)); D.append(np.array(M @ arm.pose.bones[head].head)[2]); F.append(min((M @ arm.pose.bones[b].head).z for b in feet))
    H, D = np.array(H), np.array(D); z = min(F)
    travel = np.linalg.norm(np.diff(H[:, :2], axis=0), axis=1).sum()
    rows.append("%s\t%d\t%g\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f" % (os.path.basename(p), a1 - a0 + 1, fps, (a1 - a0) / fps, H[0, 2] - z, H[:, 2].min() - z, H[:, 2].max() - z, D.min() - z, travel))
    print("ROW", rows[-1], flush=True)
open(out, "w").write("\n".join(rows) + "\n")
print("wrote", out, len(rows) - 1)
