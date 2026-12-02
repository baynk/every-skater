extends TestCase
## The mercury-arc rectifier in its cell over against the draft trench: behind bars that are flush with the wall, alive and not a strobe, of a light that is no neon.

const R := preload("res://src/art/rectifier.gd")


func _make() -> Node3D:
	var r := R.new()
	holder.add_child(r)
	return r


func test_the_cell_is_where_the_wall_is_cut() -> void:
	var f := ProjectSettings.globalize_path("res://").path_join("../tools/art/cuts.py").simplify_path()
	if not FileAccess.file_exists(f):
		return
	var t := FileAccess.get_file_as_string(f)
	var x := RegEx.create_from_string("name=\"rectifier\", lo=\\(([-0-9.]+), ([-0-9.]+), [-0-9.]+\\), hi=\\(([-0-9.]+), ([-0-9.]+), [-0-9.]+\\)").search(t)
	check(x != null, "no cut of that name")
	if x == null:
		return
	near(R.LO.x, float(x.get_string(1)), 1e-4, "left")
	near(R.LO.y, float(x.get_string(2)), 1e-4, "foot")
	near(R.HI.x, float(x.get_string(3)), 1e-4, "right")
	near(R.HI.y, float(x.get_string(4)), 1e-4, "top")


func test_the_bars_are_flush_and_close() -> void:
	var r := _make()
	var m: ArrayMesh = r.grille.mesh
	var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var first := 99.0
	for p in v:
		first = minf(first, p.z)
	near(first, R.FACE, 0.0015, "how far the bars stand out of the wall")
	check(r.bars.size() > 15, "%d bars" % r.bars.size())
	var last := R.LO.x
	for b: float in r.bars:
		check(b - last <= 0.0905, "a gap of %.3f m" % (b - last))
		last = b
	check(R.HI.x - last <= 0.0905, "a gap at the end")
	# and all of it is within the cell
	for n: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		if n.name == &"Beam":                               # (light in the air before it, no thing)
			continue
		var b := n.transform * n.mesh.get_aabb()
		check(b.position.x > R.LO.x - 0.03 and b.end.x < R.HI.x + 0.03 and b.position.y > R.LO.y - 0.03 and b.end.y < R.HI.y + 0.03 and b.position.z > R.FACE - 0.002 and b.end.z < R.BACK + 0.03, "%s comes out of the cell: %s" % [n.name, b])


func test_every_face_looks_out() -> void:
	var r := _make()
	for n: MeshInstance3D in [r.grille, r.cell]:
		var a: Array = n.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var bad := 0
		for k in ix.size() / 3:
			var p := v[ix[k * 3]]
			var g := (v[ix[k * 3 + 2]] - p).cross(v[ix[k * 3 + 1]] - p)
			if g.length() > 1e-9 and g.dot(nn[ix[k * 3]] + nn[ix[k * 3 + 1]] + nn[ix[k * 3 + 2]]) <= 0.0:
				bad += 1
		check(bad == 0, "%s: %d faces turned in" % [n.name, bad])


func test_it_lives_and_is_no_strobe() -> void:
	var r := _make()
	var lo := 99.0
	var hi := 0.0
	var last := -1.0
	var jumps := 0
	var sum := 0.0
	var moved := 0.0
	var at := Vector3.ZERO
	for i in 60 * 30:
		r.step(1.0 / 60.0)
		lo = minf(lo, r.level)
		hi = maxf(hi, r.level)
		sum += r.level
		if last >= 0.0 and absf(r.level - last) > 0.22:
			jumps += 1
		last = r.level
		moved += r.spot_at.distance_to(at) if i > 0 else 0.0
		at = r.spot_at
		check(Vector2(r.spot_at.x - R.POOL.x, r.spot_at.z - R.POOL.z).length() <= R.POOL_R, "the spot leaves the pool")
	var mean := sum / (60 * 30)
	check(lo > 0.55 * mean and hi < 1.55 * mean, "its light goes from %.2f to %.2f of %.2f" % [lo, hi, mean])
	check(hi - lo > 0.2 * mean, "it stands still")
	check(jumps <= 30 * 2, "%d jumps in half a minute" % jumps)
	check(moved > 2.0, "the spot does not wander: %.2f m" % moved)


func test_it_is_no_neon() -> void:
	var r := _make()
	for l: Light3D in r.find_children("*", "Light3D", true, false):
		check(l.light_color.s <= 0.50, "%s: saturation %.2f" % [l.name, l.light_color.s])
		check(l.light_color.b >= l.light_color.r and l.light_color.r >= 0.4, "%s is not blue and violet: %s" % [l.name, l.light_color])


func test_far_away_it_costs_nothing() -> void:
	var r := _make()
	r.look(Vector3(-40, 3, -40))
	for l: Light3D in r.find_children("*", "Light3D", true, false):
		check(not l.visible, "%s burns for nobody" % l.name)
	r.look(Vector3(29, 1.5, 0))
	check(r.find_children("*", "SpotLight3D", true, false).all(func(l): return l.visible), "nobody sees it from the trench")


# where he goes on the judges' tape (m07_light, a tenth of a second apart): his feet, out of the pit through the trench, past the bars, along the bank and out by an arch
const WAY := [[27.14, 1.06, -3.65], [26.99, 1.01, -2.82], [26.84, 0.69, -1.99], [26.69, 0.16, -1.16], [26.55, -0.41, -0.33], [26.41, -0.6, 0.48], [26.29, -0.6, 1.27], [26.25, -0.6, 2.04], [26.3, -0.6, 2.73], [26.43, -0.6, 3.36],
	[26.62, -0.6, 3.96], [26.86, -0.6, 4.53], [27.15, -0.6, 5.09], [27.48, -0.6, 5.61], [27.84, -0.6, 6.12], [28.24, -0.6, 6.59], [28.69, -0.6, 7.01], [29.26, -0.6, 7.44], [29.92, -0.53, 7.81], [30.61, -0.39, 8.09], [31.32, -0.25, 8.28],
	[32.03, -0.14, 8.44], [32.74, -0.06, 8.56], [33.45, 0.32, 8.58], [34.16, 0.73, 8.61], [34.86, 0.94, 8.63], [35.57, 0.85, 8.66], [36.28, 0.53, 8.68], [36.99, 0.19, 8.7], [37.69, -0.11, 8.73], [38.4, -0.51, 8.75], [39.11, -0.6, 8.78]]


static func at(t: float) -> Vector3:
	var k := clampf(t * 10.0, 0.0, WAY.size() - 1.001)
	var a: Array = WAY[int(k)]
	var b: Array = WAY[int(k) + 1]
	return Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), k - int(k)) + Vector3.UP * 0.85


func test_it_wakes_for_him_and_flares_up() -> void:
	var r := _make()
	r.him = Vector3(-30, 6, -37)
	for i in 60 * 5:
		r.step(1.0 / 60.0)
	var idle: float = r.out_.light_energy
	check(r.power <= R.IDLE + 0.02, "it burns low when nobody is there: %.2f" % r.power)
	var seen: Array = []
	r.struck.connect(func(p: Vector3, hard: float) -> void: seen.append([p, hard]))
	var most := 0.0
	var first := -1.0
	var mean := 0.0
	var n := 0
	for i in 60 * 3:
		r.him = at(i / 60.0)
		r.step(1.0 / 60.0)
		most = maxf(most, r.out_.light_energy)
		if first < 0.0 and r.out_.light_energy > 2.2 * idle:
			first = i / 60.0
		if i / 60.0 > 0.6 and i / 60.0 < 2.2:
			mean += r.out_.light_energy
			n += 1
	check(first >= 0.0 and first < 0.7, "he is in the trench and it has not woken: %.2f s" % first)
	check(most > 3.2 * idle, "no flare: %.2f of %.2f" % [most, idle])
	check(mean / n > 1.8 * idle, "while he passes: %.2f of %.2f" % [mean / n, idle])
	between(float(seen.size()), 2.0, 3.0, "how often it is struck while he passes")
	for q: Array in seen:
		check(q[0].distance_to(R.SOUND) < 1.5, "struck at %s" % q[0])
	for i in 60 * 12:
		r.him = Vector3(60, 1, 20)
		r.step(1.0 / 60.0)
	check(r.here < 0.01, "he is not there any more: %.2f" % r.here)
	check(r.out_.light_energy < idle * 1.35, "it does not calm down: %.2f of %.2f" % [r.out_.light_energy, idle])
	# who rides about in the hall over it does not wake it
	r.him = Vector3(28.8, 6.0, 2.0)
	for i in 60:
		r.step(1.0 / 60.0)
	check(r.power <= R.IDLE + 0.05, "woken from the hall")


## Nothing that flashes: three rises of the light in a second at most, whoever rides about before it.
func test_it_never_flashes() -> void:
	var r := _make()
	for way in 3:
		var e: Array[float] = []
		for i in 60 * 12:
			var t := i / 60.0
			r.him = at(fmod(t, 3.1)) if way == 0 else Vector3(28.8 + 6.0 * sin(t * 2.3), 0.2, 4.0 + 4.0 * cos(t * 1.9)) if way == 1 else Vector3(28.8, 0.2, 9.93 - (12.4 + 0.4 * sin(t * 9.0)))
			r.step(1.0 / 60.0)
			e.append(r.out_.light_energy)
		var rises: Array[float] = []
		for i in range(6, e.size()):
			if e[i] > e[i - 6] * 1.3 and (rises.is_empty() or i / 60.0 - rises[-1] > 0.15):
				rises.append(i / 60.0)
		for k in range(3, rises.size()):
			check(rises[k] - rises[k - 3] > 1.0, "way %d: four rises within %.2f s" % [way, rises[k] - rises[k - 3]])


func test_its_light_is_on_him() -> void:
	var r := _make()
	for i in 90:
		r.him = at(i / 60.0)
		r.step(1.0 / 60.0)
	var near_: Color = r.on_him(at(1.5))
	check(near_.get_luminance() > 0.10, "on him before the bars: %s" % near_)
	check(near_.b > near_.r and near_.r > 0.4 * near_.b, "of its own colour: %s" % near_)
	check(r.on_him(Vector3(28.8, 6.0, 2.0)).get_luminance() == 0.0, "through the hall's floor")
	check(r.on_him(Vector3(-20, 3, 0)).get_luminance() == 0.0, "so far away")
