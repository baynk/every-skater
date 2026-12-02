"""Draws what dump.gd wrote, in Blender without a window (called by plain.py; README.md).
    blender -b --factory-startup -P tools/film/plain/draw.py -- JOB.json
The job: {dump, out, pictures: [number of the row in frames.bin], cams: file of float32 (n, 13): 3x4 of the camera as the game has it, its field of view
from top to bottom in degrees; size, colors: file of float32 (vertices, 3) linear, ground: npz, engine, samples}. The game's y is up: here z is."""
import json
import os
import sys
import time

T0 = time.time()
import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import body

job = json.load(open(sys.argv[sys.argv.index("--") + 1]))


def zup(a):
    """The game's places (y up) as Blender's (z up); nothing is mirrored."""
    return np.stack([a[..., 0], -a[..., 2], a[..., 1]], axis=-1)


def mesh_of(name, verts, tris):
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(verts))
    me.vertices.foreach_set("co", np.asarray(verts, np.float32).ravel())
    me.loops.add(len(tris) * 3)
    me.loops.foreach_set("vertex_index", np.asarray(tris, np.int32).ravel())
    me.polygons.add(len(tris))
    me.polygons.foreach_set("loop_start", np.arange(0, len(tris) * 3, 3, dtype=np.int32))
    me.update(calc_edges=True)
    return me


def put(name, me, mat):
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if mat is not None:
        me.materials.append(mat)
    return ob


def nodes_of(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bs = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bs.outputs[0], out.inputs[0])
    return m, nt, bs


def set_in(bs, names, v):
    for n in names:
        if n in bs.inputs:
            bs.inputs[n].default_value = v
            return


def figure_material():
    m, nt, bs = nodes_of("figure")
    at = nt.nodes.new("ShaderNodeAttribute")
    at.attribute_name = "c"
    nt.links.new(at.outputs["Color"], bs.inputs["Base Color"])
    set_in(bs, ["Roughness"], 0.8)
    set_in(bs, ["Specular IOR Level", "Specular"], 0.25)
    return m


def ground_material():
    """Mid grey with a thin line every metre, on the ground and on walls. How thick a line is grows with how far off it is."""
    m, nt, bs = nodes_of("ground")
    N = nt.nodes.new
    L = nt.links.new
    geo = N("ShaderNodeNewGeometry")
    pos = N("ShaderNodeSeparateXYZ")
    L(geo.outputs["Position"], pos.inputs[0])
    nor = N("ShaderNodeSeparateXYZ")
    L(geo.outputs["True Normal"], nor.inputs[0])
    cam = N("ShaderNodeCameraData")

    def math(op, a, b=None, c=None, clamp=False):
        n = N("ShaderNodeMath")
        n.operation = op
        n.use_clamp = clamp
        for k, x in enumerate((a, b, c)):
            if x is None:
                continue
            if isinstance(x, (int, float)):
                n.inputs[k].default_value = x
            else:
                L(x, n.inputs[k])
        return n.outputs[0]

    half = math("MAXIMUM", math("MULTIPLY", cam.outputs["View Distance"], job.get("line", 0.00085)), 0.0055)
    lines = None
    for k in range(3):
        q = math("ABSOLUTE", math("SUBTRACT", math("FRACT", math("ADD", pos.outputs[k], 0.5)), 0.5))
        on = math("SUBTRACT", 1.0, math("DIVIDE", math("SUBTRACT", q, math("MULTIPLY", half, 0.5)), half), clamp=True)
        # (a face that lies in that plane itself has no line)
        on = math("MULTIPLY", on, math("LESS_THAN", math("ABSOLUTE", nor.outputs[k]), 0.8))
        lines = on if lines is None else math("MAXIMUM", lines, on)
    fade = math("SUBTRACT", 1.0, math("DIVIDE", cam.outputs["View Distance"], 60.0), clamp=True)
    lines = math("MULTIPLY", math("MULTIPLY", lines, fade), job.get("grid", 0.55))
    col = N("ShaderNodeAttribute")
    col.attribute_name = "c"
    mix = N("ShaderNodeMix")
    mix.data_type = "RGBA"
    fac = [s for s in mix.inputs if s.name == "Factor" and s.type == "VALUE"][0]
    ab = [s for s in mix.inputs if s.type == "RGBA"]
    L(lines, fac)
    L(col.outputs["Color"], ab[0])
    ab[1].default_value = (0.055, 0.055, 0.06, 1.0)
    L([s for s in mix.outputs if s.type == "RGBA"][0], bs.inputs["Base Color"])
    set_in(bs, ["Roughness"], 0.95)
    set_in(bs, ["Specular IOR Level", "Specular"], 0.1)
    return m


def colour(me, corner_rgb):
    a = me.color_attributes.new("c", "FLOAT_COLOR", "CORNER")
    rgba = np.ones((len(corner_rgb), 4), np.float32)
    rgba[:, :3] = corner_rgb
    a.data.foreach_set("color", rgba.ravel())


def main():
    sc = bpy.context.scene
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    d = body.Dump(job["dump"])
    b = body.Body(d)
    W, H = job["size"]
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = W, H, 100
    sc.render.engine = job.get("engine", "BLENDER_EEVEE")
    sc.render.use_motion_blur = False
    sc.render.use_persistent_data = True
    sc.render.image_settings.file_format = "JPEG" if job.get("ext", "jpg") == "jpg" else "PNG"
    sc.render.image_settings.quality = 95
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    if sc.render.engine == "BLENDER_EEVEE":
        e = sc.eevee
        for k, v in {"taa_render_samples": job.get("samples", 16), "use_shadows": True, "shadow_ray_count": 1, "shadow_step_count": 6, "use_raytracing": False,
                     "use_volumetric_shadows": False, "gi_diffuse_bounces": 0}.items():
            if hasattr(e, k):
                try:
                    setattr(e, k, v)
                except (TypeError, AttributeError):
                    pass
    # --- what stands there
    g = np.load(job["ground"])
    gm = ground_material()
    if len(g["tri"]):
        tri = zup(g["tri"])[:, [0, 2, 1]]
        me = mesh_of("ground", tri.reshape(-1, 3), np.arange(len(tri) * 3).reshape(-1, 3))
        colour(me, np.repeat(g["rgb"], 3, axis=0))
        ob = put("ground", me, gm)
        ob.visible_shadow = bool(job.get("ground_shadow", False))
    if "edge_v" in g and len(g["edge_v"]):
        me = mesh_of("edges", zup(g["edge_v"]), g["edge_t"])
        colour(me, np.full((len(g["edge_t"]) * 3, 3), 0.62, np.float32))
        ob = put("edges", me, figure_material())
        ob.visible_shadow = False
    # --- him
    me = mesh_of("him", np.zeros((len(b.keep), 3)), b.tri)
    rgb = np.fromfile(job["colors"], dtype=np.float32).reshape(-1, 3)
    colour(me, rgb[b.corner.ravel()])
    him = put("him", me, figure_material())
    me.polygons.foreach_set("use_smooth", np.ones(len(b.tri), dtype=bool))
    rest = np.concatenate([p.v for p in b.parts])[b.keep]
    # (hard edges on the board only)
    hard = np.array([not p.skinned for p in b.parts])[b.tri_part]
    if hard.any():
        sharp_edges(me, rest, b.tri, hard)
    # --- light
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = job.get("sun", 3.0)
    sun.angle = 0.02
    sun.color = (1.0, 0.96, 0.90)
    so = bpy.data.objects.new("sun", sun)
    sc.collection.objects.link(so)
    to = zup(np.array(job["sun_dir"], float))         # which way the light goes
    so.rotation_mode = "QUATERNION"
    from mathutils import Vector
    so.rotation_quaternion = Vector(to).to_track_quat("-Z", "Y")
    w = bpy.data.worlds.new("sky")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    sky = job.get("sky", [0.46, 0.53, 0.62])
    bg.inputs[0].default_value = (*sky, 1.0)
    bg.inputs[1].default_value = job.get("sky_light", 0.9)
    # --- camera
    cd = bpy.data.cameras.new("cam")
    cd.sensor_fit = "VERTICAL"
    cd.clip_start = 0.05
    cd.clip_end = 400.0
    co = bpy.data.objects.new("cam", cd)
    sc.collection.objects.link(co)
    sc.camera = co
    cams = np.fromfile(job["cams"], dtype=np.float32).reshape(-1, 13)
    turn = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)
    from mathutils import Matrix
    cloth = None
    if job.get("cloth"):
        import clothrows
        cloth = clothrows.Rows(job["cloth"])
    print("plain: set up %.1f s" % (time.time() - T0), flush=True)
    for k, i in enumerate(job["pictures"]):
        t1 = time.time()
        c = cams[k, :12].reshape(3, 4).astype(float)
        x = b.posed(i)
        more = None
        if cloth is not None:
            more = np.zeros(b.count)
            cloth.put(b, i, x, more)
            more = more[b.keep]
        x = x[b.keep]
        if not job.get("no_layers"):
            x = b.layers(x, rest[:, 1], c[:, 3], more)
        me.vertices.foreach_set("co", zup(x).astype(np.float32).ravel())
        me.update()
        m4 = np.eye(4)
        m4[:3, :3] = turn @ c[:, :3]
        m4[:3, 3] = turn @ c[:, 3]
        co.matrix_world = Matrix(m4.tolist())
        cd.angle_y = np.radians(float(cams[k, 12]))
        t2 = time.time()
        sc.render.filepath = os.path.join(job["out"], "p%04d.%s" % (k, job.get("ext", "jpg")))
        bpy.ops.render.render(write_still=True)
        if k < 3 or k % 10 == 0:
            print("plain: picture %d: %.2f s to place, %.2f s to draw" % (k, t2 - t1, time.time() - t2), flush=True)
    print("plain: %d pictures, %.1f s" % (len(job["pictures"]), time.time() - T0), flush=True)


def sharp_edges(me, rest, tri, hard):
    """Edges of the board's parts that are bent by more than 35 degrees at rest are drawn hard."""
    n = np.cross(rest[tri[:, 1]] - rest[tri[:, 0]], rest[tri[:, 2]] - rest[tri[:, 0]])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    ne = len(me.edges)
    ev = np.empty(ne * 2, np.int32)
    me.edges.foreach_get("vertices", ev)
    ev = np.sort(ev.reshape(-1, 2), axis=1)
    big = int(ev.max()) + 1
    key = ev[:, 0].astype(np.int64) * big + ev[:, 1]
    order = np.argsort(key)
    sharp = np.zeros(ne, bool)
    e = np.sort(np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), axis=1)
    f = np.tile(np.arange(len(tri)), 3)
    ek = e[:, 0].astype(np.int64) * big + e[:, 1]
    o = np.argsort(ek, kind="stable")
    ek, f = ek[o], f[o]
    same = ek[1:] == ek[:-1]
    bent = (n[f[1:]] * n[f[:-1]]).sum(axis=1) < np.cos(np.radians(35.0))
    hit = ek[1:][same & bent & hard[f[1:]]]
    sharp[order[np.searchsorted(key[order], hit)]] = True
    a = me.attributes.get("sharp_edge") or me.attributes.new("sharp_edge", "BOOLEAN", "EDGE")
    a.data.foreach_set("value", sharp)


try:
    main()
except Exception:
    import traceback
    traceback.print_exc()
    sys.stdout.flush()
    os._exit(1)
