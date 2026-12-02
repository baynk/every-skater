extends SceneTree
## Is any place a trap? From a standstill at every square metre of the floor a skater can reach (work/level/floor.json,
## written by check.py): pushing alone, without steering, has to take him 4 m away within 10 s in at least two of eight
## directions. Where it does not, hopping in some rhythm and steering may be needed as well (out of a bowl, over a pool's wall);
## where nothing helps, the place is a trap.
##   godot --headless --path game -s res://level/getout.gd -- [--every=N] [--out=ABS_DIR] [--floor=FILE] [--level=DIR]
## --every=4 looks at every fourth place only. The whole takes some minutes. (--floor: the floor.json of a level that is checked elsewhere)

const DT := 1.0 / 120.0
const FAR := 4.0
const LONG := 10.0
const RHYTHMS := [[110, 40, 90], [108, 72, 108], [180, 108, 180], [240, 144, 216]]     # ticks: every, pressed from, to

var lv: Level
var sim := SkaterSim.new()
var inp := SimInput.new()
var fresh: Array


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var opt := {}
	for a in OS.get_cmdline_user_args():
		var k := a.trim_prefix("--").split("=", true, 1)
		opt[k[0]] = k[1] if k.size() > 1 else "1"
	lv = Level.new()
	lv.auto_load = false
	lv.visuals = false
	if opt.has("level"):
		lv.dir = String(opt.level).trim_suffix("/") + "/"
	root.add_child(lv)
	lv.load_level()
	await physics_frame
	await physics_frame
	sim.setup(WorldQuery.new(lv.get_world_3d()), lv.edges)
	sim.stay_down = true
	fresh = sim.save()
	var base := ProjectSettings.globalize_path("res://").path_join("../work/level")
	var places: Array = JSON.parse_string(FileAccess.get_file_as_string(opt.get("floor", base.path_join("floor.json"))))
	var every := int(opt.get("every", "1"))
	var n := {"places": 0, "push": 0, "hop": 0, "none": 0}
	var hop := {}
	var none := PackedStringArray()
	for i in range(0, places.size(), every):
		var q: Array = places[i]
		var at := Vector3(q[0], q[2], -q[1])
		n.places += 1
		if _ways(at, false) >= 2:
			n.push += 1
			continue
		var where := lv.zone_at(at)
		if _ways(at, true) >= 1:
			n.hop += 1
			if not hop.has(where):
				hop[where] = PackedStringArray()
			hop[where].append("(%.1f, %.1f, %.1f)" % [q[0], q[1], q[2]])
		else:
			n.none += 1
			none.append("   TRAP at (%.2f, %.2f, %.2f) %s" % [q[0], q[1], q[2], where])
	var text := PackedStringArray()
	text.append("GETOUT: %d places: from %d pushing is enough, from %d it takes a hop or a turn, from %d nothing helps" % [n.places, n.push, n.hop, n.none])
	for z in hop:
		text.append("   hop or turn: %-24s %3d  %s" % [z, hop[z].size(), " ".join(hop[z].slice(0, 12))])
	text.append_array(none)
	for s in text:
		print(s)
	var dir: String = opt.get("out", base)
	DirAccess.make_dir_recursive_absolute(dir)
	FileAccess.open(dir.path_join("getout.txt"), FileAccess.WRITE).store_string("\n".join(text) + "\n")
	quit(0 if n.none == 0 else 1)


## In how many of eight directions he gets away (it stops counting at two, or at one with hops).
func _ways(at: Vector3, hops: bool) -> int:
	var won := 0
	for h in [0, 4, 2, 6, 1, 5, 3, 7]:
		if not hops:
			won += 1 if _away(at, h * PI / 4.0, 0.0, []) else 0
			if won >= 2:
				return won
			continue
		for steer: float in [0.0, 0.7, -0.7]:
			for r: Array in RHYTHMS:
				if _away(at, h * PI / 4.0, steer, r):
					return 1
	return won


func _away(at: Vector3, a: float, steer: float, rhythm: Array) -> bool:
	sim.restore(fresh)
	sim.reset(at, Vector3(cos(a), 0, sin(a)), 0.0)
	sim.events.clear()
	inp.clear()
	inp.y = 1.0
	var i := 0
	while i < int(LONG / DT):
		if not rhythm.is_empty():
			inp.pop = i % rhythm[0] >= rhythm[1] and i % rhythm[0] < rhythm[2]
			inp.x = steer if i % 360 < 120 else 0.0
		sim.tick(inp, DT)
		sim.events.clear()
		i += 1
		if sim.state == SkaterSim.S.BAIL:
			return false
		if Vector2(sim.pos.x - at.x, sim.pos.z - at.z).length() > FAR:
			return true
	return false
