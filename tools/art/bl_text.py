"""Solid letters from the game's own fonts, made in Blender: blender -b --factory-startup -P bl_text.py -- OUT.npz
Each text: x to the right from its middle, y up from the baseline, z out of the wall; cap height 1."""
import os
import sys

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "..", "game", "fonts")
OUT = sys.argv[sys.argv.index("--") + 1]
# name, words, font, letter spacing, depth, bevel (the last two for capitals one unit high)
TEXTS = [("frieze", "MORROW WEIR LIGHT & WATER", "DINish-Medium", 1.45, 0.050, 0.010), ("year", "1926", "DINish-Medium", 1.15, 0.055, 0.012), ("hall", "TURBINE HALL", "DINish-Medium", 1.40, 0.055, 0.012)]
bpy.ops.wm.read_factory_settings(use_empty=True)
out = {}
for name, words, font, space, depth, bevel in TEXTS:
    f = bpy.data.fonts.load(os.path.join(FONTS, font + ".ttf"))
    c = bpy.data.curves.new(name, "FONT")
    c.body, c.font, c.align_x, c.space_character = words, f, "CENTER", space
    c.resolution_u = 5
    ob = bpy.data.objects.new(name, c)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.update()
    cap = 0.0
    t = bpy.data.curves.new("cap", "FONT")
    t.body, t.font = "H", f
    tob = bpy.data.objects.new("cap", t)
    bpy.context.scene.collection.objects.link(tob)
    bpy.context.view_layer.update()
    cap = tob.dimensions.y
    c.size = 1.0 / cap
    c.extrude, c.bevel_depth, c.bevel_resolution, c.offset = depth / 2, bevel, 0, -bevel * 0.8
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    m = ob.evaluated_get(dg).to_mesh()
    m.calc_loop_triangles()
    V = np.array([v.co[:] for v in m.vertices])
    T = np.array([t.vertices[:] for t in m.loop_triangles])
    V[:, 2] += depth / 2
    out[name + "_V"], out[name + "_T"] = V, T
    print(name, len(T), V.min(0), V.max(0))
np.savez(OUT, **out)
