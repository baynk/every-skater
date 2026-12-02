class_name Pose
extends RefCounted
## A body pose for a REGULAR rider in rider space: +X to the rider's right of travel (toe side),
## +Y away from the board, -Z along travel. Origin on the deck, midway between the trucks.
## Rotations are global deltas from a T-pose facing +Z. Arms are unit directions in chest space
## (x out from the body, y up, z forward), so tracked joints convert straight into them.

var hips := Vector3(0, 0.86, 0)
var q_hips := Quaternion.IDENTITY
var q_chest := Quaternion.IDENTITY
var q_head := Quaternion.IDENTITY
# arms: 0 = front (left for regular), 1 = back
var ua := [Vector3(0.5, -0.85, 0.1), Vector3(0.5, -0.85, 0.1)]
var la := [Vector3(0.3, -0.8, 0.5), Vector3(0.3, -0.8, 0.5)]
# feet on the deck: x, z, yaw (0 = toes to +X), pitch (toe up +), lift, roll
var foot := [Vector3(0.0, 0.0, -0.14), Vector3(0.0, 0.0, 0.26)]
var foot_yaw := [22.0, -4.0]
var foot_pitch := [0.0, 0.0]
var foot_roll := [0.0, 0.0]
var knee := [0.0, 0.0]          # degrees of knee swivel, + = outward


func copy() -> Pose:
	var p := Pose.new()
	p.take(self)
	return p


func take(o: Pose) -> void:
	hips = o.hips
	q_hips = o.q_hips
	q_chest = o.q_chest
	q_head = o.q_head
	for i in 2:
		ua[i] = o.ua[i]
		la[i] = o.la[i]
		foot[i] = o.foot[i]
		foot_yaw[i] = o.foot_yaw[i]
		foot_pitch[i] = o.foot_pitch[i]
		foot_roll[i] = o.foot_roll[i]
		knee[i] = o.knee[i]


func mix(o: Pose, w: float, feet := true) -> void:
	if w <= 0.0:
		return
	if w >= 1.0 and feet:
		take(o)
		return
	hips = hips.lerp(o.hips, w)
	q_hips = q_hips.slerp(o.q_hips, w)
	q_chest = q_chest.slerp(o.q_chest, w)
	q_head = q_head.slerp(o.q_head, w)
	for i in 2:
		ua[i] = (ua[i] as Vector3).lerp(o.ua[i], w).normalized()
		la[i] = (la[i] as Vector3).lerp(o.la[i], w).normalized()
		knee[i] = lerpf(knee[i], o.knee[i], w)
		if feet:
			foot[i] = (foot[i] as Vector3).lerp(o.foot[i], w)
			foot_yaw[i] = lerpf(foot_yaw[i], o.foot_yaw[i], w)
			foot_pitch[i] = lerpf(foot_pitch[i], o.foot_pitch[i], w)
			foot_roll[i] = lerpf(foot_roll[i], o.foot_roll[i], w)


## yaw: 0 faces travel (-Z), 90 faces toe side (+X). pitch: bend forward +. roll: lean toward own left +.
static func rot(yaw: float, pitch: float, roll: float) -> Quaternion:
	var th := deg_to_rad(180.0 - yaw)
	var qy := Quaternion(Vector3.UP, th)
	var qx := Quaternion(Vector3.RIGHT, deg_to_rad(pitch))
	var qz := Quaternion(Vector3.BACK, deg_to_rad(roll))
	return (qy * qx * qz).normalized()


static func from_dict(d: Dictionary, base: Pose = null) -> Pose:
	var p := base.copy() if base else Pose.new()
	if d.has("hips"):
		p.hips = Vector3(d.hips[0], d.hips[1], d.hips[2])
	if d.has("hips_rot"):
		p.q_hips = rot(d.hips_rot[0], d.hips_rot[1], d.hips_rot[2])
	if d.has("chest_rot"):
		p.q_chest = rot(d.chest_rot[0], d.chest_rot[1], d.chest_rot[2])
	if d.has("head_rot"):
		p.q_head = rot(d.head_rot[0], d.head_rot[1], d.head_rot[2])
	for i in 2:
		var k := "arm_front" if i == 0 else "arm_back"
		if d.has(k):
			p.ua[i] = Vector3(d[k][0], d[k][1], d[k][2]).normalized()
			p.la[i] = Vector3(d[k][3], d[k][4], d[k][5]).normalized()
		k = "foot_front" if i == 0 else "foot_back"
		if d.has(k):
			var f: Array = d[k]
			p.foot[i] = Vector3(f[0], f[1], f[2])
			p.foot_yaw[i] = f[3]
			p.foot_pitch[i] = f[4] if f.size() > 4 else 0.0
			p.foot_roll[i] = f[5] if f.size() > 5 else 0.0
		k = "knee_front" if i == 0 else "knee_back"
		if d.has(k):
			p.knee[i] = d[k]
	return p
