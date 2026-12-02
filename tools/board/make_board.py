"""The skateboard, modelled by numbers. blender -b --python tools/board/make_board.py -- OUT.glb
Game axes: +X right (toe side of a regular rider), +Y up, -Z nose. Blender here is x, -z, y of that."""
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)

L2, W2, TH = 0.4075, 0.103, 0.0105
TOP, AXLE_Z, WR = 0.100, 0.19, 0.027
KICK0, KICK1, KANG = 0.232, 0.272, math.radians(17.5)
BOLTS = [(sx * 0.0205, sz * (AXLE_Z - 0.013 + k * 0.054 - 0.027 + 0.013)) for sz in (-1, 1) for k in (0, 1) for sx in (-1, 1)]


def G(x, y, z):
    return Vector((x, -z, y))


def sstep(a, b, v):
    t = min(1.0, max(0.0, (v - a) / (b - a)))
    return t * t * (3 - 2 * t)


# height of the deck along it: flat, then a smooth kick
_prof = [0.0]
_dz = 0.0005
for i in range(1, int(L2 / _dz) + 4):
    z = i * _dz
    _prof.append(_prof[-1] + math.tan(KANG) * sstep(KICK0, KICK1, z) * _dz)


def prof(z):
    a = min(abs(z), L2) / _dz
    i = int(a)
    f = a - i
    return _prof[i] * (1 - f) + _prof[i + 1] * f


def concave(x, z):
    return 0.0085 * (abs(x) / W2) ** 2.3 * (1.0 - 0.55 * sstep(0.22, 0.34, abs(z)))


def half_width(z):
    a = abs(z)
    if a < 0.275:
        return W2 - 0.0016 * (a / 0.275) ** 2
    w0 = W2 - 0.0016
    t = min(1.0, (a - 0.275) / (L2 - 0.275))
    return w0 * max(0.0, 1.0 - t ** 2.25) ** 0.5


# outline, evenly spaced along its length
pts = []
N = 4000
for i in range(N + 1):
    # quarter from the side middle to the tip, by angle so the tip is well covered
    a = i / N * math.pi / 2
    pts.append(a)
quarter = []
for i in range(N + 1):
    s = i / N
    z = L2 * (1 - (1 - s) ** 2) if s > 0.0 else 0.0
    quarter.append((half_width(z), z))
quarter[-1] = (0.0, L2)
# arc length table
acc = [0.0]
for i in range(1, len(quarter)):
    acc.append(acc[-1] + math.dist(quarter[i], quarter[i - 1]))


def at(s):
    s = s * acc[-1]
    lo, hi = 0, len(acc) - 1
    while hi - lo > 1:
        m = (lo + hi) // 2
        if acc[m] <= s:
            lo = m
        else:
            hi = m
    f = (s - acc[lo]) / max(acc[hi] - acc[lo], 1e-9)
    return (quarter[lo][0] + (quarter[hi][0] - quarter[lo][0]) * f, quarter[lo][1] + (quarter[hi][1] - quarter[lo][1]) * f)


Q = 34
ring = []
for k in range(Q):
    x, z = at(k / Q)
    ring.append((x, z))
ring.append((0.0, L2))
for k in range(Q - 1, -1, -1):
    x, z = at(k / Q)
    ring.append((-x, z))
full = ring[:]
for k in range(1, len(ring) - 1):
    x, z = ring[len(ring) - 1 - k]
    full.append((x, -z))
ring = full
n = len(ring)
# outward normals of the outline
nor = []
for i in range(n):
    a, b = ring[i - 1], ring[(i + 1) % n]
    tx, tz = b[0] - a[0], b[1] - a[1]
    l = math.hypot(tx, tz)
    nx, nz = tz / l, -tx / l
    if nx * ring[i][0] + nz * (ring[i][1] if abs(ring[i][1]) > 0.28 else 0) < 0:
        nx, nz = -nx, -nz
    nor.append((nx, nz))


def spine(x, z):
    return (0.0, max(-0.315, min(0.315, z)))


bm = bmesh.new()
uv = bm.loops.layers.uv.new("UVMap")
RND = 0.0034
rows = []       # rows of vertices from the middle of the top over the edge to the middle of the underside
radial = [0.0, 0.30, 0.58, 0.80, 0.93, 1.0]


def row(off_in, dy, k=None):
    """One ring: outline moved in by off_in, at top surface + dy; k < 1 pulls it to the spine."""
    r = []
    for i in range(n):
        x, z = ring[i][0] - nor[i][0] * off_in, ring[i][1] - nor[i][1] * off_in
        if k is not None:
            sx, sz = spine(x, z)
            x, z = sx + (x - sx) * k, sz + (z - sz) * k
        y = TOP + prof(z) + concave(x, z) + dy
        r.append((bm.verts.new(G(x, y, z)), x, z))
    return r


for k in radial:
    rows.append((row(RND, 0.0, k if k < 1.0 else None), "top"))
edge_ang = [30, 62, 90]
for a in edge_ang:
    r = math.radians(a)
    rows.append((row(RND * (1 - math.sin(r)), -RND * (1 - math.cos(r))), "edge"))
for a in (90, 118, 150, 180):
    r = math.radians(a)
    rows.append((row(RND * (1 - math.sin(r)), -(TH - RND) + RND * math.cos(r)), "edge"))
for k in reversed(radial):
    rows.append((row(RND, -TH, k if k < 1.0 else None), "under"))
mats = []
for nm in ("grip", "ply", "under"):
    m = bpy.data.materials.new("board_" + nm)
    mats.append(m)
MI = {"grip": 0, "ply": 1, "under": 2}
per = [0.0]
for i in range(1, n + 1):
    per.append(per[-1] + math.dist(ring[i % n], ring[i - 1]))
for j in range(len(rows) - 1):
    (ra, ka), (rb, kb) = rows[j], rows[j + 1]
    if ka == "top" and kb == "top":
        mat = "grip"
    elif ka == "under" and kb == "under":
        mat = "under"
    else:
        mat = "ply"
    for i in range(n):
        i2 = (i + 1) % n
        q = [ra[i], ra[i2], rb[i2], rb[i]]
        vs = []
        for v in q:
            if v[0] not in vs:
                vs.append(v[0])
        if len(vs) < 3 or len({(round(v.co.x, 6), round(v.co.y, 6), round(v.co.z, 6)) for v in vs}) < 3:
            continue
        try:
            f = bm.faces.new(vs)
        except ValueError:
            continue
        f.material_index = MI[mat]
        f.smooth = True
        for lp, v in zip(f.loops, [w for w in q if w[0] in vs]):
            x, z = v[1], v[2]
            if mat == "ply":
                u = per[i2] if v[0] in (ra[i2][0], rb[i2][0]) else per[i]
                y0 = TOP + prof(z) + concave(x, z)
                vv = (y0 - v[0].co.z) / TH
                lp[uv].uv = (u * 1.6, 1.0 - min(1.0, max(0.0, vv)))
            else:
                lp[uv].uv = (z / (2 * L2) + 0.5, 1.0 - ((x if mat == "grip" else x) / (2 * W2) + 0.5))
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
me = bpy.data.meshes.new("Deck")
bm.to_mesh(me)
bm.free()
for m in mats:
    me.materials.append(m)
deck = bpy.data.objects.new("Deck", me)
bpy.context.scene.collection.objects.link(deck)

M = {k: bpy.data.materials.new("board_" + k) for k in ("truck", "steel", "rubber", "bush", "wheel", "tread", "bearing")}


def mesh_obj(name, bm, mat, parent=None, smooth=True, loc=None):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = smooth
    bm.to_mesh(me)
    bm.free()
    me.materials.append(M[mat])
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if parent:
        o.parent = parent
    if loc is not None:
        o.location = loc
    return o


def cyl(r0, r1, h, seg=20, bevel=0.0):
    """Axis along blender z, centred."""
    b = bmesh.new()
    bmesh.ops.create_cone(b, cap_ends=True, segments=seg, radius1=r0, radius2=r1, depth=h)
    if bevel > 0:
        bmesh.ops.bevel(b, geom=[e for e in b.edges if len(e.link_faces) == 2 and any(len(f.verts) > 4 for f in e.link_faces)], offset=bevel, segments=2, affect='EDGES')
    return b


def box(sx, sy, sz, bevel=0.0, segs=2):
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1.0)
    bmesh.ops.scale(b, vec=(sx, sy, sz), verts=b.verts)
    if bevel > 0:
        bmesh.ops.bevel(b, geom=list(b.edges), offset=bevel, segments=segs, affect='EDGES')
    return b


def lathe(profile, seg=28):
    """profile [(radius, x)], axis = blender x."""
    b = bmesh.new()
    uvl = b.loops.layers.uv.new("UVMap")
    rows = []
    for r, x in profile:
        rows.append([b.verts.new((x, r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg))) for k in range(seg)])
    for a, c in zip(rows, rows[1:]):
        for k in range(seg):
            k2 = (k + 1) % seg
            f = b.faces.new((a[k], a[k2], c[k2], c[k]))
            for lp in f.loops:
                v = lp.vert.co
                lp[uvl].uv = (0.5 + v.y / (2 * WR), 0.5 + v.z / (2 * WR))
    return b


def tube(path, radius, seg=12):
    b = bmesh.new()
    rows = []
    for i, p in enumerate(path):
        a = path[max(i - 1, 0)]
        c = path[min(i + 1, len(path) - 1)]
        t = (Vector(c) - Vector(a)).normalized()
        u = t.orthogonal().normalized()
        w = t.cross(u)
        r = radius[i] if isinstance(radius, (list, tuple)) else radius
        rows.append([b.verts.new(Vector(p) + (u * math.cos(2 * math.pi * k / seg) + w * math.sin(2 * math.pi * k / seg)) * r) for k in range(seg)])
    for a, c in zip(rows, rows[1:]):
        for k in range(seg):
            b.faces.new((a[k], a[(k + 1) % seg], c[(k + 1) % seg], c[k]))
    b.faces.new(rows[0])
    b.faces.new(rows[-1])
    return b


# bolts: heads in the grip, nuts under the baseplates
for x, z in BOLTS:
    y = TOP + prof(z) + concave(x, z)
    o = mesh_obj("Bolt", cyl(0.0044, 0.0036, 0.0016, 14, 0.0004), "steel", deck, True, G(x, y + 0.0002, z))
    o2 = mesh_obj("Nut", cyl(0.0052, 0.0052, 0.005, 6), "steel", deck, False, G(x, TOP - TH - 0.0135, z))
for side in (-1, 1):
    # riser and baseplate are fixed to the deck
    zc = side * AXLE_Z
    yb = TOP - TH
    mesh_obj("Riser", box(0.055, 0.080, 0.0035, 0.0012), "rubber", deck, True, G(0, yb - 0.00175, zc))
    mesh_obj("Base", box(0.054, 0.079, 0.0075, 0.0028), "truck", deck, True, G(0, yb - 0.0035 - 0.0037, zc))
    # kingpin seat block (inner side) and pivot cup (outer side)
    mesh_obj("Seat", cyl(0.017, 0.0135, 0.014, 20, 0.002), "truck", deck, True, G(0, yb - 0.016, zc - side * 0.013))
    mesh_obj("Cup", cyl(0.0105, 0.0085, 0.016, 16, 0.002), "truck", deck, True, G(0, yb - 0.017, zc + side * 0.027))
    nm = "TruckF" if side < 0 else "TruckB"
    tr = bpy.data.objects.new(nm, None)
    bpy.context.scene.collection.objects.link(tr)
    tr.location = G(0, WR, zc)
    # everything below is relative to the axle: blender y = -game z
    s = -side            # blender y of the inner side
    # axle and hanger
    b = tube([(-0.1030, 0, 0), (0.1030, 0, 0)], 0.0040, 12)
    mesh_obj("Axle", b, "steel", tr)
    prof_h = [(-0.0665, 0.0085), (-0.060, 0.0108), (-0.045, 0.0118), (-0.028, 0.0135), (-0.012, 0.0165), (0.0, 0.0172), (0.012, 0.0165), (0.028, 0.0135), (0.045, 0.0118), (0.060, 0.0108), (0.0665, 0.0085)]
    b = tube([(x, 0, 0.0035 + (0.004 if abs(x) < 0.02 else 0.0)) for x, r in prof_h], [r for x, r in prof_h], 18)
    mesh_obj("Hanger", b, "truck", tr)
    # ring the kingpin goes through, leaning
    ang = math.radians(24.0) * s
    rot = Matrix.Rotation(-ang, 4, 'X')
    for (r0, r1, h, up, mat) in [(0.0165, 0.0165, 0.0085, 0.0215, "truck"), (0.0130, 0.0150, 0.0105, 0.0315, "bush"), (0.0150, 0.0105, 0.0095, 0.0120, "bush"), (0.0115, 0.0115, 0.0018, 0.0064, "steel"), (0.0070, 0.0070, 0.0065, 0.0025, "steel"), (0.0042, 0.0042, 0.052, 0.020, "steel")]:
        o = mesh_obj("Pin", cyl(r0, r1, h, 20 if mat != "steel" or h < 0.003 or h > 0.02 else 6, 0.0012 if mat in ("bush", "truck") else 0.0), mat, tr, True)
        base = Vector((0, -s * 0.004 + s * 0.016, 0.004))
        o.matrix_local = Matrix.Translation(base) @ rot @ Matrix.Translation((0, 0, up))
    # yoke from the hanger to the ring and the arm to the pivot cup
    mesh_obj("Yoke", tube([(0, 0.002 * s, 0.010), (0, s * 0.009, 0.0185), (0, s * 0.020, 0.0235)], [0.0150, 0.0150, 0.0120], 16), "truck", tr)
    mesh_obj("Pivot", tube([(0, 0, 0.008), (0, -s * 0.012, 0.020), (0, -s * 0.024, 0.034), (0, -s * 0.0265, 0.040)], [0.0125, 0.0095, 0.0070, 0.0055], 14), "truck", tr)
    for sx in (-1, 1):
        w = bpy.data.objects.new("Wheel%s%s" % ("F" if side < 0 else "B", "L" if sx < 0 else "R"), None)
        bpy.context.scene.collection.objects.link(w)
        w.parent = tr
        w.location = (sx * 0.0865, 0, 0)
        hw = 0.0160
        out = [(0.0112, hw - 0.0065), (0.0118, hw - 0.0020), (0.0140, hw - 0.0004), (0.0190, hw - 0.0006), (0.0222, hw - 0.0024), (0.0248, hw - 0.0056), (0.0264, hw - 0.0084)]
        inn = [(r, -x) for r, x in reversed(out)]
        mesh_obj("WheelSideO", lathe(out), "wheel", w)
        mesh_obj("WheelSideI", lathe(inn), "wheel", w)
        mesh_obj("Tread", lathe([(0.0264, hw - 0.0084), (WR, hw - 0.0105), (WR, -hw + 0.0105), (0.0264, -hw + 0.0084)]), "tread", w)
        for e in (-1, 1):
            mesh_obj("Bearing", lathe([(0.0048, e * (hw - 0.0072)), (0.0078, e * (hw - 0.0068)), (0.0080, e * (hw - 0.0066)), (0.0100, e * (hw - 0.0066)), (0.0112, e * (hw - 0.0064))], 24), "bearing", w)
        o = mesh_obj("AxleNut", cyl(0.0068, 0.0068, 0.0055, 6), "steel", w, False)
        o.matrix_local = Matrix.Translation((sx * 0.0145, 0, 0)) @ Matrix.Rotation(math.pi / 2, 4, 'Y')

# one mesh per node and material group
def join(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    objs[0].name = name
    return objs[0]


for o in list(bpy.data.objects):
    if o.type == 'MESH':
        for lay in list(o.data.uv_layers):
            lay.name = "UVMap"
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
            ul = o.data.uv_layers[0].data
            for poly in o.data.polygons:
                nm = poly.normal
                for li in poly.loop_indices:
                    c = o.data.vertices[o.data.loops[li].vertex_index].co
                    if abs(nm.x) >= max(abs(nm.y), abs(nm.z)):
                        uvc = (c.y, c.z)
                    elif abs(nm.y) >= abs(nm.z):
                        uvc = (c.x, c.z)
                    else:
                        uvc = (c.x, c.y)
                    ul[li].uv = (uvc[0] * 8.0, uvc[1] * 8.0)
kids = {}
for o in list(bpy.data.objects):
    if o.type == 'MESH' and o.parent is not None:
        kids.setdefault(o.parent.name, []).append(o)
for par, objs in kids.items():
    p = bpy.data.objects[par]
    if p.type == 'MESH':
        continue
    j = join(objs, par + "Mesh")
fixed = [o for o in bpy.data.objects if o.type == 'MESH' and o.parent == deck]
if fixed:
    for o in fixed:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    join([deck] + fixed, "Deck")
for o in bpy.data.objects:
    if o.type == 'MESH':
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        for p in o.data.polygons:
            p.use_smooth = True
        mod = o.modifiers.new("es", 'EDGE_SPLIT')
        mod.split_angle = math.radians(38)
tris = 0
dg = bpy.context.evaluated_depsgraph_get()
for o in bpy.data.objects:
    if o.type == 'MESH':
        e = o.evaluated_get(dg).data
        e.calc_loop_triangles()
        tris += len(e.loop_triangles)
print("BOARD tris", tris)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True, export_yup=True, export_materials='EXPORT', export_image_format='NONE', export_tangents=False)
