extends RefCounted
## The falls of t05, each from many starts that differ by centimetres, degrees and a fifth of the speed, regular and goofy: how far his
## joints come apart, and how fast a bone turns from one picture to the next while he gets up. (A fall is chaos: one start says little.)
## Used by t05, and alone:
##   godot --headless --fixed-fps 60 --path game -s res://tests/t26_sweep_run.gd -- wall,flat3 24 SEED

const F := Vector3(0, 0, -1)
## name, where, which way, how fast, after how long he falls (-1: of himself)
const CASES := {
	"flat3": [Vector3(20, 0, 20), F, 3.0, 0.1],
	"flat6": [Vector3(20, 0, 20), F, 6.0, 0.1],
	"flat9": [Vector3(20, 0, 20), F, 9.0, 0.1],
	"ledge": [Vector3(-11.7, 0, -1.0), F, 7.0, -1.0],
	"wall": [Vector3(26, 0, 0), Vector3(1, 0, 0), 8.0, -1.0],
	"air": [Vector3(20, 0, 20), F, 7.0, 0.45],
	"quarter": [Vector3(0, 0, -70), F, 8.5, 0.95],
}


## One of them: {gap, part, at, turn, bone, rise_at, rose, put_back}. `down`: only until he lies there.
func fall(tree: SceneTree, s: Session, name: String, k: int, seed_: String, down := false) -> Dictionary:
	var c: Array = CASES[name]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %d %s" % [name, k, seed_])
	var d: Vector3 = c[1]
	var dev := 0.0 if k == 0 else 1.0
	var dir := d.rotated(Vector3.UP, deg_to_rad(rng.randf_range(-6.0, 6.0) * dev))
	var pos: Vector3 = c[0] + (d.cross(Vector3.UP) * rng.randf_range(-0.20, 0.20) + d * rng.randf_range(-0.35, 0.35)) * dev
	var v: float = c[2] * (1.0 + rng.randf_range(-0.22, 0.22) * dev)
	s.sim.goofy = k % 2 == 1
	s.begin({"pos": [pos.x, pos.y, pos.z], "dir": [dir.x, dir.y, dir.z], "speed": v}, 999.0)
	s.sim.goofy = k % 2 == 1
	s.listening = false
	s.sim.stay_down = down
	var when: float = c[3] * (1.0 + (rng.randf_range(-0.2, 0.3) * dev if name in ["air", "quarter"] else 0.0))
	if name == "air":
		s.inp.pop = true
	var f := s.fall
	var out := {"gap": 0.0, "part": -1, "at": 0.0, "turn": 0.0, "bone": "", "rise_at": 0.0, "rose": false, "stays": "", "put_back": 0}
	var t := 0.0
	var since := 0.0
	var fell := false
	var last: Array[Quaternion] = []
	f.put_back = 0
	for i in 60 * 7:
		for h in 2:
			await tree.physics_frame
			t += 1.0 / 120.0
			if not fell and when >= 0.0 and t >= when:
				s.sim._bail("Test")
			fell = fell or s.sim.state == SkaterSim.S.BAIL
			if not fell or not f.active:
				continue
			since += 1.0 / 120.0
			for j in range(1, Fall.N):
				var p: int = Fall.PARENT[j]
				var g := (f.bodies[p].global_transform * (f._joint_tp[j] - f._centre_tp[p])).distance_to(f.bodies[j].global_transform * (f._joint_tp[j] - f._centre_tp[j]))
				if g > out.gap:
					out.gap = g
					out.part = j
					out.at = since
		if fell and s.sim.state != SkaterSim.S.BAIL or not fell and t > 3.0 or down and since > 2.2:
			break
		if not fell or not f.active:
			continue
		await tree.process_frame
		var qs: Array[Quaternion] = []
		for b in RiderRig.CORE.size():
			qs.append((s.anim.global_transform.basis * s.anim.rig.g[b].basis).orthonormalized().get_rotation_quaternion())
		if f.rising:
			out.rose = true
			for b in last.size():
				var a := rad_to_deg(qs[b].angle_to(last[b]))
				if a > out.turn:
					out.turn = a
					out.bone = RiderRig.CORE[b]
					out.rise_at = f.rise_t
		last = qs
	out.put_back = f.put_back
	out.stays = "" if out.rose else f.stays
	s.sim.stay_down = false
	return out
