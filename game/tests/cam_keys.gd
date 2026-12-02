extends RefCounted
## Keys as a person holds them, for the cameras' films and tables (cam_move.gd, cam_shots.gd: --turns SPEED [--segs "FROM:TO:SIDE,..."] [--every S] [--keys 85:100]):
## which key is down at that time, and what the game makes of it (aim_help.gd: steer) with those degrees a second.

var segs := [[2.0, 4.0, 1.0], [5.0, 7.0, -1.0]]
var every := 8.0
var deg: Array = []           # (none: the whole stick)
var t := 0.0
var held := 0.0
var was := 0.0


func setup(of: Callable) -> void:
	var s: String = of.call("--segs", "")
	if s != "":
		segs.clear()
		for x in s.split(","):
			segs.append([float(x.get_slice(":", 0)), float(x.get_slice(":", 1)), float(x.get_slice(":", 2))])
	every = float(of.call("--every", "8"))
	var k: String = of.call("--keys", "")
	if k != "":
		deg = [float(k.get_slice(":", 0)), float(k.get_slice(":", 1))]


func press(inp: SimInput, sim: SkaterSim, speed: float, dt: float) -> void:
	inp.clear()
	t += dt
	var now := fmod(t, every)
	var x := 0.0
	for g: Array in segs:
		if now >= g[0] and now < g[1]:
			x = g[2]
	held = held + dt if x == was and x != 0.0 else 0.0
	was = x
	if x != 0.0 and not deg.is_empty():
		var rate := minf(165.0, rad_to_deg(SkaterSim.GRIP / maxf(sim.vel.length(), 0.1)))
		var a := lerpf(AimHelp.KEY_A, AimHelp.KEY_B, held / AimHelp.KEY_T1) if held < AimHelp.KEY_T1 else lerpf(AimHelp.KEY_B, 1.0, minf((held - AimHelp.KEY_T1) / AimHelp.KEY_T2, 1.0))
		a = minf(a, lerpf(minf(deg[0] / rate, 1.0), minf(deg[1] / rate, 1.0), clampf((held - AimHelp.KEY_HOLD) / AimHelp.KEY_GO, 0.0, 1.0)))
		x *= maxf(a, AimHelp.KEY_LEAST)
	inp.x = x
	inp.y = 0.0
	sim.push_rest = 9.0
	if sim.state == SkaterSim.S.RIDE and sim.vel.length() > 0.5:
		sim.vel = sim.vel.normalized() * speed
