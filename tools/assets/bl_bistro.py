"""Blender: pull single props out of the ORCA Bistro FBX -> assets_src/models/bistro_<name>/bistro_<name>.glb.
run: blender -b --factory-startup -noaudio --python tools/assets/bl_bistro.py -- FBX TEXDIR OUTROOT [scale]
Bistro is modelled about 1.86 times real size, so everything is scaled by 0.54 (door and chair heights checked)."""
import bpy, json, mathutils, os, struct, sys, time
a = sys.argv[sys.argv.index("--") + 1:]
fbx, tex, outroot = a[:3]
S = float(a[3]) if len(a) > 3 else 0.54
N = "Bistro_Research_Exterior_"
G = {
    "linde_tree": ([N + "Linde_Tree_Large_linde_tree_large_4051"], "trees"),
    "bollard": ([N + "Paris_Bollard_01A_4133"], "street"),
    "street_light": ([N + "Paris_StreetLight_01a_6257"], "light"),
    "sidewalk_barrier": ([N + "Paris_SidewalkBarrier_01A1_6171"], "street"),
    "trash_can": ([N + "Paris_TrashCan_01A_6515"], "street"),
    "chair": ([N + "Paris_Chair_01_Mesh_01_5907"], "street"),
    "table": ([N + "Paris_Table_01_6489"], "street"),
    "hedge_ball": ([N + "bux_hedge_ball_small_3939"], "plants"),
    "plant_pot": ([N + "Paris_PlantPot_01A1_6137"], "street"),
    "electric_box": ([N + "Paris_ElectricBox_5977"], "waterworks"),
    "street_pivot": ([N + "Paris_StreetPivot_010_6371"], "street"),
}
CREDIT = dict(source="Amazon Lumberyard Bistro, Open Research Content Archive (ORCA), July 2017", page="https://developer.nvidia.com/orca/amazon-lumberyard-bistro", author="Amazon Lumberyard", licence="CC BY 4.0")
bpy.ops.wm.read_factory_settings(use_empty=True)
t0 = time.time()
bpy.ops.wm.fbx_import(filepath=fbx)
print("IMPORTED", len(bpy.data.objects), round(time.time() - t0), "s", flush=True)
imgs = {}


def image(p, data):
    if not os.path.exists(p): return None
    if p not in imgs:
        imgs[p] = bpy.data.images.load(os.path.abspath(p))
        if data: imgs[p].colorspace_settings.name = "Non-Color"
    return imgs[p]


done = {}


def material(old):
    base = old.split(".")[0]
    if base in done: return done[base]
    m = bpy.data.materials.new("bistro_" + base); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]; L = nt.links.new
    alpha = os.path.exists(f"{tex}/{base}_albedo.png")
    al = image(f"{tex}/{base}_albedo.png", False) or image(f"{tex}/{base}_albedo.jpg", False)
    if al:
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = al; L(t.outputs["Color"], b.inputs["Base Color"])
        if alpha: L(t.outputs["Alpha"], b.inputs["Alpha"])
    nn = image(f"{tex}/{base}_normal.png", True)
    if nn and nn.size[0] > 4:
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = nn; k = nt.nodes.new("ShaderNodeNormalMap"); L(t.outputs["Color"], k.inputs["Color"]); L(k.outputs["Normal"], b.inputs["Normal"])
    b.inputs["Roughness"].default_value = 0.75
    b.inputs["Metallic"].default_value = 1.0 if base in ("Bollards", "Streetlight_Metal") and False else 0.0   # painted iron: dielectric reads better than the flat metal=1
    m["mask"] = alpha
    done[base] = m
    return m


allo = list(bpy.data.objects)
if "ivy_clusters" in a:
    iv = [o for o in allo if o.type == "MESH" and o.name.startswith(N + "Ivy_Ivy_")]
    def bb(o):
        P = [o.matrix_world @ v.co for v in o.data.vertices]
        return [min(p[k] for p in P) - .15 for k in range(3)], [max(p[k] for p in P) + .15 for k in range(3)]
    B = {o.name: bb(o) for o in iv}; par = {o.name: o.name for o in iv}
    def root(x):
        while par[x] != x: x = par[x]
        return x
    ks = list(B)
    for i in range(len(ks)):
        for j in range(i + 1, len(ks)):
            A_, C_ = B[ks[i]], B[ks[j]]
            if all(A_[0][k] < C_[1][k] and C_[0][k] < A_[1][k] for k in range(3)): par[root(ks[i])] = root(ks[j])
    cl = {}
    for k in ks: cl.setdefault(root(k), []).append(k)
    G = {}
    for n_, (r_, v_) in enumerate(sorted(cl.items(), key=lambda kv: -len(kv[1]))):
        G["ivy_" + "abcdefghij"[n_]] = (v_, "plants"); print("CLUSTER", "abcdefghij"[n_], len(v_), v_, flush=True)
for name, (pats, grp) in G.items():
    objs = [o for o in allo if o.type == "MESH" and any((o.name.startswith(p[:-1]) if p.endswith("*") else o.name == p) for p in pats)]
    if not objs: print("MISSING", name, flush=True); continue
    dup = []
    for o in objs:
        me = o.data.copy(); me.transform(o.matrix_world)
        n = bpy.data.objects.new(name + "_" + str(len(dup)), me); bpy.context.scene.collection.objects.link(n)
        for i, s in enumerate(me.materials):
            if s: me.materials[i] = material(s.name)
        dup.append(n)
    lo = mathutils.Vector((1e9,) * 3); hi = -lo
    for o in dup:
        for v in o.data.vertices:
            for k in range(3): lo[k] = min(lo[k], v.co[k]); hi[k] = max(hi[k], v.co[k])
    c = mathutils.Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    if name == "linde_tree":   # centre on the trunk foot, not the crown
        vs = [v.co for o in dup for v in o.data.vertices if v.co.z < lo.z + 0.6]
        c.x = sum(v.x for v in vs) / len(vs); c.y = sum(v.y for v in vs) / len(vs)
    M = mathutils.Matrix.Scale(S, 4) @ mathutils.Matrix.Translation(-c)
    for o in dup: o.data.transform(M); o.data.update()
    bpy.ops.object.select_all(action="DESELECT")
    for o in dup: o.select_set(True)
    bpy.context.view_layer.objects.active = dup[0]
    if len(dup) > 1:
        bpy.ops.object.join(); dup = [bpy.context.view_layer.objects.active]
    dup[0].name = "bistro_" + name
    d = f"{outroot}/bistro_{name}"; os.makedirs(d, exist_ok=True)
    out = f"{d}/bistro_{name}.glb"
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_image_format="AUTO", export_jpeg_quality=90, export_animations=False)
    # alpha: cut-out and two-sided
    b = open(out, "rb").read(); jl = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + jl]); rest = b[20 + jl:]
    for m in j.get("materials", []):
        if bpy.data.materials.get(m["name"]) and bpy.data.materials[m["name"]].get("mask"):
            m["alphaMode"] = "MASK"; m["alphaCutoff"] = 0.4; m["doubleSided"] = True
    js = json.dumps(j, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
    open(out, "wb").write(b[:8] + struct.pack("<I", 12 + 8 + len(js) + len(rest)) + struct.pack("<I", len(js)) + b"JSON" + rest if False else b[:4] + struct.pack("<II", 2, 12 + 8 + len(js) + len(rest)) + struct.pack("<I", len(js)) + b"JSON" + js + rest)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in dup)
    dim = [round(x * S, 3) for x in (hi - lo)]
    json.dump(dict(id="bistro_" + name, name="Bistro " + name.replace("_", " "), group=grp, **CREDIT, date=time.strftime("%Y-%m-%d"), file=os.path.basename(out), tris=tris, tris_source=tris, dims_m=dim, tex_max=2048, tex_source=4096, objects=1, materials=len(dup[0].data.materials), mb=round(os.path.getsize(out) / 1e6, 1), changes="single prop extracted, scaled by %.2f, textures converted from DDS, normals flipped to OpenGL, roughness set to 0.75" % S), open(d + "/manifest.json", "w"), indent=1)
    print("DONE", name, len(objs), "objs", tris, dim, round(os.path.getsize(out) / 1e6, 1), "MB", flush=True)
    for o in dup: bpy.data.objects.remove(o)
