"""Triangles, bones and texture sizes of the Rocketbox avatars kept here.

  blender -b --factory-startup --python-exit-code 1 -P tools/char/rocketbox_stats.py -- OUT.tsv
"""
import bpy, glob, os, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
out = sys.argv[sys.argv.index("--") + 1]
rows = ["avatar\ttriangles_hipoly\tbones\tfinger_bones_per_hand\ttoe_bones\ttwist_bones\tface_bones\ttextures\ttexture_size\theight_m"]
for d in sorted(glob.glob(os.path.join(ROOT, "assets_src/characters/rocketbox/*"))):
    n = os.path.basename(d)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.join(d, "Export", n + ".fbx"))
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    ms = [o for o in bpy.data.objects if o.type == "MESH"]; hp = [m for m in ms if "hipoly" in m.name.lower()] or ms
    tris = 0; zs = []
    for m in hp:
        m.data.calc_loop_triangles(); tris += len(m.data.loop_triangles)
        zs += [(m.matrix_world @ v.co).z for v in m.data.vertices]
    b = [x.name for x in arm.data.bones]; low = [x.lower() for x in b]
    tex = glob.glob(os.path.join(d, "Textures", "*.png")) + glob.glob(os.path.join(d, "Textures", "*.tga"))
    size = set()
    for t in tex:
        im = bpy.data.images.load(t); size.add("%dx%d" % tuple(im.size)); bpy.data.images.remove(im)
    rows.append("\t".join(str(x) for x in (n, tris, len(b), sum(" l finger" in x and "nub" not in x for x in low), sum("toe" in x and "nub" not in x for x in low), sum("twist" in x for x in low),
                                           sum(any(k in x for k in ("eye", "jaw", "lip", "brow", "cheek", "mouth", "nose", "tongue")) for x in low), len(tex), "/".join(sorted(size)), round(max(zs) - min(zs), 2))))
    print("ROW", rows[-1], flush=True)
open(out, "w").write("\n".join(rows) + "\n")
