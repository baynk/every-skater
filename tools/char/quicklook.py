"""Clay/texture quick look at downloaded models (Workbench, fast; no Cycles kernels).

  blender -b --factory-startup --python-exit-code 1 -P tools/char/quicklook.py -- OUTDIR [--tex] [--res 700] FILE.glb [FILE ...]
"""
import bpy, math, os, sys
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
out = a[0]; tex = "--tex" in a
res = 700
if "--res" in a:
    res = int(a[a.index("--res") + 1])
files = [f for f in a[1:] if f.endswith((".glb", ".gltf", ".fbx", ".obj"))]
os.makedirs(out, exist_ok=True)
for f in files:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if f.endswith((".glb", ".gltf")):
        bpy.ops.import_scene.gltf(filepath=f)
    elif f.endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=f)
    else:
        bpy.ops.wm.obj_import(filepath=f)
    ms = [o for o in bpy.data.objects if o.type == "MESH"]
    pts = []
    for o in ms:
        pts += [o.matrix_world @ Vector(c) for c in o.bound_box]
    mn = Vector([min(p[i] for p in pts) for i in range(3)]); mx = Vector([max(p[i] for p in pts) for i in range(3)])
    c = (mn + mx) / 2; r = (mx - mn).length / 2
    s = bpy.context.scene
    s.render.engine = "BLENDER_WORKBENCH"
    sh = s.display.shading
    sh.light = "STUDIO"; sh.color_type = "TEXTURE" if tex else "SINGLE"
    sh.single_color = (.62, .62, .62)
    sh.show_cavity = True; sh.cavity_type = "BOTH"; sh.show_shadows = True
    s.display.render_aa = "8"
    s.render.resolution_x = res; s.render.resolution_y = res
    s.view_settings.view_transform = "Standard"
    s.world = bpy.data.worlds.new("w"); s.world.color = (.25, .25, .27)
    cd = bpy.data.cameras.new("c"); cam = bpy.data.objects.new("c", cd); s.collection.objects.link(cam); s.camera = cam
    cd.lens = 70; cd.clip_end = r * 40; cd.clip_start = r * .01
    d = r / math.tan(cd.angle / 2) * 1.02
    n = os.path.splitext(os.path.basename(f))[0]
    for nm, az, el in (("f", 25, 8), ("s", 100, 8), ("b", 205, 8)):
        p = c + Vector((math.sin(math.radians(az)) * math.cos(math.radians(el)), -math.cos(math.radians(az)) * math.cos(math.radians(el)), math.sin(math.radians(el)))) * d
        cam.location = p; cam.rotation_euler = (c - p).to_track_quat("-Z", "Y").to_euler()
        s.render.filepath = os.path.join(out, f"{n}_{nm}.png"); s.render.image_settings.file_format = "PNG"
        bpy.ops.render.render(write_still=True)
    print("QL", n, [round(x, 3) for x in mn], [round(x, 3) for x in mx], sum(len(o.data.polygons) for o in ms), flush=True)
