"""Clay view of npz meshes (keys v, f or quads), quick (Workbench).

  blender -b --factory-startup --python-exit-code 1 -P tools/char/hero/show.py -- OUT.png [--views f,s,b,q] [--res 700] [--zoom z0,z1] FILE.npz[:r,g,b] ...
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
out = a.pop(0)


def opt(k, d):
    if k in a:
        i = a.index(k); v = a[i + 1]; del a[i:i + 2]; return v
    return d


views = opt("--views", "f,q,s,b").split(","); res = int(opt("--res", "700")); zoom = opt("--zoom", "")
bpy.ops.wm.read_factory_settings(use_empty=True)
s = bpy.context.scene
allv = []
for k, f in enumerate(a):
    col = (.62, .62, .62)
    if ":" in f:
        f, c = f.split(":"); col = tuple(float(x) for x in c.split(","))
    d = np.load(f)
    v = d["v"]; fa = d["f"] if "f" in d else d["quads"]
    me = bpy.data.meshes.new("m%d" % k)
    me.from_pydata(v.tolist(), [], [list(dict.fromkeys(q)) for q in fa.tolist()]); me.update()
    me.shade_smooth()
    o = bpy.data.objects.new("m%d" % k, me); s.collection.objects.link(o)
    o.color = (*col, 1)
    allv.append(v)
v = np.concatenate(allv)
mn, mx = v.min(0), v.max(0)
if zoom:
    z0, z1 = [float(x) for x in zoom.split(",")]
    sel = v[(v[:, 2] > z0) & (v[:, 2] < z1)]; mn, mx = sel.min(0), sel.max(0); mn[2], mx[2] = z0, z1
c = Vector((mn + mx) / 2); r = float(np.linalg.norm(mx - mn)) / 2
s.render.engine = "BLENDER_WORKBENCH"
sh = s.display.shading
sh.light = "STUDIO"; sh.color_type = "OBJECT"; sh.show_cavity = True; sh.cavity_type = "BOTH"; sh.show_shadows = True; sh.shadow_intensity = .35
s.display.render_aa = "8"
s.render.resolution_x = res; s.render.resolution_y = int(res * 1.25)
s.view_settings.view_transform = "Standard"
s.world = bpy.data.worlds.new("w"); s.world.color = (.2, .2, .22)
cd = bpy.data.cameras.new("c"); cam = bpy.data.objects.new("c", cd); s.collection.objects.link(cam); s.camera = cam
cd.lens = 60; cd.clip_end = 60; cd.clip_start = .02
h = (mx - mn)[2] / 2; wd = max((mx - mn)[0], (mx - mn)[1]) / 2
d = max(h / math.tan(math.atan(18 / 60)), wd / math.tan(math.atan(18 / 60) * .8)) * 1.04 + wd * .6
AZ = dict(f=0, q=35, s=90, b=180, bq=215, fl=-35, top=0)
fs = []
for w in views:
    az = AZ[w]; el = 60 if w == "top" else 6
    p = c + Vector((math.sin(math.radians(az)) * math.cos(math.radians(el)), -math.cos(math.radians(az)) * math.cos(math.radians(el)), math.sin(math.radians(el)))) * d
    cam.location = p; cam.rotation_euler = (c - p).to_track_quat("-Z", "Y").to_euler()
    f = out[:-4] + "_" + w + ".png"; s.render.filepath = os.path.abspath(f); s.render.image_settings.file_format = "PNG"
    bpy.ops.render.render(write_still=True); fs.append(f)
print("SHOW", fs)
