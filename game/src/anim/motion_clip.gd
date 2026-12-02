class_name MotionClip
extends RefCounted
## One piece of tracked skating as pose curves (tools/anim/build_clips.py makes res://anim/clips.json).

static var fps := 60.0
static var leg := 0.861

var name := ""
var n := 0
var events := {}
var hips := PackedVector3Array()
var qh: Array[Quaternion] = []
var qc: Array[Quaternion] = []
var qd: Array[Quaternion] = []
var arm: Array[PackedVector3Array] = []      # ua front, la front, ua back, la back
var foot: Array = []                          # [front, back], each frame [x, height, z, yaw, pitch, roll]
var on: Array = []
var board: Array = []                         # pitch, yaw, roll, height, flip, spin


static func load_all(path := "res://anim/clips.json") -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	fps = float(d.fps)
	leg = float(d.leg)
	var out := {}
	for k: String in d.clips:
		out[k] = _from(k, d.clips[k])
	return out


static func _from(k: String, c: Dictionary) -> MotionClip:
	var m := MotionClip.new()
	m.name = k
	m.events = c.events
	for v: Array in c.hips:
		m.hips.append(Vector3(v[0], v[1], v[2]))
	m.n = m.hips.size()
	for q: Array in c.qh:
		m.qh.append(Quaternion(q[0], q[1], q[2], q[3]).normalized())
	for q: Array in c.qc:
		m.qc.append(Quaternion(q[0], q[1], q[2], q[3]).normalized())
	for q: Array in c.qd:
		m.qd.append(Quaternion(q[0], q[1], q[2], q[3]).normalized())
	for key in ["ua0", "la0", "ua1", "la1"]:
		var pv := PackedVector3Array()
		for v: Array in c[key]:
			pv.append(Vector3(v[0], v[1], v[2]))
		m.arm.append(pv)
	m.foot = [c.foot0, c.foot1]
	m.on = [c.on0, c.on1]
	m.board = c.board
	return m


func length() -> float:
	return (n - 1) / fps


func ev(e: String) -> float:
	return float(events[e])


func _lerp6(a: Array, b: Array, k: float) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	r.resize(6)
	for i in 6:
		r[i] = lerpf(float(a[i]), float(b[i]), k)
	return r


func foot_at(i: int, t: float) -> PackedFloat32Array:
	var x := clampf(t * fps, 0.0, n - 1.0)
	var a := mini(int(x), n - 1)
	return _lerp6(foot[i][a], foot[i][mini(a + 1, n - 1)], x - a)


func board_at(t: float) -> PackedFloat32Array:
	var x := clampf(t * fps, 0.0, n - 1.0)
	var a := mini(int(x), n - 1)
	return _lerp6(board[a], board[mini(a + 1, n - 1)], x - a)


## Body only: the feet in `out` stay as they are, and the hips go where this body has them over those feet.
func sample(t: float, out: Pose, rig: RiderRig, deck: float) -> void:
	var x := clampf(t * fps, 0.0, n - 1.0)
	var a := mini(int(x), n - 1)
	var b := mini(a + 1, n - 1)
	var k := x - a
	out.q_hips = qh[a].slerp(qh[b], k)
	out.q_chest = qc[a].slerp(qc[b], k)
	out.q_head = qd[a].slerp(qd[b], k)
	for i in 2:
		out.ua[i] = arm[i * 2][a].lerp(arm[i * 2][b], k).normalized()
		out.la[i] = arm[i * 2 + 1][a].lerp(arm[i * 2 + 1][b], k).normalized()
	var hp := hips[a].lerp(hips[b], k)
	var s: float = (rig.len_ul[0] + rig.len_ll[0]) / leg
	var f0: Vector3 = out.foot[0]
	var f1: Vector3 = out.foot[1]
	var mid := Vector3((f0.x + f1.x) * 0.5 - rig.sole_shift, 0.0, (f0.z + f1.z) * 0.5)
	var joint := mid + Vector3(hp.x * s, deck + rig.ankle_h + hp.y * s, hp.z * s)
	out.hips = joint - out.q_hips * (((rig.hip_local[0] as Vector3) + (rig.hip_local[1] as Vector3)) * 0.5)
