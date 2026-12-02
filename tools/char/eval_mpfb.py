"""Judge an MPFB/MakeHuman character (needs MPFB installed in work/blender_user):

  BLENDER_USER_RESOURCES=$PWD/work/blender_user blender -b --python-exit-code 1 -P tools/char/eval_mpfb.py -- NAME OUTDIR

NAME picks one of the presets below.
"""
import bpy, sys, os, math, glob
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import evalrig as E
from mathutils import Matrix

name, outdir = sys.argv[sys.argv.index("--") + 1:][:2]
D = os.path.join(E.ROOT, "assets_src/characters/mh_data")
P = {
    "mpfb_hero": dict(mac=dict(gender=1.0, age=.5, muscle=.62, weight=.42, proportions=.65, height=.58), race=dict(asian=0.0, caucasian=.25, african=.75),
                      skin="young_african_male", hair="afro01", brows="eyebrow001", clothes=["elvs_crude_t-shirt_male", "elvs_jeans_straight_leg", "shoes02"]),
    "mpfb_male2": dict(mac=dict(gender=1.0, age=.5, muscle=.55, weight=.45, proportions=.6, height=.5), race=dict(asian=0.0, caucasian=1.0, african=0.0),
                       skin="young_caucasian_male", hair="short02", brows="eyebrow006", clothes=["punkduck_male_classic_jeans", "elvs_male_logo_tshirt1", "shoes01"]),
    "mpfb_female": dict(mac=dict(gender=0.0, age=.5, muscle=.55, weight=.42, proportions=.6, height=.5), race=dict(asian=1.0, caucasian=0.0, african=0.0),
                        skin="young_asian_female", hair="ponytail01", brows="eyebrow010", clothes=["cortu_cargo_pants", "toigo_basic_tucked_t-shirt", "shoes04"]),
}[name]
E.reset()
bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService
mac = TargetService.get_default_macro_info_dict()
mac.update(P["mac"]); mac["cupsize"] = .5; mac["firmness"] = .5; mac["race"] = P["race"]
bm = HumanService.create_human(macro_detail_dict=mac)
arm = HumanService.add_builtin_rig(bm, "game_engine")
HumanService.set_character_skin(glob.glob(f"{D}/skins/{P['skin']}/*.mhmat")[0], bm, skin_type="MAKESKIN")


def add(kind, n, sub=0):
    f = glob.glob(f"{D}/{kind}/{n}/*.mhclo")
    if not f:
        print("MISSING", kind, n); return
    try:
        o = HumanService.add_mhclo_asset(f[0], bm, asset_type=kind.capitalize(), subdiv_levels=sub, material_type="MAKESKIN")
        print("ADDED", kind, n, len(o.data.polygons))
    except Exception as e:
        print("FAILED", kind, n, repr(e)[:200])


add("eyes", "high-poly"); add("hair", P["hair"]); add("eyebrows", P["brows"]); add("eyelashes", "eyelashes01"); add("teeth", "teeth_base")
for c in P["clothes"]:
    add("clothes", c)
bpy.context.view_layer.update()
meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.visible_get()]
for o in meshes:
    for m in o.data.materials:
        if m and m.use_nodes:
            for nd in m.node_tree.nodes:
                if nd.type == "BSDF_PRINCIPLED":
                    print("MAT", o.name, m.name, [l.from_node.type for l in nd.inputs["Base Color"].links])
dg = bpy.context.evaluated_depsgraph_get()
tr = 0
for o in meshes:
    me = o.evaluated_get(dg).to_mesh(); t = sum(len(p.vertices) - 2 for p in me.polygons); tr += t
    print("PART", o.name, t)
print("TRIS", tr, "BONES", len(arm.data.bones))
lo, hi = E.height_bounds(meshes); H = hi - lo
N = E.GAME_ENGINE
E.setup_cycles(samples=64, w=800, h=1100); E.setup_world()
os.makedirs(outdir, exist_ok=True)
hd = E.arm_world(arm, N["head"])
E.orbit((hd.x, hd.y, hd.z + 0.02), 1.05, 25, hd.z + 0.05, 50); E.render(f"{outdir}/{name}_face.png")
E.orbit((0, 0, H * 0.52), 4.0, 35, 1.35, 40); E.render(f"{outdir}/{name}_front.png")
E.orbit((0, 0, H * 0.52), 4.0, 215, 1.35, 40); E.render(f"{outdir}/{name}_back.png")
E.set_pose(arm, N, "squat"); bpy.context.view_layer.update()
E.orbit((0, 0, H * 0.45), 4.0, 35, 1.35, 40); E.render(f"{outdir}/{name}_squat_f.png")
E.orbit((0, 0, H * 0.45), 4.0, 215, 1.35, 40); E.render(f"{outdir}/{name}_squat_b.png")
