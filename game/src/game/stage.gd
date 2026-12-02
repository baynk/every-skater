class_name Stage
extends Node3D
## A place to skate: collision, edges, spawn points, names, light. Subclasses fill it in.

var edges := EdgeSet.new()
var meta := {}                   # spawns, groups, gaps, zones, title_cams


## May await; emits nothing, just returns when the place is ready.
func build() -> void:
	pass


func spawn(id := "start") -> Dictionary:
	for s in meta.get("spawns", []):
		if s.get("id", "") == id:
			return s
	var all: Array = meta.get("spawns", [])
	return all[0] if all.size() > 0 else {"pos": [0, 0, 0], "dir": [0, 0, -1], "speed": 4.0}


func group_name(g: int) -> String:
	var gs: Dictionary = meta.get("groups", {})
	var d: Dictionary = gs.get(str(g), {})
	return d.get("name", "")


## The zone a point is in: {name, reverb...}. Empty when outside all of them.
func zone_at(p: Vector3) -> Dictionary:
	for z in meta.get("zones", []):
		var b: Array = z.get("box", [])
		if b.size() == 2 and p.x >= b[0][0] and p.x <= b[1][0] and p.y >= b[0][1] and p.y <= b[1][1] and p.z >= b[0][2] and p.z <= b[1][2]:
			return z
	return {}


## What a place echoes like: "open", "yard", "bowl", "channel", "hall", "tunnel", "pipe".
func room_at(_p: Vector3) -> String:
	return "open"


## 0 far from the river, 1 beside it.
func near_water(_p: Vector3) -> float:
	return 0.0


## Inside a pipe: which way it runs. Nothing elsewhere.
func tube_at(_p: Vector3) -> Vector3:
	return Vector3.ZERO
