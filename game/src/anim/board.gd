class_name Board
extends Node3D
## The skateboard as a visible object: deck, trucks, wheels, modelled by tools/board/make_board.py (textures.py draws its
## surfaces). Without that file, a plain stand-in.

const DECK_TOP := 0.100
const AXLE_Z := 0.19
const WHEEL_R := 0.027
const KICK := Vector2(0.232, 0.272)      # where nose and tail begin to rise, and from where on they go straight (make_board.py)
const KICK_SLOPE := 0.31530              # tan 17.5 degrees

const SCENE := "res://assets/board/board.glb"
const BARE := "res://assets/board/board_bare.scn"      ## the same without the materials of the file, which it does not wear (tools/art/gd/bare.gd)

var wheels: Array[Node3D] = []
var trucks: Array[Node3D] = []
var spin := 0.0


## How much higher than in its flat middle the deck's top is, so far along it.
static func rise(z: float) -> float:
	var w := KICK.y - KICK.x
	var t := clampf((absf(z) - KICK.x) / w, 0.0, 1.0)
	return KICK_SLOPE * (w * t * t * t * (1.0 - 0.5 * t) + maxf(absf(z) - KICK.y, 0.0))


func _init() -> void:
	name = "Board"


func build() -> void:
	var path := BARE if ResourceLoader.exists(BARE) else SCENE
	if ResourceLoader.exists(path):
		var n: Node3D = (load(path) as PackedScene).instantiate()
		add_child(n)
		for w in n.find_children("Wheel??", "Node3D", true, false):
			wheels.append(w)
		for t in n.find_children("Truck?", "Node3D", true, false):
			trucks.append(t)
		_dress(n)
		return
	var grip := StandardMaterial3D.new()
	grip.albedo_color = Color(0.05, 0.05, 0.05)
	grip.roughness = 1.0
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.62, 0.42, 0.22)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.6, 0.6, 0.62)
	metal.metallic = 0.9
	metal.roughness = 0.35
	var ur := StandardMaterial3D.new()
	ur.albedo_color = Color(0.88, 0.85, 0.76)
	for part in [[0.0, 0.46, 0.0, 0.0], [-0.315, 0.19, 18.0, 0.028], [0.315, 0.19, -18.0, 0.028]]:
		for k in 2:
			var mi := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.208, 0.006, part[1])
			mi.mesh = b
			mi.material_override = grip if k == 0 else wood
			mi.position = Vector3(0, DECK_TOP - 0.003 - 0.006 * k + part[3], part[0])
			mi.rotation_degrees.x = part[2]
			add_child(mi)
	for z in [-AXLE_Z, AXLE_Z]:
		var t := Node3D.new()
		t.position = Vector3(0, 0.05, z)
		add_child(t)
		trucks.append(t)
		var h := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(0.14, 0.02, 0.025)
		h.mesh = hb
		h.material_override = metal
		h.position.y = -0.018
		t.add_child(h)
		var bp := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(0.05, 0.035, 0.06)
		bp.mesh = bb
		bp.material_override = metal
		bp.position.y = 0.018
		t.add_child(bp)
		for x in [-0.088, 0.088]:
			var w := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = WHEEL_R
			c.bottom_radius = WHEEL_R
			c.height = 0.032
			w.mesh = c
			w.material_override = ur
			w.rotation_degrees.z = 90
			var holder := Node3D.new()
			holder.position = Vector3(x, WHEEL_R - 0.05, 0)
			holder.add_child(w)
			t.add_child(holder)
			wheels.append(holder)


func _dress(n: Node3D) -> void:
	var d := "res://assets/board/"
	var by := {
		"board_grip": Lit.make(d + "grip", {"spec": 0.25, "n_amount": 0.8}),
		"board_under": Lit.make(d + "under", {"spec": 0.5}),
		"board_ply": Lit.make(d + "ply", {"rough": 0.75, "spec": 0.35}),
		"board_truck": Lit.make(d + "truck", {}),
		"board_steel": Lit.make("", {"tint": Color(0.78, 0.77, 0.75), "rough": 0.32, "metal": 1.0}),
		"board_rubber": Lit.make("", {"tint": Color(0.07, 0.07, 0.07), "rough": 0.8, "spec": 0.4}),
		"board_bush": Lit.make("", {"tint": Color(0.55, 0.20, 0.12), "rough": 0.45, "spec": 0.5}),
		"board_wheel": Lit.make(d + "wheel", {"rough": 0.5, "spec": 0.45}),
		"board_tread": Lit.make(d + "tread", {"rough": 0.8, "spec": 0.3}),
		"board_bearing": Lit.make("", {"tint": Color(0.30, 0.30, 0.31), "rough": 0.38, "metal": 0.9}),
	}
	for x in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = x
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m == null and mi.mesh.has_meta("looks"):
				m = mi.mesh.get_meta("looks")[s]
			if m != null and by.has(m.resource_name):
				mi.set_surface_override_material(s, by[m.resource_name])


func roll(dist: float) -> void:
	spin = fmod(spin + dist / WHEEL_R, TAU)
	for w in wheels:
		w.rotation.x = -spin


func lean(deg: float) -> void:
	for i in trucks.size():
		trucks[i].rotation.y = deg_to_rad(deg * 0.9) * (1.0 if trucks[i].position.z > 0.0 else -1.0)
