"""Quick looks at the built world from inside Blender (Workbench): preview.run(world, edges, ["plaza", ...], outdir)."""
import math
import os
import time

import bpy
import mathutils
import numpy as np

import export
from kit import MATS

# name -> (eye, target, lens mm) ; plan space
CAMS = {}


def cam(name, eye, at, lens=24.0):
    CAMS[name] = (eye, at, lens)


def load(world, edges=True, es=(), col=False):
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for k, (s, c, ro, me) in MATS.items():
        m = bpy.data.materials.get(k) or bpy.data.materials.new(k)
        m.diffuse_color = (*[export.srgb_to_lin(x) for x in c], 1.0)
        m.roughness = ro
    for z in world.zones.values():
        if col:
            if not z.col:
                continue
            v, t, _ = z.col_soup()
            me = bpy.data.meshes.new(z.name)
            me.from_pydata(v.tolist(), [], t.tolist())
            o = bpy.data.objects.new(z.name, me)
            bpy.context.collection.objects.link(o)
            continue
        f = export.flatten_vis(z, normals=False)
        if f is None:
            continue
        P, _, _, M, names = f
        me = bpy.data.meshes.new(z.name)
        n = len(P)
        me.vertices.add(3 * n)
        me.vertices.foreach_set("co", P.reshape(-1).astype(np.float32))
        me.loops.add(3 * n)
        me.loops.foreach_set("vertex_index", np.arange(3 * n, dtype=np.int32))
        me.polygons.add(n)
        me.polygons.foreach_set("loop_start", np.arange(0, 3 * n, 3, dtype=np.int32))
        for nm in names:
            me.materials.append(bpy.data.materials[nm])
        me.polygons.foreach_set("material_index", M.astype(np.int32))
        me.update()
        o = bpy.data.objects.new(z.name, me)
        bpy.context.collection.objects.link(o)
    if edges and len(es):
        em = bpy.data.materials.new("edge_line")
        em.diffuse_color = (1.0, 0.75, 0.0, 1)
        vs, fs = [], []
        for e in es:
            for a, b in zip(e.pts[:-1], e.pts[1:]):
                d = np.array(b) - np.array(a)
                L = np.linalg.norm(d)
                if L < 1e-6:
                    continue
                u = np.cross(d / L, (0, 0, 1.0))
                u = u / max(np.linalg.norm(u), 1e-6) * 0.02
                up = np.array([0, 0, 0.012])
                k = len(vs)
                vs += [tuple(a - u + up), tuple(a + u + up), tuple(b + u + up), tuple(b - u + up)]
                fs.append((k, k + 1, k + 2, k + 3))
        me = bpy.data.meshes.new("edges")
        me.from_pydata(vs, [], fs)
        me.materials.append(em)
        o = bpy.data.objects.new("edges", me)
        bpy.context.collection.objects.link(o)


def setup(w=1280, h=720, backface=True):
    s = bpy.context.scene
    s.render.engine = "BLENDER_WORKBENCH"
    s.render.resolution_x, s.render.resolution_y = w, h
    s.render.film_transparent = False
    d = s.display
    d.shading.light = "STUDIO"
    d.shading.color_type = "MATERIAL"
    d.shading.show_shadows = True
    d.shading.shadow_intensity = 0.45
    d.shading.show_cavity = True
    d.shading.cavity_type = "BOTH"
    d.shading.show_backface_culling = backface
    d.light_direction = (-0.65, -0.5, 0.55)
    d.shading.background_type = "VIEWPORT"
    d.shading.background_color = (0.55, 0.62, 0.70)
    s.view_settings.view_transform = "Standard"
    s.view_settings.exposure = 1.3
    c = bpy.data.cameras.new("cam")
    c.clip_end = 600
    c.clip_start = 0.05
    o = bpy.data.objects.new("cam", c)
    bpy.context.collection.objects.link(o)
    s.camera = o
    return o


def shoot(o, eye, at, lens, fn, ortho=None):
    o.data.type = "ORTHO" if ortho else "PERSP"
    if ortho:
        o.data.ortho_scale = ortho
    o.data.lens = lens
    o.location = eye
    d = mathutils.Vector(at) - mathutils.Vector(eye)
    o.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.render.filepath = fn
    bpy.ops.render.render(write_still=True)


def run(world, es, names, outdir, col=False):
    import shots
    load(world, True, es, col)
    o = setup()
    out = os.path.join(outdir, "preview")
    os.makedirs(out, exist_ok=True)
    for n in names:
        for k, (eye, at, lens) in shots.SHOTS.items():
            if n == "all" or k.startswith(n):
                t = time.time()
                shoot(o, eye, at, lens, os.path.join(out, k + ".png"))
