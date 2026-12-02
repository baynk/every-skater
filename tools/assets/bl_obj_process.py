"""Blender: normalise raw Objaverse GLBs -> assets_src/models/<name>/<name>.glb (metres, base at 0, decimated, textures capped).
run: blender -b --factory-startup -noaudio --python tools/assets/bl_obj_process.py -- ROOT [name ...]"""
import bpy, json, math, mathutils, os, sys, time
a = sys.argv[sys.argv.index("--") + 1:]
ROOT = a[0]; sys.path.insert(0, ROOT + "/tools/assets")
from obj_picks import P
only = a[1:]


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


for name, (uid, ax, metres, max_tris, tex, grp) in P.items():
    if only and name not in only: continue
    d = f"{ROOT}/assets_src/models/{name}"; raw = d + "/raw/model.glb"
    if not os.path.exists(raw) or (os.path.exists(d + "/manifest.json") and not only): continue
    try:
        clear()
        bpy.ops.import_scene.gltf(filepath=raw)
        # drop cameras, lights, empties with no mesh children; bake armatures away
        for o in list(bpy.data.objects):
            if o.type in {"CAMERA", "LIGHT"}: bpy.data.objects.remove(o)
        ms = [o for o in bpy.data.objects if o.type == "MESH"]
        for o in ms:
            for m in list(o.modifiers): o.modifiers.remove(m)
            if o.animation_data: o.animation_data_clear()
            if o.data.shape_keys: o.shape_key_clear()
        for o in ms:
            w = o.matrix_world.copy(); o.parent = None; o.matrix_world = w
        for o in list(bpy.data.objects):
            if o.type != "MESH": bpy.data.objects.remove(o)
        bpy.ops.object.select_all(action="DESELECT")
        for o in ms: o.select_set(True)
        bpy.context.view_layer.objects.active = ms[0]
        for o in ms:
            if o.data.users > 1: o.data = o.data.copy()
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in ms)
        if tris > max_tris * 1.05:
            r = max_tris / tris
            for o in ms:
                m = o.modifiers.new("dec", "DECIMATE"); m.ratio = r
                bpy.context.view_layer.objects.active = o
                bpy.ops.object.modifier_apply(modifier="dec")
        lo = mathutils.Vector((1e9,) * 3); hi = -lo
        for o in ms:
            for v in o.data.vertices:
                for k in range(3): lo[k] = min(lo[k], v.co[k]); hi[k] = max(hi[k], v.co[k])
        size = hi - lo
        s = 1.0
        if ax == "h" and size.z > 0: s = metres / size.z
        elif ax == "l": s = metres / max(size.x, size.y)
        elif ax == "s": s = metres
        c = mathutils.Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
        M = mathutils.Matrix.Scale(s, 4) @ mathutils.Matrix.Translation(-c)
        for o in ms: o.data.transform(M); o.data.update()
        ims = [im for im in bpy.data.images if im.size[0] > 0]
        src_max = max([max(im.size) for im in ims] or [0])
        for im in ims:
            if max(im.size) > tex:
                k = tex / max(im.size); im.scale(max(1, int(im.size[0] * k)), max(1, int(im.size[1] * k)))
        out = f"{d}/{name}.glb"
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_image_format="AUTO", export_jpeg_quality=88, export_animations=False, export_apply=True, export_tangents=False)
        t2 = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in ms)
        cr = json.load(open(d + "/raw/credit.json"))
        dim = [round(x * s, 3) for x in size]
        cr.update(file=f"{name}.glb", tris_source=tris, tris=t2, dims_m=dim, scale_applied=round(s, 6), tex_source=src_max, tex_max=min(src_max, tex), objects=len(ms), materials=len(bpy.data.materials), mb=round(os.path.getsize(out) / 1e6, 1), changes="scaled to metres, origin at base, textures capped at %d px%s" % (tex, ", decimated" if t2 < tris else ""))
        json.dump(cr, open(d + "/manifest.json", "w"), indent=1)
        print("DONE", name, tris, "->", t2, dim, "tex", src_max, cr["mb"], "MB", flush=True)
    except Exception as e:
        print("FAIL", name, repr(e)[:300], flush=True)
