"""Shared Blender helpers for judging characters: outdoor light, cameras, posing
any rig by aiming bones, and contact sheets. Import from other scripts in this
folder (they add the folder to sys.path themselves)."""
import bpy, math, os, sys
from mathutils import Vector, Matrix, Quaternion

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
HDRI = os.path.join(ROOT, "assets_src/characters/polyhaven_hdri/autumn_park_2k.hdr")


# ---------------------------------------------------------------- scene / render
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_cycles(samples=96, w=900, h=1200, threads=4):
    import addon_utils
    addon_utils.enable("cycles")
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    cp = bpy.context.preferences.addons["cycles"].preferences
    cp.compute_device_type = "METAL"
    cp.get_devices()
    for d in cp.devices:
        d.use = d.type == "METAL"
    sc.cycles.device = "GPU"
    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.02
    sc.cycles.use_denoising = True
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    sc.cycles.max_bounces = 6
    sc.cycles.transparent_max_bounces = 24
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.resolution_percentage = 100
    sc.render.threads_mode = "FIXED"
    sc.render.threads = threads
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.view_settings.exposure = 0.0
    sc.render.image_settings.file_format = "PNG"
    return sc


def setup_world(hdri=HDRI, strength=1.0, rot_deg=200.0, ground=(0.32, 0.31, 0.30), sun=2.2, sun_az=-35, sun_el=32):
    sc = bpy.context.scene
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    env = nt.nodes.new("ShaderNodeTexEnvironment")
    mp = nt.nodes.new("ShaderNodeMapping")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    env.image = bpy.data.images.load(hdri, check_existing=True)
    nt.links.new(tc.outputs["Generated"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], env.inputs["Vector"])
    nt.links.new(env.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])
    mp.inputs["Rotation"].default_value[2] = math.radians(rot_deg)
    bg.inputs["Strength"].default_value = strength
    if ground is not None:
        bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
        g = bpy.context.object
        g.name = "Ground"
        m = bpy.data.materials.new("Ground")
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*ground, 1)
        b.inputs["Roughness"].default_value = 0.85
        g.data.materials.append(m)
    if sun:
        l = bpy.data.lights.new("Sun", "SUN")
        l.energy = sun
        l.angle = math.radians(0.6)
        l.color = (1.0, 0.91, 0.78)
        o = bpy.data.objects.new("Sun", l)
        sc.collection.objects.link(o)
        d = Vector((math.sin(math.radians(sun_az)) * math.cos(math.radians(sun_el)),
                    -math.cos(math.radians(sun_az)) * math.cos(math.radians(sun_el)),
                    math.sin(math.radians(sun_el))))
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = (d).to_track_quat("Z", "Y")


def camera(pos, target, lens=45.0):
    sc = bpy.context.scene
    cam = bpy.data.objects.get("EvalCam")
    if cam is None:
        cd = bpy.data.cameras.new("EvalCam")
        cam = bpy.data.objects.new("EvalCam", cd)
        sc.collection.objects.link(cam)
    cam.data.lens = lens
    cam.data.sensor_width = 36
    cam.data.sensor_fit = "AUTO"
    cam.location = Vector(pos)
    d = Vector(target) - Vector(pos)
    cam.rotation_mode = "QUATERNION"
    cam.rotation_quaternion = d.to_track_quat("-Z", "Y")
    cam.data.clip_start = 0.02
    sc.camera = cam
    return cam


def orbit(target, dist, az_deg, height, lens=45.0):
    """az 0 = in front of a character that faces -Y; positive = its left side."""
    a = math.radians(az_deg)
    t = Vector(target)
    return camera((t.x + dist * math.sin(a), t.y - dist * math.cos(a), height), t, lens)


def render(path):
    sc = bpy.context.scene
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------- posing any rig
def arm_world(arm, bone, tail=False):
    pb = arm.pose.bones[bone]
    return arm.matrix_world @ (pb.tail if tail else pb.head)


def rotate_bone_world(arm, bone, q):
    """Rotate pose bone by world-space quaternion q about its own head."""
    pb = arm.pose.bones[bone]
    mw = arm.matrix_world
    head = mw @ pb.head
    M = mw @ pb.matrix
    R = Matrix.Translation(head) @ q.to_matrix().to_4x4() @ Matrix.Translation(-head)
    pb.matrix = mw.inverted() @ (R @ M)
    bpy.context.view_layer.update()


def aim(arm, bone, child, target_dir):
    """Minimal rotation so that bone head -> child head points along target_dir (world)."""
    if bone not in arm.pose.bones:
        return
    h = arm_world(arm, bone)
    c = arm_world(arm, child) if child else arm_world(arm, bone, True)
    d = (c - h).normalized()
    t = Vector(target_dir).normalized()
    q = d.rotation_difference(t)
    rotate_bone_world(arm, bone, q)


def move_bone_world(arm, bone, delta):
    pb = arm.pose.bones[bone]
    mw = arm.matrix_world
    M = mw @ pb.matrix
    pb.matrix = mw.inverted() @ (Matrix.Translation(Vector(delta)) @ M)
    bpy.context.view_layer.update()


def clear_pose(arm):
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()


def set_pose(arm, names, pose):
    """names: dict of logical -> bone names. pose: one of 'rest','stance','squat','armsup'.
    Character faces -Y, up +Z; left is +X."""
    clear_pose(arm)
    N = names
    F = Vector((0, -1, 0)); U = Vector((0, 0, 1)); L = Vector((1, 0, 0))

    def leg(side, thigh_dir, shin_dir, foot_dir=None):
        s = "L" if side > 0 else "R"
        aim(arm, N["thigh" + s], N["shin" + s], thigh_dir)
        aim(arm, N["shin" + s], N["foot" + s], shin_dir)
        if foot_dir is not None:
            aim(arm, N["foot" + s], N["toe" + s], foot_dir)

    def armp(side, up_dir, low_dir, hand_dir=None):
        s = "L" if side > 0 else "R"
        aim(arm, N["upperarm" + s], N["lowerarm" + s], up_dir)
        aim(arm, N["lowerarm" + s], N["hand" + s], low_dir)
        if hand_dir is not None and N.get("mid" + s):
            aim(arm, N["hand" + s], N["mid" + s], hand_dir)

    def bend(bone, deg, axis):
        if bone in arm.pose.bones:
            rotate_bone_world(arm, bone, Quaternion(axis, math.radians(deg)))

    if pose == "rest":
        return
    if pose == "armsup":
        for side in (1, -1):
            S = L * side
            s = "L" if side > 0 else "R"
            if N.get("clav" + s):
                bend(N["clav" + s], -18 * side, (0, 1, 0))
            armp(side, S * 0.45 + U * 0.9 + F * 0.1, S * 0.25 + U * 0.95 + F * 0.25)
        return
    if pose in ("squat", "stance"):
        if pose == "squat":
            thigh_f, thigh_u, shin_b, shin_u, splay, lean = 1.0, 0.02, 0.5, 0.866, 0.22, 34
        else:
            thigh_f, thigh_u, shin_b, shin_u, splay, lean = 0.62, -0.78, 0.36, 0.93, 0.22, 24
        lh = arm_world(arm, N["footL"]).z
        # lean the trunk first
        for i, b in enumerate(N["spine"]):
            bend(b, lean / len(N["spine"]), (1, 0, 0))
        if N.get("neck"):
            bend(N["neck"], -lean * 0.55, (1, 0, 0))
        for side in (1, -1):
            S = L * side
            leg(side, F * thigh_f + U * thigh_u + S * splay, -F * shin_b - U * shin_u - S * 0.02, F * 0.98 - U * 0.35 + S * 0.12)
        d = lh - arm_world(arm, N["footL"]).z
        move_bone_world(arm, N["hips"], (0, 0, d))
        for side in (1, -1):
            S = L * side
            s = "L" if side > 0 else "R"
            if pose == "squat":
                if N.get("clav" + s):
                    bend(N["clav" + s], -14 * side, (0, 1, 0))
                armp(side, S * 0.72 + U * 0.62 - F * 0.05, S * 0.45 + U * 0.85 + F * 0.3)
            else:
                armp(side, S * 0.80 - U * 0.58 + F * (0.1 * side), S * 0.62 - U * 0.42 + F * 0.55)


def height_bounds(objs):
    lo, hi = 1e9, -1e9
    dg = bpy.context.evaluated_depsgraph_get()
    for o in objs:
        e = o.evaluated_get(dg)
        me = e.to_mesh()
        mw = o.matrix_world
        for v in me.vertices:
            z = (mw @ v.co).z
            lo = min(lo, z); hi = max(hi, z)
        e.to_mesh_clear()
    return lo, hi


BIPED = dict(hips="Bip01 Pelvis", spine=["Bip01 Spine", "Bip01 Spine1", "Bip01 Spine2"], neck="Bip01 Neck", head="Bip01 Head",
             thighL="Bip01 L Thigh", shinL="Bip01 L Calf", footL="Bip01 L Foot", toeL="Bip01 L Toe0",
             thighR="Bip01 R Thigh", shinR="Bip01 R Calf", footR="Bip01 R Foot", toeR="Bip01 R Toe0",
             clavL="Bip01 L Clavicle", upperarmL="Bip01 L UpperArm", lowerarmL="Bip01 L Forearm", handL="Bip01 L Hand", midL="Bip01 L Finger2",
             clavR="Bip01 R Clavicle", upperarmR="Bip01 R UpperArm", lowerarmR="Bip01 R Forearm", handR="Bip01 R Hand", midR="Bip01 R Finger2")
GAME_ENGINE = dict(hips="pelvis", spine=["spine_01", "spine_02", "spine_03"], neck="neck_01", head="head",
                   thighL="thigh_l", shinL="calf_l", footL="foot_l", toeL="ball_l",
                   thighR="thigh_r", shinR="calf_r", footR="foot_r", toeR="ball_r",
                   clavL="clavicle_l", upperarmL="upperarm_l", lowerarmL="lowerarm_l", handL="hand_l", midL="middle_01_l",
                   clavR="clavicle_r", upperarmR="upperarm_r", lowerarmR="lowerarm_r", handR="hand_r", midR="middle_01_r")
GODOT = dict(hips="Hips", spine=["Spine", "Chest", "UpperChest"], neck="Neck", head="Head",
             thighL="LeftUpperLeg", shinL="LeftLowerLeg", footL="LeftFoot", toeL="LeftToes",
             thighR="RightUpperLeg", shinR="RightLowerLeg", footR="RightFoot", toeR="RightToes",
             clavL="LeftShoulder", upperarmL="LeftUpperArm", lowerarmL="LeftLowerArm", handL="LeftHand", midL="LeftMiddleProximal",
             clavR="RightShoulder", upperarmR="RightUpperArm", lowerarmR="RightLowerArm", handR="RightHand", midR="RightMiddleProximal")
