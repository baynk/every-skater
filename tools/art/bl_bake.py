"""Stage 3 (inside Blender): bake light for the world. One command does one job so jobs can be run apart.

blender -b --factory-startup -P tools/art/bl_bake.py -- --job A|B|V|P --res 2048 --spp 128 --out DIR [--pages 0 1]
  A  sky light with all bounces, white-free (irradiance / pi)
  B  bounced light of a white sun of irradiance pi (direct part left out: the game's sun is real time)
  L  the lit lamps of work/art/geo/lamps.json, white, 100 W each (times w), with all bounces
  V  share of the hemisphere that sees the back of a face (texels inside solids)
  M  masks: R openness within 0.45 m, G convex edges within 0.07 m, B openness within 2 m
  PA PB PV  the same at the probes of work/art/geo/probes.npz, six directions each
Results are float32 .npy files, rows from the top.
"""
import json
import os
import sys
import time

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
WORK = os.environ.get("ART_WORK") or os.path.join(ROOT, "work", "art")
LAMP = json.load(open(os.path.join(ROOT, "tools", "art", "look.json")))["lamp_color"]


def args():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--job", required=True)
    ap.add_argument("--res", type=int, default=2048)
    ap.add_argument("--spp", type=int, default=64)
    ap.add_argument("--out", default=os.path.join(WORK, "bake"))
    ap.add_argument("--pages", type=int, nargs="*")
    ap.add_argument("--bounces", type=int, default=5)
    ap.add_argument("--cpu", action="store_true")
    ap.add_argument("--sky", type=int, default=2048)
    return ap.parse_args(sys.argv[sys.argv.index("--") + 1:])


def setup(a):
    sc = bpy.context.scene
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    sc.render.engine = "CYCLES"
    c = sc.cycles
    if not a.cpu:
        p = bpy.context.preferences.addons["cycles"].preferences
        p.compute_device_type = "METAL"
        p.get_devices()
        for d in p.devices:
            d.use = d.type != "CPU"
        c.device = "GPU"
    c.samples = a.spp
    c.use_adaptive_sampling = False
    c.use_denoising = False
    c.max_bounces = a.bounces
    c.diffuse_bounces = a.bounces
    c.glossy_bounces = 0
    c.transmission_bounces = 4
    c.transparent_max_bounces = 12
    c.caustics_reflective = False
    c.caustics_refractive = False
    c.sample_clamp_indirect = 12.0
    c.sample_clamp_direct = 0.0
    c.use_auto_tile = False
    sc.render.bake.margin = 0
    sc.render.bake.use_clear = True
    sc.render.bake.use_selected_to_active = False
    return sc


def world(sc, a, on):
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    nt.links.new(bg.outputs[0], out.inputs[0])
    bg.inputs[0].default_value = (0, 0, 0, 1)
    if not on:
        return
    sky = np.load(os.path.join(WORK, "sky", "sky.npy"))
    f = max(1, sky.shape[1] // a.sky)
    h, wd = sky.shape[0] // f, sky.shape[1] // f
    sky = sky[:h * f, :wd * f].reshape(h, f, wd, f, 3).mean((1, 3))
    im = bpy.data.images.new("sky", wd, h, float_buffer=True, is_data=True)
    px = np.ones((h, wd, 4), np.float32)
    px[..., :3] = sky[::-1]
    im.pixels.foreach_set(px.ravel())
    im.update()
    im.pack()
    env = nt.nodes.new("ShaderNodeTexEnvironment")
    env.image = im
    env.interpolation = "Linear"
    nt.links.new(env.outputs[0], bg.inputs[0])
    # Blender's equirect: direction (x, y, z) -> u = atan2(y, -x) / 2 pi + 0.5, v = elevation. Ours: azimuth from +y clockwise.
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Rotation"].default_value = (0, 0, np.radians(90.0))
    nt.links.new(tc.outputs["Generated"], mp.inputs[0])
    nt.links.new(mp.outputs[0], env.inputs[0])
    w.cycles.sampling_method = "MANUAL"
    w.cycles.sample_map_resolution = 1024


def sun_lamp(sc):
    s = json.load(open(os.path.join(WORK, "sky", "sky.json")))
    d = np.array(s["dir"])
    b = np.array([d[0], -d[2], d[1]])
    import mathutils
    L = bpy.data.lights.new("sun", "SUN")
    L.energy = np.pi
    L.angle = np.radians(0.53)
    L.color = (1, 1, 1)
    o = bpy.data.objects.new("sun", L)
    o.rotation_euler = mathutils.Vector(b).to_track_quat("Z", "Y").to_euler()
    sc.collection.objects.link(o)


def lamps(sc):
    p = os.path.join(WORK, "geo", "lamps.json")
    for k, q in enumerate(json.load(open(p)) if os.path.exists(p) else []):
        if "area" in q:                                                # a pane that shines: so wide along x and along z
            L = bpy.data.lights.new("lamp%d" % k, "AREA")
            L.shape = "RECTANGLE"
            L.size, L.size_y = q["area"]
        else:
            L = bpy.data.lights.new("lamp%d" % k, "SPOT")
        L.energy = 100.0 * q.get("w", 1.0)
        if "color" in q:                                               # all of it is multiplied by the bulbs' colour afterwards (light.combine)
            L.color = [c / b for c, b in zip(q["color"], LAMP)]
        if "area" not in q:
            L.shadow_soft_size = 0.06
            L.spot_size = np.radians(q.get("cone", 168))
            L.spot_blend = 0.6
        o = bpy.data.objects.new("lamp%d" % k, L)
        o.location = (q["p"][0], -q["p"][2], q["p"][1])               # a spot looks down its own -z: straight down
        sc.collection.objects.link(o)


LOOSE = ("leaves", "bark", "water", "river_bed", "glass", "lamp_glass", "slate")       # cards and sheets with no inside


def materials(names, albedo, job, solid=0):
    out = []
    for k_, n in enumerate(names):
        m = bpy.data.materials.new(n)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        o = nt.nodes.new("ShaderNodeOutputMaterial")
        if job == "M":
            em = nt.nodes.new("ShaderNodeEmission")
            comb = nt.nodes.new("ShaderNodeCombineColor")
            for k, (dist, inside) in enumerate(((0.45, False), (0.07, True), (2.0, False))):
                ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
                ao.samples = 8
                ao.inside = inside
                ao.only_local = False
                ao.inputs["Distance"].default_value = dist
                if inside:
                    inv = nt.nodes.new("ShaderNodeMath")
                    inv.operation = "SUBTRACT"
                    inv.inputs[0].default_value = 1.0
                    nt.links.new(ao.outputs["AO"], inv.inputs[1])
                    nt.links.new(inv.outputs[0], comb.inputs[k])
                else:
                    nt.links.new(ao.outputs["AO"], comb.inputs[k])
            nt.links.new(comb.outputs[0], em.inputs[0])
            nt.links.new(em.outputs[0], o.inputs[0])
        elif job in ("V", "PV"):
            geo = nt.nodes.new("ShaderNodeNewGeometry")
            mix = nt.nodes.new("ShaderNodeMixShader")
            df = nt.nodes.new("ShaderNodeBsdfDiffuse")
            df.inputs[0].default_value = (1, 1, 1, 1)
            em = nt.nodes.new("ShaderNodeEmission")
            if k_ < solid and n not in LOOSE:             # the level's own solids only: plants and panes are sheets that are seen from both sides
                nt.links.new(geo.outputs["Backfacing"], mix.inputs[0])
            else:
                mix.inputs[0].default_value = 0.0
            nt.links.new(df.outputs[0], mix.inputs[1])
            nt.links.new(em.outputs[0], mix.inputs[2])
            nt.links.new(mix.outputs[0], o.inputs[0])
        else:
            c = albedo.get(n, [0.4, 0.4, 0.4])
            df = nt.nodes.new("ShaderNodeBsdfDiffuse")
            df.inputs[0].default_value = (*c[:3], 1)
            if len(c) > 3 and c[3] < 1.0:               # leaves and dirty glass let some light through
                tr = nt.nodes.new("ShaderNodeBsdfTransparent")
                mix = nt.nodes.new("ShaderNodeMixShader")
                mix.inputs[0].default_value = c[3]
                nt.links.new(tr.outputs[0], mix.inputs[1])
                nt.links.new(df.outputs[0], mix.inputs[2])
                nt.links.new(mix.outputs[0], o.inputs[0])
            else:
                nt.links.new(df.outputs[0], o.inputs[0])
        out.append(m)
    return out


def mesh(name, V, N, T, slot, mats, uv=None):
    used, inv = np.unique(T, return_inverse=True)
    T = inv.reshape(-1, 3)
    P = V[used]
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(P))
    b = np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1).astype(np.float32)
    me.vertices.foreach_set("co", b.ravel())
    me.loops.add(len(T) * 3)
    me.loops.foreach_set("vertex_index", T.ravel().astype(np.int32))
    me.polygons.add(len(T))
    me.polygons.foreach_set("loop_start", (np.arange(len(T)) * 3).astype(np.int32))
    ms, mi = np.unique(slot, return_inverse=True)
    for s in ms:
        me.materials.append(mats[s])
    me.polygons.foreach_set("material_index", mi.reshape(-1).astype(np.int32))
    me.polygons.foreach_set("use_smooth", np.ones(len(T), bool))
    if uv is not None:
        l = me.uv_layers.new(name="lm")
        q = uv[used][T.ravel()].astype(np.float32).copy()
        q[:, 1] = 1.0 - q[:, 1]
        l.data.foreach_set("uv", q.ravel())
        l.active = True
        l.active_render = True
    me.update(calc_edges=True)
    if N is not None:
        n = N[used]
        me.normals_split_custom_set_from_vertices(np.stack([n[:, 0], -n[:, 2], n[:, 1]], 1).astype(np.float32))
    me.validate(verbose=False)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def bake(sc, o, im, what):
    for m in o.data.materials:
        nt = m.node_tree
        t = nt.nodes.get("target") or nt.nodes.new("ShaderNodeTexImage")
        t.name = "target"
        t.image = im
        nt.nodes.active = t
        t.select = True
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    sc.render.bake.use_pass_direct = what != "INDIRECT"
    sc.render.bake.use_pass_indirect = True
    sc.render.bake.use_pass_color = False
    bpy.ops.object.bake(type="EMIT" if what == "EMIT" else "DIFFUSE")
    w, h = im.size
    px = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(px)
    return px.reshape(h, w, 4)[::-1]


def extras():
    """More geometry that blocks or bounces light but has no lightmap of its own: work/art/geo/extra_*.npz with V, N, T, slot names."""
    d = os.path.join(WORK, "geo")
    for f in sorted(os.listdir(d)):
        if f.startswith("extra_") and f.endswith(".npz"):
            yield f[6:-4], np.load(os.path.join(d, f), allow_pickle=False)


def main():
    a = args()
    t0 = time.time()
    sc = setup(a)
    os.makedirs(a.out, exist_ok=True)
    g = np.load(os.path.join(WORK, "geo", "world.npz"))
    info = json.load(open(os.path.join(WORK, "geo", "world.json")))
    albedo = json.load(open(os.path.join(WORK, "geo", "albedo.json")))
    import coats
    slot, names = coats.apply(g, info)                             # light bounces off the coat, not off what is under it
    solid = len(names)
    ex = list(extras())
    for _, e in ex:
        for n in e["slots"]:
            if str(n) not in names:
                names.append(str(n))
    mats = materials(names, albedo, a.job, solid)
    world(sc, a, a.job in ("A",) or a.job == "PA")
    if a.job in ("B", "PB"):
        sun_lamp(sc)
    if a.job in ("L", "PL"):
        lamps(sc)
    objs = {}
    tp = g["tpage"]
    for p in sorted(set(tp.tolist())):
        m = tp == p
        objs[p] = mesh("page%d" % p, g["V"], g["N"], g["T"][m], slot[m], mats, g["UV2"] if p >= 0 else None)
    for n, e in ex:
        if a.job in ("M", "V", "PV") and n == "windowpanes":
            continue
        sl = np.array([names.index(str(x)) for x in e["slots"]])[e["slot"]]
        mesh("extra_" + n, e["V"], e["N"] if "N" in e else None, e["T"], sl, mats)
    print("scene %.1fs" % (time.time() - t0), flush=True)
    if a.job in ("V", "PV"):
        sc.cycles.max_bounces = 1
        sc.cycles.diffuse_bounces = 1
    if a.job in ("PA", "PB", "PV", "PL"):
        probes(sc, a, mats)
        return
    for p, o in objs.items():
        if p < 0 or (a.pages and p not in a.pages):
            continue
        t = time.time()
        im = bpy.data.images.new("t%d" % p, a.res, a.res, alpha=True, float_buffer=True, is_data=True)
        px = bake(sc, o, im, "EMIT" if a.job == "M" else "INDIRECT" if a.job == "B" else "ALL")
        np.save(os.path.join(a.out, "%s_%d.npy" % (a.job, p)), px[..., :1 if a.job == "V" else 3].astype(np.float16))        # half floats: a quarter of the disk
        np.save(os.path.join(a.out, "cov_%d.npy" % p), px[..., 3] > 0.5)
        bpy.data.images.remove(im)
        print("job %s page %d res %d spp %d: %.1fs, mean %s" % (a.job, p, a.res, a.spp, time.time() - t, px[px[..., 3] > 0.5][:, :3].mean(0)), flush=True)


def probes(sc, a, mats):
    """Six tiny faces per probe, unseen by every ray, baked into one image with one texel per face."""
    q = np.load(os.path.join(WORK, "geo", "probes.npz"))["P"]
    n = len(q)
    ax = np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], float)
    W = 6 * max(1, int(np.ceil(np.sqrt(n / 6.0))))
    per = W // 6
    H = int(np.ceil(n / per))
    V, N, T, UV = [], [], [], []
    r = 0.004
    k = 0
    P = np.repeat(q, 6, 0)
    D = np.tile(ax, (n, 1))
    up = np.where(np.abs(D[:, 1:2]) > 0.5, np.array([[1.0, 0, 0]]), np.array([[0, 1.0, 0]]))
    s = np.cross(up, D)
    u = np.cross(D, s)
    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    V = np.stack([P + (s * i + u * j) * r for i, j in corners], 1).reshape(-1, 3)
    N = np.repeat(D, 4, 0)
    f = np.arange(6 * n)
    col = (np.arange(6 * n) // 6 % per) * 6 + np.arange(6 * n) % 6
    row = np.arange(6 * n) // 6 // per
    UV = np.stack([np.stack([(col + 0.5 + 0.48 * i) / W, (row + 0.5 + 0.48 * j) / H], 1) for i, j in corners], 1).reshape(-1, 2)
    T = np.concatenate([np.stack([f * 4, f * 4 + 1, f * 4 + 2], 1), np.stack([f * 4, f * 4 + 2, f * 4 + 3], 1)])
    m = bpy.data.materials.new("probe")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    o_ = nt.nodes.new("ShaderNodeOutputMaterial")
    df = nt.nodes.new("ShaderNodeBsdfDiffuse")
    df.inputs[0].default_value = (1, 1, 1, 1)
    nt.links.new(df.outputs[0], o_.inputs[0])
    o = mesh("probes", V, N, T, np.zeros(len(T), int), [m], UV)
    o.visible_camera = o.visible_diffuse = o.visible_glossy = o.visible_transmission = o.visible_shadow = o.visible_volume_scatter = False
    im = bpy.data.images.new("probes", W, H, alpha=True, float_buffer=True, is_data=True)
    t = time.time()
    px = bake(sc, o, im, "INDIRECT" if a.job == "PB" else "ALL")[..., :3]             # what shines by itself counts as direct
    out = px[row, col].reshape(n, 6, 3)
    np.save(os.path.join(a.out, "%s.npy" % a.job), out.astype(np.float32))
    print("job %s %d probes: %.1fs mean %s" % (a.job, n, time.time() - t, out.mean((0, 1))), flush=True)


main()
