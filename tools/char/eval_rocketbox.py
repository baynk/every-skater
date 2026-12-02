"""blender -b --factory-startup --python-exit-code 1 -P tools/char/eval_rocketbox.py -- NAME OUTDIR"""
import bpy, sys, os, glob, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import evalrig as E
from mathutils import Vector

name, outdir = sys.argv[sys.argv.index("--") + 1:][:2]
base = os.path.join(E.ROOT, "assets_src/characters/rocketbox", name)
E.reset()
bpy.ops.import_scene.fbx(filepath=os.path.join(base, "Export", name + ".fbx"))
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
hp = [m for m in meshes if "hipoly" in m.name.lower()] or meshes
for m in meshes:
    if m not in hp:
        bpy.data.objects.remove(m)
meshes = hp
tex = glob.glob(os.path.join(base, "Textures", "*.tga")) + glob.glob(os.path.join(base, "Textures", "*.png"))


def find(part, kind):
    for t in tex:
        b = os.path.basename(t).lower()
        if ("_" + part + "_") in b and kind in b:
            return t


for o in meshes:
    for mat in o.data.materials:
        part = "body" if "body" in mat.name else "head" if "head" in mat.name else "opacity" if "opac" in mat.name else None
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        b = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(b.outputs[0], out.inputs[0])
        b.inputs["Roughness"].default_value = 0.6
        c = find(part, "color") if part else None
        if c:
            t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(c)
            nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
            if part == "opacity":
                nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
            if part == "head":
                b.inputs["Subsurface Weight"].default_value = 0.12
                b.inputs["Subsurface Radius"].default_value = (0.012, 0.005, 0.003)
        n = find(part, "normal") if part else None
        if n:
            t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(n); t.image.colorspace_settings.name = "Non-Color"
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(t.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs[0], b.inputs["Normal"])
        s = find(part, "specular") if part else None
        if s:
            t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(s); t.image.colorspace_settings.name = "Non-Color"
            nt.links.new(t.outputs["Color"], b.inputs["Specular IOR Level"])
    for p in o.data.polygons:
        p.use_smooth = True

bpy.context.view_layer.update()
lo, hi = E.height_bounds(meshes)
print("HEIGHT", lo, hi)
# find which way the figure faces: toes vs foot
N = E.BIPED
toe = E.arm_world(arm, N["toeL"]) - E.arm_world(arm, N["footL"])
ang = math.atan2(toe.x, -toe.y)
arm.rotation_euler.z -= 0
from mathutils import Matrix
arm.matrix_world = Matrix.Rotation(-ang + math.radians(0), 4, "Z") @ arm.matrix_world
bpy.context.view_layer.update()
l = E.arm_world(arm, N["thighL"])
print("left thigh x", l.x, "toe", (E.arm_world(arm, N["toeL"]) - E.arm_world(arm, N["footL"])))
E.setup_cycles(samples=64, w=800, h=1100)
E.setup_world()
os.makedirs(outdir, exist_ok=True)
H = hi - lo
tris = sum(len(p.vertices) - 2 for o in meshes for p in o.data.polygons)
print("TRIS", tris, "BONES", len(arm.data.bones))
hd = E.arm_world(arm, N["head"])
E.orbit((hd.x, hd.y, hd.z + 0.02), 1.05, 25, hd.z + 0.05, 50); E.render(f"{outdir}/{name}_face.png")
E.orbit((0, 0, H * 0.52), 4.0, 35, 1.35, 40); E.render(f"{outdir}/{name}_front.png")
E.orbit((0, 0, H * 0.52), 4.0, 145, 1.35, 40); E.render(f"{outdir}/{name}_back.png")
E.set_pose(arm, N, "squat")
E.orbit((0, -0.1, H * 0.40), 3.4, 35, 1.2, 40); E.render(f"{outdir}/{name}_squat_f.png")
E.orbit((0, 0, H * 0.40), 3.4, 145, 1.2, 40); E.render(f"{outdir}/{name}_squat_b.png")
