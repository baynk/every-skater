"""Stage 3d: light beanie with the scan baked on to it.

  blender -b --factory-startup --python-exit-code 1 -P tools/char/hero/hat_bake.py -- PRESET TRIS SIZE

Writes hat_lo.npz (v n f uv, rest pose) and tex/hat_{albedo,normal}.png. The maker's woven label is baked blank.
"""
import bpy, json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, ".."))
import hatfit
preset, tris, size = sys.argv[sys.argv.index("--") + 1:][:3]; tris, size = int(tris), int(size)
OUT = os.path.join(ROOT, "work/hero", preset); os.makedirs(OUT + "/tex", exist_ok=True)
p = json.load(open(OUT + "/hat.json"))
bpy.ops.wm.read_factory_settings(use_empty=True)
import addon_utils
addon_utils.enable("cycles")
sc = bpy.context.scene
# ---- light mesh
d = np.load(OUT + "/hat_light.npz")
me = bpy.data.meshes.new("lo"); me.from_pydata(d["v"].tolist(), [], d["f"].tolist()); me.update(); me.validate()
lo = bpy.data.objects.new("lo", me); sc.collection.objects.link(lo)
bpy.context.view_layer.objects.active = lo; lo.select_set(True)
m = lo.modifiers.new("s", "SMOOTH"); m.factor = .5; m.iterations = 3            # knit ridges belong in the normal map
bpy.ops.object.modifier_apply(modifier="s")
m = lo.modifiers.new("d", "DECIMATE"); m.ratio = tris / len(me.polygons); bpy.ops.object.modifier_apply(modifier="d")
me = lo.data; me.shade_smooth()
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.uv.smart_project(angle_limit=np.radians(72), island_margin=.012); bpy.ops.uv.pack_islands(margin=.012)
bpy.ops.object.mode_set(mode="OBJECT")
print("HAT lo", len(me.polygons))
# ---- scan
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, p["scan"])); bpy.context.view_layer.update()
hi = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
lab_lo, lab_hi = np.array(p["label"][0]), np.array(p["label"][1])
for o in hi:
    M = np.array(o.matrix_world); h = o.data
    co = np.empty(len(h.vertices) * 3, np.float32); h.vertices.foreach_get("co", co); co = co.reshape(-1, 3).astype(float) @ M[:3, :3].T + M[:3, 3]
    raw = co * p["unit"]; x = hatfit.apply(raw, p)
    o.parent = None; o.matrix_world.identity()
    h.vertices.foreach_set("co", x.astype(np.float32).ravel())
    at = h.attributes.new("label", "FLOAT", "POINT"); inside = ((raw > lab_lo) & (raw < lab_hi)).all(1).astype(np.float32); at.data.foreach_set("value", inside)
    h.update(); h.shade_smooth()
mat = hi[0].data.materials[0]; nt = mat.node_tree
image = next(n.image for n in nt.nodes if n.type == "TEX_IMAGE"); nt.nodes.clear()
tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = image
out = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission"); mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; a = nt.nodes.new("ShaderNodeAttribute"); a.attribute_name = "label"
gt = nt.nodes.new("ShaderNodeMath"); gt.operation = "GREATER_THAN"; gt.inputs[1].default_value = .01
nt.links.new(a.outputs["Fac"], gt.inputs[0]); nt.links.new(gt.outputs[0], mix.inputs["Factor"])
nt.links.new(tex.outputs[0], mix.inputs[6]); mix.inputs[7].default_value = (*p["label_rgb"], 1)
nt.links.new(mix.outputs[2], em.inputs["Color"]); nt.links.new(em.outputs[0], out.inputs["Surface"])
# ---- bake
sc.render.engine = "CYCLES"; cp = bpy.context.preferences.addons["cycles"].preferences; cp.compute_device_type = "METAL"; cp.get_devices()
for dv in cp.devices:
    dv.use = dv.type == "METAL"
sc.cycles.device = "GPU"; sc.cycles.samples = 8
lm = bpy.data.materials.new("lo"); lm.use_nodes = True; ln = lm.node_tree; lo.data.materials.clear(); lo.data.materials.append(lm)
bpy.ops.object.select_all(action="DESELECT")
for o in hi:
    o.select_set(True)
lo.select_set(True); bpy.context.view_layer.objects.active = lo
for kind in ("albedo", "normal"):
    im = bpy.data.images.new(kind, size, size); im.colorspace_settings.name = "sRGB" if kind == "albedo" else "Non-Color"
    t = ln.nodes.new("ShaderNodeTexImage"); t.image = im; ln.nodes.active = t
    sc.render.bake.use_selected_to_active = True; sc.render.bake.cage_extrusion = .006; sc.render.bake.max_ray_distance = .016; sc.render.bake.margin = 12
    bpy.ops.object.bake(type="EMIT" if kind == "albedo" else "NORMAL")
    im.filepath_raw = OUT + f"/tex/hat_{kind}.png"; im.file_format = "PNG"; im.save(); print("baked", kind, flush=True)
me = lo.data; me.calc_loop_triangles(); ul = me.uv_layers.active.data
V = np.array([v.co for v in me.vertices]); Nn = np.array([v.normal for v in me.vertices])
T = np.array([list(t.vertices) for t in me.loop_triangles]); U = np.array([[tuple(ul[l].uv) for l in t.loops] for t in me.loop_triangles])
key = np.c_[T.ravel(), (U.reshape(-1, 2) * 1e5).round().astype(int)]
_, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); vi = T.ravel()[first]
np.savez_compressed(OUT + "/hat_lo.npz", v=V[vi], n=Nn[vi], f=inv.ravel().reshape(-1, 3), uv=U.reshape(-1, 2)[first])
print("HAT", len(T), "tris", len(vi), "verts")
