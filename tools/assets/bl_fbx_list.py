"""Blender: import an FBX and print objects, triangles, dimensions, materials.  -- FILE.fbx OUT.json"""
import bpy, json, sys, os
a = sys.argv[sys.argv.index("--") + 1:]
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
bpy.ops.wm.fbx_import(filepath=os.path.abspath(a[0]))
R = []
for o in bpy.data.objects:
    if o.type != "MESH": continue
    me = o.data; t = sum(len(p.vertices) - 2 for p in me.polygons)
    R.append(dict(name=o.name, mesh=me.name, tris=t, dim=[round(x, 3) for x in o.dimensions], loc=[round(x, 2) for x in o.matrix_world.translation], mats=[m.name if m else None for m in me.materials]))
json.dump(R, open(a[1], "w"))
print("LISTED", len(R), sum(r["tris"] for r in R))
