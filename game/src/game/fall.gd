class_name Fall
extends Node3D
## A body that has come off its board: rigid parts, joints with a person's range, and muscles that do what a person's do: they try to
## save it while there is time, reach for what is coming, give when it comes, make him small while he tumbles and let go when he lies.
## And a board of its own. Starts from the drawn body at the instant of the fall, with the speed every part of it had.

signal thud(speed: float, at: Vector3, part: int)        # a part has met something: how fast it came at it (m/s). Part -1: he has begun to slide
signal board_hit(speed: float, at: Vector3)
## Every part that comes down on something, the board too, in the tick it does: {t: the simulation's time, part (N: the board), name, v: how
## fast it came at it, along: how fast it goes along it (m/s), surf, at}. From 0.3 m/s on, each part at most once in 0.06 s.
signal contact(e: Dictionary)


const Afoot := preload("res://src/game/afoot.gd")
const LAYER_WORLD := 1
const LAYER_BODY := 8
const LAYER_BOARD := 16
const TICK := 1.0 / 120.0
const G := 9.81
enum { PELVIS, CHEST, HEAD, LUA, LLA, RUA, RLA, LUL, LLL, LFT, RUL, RLL, RFT }
const N := 13
const PARENT := [-1, 0, 1, 1, 3, 1, 5, 0, 7, 8, 0, 10, 11]
const MASS := [11.5, 21.0, 5.2, 2.2, 1.9, 2.2, 1.9, 8.6, 3.7, 1.2, 8.6, 3.7, 1.2]
## what each muscle can do with all its strength: stiffness (Nm/rad), damping (Nm s/rad), the most it pulls (Nm)
const STIFF := [0.0, 250.0, 230.0, 150.0, 120.0, 150.0, 120.0, 230.0, 115.0, 20.0, 230.0, 115.0, 20.0]
const DAMP := [0.0, 40.0, 8.0, 6.6, 3.0, 6.6, 3.0, 17.0, 7.5, 1.6, 17.0, 7.5, 1.6]
## ... and no more than this, or what hangs on the hips turns them back and forth
const DAMP_MOST := [99.0, 13.0, 99.0, 99.0, 99.0, 99.0, 99.0, 8.0, 99.0, 99.0, 8.0, 99.0, 99.0]
const MOST := [0.0, 240.0, 130.0, 90.0, 66.0, 90.0, 66.0, 170.0, 120.0, 26.0, 170.0, 120.0, 26.0]
## what the part and the one it hangs on can be turned by in one step (1 / kg m2), across its length and about it: the muscle is scaled
## down so that no tick overshoots, or it rattles at the rate of the ticks
const EASE_S := [0.0, 4.0, 18.0, 22.0, 70.0, 22.0, 70.0, 12.0, 14.0, 200.0, 12.0, 14.0, 200.0]
const EASE_T := [0.0, 22.0, 46.0, 160.0, 160.0, 160.0, 160.0, 50.0, 60.0, 330.0, 50.0, 60.0, 330.0]
## what hangs on the chest and on the hips holds them together, not each by itself: two arms, the head and the back each took what one of them may, and hips
## and chest were turned back and forth by four to eight radians a second in every tick of a fall over the nose (without the arms, or without the back, they
## were not). So much less along them, then, and back and thighs are damped by no more than DAMP_MOST (29 and 11 to 23 Nm s in a fall over the nose until Nov 29:
## together 3 times what stops the hips in a tick; now about 2)
const EASE_P := [0.0, 0.0, 54.0, 38.0, 0.0, 38.0, 0.0, 20.0, 0.0, 0.0, 20.0, 0.0, 0.0]
const SWING := [0.0, 42.0, 58.0, 98.0, 0.0, 98.0, 0.0, 62.0, 0.0, 42.0, 62.0, 0.0, 42.0]
const TWIST := [0.0, 36.0, 55.0, 64.0, 0.0, 64.0, 0.0, 42.0, 0.0, 22.0, 42.0, 0.0, 22.0]
## cloth on concrete slides at about 0.55 of his weight (a fall filmed at 30 pictures a second: 1.8 m in 0.7 s), palms and shoes hold more
const RUB := [0.53, 0.53, 0.47, 0.53, 0.54, 0.53, 0.54, 0.51, 0.49, 0.48, 0.51, 0.49, 0.48]
## and other ground holds more or less than concrete does
const GROUND := {"smooth": 0.42, "tile": 0.60, "granite": 0.84, "wood": 0.74, "bark": 0.74, "steel": 0.52, "brick": 1.36, "asphalt": 1.14, "rough": 1.24, "gravel": 1.12, "grass": 1.25, "leaves": 0.92}
const NAMES := ["hips", "chest", "head", "shoulder", "hand", "shoulder", "hand", "thigh", "knee", "foot", "thigh", "knee", "foot", "board"]
const SKIDS := 0.50              # what is left of that when a part has only just come down on it
const SOLES := 1.9               # what rubber soles hold, against that
const OUCH := [1.0, 0.9, 1.5, 1.1, 0.8, 1.1, 0.8, 0.8, 0.9, 0.2, 0.8, 0.9, 0.2]       # where a blow hurts more
const WET_G := 0.18              # what is left of its weight in water

var anim: RiderAnimator
var rig: RiderRig
var sim: SkaterSim
var wq: WorldQuery
var active := false
var hold := false                # tests: never get up
var t := 0.0
var why := ""
var still := 0.0                 # seconds nearly at rest
var slow := 0.0                  # seconds slow enough to start getting up
var hard := 0.0                  # how hard the hardest of it was (m/s)
var bodies: Array[RigidBody3D] = []
var board_body: RigidBody3D
var _bone := [RiderRig.HIPS, RiderRig.UCHEST, RiderRig.HEAD, RiderRig.LUA, RiderRig.LLA, RiderRig.RUA, RiderRig.RLA, RiderRig.LUL, RiderRig.LLL, RiderRig.LF, RiderRig.RUL, RiderRig.RLL, RiderRig.RF]
var _joint_tp: Array[Vector3] = []     # joint with the parent, in the T-pose
var _centre_tp: Array[Vector3] = []    # centre of mass, in the T-pose
var _bone_tp: Array[Vector3] = []
var _rest_q: Array[Quaternion] = []    # rest rotation of each CORE bone times its correction
var _s_q0: Array[Quaternion] = []      # last two drawn poses: rotation and centre of each part
var _s_q1: Array[Quaternion] = []
var _s_c0: Array[Vector3] = []
var _s_c1: Array[Vector3] = []
var _s_v0 := Vector3.ZERO              # ... and what the simulation's speed was
var _s_v1 := Vector3.ZERO
var _s_bq0 := Quaternion.IDENTITY
var _s_bq1 := Quaternion.IDENTITY
var _s_dt := 0.0
var _s_n := 0
var _age := 0.0                  # how far the last drawn pose is behind now
var _begun := -1                 # the physics frame it began in
var _p0: Array[Transform3D] = []
var _p1: Array[Transform3D] = []
var _b0 := Transform3D.IDENTITY
var _b1 := Transform3D.IDENTITY
var _fix_q: Array[Quaternion] = []     # drawn pose minus ragdoll pose at the start, joint by joint, fades out
var _rel0: Array[Quaternion] = []      # how every joint was held then
var _cv: Array[Vector3] = []           # speeds and places at the end of the last tick, the board's last
var _cw: Array[Vector3] = []
var _cc: Array[Vector3] = []
var _touch: PackedFloat32Array = []    # seconds since each part, and last the board, was on something
var _quiet: PackedFloat32Array = []
var _slid := false
var _said: PackedFloat32Array = []     # how hard the last knock of each part that was told of
var _rest_t: PackedFloat32Array = []   # seconds each part has been slow of itself
var _mats: Array[PhysicsMaterial] = []
var _wet := PackedByteArray()          # each part, and last the board: is it in water
var _sloped := false
var _steep := false                    # ... so much that nobody gets up from it: he slides on down
var _under := "concrete"               # what he slides on
var _ground_k := 1.0                   # ... and how much that holds
var _down := -1.0                      # seconds since the trunk first met something, below zero: not yet
var _handed := [-1.0, -1.0]            # ... and each hand
var _high := [0.0, 0.0]                # a hand in the air while he lies there
var _leg_high := [0.0, 0.0]            # ... a foot
var _leg_up := [0.0, 0.0]              # ... a whole leg, straight up
var _leg_fold := [0.0, 0.0]            # ... and while he slides yet: it folds
var _limp := [0.0, 0.0]                # an arm he lies on
var _tuck := 0.0                       # how much of a ball he is
var _dive := 0.0                       # ... and because he comes down on his hands or his head, all of him over them
var _log := 0.0                        # how much he rolls like a log
var _shock := 0.0
var _tc := 9.0                         # in how many seconds the trunk comes down on something
var _tp := Vector3.ZERO                # where
var _tn := Vector3.UP                  # and which way that faces
var _gn := Vector3.UP
var _imp_v := Vector3.ZERO             # what the stop of his feet does to the whole of him, over `_imp_s` seconds
var _imp_w := Vector3.ZERO
var _imp_s := 0.0
var _imp_t := 9.0
var _back := 0.0                       # 1: his feet were taken from under him, he sits down
var _kick := 0.0                       # ... and they go on up when he is down
var _calm_w := 0.0
var _pic := 0.0                        # s since the last picture
var _end_q := {}                       # how a hand or a foot is turned to lie on what it would be in
var _end_r := {}                       # ... and how it is drawn then
var _seen_q: Array[Quaternion] = []    # how every bone was turned in the picture before
var _heap := 0.0                       # he lies in a heap, hips up
var _sit := 0.0                        # he sits, and stays so
var _lead := 1.0                       # the shoulder that goes first: 1 left, -1 right
var _out_for := 0.0                      # how much of him reaches for it
var _lie := 0.0                        # how much of him is down
var _aloft := false
var _aloft_t := 0.0                    # how long nothing of his trunk has touched anything
var _lean_to := 0.3                    # how far back he leans when he comes down (a share of one, at 8 m/s)
var _gear := 0.0                       # how much his legs are out to take it
var _tight := 0.0                      # how small he makes himself
var _wind := [0.0, 0.0]                # the arms going round
var _wind_v := 9.0
var _run := 0.0                        # the legs running
var _rng := RandomNumberGenerator.new()
var walk: Afoot = null           # he is on his feet: steps off, or goes after his board
var _mode := ""                  # "off": to a stop; "go": to the board and on to it
var _mode_t := 0.0
var _fetch_i := -1               # he looks how he can take his board and where he can put it down: so far he is with that
var _fetch_f: Array = []         # places to take it from: [cost, where he stands, which end (3D), the way he looks, the end (1 or -1), with the foot?]
var _fetch_why := [0, 0, 0, 0, 0] # why he cannot get at it: no ground, another height, something between, no room, no way
var _via_i := -1                 # ... or whether there is a way round
var _fetch_n := 0                # how often the simulation was asked for a place
var _got := {}                   # {F: where he takes it, E: the end of it, face: the way he looks then, end, stomp, D: where he puts it down, dir: the way he rolls then, s: the hand, t, from}
var _carried_out := Vector3.ZERO
var _carry := 0                  # 0: no; 1: it comes up to his hand; 2: he carries it; 3: he throws it down before him
var _throw_t := -1.0
var _hop := {}                   # {at: where the board will be under him, dir: the way he rolls then, from: how it lay, s: the foot that goes on it first}
var _hop_t := -1.0               # since when the board comes under his foot
var _on := false                 # his foot is on it
var _g_q: Array[Quaternion] = [] # as he was drawn last, lying, how far every bone had turned, and for how many pictures nothing has turned
var _g_w: Array[Vector3] = []
var _g_n := 0
var _arm_no := [0.0, 0.0]        # an arm that is held up in the air because it hurts, for how long: then it is not
var why_not := ""                # tests: why he has not gone to his board on foot
var _off_wall := Vector3.ZERO
var _off_wall_v := 0.0
var _off_wall_t := 0.0
var _walled := false             # he falls into something as high as he is: hands out, and off it again
var _bounced := false
var _asked := false
var _stuck := 0.0
var filmer: Camera3D = null      # who films him sends him his board back, if it has gone out of the picture
var _sent := {}                  # ... {from, to, basis, t, T}: it is on its way
var _send_k := 0
var _dq0: Array[Quaternion] = [] # as he was drawn in the last picture but one, and the last, and when
var _dq1: Array[Quaternion] = []
var _dt0 := 0.0
var _dt1 := 0.0
var place: Array[PackedVector2Array] = []      # the areas of the place, seen from above (Session.setup)
var _in_at := Vector3.INF           # where he lay last that was in it
var left_on := {}                # how he was when he rolled again without a cut: what is drawn goes on from there
var rising := false              # getting up (a recording of a person doing it)
var rise_t := 0.0
var stays := ""                 # why he is still lying there
var acting := 0.0                # how much of what he does, lying there, is because it hurts
var _act_t := 0.0                # ... for so long
var _act_q: Array[Quaternion] = []     # how every joint was when it began
var _acted := 0.0                # ... how long ago
var _cramped := false            # (there is no room for it)
var _ache := 0.0                 # ... and how much it hurts
var _hurt := -1                  # the part that took the hardest of it, how hard, and where on it
var _hurt_v := 0.0
var _hurt_at := Vector3.ZERO
var _breath := 0.0               # he breathes
var _puff := 0.0                 # ... this much
var _sit_t := 0.0                # he sits for so long
var _weary := 0.0                # he has gone nowhere much for so long
var _calm_t := 0.0               # ... and has not moved at all for so long
var _rest_at := -1.0             # when he first did not
var _on_again := 0.0
var _cat := 1.0                  # how well he knows how to turn in the air
var _cover := 1.0                # rolling over, his arms are round his head (1) or at his belly (0)
var _met: PackedFloat32Array = []      # seconds since each part came on what it is on
var _hold: PackedFloat32Array = []     # ... and how much of its friction it has by now
var _told: PackedFloat32Array = []     # s since a contact of it was told of, and how hard that was
var _told_v: PackedFloat32Array = []
var scrapes := 0.0               # how fast (m/s) what lies on the ground of him slides along it, and what that is
var scrapes_on := ""
var _loft := 0.0                 # how long his trunk has been held off everything
var _bridged := 0.0              # ... and for how long something was done about it
var _gather := 0.0               # he pulls in his arms and legs, because there is no room to get up with them where they lie
var _gather_t := 0.0             # ... for so much longer
var _gathers := 0
var _away := Vector3.INF         # ... and rolls over to where there is room
var _free_k := 0                 # (looked for so many ways so far, and the best of them)
var _free_best := Vector3.INF
var _free_least := 99.0
var _lain := 0.0                 # how long he had lain there before
var _look := 0.0
var _tip_t := 0.0
var _clip := {}
var _clip_f := 0.0               # frame it began on
var _clip_yaw := Quaternion.IDENTITY
var _clip_at := Vector3.ZERO     # where its hips began, on the floor
var _clip_rate := 1.0
var _rise_s := 0.0                # s of getting up, as they pass
var _rise_lies := false           # ... and he began lying
var _hurry := 0.0                # how much quicker he is once he sits
var _clip_end := 0               # the last frame there is room for
var _rise_in := RISE_IN          # seconds until the recording has all of him
var _ways: Array = []            # [cost, clip, frame, yaw, shift]: ways up still to be looked at
var _way_i := 0
var _ways_at := Vector3.INF      # where the hips were when that list was made
var _pick: Array = []            # [way, last frame]
var _part: Array = []
var _part_secs := 0.0
var _lenient := 1.0
var _room0 := PackedFloat32Array()    # how near each part lies to anything
var _room0_f := -1
var _put_at := Vector3.INF       # where he is going to be put back from, once that is so (soon_up), and the way he looks
var _put_f := Vector3.ZERO
var _up_t := 0.0
var _gather_more := 0.0
var _try := {}                   # the way that is being looked at, over several ticks
var _wb := {}                    # ... and the places at the board: {k: the next of them, first: what was wrong with the first, away}
var _room_p := PackedVector3Array()   # ... and where each is
var _arm_q0: Array[Quaternion] = []
var _arm_q1: Array[Quaternion] = []
var _arm_t: Array[float] = [0.0, 0.0]
var _arm_w: Array[Vector3] = []  # ... and how they turned into that
var _seen_w: Array[Vector3] = []
var _qa: Array[Quaternion] = []
var _qc: Array[Quaternion] = []
var _shown := Vector3.ZERO       # hips as last drawn
var _rel: Array[Quaternion] = []       # how every joint was last drawn
var _rel_t := 0.0
var _offs: Array[Vector3] = []   # how far each part as drawn is held off the chain of bones, in the frame of the bone before it
var _shift_fade := Vector3.ZERO  # the part of it that he is drawn on his way through
var _hits := false               # he ran into something
var _shift := Vector3.ZERO       # how far all of him was moved out of something to begin with; drawn on his way there
var _out_at := Vector3.INF       # where the hips were last drawn that is not in anything
var _head_at := Vector3.INF      # ... and the head
var _b_out := Vector3.INF        # the same for the board
var _b_fix := Vector3.ZERO       # how far it had to be moved to begin with
var _b_in := 0                   # for how many pictures it has been in something
var _b_rest := 0.0               # for how long it has lain there
var _b_look := 0.0
var _b_hangs := false            # ... across something, with nothing under its ends
var _b_way := Vector3.ZERO       # ... and which way it goes off it
var put_back := 0                # how often a part was about to go through something (for tests)
var _floor := 0.0
var _tilt := Quaternion.IDENTITY # how the ground leans that he gets up from: a recording is of level ground, and is laid on it
var _tilt_at := Vector3.INF      # where he lay when that was looked at
var _tilt_ok := false
var _foot := Vector3.ZERO        # a place on that ground
var _stand := Quaternion.IDENTITY     # how far he leans with it as he is drawn: standing, not much
var _uneven: Array[float] = [0.0, 0.0, 0.0, 0.0]      # how much higher the ground is under each foot and hand
var _hips_full := Vector3.ZERO   # where his hips would be if he leaned with it all the way
var _leg := 0.86
var _getups: Array = []
var _board_mat := PhysicsMaterial.new()


func setup(a: RiderAnimator) -> void:
	anim = a
	rig = a.rig
	sim = a.sim
	wq = WorldQuery.new(get_world_3d())
	_board_mat.friction = 0.10
	_board_mat.bounce = 0.18
	_measure()
	_build()
	_park()
	_load_getups()
	anim.over = go_over
	Afoot.clips()                    # (read now, not in the picture in which he steps off)
	for k: String in LAST:
		_made[k] = RiderAnimator.own(get(k))


# What begin() does not give a value itself: as it was when he was made. A fall has nothing in it of the one before (so it was another, up to a tenth of a
# metre, when another was before it: t102).
const LAST := ["_tp", "_seen_q", "_wind_v", "_mode_t", "_carried_out", "_throw_t", "_g_w", "_off_wall", "_off_wall_v", "_off_wall_t", "_dq0", "_dt0", "_dt1", "rise_t", "_rolls", "_rolled", "_roll_w", "_roll_t", "_roll_ax", "_roll_k", "_slack", "_in_at", "_roll_side", "_bold", "_tumbled", "_sits_up", "_neck_t", "_neck_go", "_drawn_up", "_over_t", "_lower", "_went", "_rise_s", "_rise_lies", "_act_q",
	"_cramped", "_hurt_at", "_breath", "scrapes_on", "_free_best", "_free_least", "_clip", "_clip_f", "_clip_yaw", "_clip_at", "_clip_rate", "_hurry", "_clip_end",
	"_rise_in", "_way_i", "_part", "_part_secs", "_lenient", "_room0", "_room0_f", "_put_f", "_room_p", "_arm_w", "_seen_w", "_qa", "_qc", "_shown", "_rel_t", "_b_look",
	"_b_way", "_floor", "_tilt_ok", "_foot", "_stand", "_uneven", "_hips_full", "_leg", "_palm", "_prone_s", "_prone_t", "_hand_n", "_give", "_taken", "_off_n", "_off_o", "_lag_q", "_walk_off", "_clip_lag", "_legs_t", "_leg_out", "_leg_out_t", "_pic_frac", "_pic_since", "_da0", "_da1"]
var _made := {}
var _joints: Array = []          # [the joint, what it hangs on, what hangs on it, where it is in the one and in the other]


# ---- geometry ----------------------------------------------------------------------------

func _measure() -> void:
	var tp := []
	tp.resize(RiderRig.CORE.size())
	for i in RiderRig.CORE.size():
		tp[i] = rig.rest_g[i].origin
		_rest_q.append((Basis(rig.corr[i]) * rig.rest_g[i].basis).get_rotation_quaternion())
	for s in 2:
		var sg := 1.0 if s == 0 else -1.0
		var ua := RiderRig.LUA if s == 0 else RiderRig.RUA
		var la := RiderRig.LLA if s == 0 else RiderRig.RLA
		var ha := RiderRig.LH if s == 0 else RiderRig.RH
		tp[la] = tp[ua] + Vector3(rig.len_ua[s] * sg, 0, 0)
		tp[ha] = tp[la] + Vector3(rig.len_la[s] * sg, 0, 0)
		var ul := RiderRig.LUL if s == 0 else RiderRig.RUL
		var ll := RiderRig.LLL if s == 0 else RiderRig.RLL
		var ft := RiderRig.LF if s == 0 else RiderRig.RF
		tp[ll] = tp[ul] + Vector3(0, -rig.len_ul[s], 0)
		tp[ft] = tp[ll] + Vector3(0, -rig.len_ll[s], 0)
	for i in N:
		_bone_tp.append(tp[_bone[i]])
	_joint_tp = [tp[RiderRig.HIPS], tp[RiderRig.CHEST], tp[RiderRig.NECK]]
	for i in range(3, N):
		_joint_tp.append(tp[_bone[i]])
	_centre_tp.resize(N)
	_centre_tp[PELVIS] = tp[RiderRig.HIPS] + Vector3(0, -0.01, 0)
	_centre_tp[CHEST] = ((tp[RiderRig.CHEST] as Vector3) + (tp[RiderRig.NECK] as Vector3)) * 0.5
	_centre_tp[HEAD] = tp[RiderRig.HEAD] + Vector3(0, 0.085, 0.02)
	for s in 2:
		var sg := 1.0 if s == 0 else -1.0
		var o := 0 if s == 0 else 2
		_centre_tp[LUA + o] = tp[_bone[LUA + o]] + Vector3(rig.len_ua[s] * 0.5 * sg, 0, 0)
		_centre_tp[LLA + o] = tp[_bone[LLA + o]] + Vector3((rig.len_la[s] + 0.10) * 0.5 * sg, 0, 0)
		var p := 0 if s == 0 else 3
		_centre_tp[LUL + p] = tp[_bone[LUL + p]] + Vector3(0, -rig.len_ul[s] * 0.5, 0)
		_centre_tp[LLL + p] = tp[_bone[LLL + p]] + Vector3(0, -rig.len_ll[s] * 0.5, 0)
		_centre_tp[LFT + p] = tp[_bone[LFT + p]] + Vector3(0, -rig.ankle_h * 0.55, 0.055)


## Global rotations for a pose given in plain terms (degrees), T-pose axes: x left, y up, z forward.
func _spec(d: Dictionary) -> Array[Quaternion]:
	var q: Array[Quaternion] = []
	q.resize(N)
	var rx := func(a: float) -> Quaternion: return Quaternion(Vector3.RIGHT, deg_to_rad(a))
	q[PELVIS] = Quaternion.IDENTITY
	q[CHEST] = rx.call(d.get("spine", 10.0))
	q[HEAD] = (q[CHEST] as Quaternion) * (rx.call(d.get("head", 0.0)) as Quaternion)
	for s in 2:
		var sg := 1.0 if s == 0 else -1.0
		var o := 0 if s == 0 else 2
		var dir: Vector3 = d.get("arm", Vector3(0.6, -0.6, 0.5))
		var du := Vector3(dir.x * sg, dir.y, dir.z).normalized()
		var tdir := Vector3(sg, 0, 0)
		var qa := Quaternion(tdir, du)
		q[LUA + o] = (q[CHEST] as Quaternion) * qa
		# forearm folds forward
		q[LLA + o] = (q[LUA + o] as Quaternion) * Quaternion(tdir.cross(Vector3.BACK), deg_to_rad(d.get("elbow", 60.0)))
		var p := 0 if s == 0 else 3
		q[LUL + p] = Quaternion(Vector3.BACK, deg_to_rad(d.get("apart", 10.0)) * sg) * (rx.call(-float(d.get("hip", 40.0))) as Quaternion)
		q[LLL + p] = (q[LUL + p] as Quaternion) * (rx.call(d.get("knee", 60.0)) as Quaternion)
		q[LFT + p] = (q[LLL + p] as Quaternion) * (rx.call(d.get("ankle", 0.0)) as Quaternion)
	return q


func _build() -> void:
	# built once in the middle of every joint's range, so that limits are the same both ways
	var ref := _spec({"spine": 12.0, "head": 0.0, "arm": Vector3(0.62, -0.50, 0.55), "elbow": 76.0, "hip": 46.0, "apart": 8.0, "knee": 68.0, "ankle": 15.0})
	for i in N:
		var b := RigidBody3D.new()
		b.name = "part%d" % i
		b.mass = MASS[i]
		var m := PhysicsMaterial.new()
		m.friction = RUB[i]
		m.bounce = 0.04
		_mats.append(m)
		b.physics_material_override = m
		b.max_contacts_reported = 12
		b.linear_damp = 0.03
		b.angular_damp = 0.12
		b.continuous_cd = true
		b.can_sleep = false
		b.gravity_scale = 1.0
		_shapes(b, i)
		add_child(b)
		bodies.append(b)
	var xf: Array[Transform3D] = []
	xf.resize(N)
	for i in N:
		if PARENT[i] < 0:
			xf[i] = Transform3D(Basis(ref[i]), Vector3(0, -400, 0))
		else:
			var p: int = PARENT[i]
			var j := xf[p].origin + ref[p] * (_joint_tp[i] - _centre_tp[p])
			xf[i] = Transform3D(Basis(ref[i]), j + ref[i] * (_centre_tp[i] - _joint_tp[i]))
		bodies[i].global_transform = xf[i]
	for i in range(1, N):
		var p: int = PARENT[i]
		var at := xf[p].origin + ref[p] * (_joint_tp[i] - _centre_tp[p])
		var j: Joint3D
		if i in [LLA, RLA, LLL, RLL]:
			var axis: Vector3 = Vector3.UP if i in [LLA, RLA] else Vector3.RIGHT
			var h := HingeJoint3D.new()
			add_child(h)
			var z := (ref[i] * axis).normalized()
			h.global_transform = Transform3D(_axis_basis(z, 2), at)
			h.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
			var lim := 76.0 if i in [LLA, RLA] else 68.0          # (an elbow folds until the forearm lies on the upper arm)
			h.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, -deg_to_rad(lim))
			h.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, deg_to_rad(lim))
			h.node_a = h.get_path_to(bodies[p])
			h.node_b = h.get_path_to(bodies[i])
			j = h
		else:
			var dir := Vector3.UP
			if i in [LUA, RUA]:
				dir = Vector3.RIGHT if i == LUA else Vector3.LEFT
			elif i in [LUL, RUL]:
				dir = Vector3.DOWN
			elif i in [LFT, RFT]:
				dir = Vector3.DOWN
			var c := ConeTwistJoint3D.new()
			add_child(c)
			c.global_transform = Transform3D(_axis_basis((ref[i] * dir).normalized(), 0), at)
			c.swing_span = deg_to_rad(SWING[i])
			c.twist_span = deg_to_rad(TWIST[i])
			c.node_a = c.get_path_to(bodies[p])
			c.node_b = c.get_path_to(bodies[i])
			j = c
		_joints.append([j, bodies[p], bodies[i], (bodies[p].global_transform.affine_inverse() * j.global_transform).orthonormalized(), (bodies[i].global_transform.affine_inverse() * j.global_transform).orthonormalized()])
	board_body = RigidBody3D.new()
	board_body.mass = 2.7
	board_body.physics_material_override = _board_mat
	board_body.max_contacts_reported = 20
	board_body.continuous_cd = true
	board_body.can_sleep = false
	board_body.angular_damp = 0.4
	_box(board_body, Vector3(0.205, 0.016, 0.50), Vector3(0, 0.092, 0))
	_box(board_body, Vector3(0.195, 0.016, 0.17), Vector3(0, 0.116, 0.325), -18.0)
	_box(board_body, Vector3(0.195, 0.016, 0.17), Vector3(0, 0.116, -0.325), 18.0)
	for z: float in [-0.19, 0.19]:
		for x: float in [-0.088, 0.088]:
			_ball(board_body, 0.027, Vector3(x, 0.027, z))
		_box(board_body, Vector3(0.15, 0.03, 0.04), Vector3(0, 0.05, z))
	add_child(board_body)


## The joints are made anew, all of them and always in the same order: one that has been there keeps what it held in the last tick it was in, and begins
## the next fall with that; and which is asked first is in what comes of it.
func _joint_up() -> void:
	for j: Array in _joints:
		PhysicsServer3D.joint_clear((j[0] as Joint3D).get_rid())
	for j: Array in _joints:
		var r: RID = (j[0] as Joint3D).get_rid()
		var a: RID = (j[1] as RigidBody3D).get_rid()
		var b: RID = (j[2] as RigidBody3D).get_rid()
		var h := j[0] as HingeJoint3D
		if h != null:
			PhysicsServer3D.joint_make_hinge(r, a, j[3], b, j[4])
			for k in [HingeJoint3D.PARAM_LIMIT_LOWER, HingeJoint3D.PARAM_LIMIT_UPPER]:
				PhysicsServer3D.hinge_joint_set_param(r, k, h.get_param(k))
			PhysicsServer3D.hinge_joint_set_flag(r, PhysicsServer3D.HINGE_JOINT_FLAG_USE_LIMIT, true)
		else:
			var c := j[0] as ConeTwistJoint3D
			PhysicsServer3D.joint_make_cone_twist(r, a, j[3], b, j[4])
			for k in [ConeTwistJoint3D.PARAM_SWING_SPAN, ConeTwistJoint3D.PARAM_TWIST_SPAN]:
				PhysicsServer3D.cone_twist_joint_set_param(r, k, c.get_param(k))
		PhysicsServer3D.joint_disable_collisions_between_bodies(r, (j[0] as Joint3D).exclude_nodes_from_collision)


static func _axis_basis(a: Vector3, which: int) -> Basis:
	var other := Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT
	var u := a.cross(other).normalized()
	var v := a.cross(u).normalized()
	if which == 0:
		return Basis(a, u, v)
	return Basis(u, v, a)


func _capsule(b: RigidBody3D, radius: float, length: float, dir: Vector3, at := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = radius
	c.height = maxf(length, radius * 2.0 + 0.01)
	cs.shape = c
	var bas := Basis.IDENTITY
	if absf(dir.y) < 0.99:
		bas = Basis(Quaternion(Vector3.UP, dir.normalized()))
	cs.transform = Transform3D(bas, at)
	b.add_child(cs)


func _ball(b: RigidBody3D, radius: float, at := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var c := SphereShape3D.new()
	c.radius = radius
	cs.shape = c
	cs.position = at
	b.add_child(cs)


func _box(b: RigidBody3D, size: Vector3, at := Vector3.ZERO, pitch := 0.0) -> void:
	var cs := CollisionShape3D.new()
	var c := BoxShape3D.new()
	c.size = size
	cs.shape = c
	cs.position = at
	cs.rotation_degrees.x = pitch
	b.add_child(cs)


func _shapes(b: RigidBody3D, i: int) -> void:
	match i:
		PELVIS:
			_capsule(b, 0.116, 0.345, Vector3.RIGHT)
		CHEST:
			var h := _joint_tp[HEAD].y - _joint_tp[CHEST].y
			_capsule(b, 0.122, h + 0.145, Vector3.UP, Vector3(0, -0.02, 0))
			_capsule(b, 0.085, 0.32, Vector3.RIGHT, Vector3(0, h * 0.5 - 0.10, 0))
		HEAD:
			_capsule(b, 0.100, 0.24, Vector3.UP)
		LUA, RUA:
			_capsule(b, 0.054, rig.len_ua[0] + 0.03, Vector3.RIGHT)
		LLA, RLA:
			_capsule(b, 0.045, rig.len_la[0] + 0.15, Vector3.RIGHT)
		LUL, RUL:
			_capsule(b, 0.083, rig.len_ul[0] + 0.03, Vector3.UP)
		LLL, RLL:
			_capsule(b, 0.060, rig.len_ll[0] + 0.03, Vector3.UP)
		LFT, RFT:
			# (round: how deep a box is in a face of a hundred metres the engine does not always know, and lets it out on the other side)
			for x: float in [-0.015, 0.015]:
				_capsule(b, 0.0375, 0.26, Vector3.BACK, Vector3(x, 0, 0))


func _park() -> void:
	active = false
	for b in bodies:
		b.collision_layer = 0
		b.collision_mask = 0
		b.freeze = true
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
	board_body.collision_layer = 0
	board_body.collision_mask = 0
	board_body.freeze = true
	set_physics_process(false)


# ---- the body as drawn, remembered frame by frame -------------------------------------------

func _drawn(i: int, root: Transform3D) -> Array:
	var gx := root * rig.g[_bone[i]]
	var q := (gx.basis.orthonormalized().get_rotation_quaternion() * _rest_q[_bone[i]].inverse()).normalized()
	return [q, gx.origin + q * (_centre_tp[i] - _bone_tp[i])]


## Call once per drawn frame while skating. What is drawn is some way between the last two ticks: that much behind the last.
func sample(dt: float) -> void:
	if active or dt <= 0.0:
		return
	_s_q0 = _s_q1.duplicate()
	_s_c0 = _s_c1.duplicate()
	_s_v0 = _s_v1
	_s_v1 = sim.vel
	_s_q1.clear()
	_s_c1.clear()
	var root := anim.global_transform
	for i in N:
		var d := _drawn(i, root)
		_s_q1.append(d[0])
		_s_c1.append(d[1])
	_s_bq0 = _s_bq1
	_s_bq1 = anim.board.global_transform.basis.orthonormalized().get_rotation_quaternion()
	_s_dt = dt
	_s_n += 1
	_age = (1.0 - snappedf(Engine.get_physics_interpolation_fraction(), 1.0 / 4096.0)) * TICK


func forget() -> void:
	_s_n = 0
	left_on = {}                     # (a new start within a third of a second of a hop: he was drawn on his way over from where he had been)


func tick_age(dt: float) -> void:
	_age += dt


# ---- the fall --------------------------------------------------------------------------------

func begin(e: Dictionary) -> void:
	if _s_n < 1:
		sample(1.0 / 60.0)
	for k: String in LAST:
		set(k, RiderAnimator.own(_made[k]))
	if in_place(sim.pos, 0.0):
		_in_at = sim.pos
	_joint_up()
	_board_mat.friction = 0.10
	active = true
	_begun = Engine.get_physics_frames()
	t = 0.0
	still = 0.0
	slow = 0.0
	_slides = 0.0
	_rest_1 = -1.0
	_dive = 0.0
	_to_goal = false
	hard = 0.0
	rising = false
	walk = null
	_dq1.clear()
	_mode = ""
	_hop = {}
	_hop_soon = {}
	_by_t = go_by
	_fetch_i = -1
	_fetch_f = []
	_fetch_n = 0
	_via_i = -1
	_fetch_why = [0, 0, 0, 0, 0]
	_got = {}
	_carry = 0
	_hop_t = -1.0
	_on = false
	_asked = false
	why_not = "never asked"
	_g_q.clear()
	_g_n = 0
	_arm_no = [0.0, 0.0]
	_stuck = 0.0
	_drawn_off = Vector3.ZERO
	_off_u = Vector3.ZERO
	_loose = false
	_plank = 0.0
	_prone = 0.0
	_turn_s = 0.0
	_turn_t = 0.0
	_over_w = 0.0
	_over_n = 0
	_gathered = 0.0
	_b_hang_t = 0.0
	_b_slips = 0.0
	_put_n = 0
	_put_by = Vector3.ZERO
	_put_k = 0
	_put_base = Vector3.INF
	_off_t = -9.0
	_off_seen = -9.0
	_sent = {}
	_send_k = 0
	left_on = {}
	_look = 0.0
	stays = ""
	acting = 0.0
	_act_t = 0.0
	_acted = 0.0
	_ache = 0.25
	_hurt = -1
	_hurt_v = 0.0
	_weary = 0.0
	_calm_t = 0.0
	_rest_at = -1.0
	_on_again = 0.0
	_sit_t = 0.0
	_loft = 0.0
	_bridged = 0.0
	_puff = 0.0
	_gather = 0.0
	_gather_t = 0.0
	_gathers = 0
	_away = Vector3.INF
	_free_k = 0
	_lain = 0.0
	_ways_at = Vector3.INF
	_tilt_at = Vector3.INF
	_tilt = Quaternion.IDENTITY
	_ways = []
	_try = {}
	_gather_more = 0.0
	_wb = {}
	_put_at = Vector3.INF
	_up_t = 0.0
	_pick = []
	_tip_t = 0.0
	_down = -1.0
	_handed = [-1.0, -1.0]
	_shock = 0.0
	_tc = 9.0
	_tn = Vector3.UP
	_gn = Vector3.UP
	_out_for = 0.0
	_lie = 0.0
	_tight = 0.0
	_gear = 0.0
	_tuck = 0.0
	_log = 0.0
	_high = [0.0, 0.0]
	_leg_high = [0.0, 0.0]
	_leg_up = [0.0, 0.0]
	_leg_fold = [0.0, 0.0]
	_limp = [0.0, 0.0]
	_aloft = false
	_aloft_t = 0.0
	_run = 0.0
	why = e.get("why", "")
	_under = sim.surf if sim.surf != "" else "concrete"
	_sloped = false
	_steep = false
	_rng.seed = hash(Vector3i((sim.pos * 100.0).round()))
	var v0: Vector3 = e.get("vel", Vector3.ZERO)
	var into: Vector3 = e.get("into", Vector3.ZERO)
	var board_xf := anim.board.global_transform.orthonormalized()
	# (his parts are where they are by now, and so is the board: what is drawn is one to three ticks behind. Left where it was drawn it went back by 14 cm
	# at 6 m/s and 25 at 10 in the first picture of every fall, and his legs came down on it)
	var on := anim._p1 - anim.frame_pos
	if on.length() > v0.length() * _age * 1.6 + 0.02:
		on = v0 * _age
	var spin := RiderAnimator._log((_s_bq1 * _s_bq0.inverse()).normalized()) / _s_dt if _s_n >= 2 and _s_dt > 0.0 and _s_bq1.angle_to(_s_bq0) < 0.6 else Vector3.ZERO
	board_xf = Transform3D(Basis(RiderAnimator._exp(spin * _age)) * board_xf.basis, board_xf.origin + on)
	# where every part is by now and how fast it is going
	var qs: Array[Quaternion] = []
	var cs: Array[Vector3] = []
	var vs: Array[Vector3] = []
	var ws: Array[Vector3] = []
	var base := v0
	for i in N:
		var v := v0
		var w := Vector3.ZERO
		if _s_n >= 2 and _s_dt > 0.0:
			v = (_s_c1[i] - _s_c0[i]) / _s_dt
			# (what he did with his arms and legs is in it, and a place he was put to from one picture to the next is not; a landing
			# stops the board and not yet him)
			if i == PELVIS:
				for u: Vector3 in [_s_v1, _s_v0]:
					if v.distance_squared_to(u) < v.distance_squared_to(base):
						base = u
			v = base + (v - base).limit_length(4.0 if i <= HEAD else 9.0)
			w = RiderAnimator._log((_s_q1[i] * _s_q0[i].inverse()).normalized()) / _s_dt
			# (a foot in the middle of a flick or a catch turns faster than anything else of him)
			w = w.limit_length(26.0 if i == LFT or i == RFT else 12.0)
		qs.append((RiderAnimator._exp(w * _age) * _s_q1[i]).normalized())
		cs.append(_s_c1[i] + v * _age)
		vs.append(v)
		ws.append(w)
	# a rigid chain from the pelvis out, so no joint starts apart
	for i in range(1, N):
		var p: int = PARENT[i]
		var j := cs[p] + qs[p] * (_joint_tp[i] - _centre_tp[p])
		cs[i] = j + qs[i] * (_centre_tp[i] - _joint_tp[i])
	if _s_n >= 2:
		_legs_stop(cs, qs)
	_shift = _start_out(cs, qs)
	for i in N:
		cs[i] += _shift
	# (as much of that as he has come since he was last drawn is no jump: he ran into it)
	_shift_fade = _shift
	_hits = into != Vector3.ZERO
	if _shift.length() > 0.001:
		_shift_fade = (_shift * (1.0 - clampf(-(vs[PELVIS] * _age).dot(_shift) / _shift.length_squared(), 0.0, 1.0))).limit_length(0.40)
		# (as long as that does not have his hips on the other side of it: chest and head are bent out of it as he is drawn)
		var free := _free_side()
		for k in 4:
			if not (wq.ray(free, cs[PELVIS] - _shift_fade) or wq.ray(cs[CHEST], cs[CHEST] - _shift_fade) or wq.ray(cs[HEAD], cs[HEAD] - _shift_fade)):
				break
			_shift_fade = _shift_fade * 0.5 if k < 2 else Vector3.ZERO
	var walled := false
	for i: int in [PELVIS, CHEST, HEAD]:
		walled = walled or cs[i].distance_squared_to(_s_c1[i]) > 1e-6 and wq.ray(cs[i], _s_c1[i])
	_plan(cs, qs, vs, v0, into)
	_p0.clear()
	_p1.clear()
	_cv.clear()
	_cw.clear()
	_cc.clear()
	_rel0.clear()
	_offs.resize(N)
	_offs.fill(Vector3.ZERO)
	_rel.clear()
	_wet.resize(N + 1)
	_wet.fill(0)
	_quiet.resize(N + 1)
	_quiet.fill(0.0)
	_touch.resize(N + 1)
	_touch.fill(9.0)
	_met.resize(N)
	_met.fill(0.0)
	_hold.resize(N)
	_hold.fill(1.0)
	_told.resize(N + 1)
	_told.fill(9.0)
	_told_v.resize(N + 1)
	_told_v.fill(0.0)
	scrapes = 0.0
	_slid = false
	_said.resize(N + 1)
	_said.fill(0.0)
	_out_at = Vector3.INF
	_head_at = Vector3.INF
	_b_in = 0
	_b_rest = 0.0
	_b_hangs = false
	_rest_t.resize(N)
	_rest_t.fill(0.0)
	var root := anim.global_transform
	for i in N:
		var b := bodies[i]
		var xf := Transform3D(Basis(qs[i]), cs[i])
		b.freeze = false
		b.angular_damp = DAMP_A
		b.linear_damp = 0.03
		b.gravity_scale = 1.0
		b.collision_layer = LAYER_BODY
		b.collision_mask = LAYER_WORLD | LAYER_BODY | LAYER_BOARD
		b.global_transform = xf
		PhysicsServer3D.body_set_state(b.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
		b.linear_velocity = vs[i]
		b.angular_velocity = ws[i]
		# a tick ago it was there
		_p0.append(Transform3D(Basis((RiderAnimator._exp(ws[i] * -TICK) * qs[i]).normalized()), cs[i] - vs[i] * TICK))
		_p1.append(xf)
		_cv.append(vs[i])
		_cw.append(ws[i])
		_cc.append(cs[i])
		_rel0.append(Quaternion.IDENTITY if PARENT[i] < 0 else (qs[PARENT[i]].inverse() * qs[i]).normalized())
	for s in 2:
		var u: Vector3 = (qs[CHEST].inverse() * qs[LUA + 2 * s]) * Vector3(1.0 - 2.0 * s, 0, 0)
		_wind[s] = atan2(u.z, u.y)
	_ground()
	_board_off(v0, into, board_xf, cs[PELVIS], spin)
	# what the drawn pose has that the rigid one has not, joint by joint: fades out in no time
	_fix_q.clear()
	var then: Array[Transform3D] = []
	for i in N:
		then.append(Transform3D(Basis(_s_q1[i]), _s_c1[i]))
	var want := _core_q(then)
	for i in RiderRig.CORE.size():
		var p := rig.parent[i]
		var shown := ((root * rig.g[i]).basis.orthonormalized().get_rotation_quaternion() * _rest_q[i].inverse()).normalized()
		if p < 0:
			_fix_q.append((want[i].inverse() * shown).normalized())
		else:
			var ps := ((root * rig.g[p]).basis.orthonormalized().get_rotation_quaternion() * _rest_q[p].inverse()).normalized()
			_fix_q.append(((want[p].inverse() * want[i]).inverse() * (ps.inverse() * shown)).normalized())
	set_physics_process(true)
	if _can_step_off(cs, vs[PELVIS], v0, into):
		_step_off(vs, v0, ws)
	else:
		_muscles(TICK)
	# (who was drawn in a wall, or a part of his trunk beyond it, is drawn out of it from now on)
	if walled:
		show_body(1.0)


## What his legs have run into since he was last drawn (a bar, a kerb) has stopped them there, and not yet the rest of him.
func _legs_stop(cs: Array[Vector3], qs: Array[Quaternion]) -> void:
	for s in 2:
		var ul := LUL + 3 * s
		var ll := LLL + 3 * s
		var ft := LFT + 3 * s
		var knee0 := _s_c1[ll] + _s_q1[ll] * (_joint_tp[ll] - _centre_tp[ll])
		var ankle0 := _s_c1[ft] + _s_q1[ft] * (_joint_tp[ft] - _centre_tp[ft])
		var tip := Vector3(0, -0.02, 0.11)
		var go := cs[ft] + qs[ft] * (_joint_tp[ft] - _centre_tp[ft]) - ankle0
		if go.length() < 0.01:
			continue
		go = go.normalized()
		var was_q := [qs[ul], qs[ll]]
		var was_c := [cs[ul], cs[ll], cs[ft]]
		var moved := 0.0
		for k in 6:
			var hip := cs[ul] + qs[ul] * (_joint_tp[ul] - _centre_tp[ul])
			var knee := cs[ll] + qs[ll] * (_joint_tp[ll] - _centre_tp[ll])
			var ankle := cs[ft] + qs[ft] * (_joint_tp[ft] - _centre_tp[ft])
			var back := 0.0
			for j in 12:
				# (eleven places down the shin, close enough together for a thin bar to be met, and the toes; he may have been drawn in it
				# already, by as much as a shin is thick)
				var u := minf(1.0, j * 0.1)
				var first := (knee0.lerp(ankle0, u) if j < 11 else _s_c1[ft] + _s_q1[ft] * tip) - go * 0.09
				var d := (knee.lerp(ankle, u) if j < 11 else cs[ft] + qs[ft] * tip) - first
				var r := 0.050 if j < 11 else 0.030
				var L := d.length()
				if d.dot(go) < 0.01 or not wq.ray(first, first + d * (1.0 + r / L)) or wq.hit_n.y > 0.95:
					continue
				back = maxf(back, (L - first.distance_to(wq.hit_pos) + r / maxf(0.3, -d.dot(wq.hit_n) / L)) / maxf(u, 0.8))
			if back < 0.003 or moved > 0.29:
				break
			back = minf(back, 0.30 - moved)
			moved += back
			var to := ankle - go * back
			var l1 := hip.distance_to(knee)
			var l2 := knee.distance_to(ankle)
			var v := to - hip
			var D := clampf(v.length(), absf(l1 - l2) + 0.10, (l1 + l2) * 0.999)
			var n := v.normalized()
			var pole := (knee - hip) - n * (knee - hip).dot(n)
			if pole.length() < 0.004:
				break
			var ca := clampf((l1 * l1 + D * D - l2 * l2) / (2.0 * l1 * D), -1.0, 1.0)
			var knee2 := hip + n * (l1 * ca) + pole.normalized() * (l1 * sqrt(1.0 - ca * ca))
			var ankle2 := hip + n * D
			qs[ul] = (Quaternion(RiderRig._arc((knee - hip).normalized(), (knee2 - hip).normalized())) * qs[ul]).normalized()
			qs[ll] = (Quaternion(RiderRig._arc((ankle - knee).normalized(), (ankle2 - knee2).normalized())) * qs[ll]).normalized()
			cs[ul] = hip + qs[ul] * (_centre_tp[ul] - _joint_tp[ul])
			cs[ll] = knee2 + qs[ll] * (_centre_tp[ll] - _joint_tp[ll])
			cs[ft] += ankle2 - ankle
		# (set back to the other side of something it was not behind: then it is left as it was)
		if moved > 0.0 and wq.ray(ankle0, cs[ft] + qs[ft] * (_joint_tp[ft] - _centre_tp[ft])) and wq.hit_n.y < 0.7:
			qs[ul] = was_q[0]
			qs[ll] = was_q[1]
			cs[ul] = was_c[0]
			cs[ll] = was_c[1]
			cs[ft] = was_c[2]


## A foot or a hand that is in something as he falls (what he rode up to is there) does not come out by itself: which way all of him has
## to go.
func _start_out(cs: Array[Vector3], qs: Array[Quaternion]) -> Vector3:
	var sh := Vector3.ZERO
	var trunk := Vector3.ZERO
	for k in 3:
		var was := sh
		# (hips, chest and head first, seen from where his hips were when he was last drawn)
		var o := _free_side()
		for c: Array in [[PELVIS, 0.105], [CHEST, 0.110], [HEAD, 0.092]]:
			var i: int = c[0]
			# (a head that was drawn in the wall before the wheels met it is brought out all the way, and he with it)
			var d := _out(o, cs[i] + sh, c[1]).limit_length(0.80)
			sh += d
			if k == 0:
				trunk += d
			o = cs[i] + sh
		for s in 2:
			for limb: Array in [[PELVIS, LLL + 3 * s, LFT + 3 * s, Vector3(0, -0.02, 0.11)], [CHEST, LLA + 2 * s, -1, Vector3.ZERO]]:
				var lo: int = limb[1]
				var from := cs[limb[0]] + sh
				var joint := cs[lo] + qs[lo] * (_joint_tp[lo] - _centre_tp[lo]) + sh
				var d := _out(from, joint, 0.035).limit_length(0.35)
				sh += d
				joint += d
				var end: Vector3
				if limb[2] >= 0:
					var ft: int = limb[2]
					var ankle := cs[ft] + qs[ft] * (_joint_tp[ft] - _centre_tp[ft]) + sh
					d = _out(joint, ankle, 0.035).limit_length(0.35)
					sh += d
					joint = ankle + d
					end = cs[ft] + qs[ft] * (limb[3] as Vector3) + sh
				else:
					end = cs[lo] * 2.0 - joint + sh * 2.0
				sh += _out(joint, end, 0.02).limit_length(0.35)
		if sh == was:
			break
	return sh.limit_length(maxf(0.40, trunk.length() + 0.05))


## Where his hips were when he was last drawn, or, if they were drawn in a wall or beyond it, before that wall: on the side of it where his board is. (Seen
## from in it or from behind he was put out of it on the far side.)
func _free_side() -> Vector3:
	var o := _s_c1[PELVIS]
	var q := sim.pos + sim.up * 0.32
	if wq.touch(q, 0.06):
		var away := q - wq.hit_pos
		q += (away.normalized() if away.length() > 0.001 else wq.hit_n) * 0.08
	if not wq.ray(q, o):
		return o
	var n := wq.hit_n if wq.hit_n.dot(q - wq.hit_pos) >= 0.0 else -wq.hit_n
	# (what he stands on is no wall)
	return wq.hit_pos + n * 0.12 if n.y < 0.7 else o


const DAMP_A := 0.12             # what air and cloth take of a limb's turning


## What stopped his feet, or took them from under him, and what that does to the whole of him: an impulse at the soles is so much
## speed for all of him and so much turning about his middle, and a body that is tense takes both as one piece.
func _plan(cs: Array[Vector3], qs: Array[Quaternion], vs: Array[Vector3], v0: Vector3, into: Vector3) -> void:
	_imp_v = Vector3.ZERO
	_imp_w = Vector3.ZERO
	_imp_s = 0.06
	_imp_t = 0.0
	_back = 0.0
	var dice := -1.0
	if why in ["Board still turning", "Landed before the catch"]:
		dice = sim.rng.randf()           # (the simulation's own dice: old tapes have this throw in them)
	var flat := Vector3(v0.x, 0, v0.z)
	var sp := flat.length()
	var d := flat / sp if sp > 0.3 else Vector3(sim.fwd.x, 0, sim.fwd.z).normalized()
	var rgt := sim.fwd.cross(sim.up)
	var mass := 0.0
	var com := Vector3.ZERO
	var vf := Vector3.ZERO
	for i in N:
		mass += MASS[i]
		com += cs[i] * MASS[i]
	com /= mass
	var feet := (cs[LFT] + cs[RFT]) * 0.5
	vf = (vs[LFT] + vs[RFT]) * 0.5
	var ix := Vector3.ZERO
	var iy := Vector3.ZERO
	var iz := Vector3.ZERO
	for i in N:
		var r := cs[i] - com
		var rr := r.length_squared() + 0.012
		ix += Vector3(rr - r.x * r.x, -r.x * r.y, -r.x * r.z) * MASS[i]
		iy += Vector3(-r.x * r.y, rr - r.y * r.y, -r.y * r.z) * MASS[i]
		iz += Vector3(-r.x * r.z, -r.y * r.z, rr - r.z * r.z) * MASS[i]
	var inv := Basis(ix, iy, iz).inverse()
	# is there anything under the feet to stop them?
	var near := wq.ray(feet + Vector3.UP * 0.2, feet - Vector3.UP * 0.35)
	# (in a transition he falls as he did: the ground that comes is another than the one under him)
	var gn_ := wq.hit_n if near else Vector3.UP
	var curved := false             # (not who is at the foot of one, on the flat)
	for k: float in [-0.7, 0.5, 1.1]:
		if near and gn_.y < 0.96 and wq.ray(feet + d * k + Vector3.UP * 1.0, feet + d * k - Vector3.UP * 1.0) and wq.hit_n.y > 0.2:
			curved = curved or wq.hit_n.angle_to(gn_) > 0.10
	var stop := 0.0                   # how much of the feet's speed is taken
	var lift := 0.0                   # how much of it goes up
	var side := 0.0                   # m/s to his right
	var tip := 0.0                    # rad/s over to his right
	var back := 0.0                   # rad/s the other way: the feet go on and he does not
	var turn := 2.8                   # how fast he can turn to face what comes (rad/s)
	# What is new (thrown over, over his shoulder and on, bent as he lies) is for who is tripped where he rides, at six metres a second and more (five, if it is a landing that he
	# does not stand). Slower he falls as he did, and in a transition (a panel of judges: better as it was), and off an edge (he is in the air before he is over: there is ground under
	# his feet yet and none before them), and who loops out of a manual sits down, and who catches a rail with his trucks is left as he was (a hand of his went through a handrail:
	# place 72).
	var lands := why in ["Landed sideways", "Came down crooked", "Landed off the board", "Still holding the board", "Board still turning", "Landed before the catch"]
	var from_ := 5.0 if lands else 5.95
	var as_before := sp <= from_ or curved or why in ["Looped out of the manual", "Caught the rail"]
	if lands:
		as_before = as_before or not wq.ray(feet + d * 0.8 + Vector3.UP * 0.9, feet + d * 0.8 - Vector3.UP * 0.5)
	# (from a height he is brought to his knees, whatever his speed)
	var vy := 0.0
	for i in N:
		vy += vs[i].y * MASS[i] / mass
	# (what throws a man over is his own speed: the faster, the more of a throw is the trip)
	var fast_ := smoothstep(3.5, 7.0, sp) * (1.0 - smoothstep(2.0, 3.2, -vy)) * float(not as_before)
	var tall := into != Vector3.ZERO and wq.ray(cs[CHEST] + Vector3.UP * 0.05, cs[CHEST] + Vector3.UP * 0.05 + into.normalized() * 1.1)
	match why:
		"Looped out of the manual":
			back = 2.0 + 0.36 * sp
		"Went over the nose":
			stop = 0.92
			lift = 0.07
			_imp_s = 0.07
		"Landed sideways":
			stop = lerpf(0.20, 0.50, fast_)
			_imp_s = 0.10
		"Came down crooked", "Landed off the board", "Still holding the board":
			stop = lerpf(0.09, 0.40, fast_)
			side = _rng.randf_range(0.2, 0.7) * (1.0 if _rng.randf() < 0.5 else -1.0)
			_imp_s = 0.10
		"Board still turning", "Landed before the catch":
			# it stops under him or shoots away
			if dice < 0.5:
				stop = lerpf(0.11, 0.38, fast_)
				side = _rng.randf_range(-0.6, 0.6)
			else:
				back = 1.6 + 0.33 * sp
				side = _rng.randf_range(-0.4, 0.4)
			_imp_s = 0.08
		"Too far to flat", "Came down on the stairs":
			stop = 0.45
			_imp_s = 0.10
		"Fell down the stairs":
			stop = 0.55
		"Hung up", "Wedged in", "Caught in the tree":
			stop = 0.70
			lift = 0.10
			_imp_s = 0.05
		"Test":
			stop = 0.50
		_:
			if into != Vector3.ZERO:
				stop = 0.0 if tall else 0.78
				lift = 0.0 if tall else 0.16
				_imp_s = 0.04
			elif why.begins_with("Hung up"):
				stop = 0.70
				lift = 0.10
				_imp_s = 0.05
			elif why.begins_with("Fell off"):
				# (the feet go out from under him with the board to one side, and all of him over to the other)
				stop = lerpf(0.32, 0.48, fast_)
				side = signf(sim.bal) * 1.3
				tip = signf(sim.bal) * lerpf(2.4, 3.4, fast_)
				_imp_s = 0.10
			elif why.begins_with("In the"):
				turn = 0.0
	if not near and not (why.begins_with("Fell off") or into != Vector3.ZERO):
		# in the air: nothing has him by the feet
		stop *= 0.12
		back *= 0.35
	if why == "Went over the nose" and near:
		_imp_w += Vector3.UP.cross(d).normalized() * 0.9
	_walled = tall
	_bounced = false
	if tall and sp > 5.5:
		# (he sees it coming: shoulders and head back from it)
		_imp_w += d.cross(Vector3.UP).normalized() * 0.30 * (sp - 3.0)
	var P := feet + Vector3(0, -0.07, 0)
	var r := P - com
	if stop > 0.0 and sp > 0.3:
		var u := (-d + Vector3.UP * lift).normalized()
		var K := 1.0 / mass + u.dot((inv * r.cross(u)).cross(r))
		var J := stop * maxf(0.0, vf.dot(d)) / K
		_imp_v += u * (J / mass)
		_imp_w += inv * (r.cross(u) * J)
	elif back > 0.0:
		_back = 1.0
		_imp_w += d.cross(Vector3.UP).normalized() * back
		# the feet go on and he sits back: no more than that
		_imp_v += d * 0.25
	_imp_w = _imp_w.limit_length(8.5)
	_imp_v += rgt * side
	_imp_w = (_imp_w + sim.fwd * tip).limit_length(8.5)
	# he turns to face where he is going, or his back to it if that is nearer
	if sp > 1.0 and turn > 0.0:
		var f := qs[CHEST] * Vector3.BACK
		var a := atan2(f.cross(d).y, f.dot(d)) if Vector2(f.x, f.z).length() > 0.2 else 0.0
		if absf(a) > 2.0:
			a -= PI * signf(a)
		_imp_w += Vector3.UP * clampf(a / 0.36, -turn, turn)
	_sit = 0.0
	_heap = 0.0
	_end_q.clear()
	_end_r.clear()
	_calm_w = 0.0
	_arm_q0.clear()
	_arm_q1.clear()
	_arm_t.fill(0.0)
	_kick = _back * clampf((sp - 3.0) / 3.5, 0.0, 1.0)
	_lean_to = _rng.randf_range(0.18, 0.50) if _back == 0.0 else _rng.randf_range(0.45, 0.80)
	# the shoulder on the side he leans to goes first
	var l := qs[CHEST] * Vector3.RIGHT
	var across := d.dot(l)
	_lead = signf(across) if absf(across) > 0.2 else (1.0 if _rng.randf() < 0.5 else -1.0)
	_cat = 0.25 if tip != 0.0 else _rng.randf_range(0.6, 1.0)
	_cover = 1.0 if _rng.randf() < 0.65 else 0.35
	_bold = smoothstep(from_, from_ + 0.7, sp) if not as_before and not tall and near and vy > -3.2 else 0.0
	if _bold > 0.0 and _back == 0.0:
		# (who comes down forwards with speed goes over his shoulder, once, or once and a half; some only slide)
		_rolls = lerpf(5.2, 10.2, clampf((sp - 3.6) / 4.6, 0.0, 1.0)) * _rng.randf_range(0.85, 1.15) if _rng.randf() < 0.85 else 0.0
		if _rolls > 0.0 and stop > 0.0 and tip == 0.0 and _rng.randf() < 0.72:
			# (thrown right over: head down before he is down, so that he goes over the shoulder and not on to his belly)
			var over_ := Vector3.UP.cross(d)
			_imp_w += over_ * clampf(lerpf(4.0, 6.1, fast_) * _rng.randf_range(0.92, 1.08) - _imp_w.dot(over_), 0.0, 4.0)
			_imp_w = _imp_w.limit_length(9.0)
			_imp_v += Vector3.UP * 0.5 * fast_
	elif _bold > 0.0 and _rng.randf() < 0.75:
		# (and who sits down fast comes down on one hip, and is thrown over it on to his side and on round)
		_rolls = lerpf(3.4, 7.0, clampf((sp - 5.4) / 3.0, 0.0, 1.0)) * _rng.randf_range(0.85, 1.15)
		_imp_w = (_imp_w + sim.fwd * (_lead * 1.6 * signf(sim.fwd.dot(d)))).limit_length(8.5)


## The board goes its own way: not with him, and not under him.
func _board_off(v0: Vector3, into: Vector3, xf: Transform3D, part_at: Vector3, spin: Vector3) -> void:
	var rgt := sim.fwd.cross(sim.up)
	var sp := v0.length()
	var d := v0 / sp if sp > 0.3 else sim.fwd
	var bv := sim.vel
	var bw := Vector3.ZERO
	var odd := _rng.randf_range(-1.0, 1.0)
	match why:
		"Looped out of the manual":
			bv = v0 + d * 2.2
		"Went over the nose":
			bv = v0 * 0.42 + Vector3.UP * 1.1
			bw = rgt * -6.5 + sim.up * odd * 2.0
		"Landed sideways", "Came down crooked", "Landed off the board":
			bv = v0 * 0.42 + Vector3.UP * 0.9 + rgt * odd * 0.8
			bw = sim.fwd * 6.5 * (1.0 if odd > 0.0 else -1.0) + sim.up * odd * 3.0
		"Board still turning", "Landed before the catch":
			bv = v0 * 0.55 + Vector3.UP * 1.3 + rgt * (1.0 if odd > 0.0 else -1.0) * 0.9
			bw = sim.fwd * 8.5 * (1.0 if odd > 0.0 else -1.0) + sim.up * odd * 2.5
		"Too far to flat":
			bv = Vector3(v0.x, 1.4, v0.z) * 0.6
			bw = sim.fwd * 5.0 + rgt * odd * 3.0
		_:
			if into != Vector3.ZERO:
				bv += Vector3.UP * 1.2 + rgt * odd * 0.7 - into.normalized() * 0.24 * maxf(0.0, v0.dot(into.normalized()))
				bw = rgt * -5.5 + sim.up * odd * 2.5
			elif why.begins_with("Fell off"):
				bv = v0 * 0.75 - rgt * signf(sim.bal) * 1.1 + Vector3.UP * 0.5
				bw = sim.fwd * -6.0 * signf(sim.bal) + sim.up * odd * 2.0
			elif why.begins_with("Hung up") or why == "Wedged in" or why == "Caught in the tree":
				bv = v0 * 0.15 + Vector3.UP * 0.8
				bw = rgt * -3.0
			elif why.begins_with("Fell down") or why.begins_with("Came down"):
				bv = v0 * 0.7 + Vector3.UP * 0.8
				bw = rgt * -3.0 + sim.fwd * odd * 5.0
	board_body.freeze = false
	board_body.collision_layer = LAYER_BOARD
	board_body.collision_mask = LAYER_WORLD | LAYER_BODY
	board_body.gravity_scale = 1.0
	xf.origin += sim.up * 0.012
	# (out of whatever it was held against: one that begins inside something stays there)
	_b_out = part_at
	_b_fix = _board_out(xf)
	xf.origin += _b_fix
	board_body.global_transform = xf.orthonormalized()
	PhysicsServer3D.body_set_state(board_body.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, board_body.global_transform)
	board_body.linear_velocity = bv
	board_body.angular_velocity = bw
	_b0 = Transform3D(Basis(RiderAnimator._exp(-spin * TICK)) * board_body.global_transform.basis, board_body.global_transform.origin - v0 * TICK)
	_b1 = board_body.global_transform
	_cv.append(bv)
	_cw.append(bw)
	_cc.append(_b1.origin)
	anim.board.top_level = true


func end() -> void:
	_park()
	rising = false
	walk = null
	anim.board.top_level = false
	_s_n = 0
	for i in RiderRig.CORE.size():
		rig.skel.set_bone_pose_position(rig.idx[i], rig.skel.get_bone_rest(rig.idx[i]).origin)


func _physics_process(dt: float) -> void:
	if not active or Engine.get_physics_frames() == _begun:
		return
	t += dt
	_pic_since += dt
	if walk != null:
		_walk(dt)
		return
	if rising:
		_rise_s += dt
		rise_t += dt * _trunk_gov(dt)
		if rise_t < _rise_in:
			# still the falling body underneath, until the recording has all of it
			var w := _rise_w(rise_t)
			var v := _tilt.inverse() * bodies[PELVIS].linear_velocity
			# (who gets up out of the slide does so where he will have stopped: there it was looked at)
			if not _to_goal:
				_clip_at += Vector3(v.x, 0, v.z) * (1.0 - w) * dt
		elif not bodies[0].freeze:
			for b in bodies:
				b.freeze = true
				b.collision_layer = 0
				b.collision_mask = 0
				b.linear_velocity = Vector3.ZERO
				b.angular_velocity = Vector3.ZERO
		if bodies[0].freeze:
			_b0 = _b1
			_b1 = board_body.global_transform
			if _sent.is_empty():
				_nudge(dt)
				_board_rolls(dt)
				_board_apart()
			_send_board(dt)
			_then_go()
			return
	for i in N:
		_p0[i] = _p1[i]
		_p1[i] = bodies[i].global_transform
	_b0 = _b1
	_b1 = board_body.global_transform
	_kept_out()
	_feel(dt)
	_carry_on(dt)
	var trunk := maxf(bodies[PELVIS].linear_velocity.length(), bodies[CHEST].linear_velocity.length())
	var turns := maxf(bodies[PELVIS].angular_velocity.length(), bodies[CHEST].angular_velocity.length())
	_gather_t = maxf(0.0, _gather_t - dt)
	# (as long as a foot of his is still up on what he lies against: kneeling in a ball with his feet on a ledge he got up with them there)
	if _gather_t <= 0.0 and _gather > 0.5 and _gather_more < 0.9 and _away.is_finite() and _propped(true) > 0.22:
		_gather_t = 0.08
		_gather_more += 0.08
		var d_ := _p1[PELVIS].origin - (_p1[LFT].origin + _p1[RFT].origin) * 0.5
		d_.y = 0.0
		if Vector2(_away.x - _p1[PELVIS].origin.x, _away.z - _p1[PELVIS].origin.z).length() < 0.2 and d_.length() > 0.1 and not wq.ray(_p1[PELVIS].origin, _p1[PELVIS].origin + d_.normalized() * 0.6):
			_away += d_.normalized() * 0.25
	# (what he has pulled in and turned as far as it goes is done: he does not stay so, held up by arms and knees)
	_gathered = _gathered + dt if _gather > 0.95 and trunk < 0.30 and turns < 1.2 else 0.0
	if _gathered > 0.10:
		_gather_t = 0.0
	_gather = move_toward(_gather, 1.0 if _gather_t > 0.0 else 0.0, dt / (0.16 if _gather_t > 0.0 else 0.30))
	still = still + dt if trunk < lerpf(0.50, 1.2, maxf(acting, _sits_up)) and (_bold == 0.0 or (_p1[CHEST].origin - _p1[PELVIS].origin).normalized().dot(_gn) > -0.40) and _lie > 0.5 and (turns < lerpf(2.5, 3.8, _sits_up) or still > 0.25) and _gather_t <= 0.0 else 0.0
	slow = slow + dt if trunk < lerpf(0.9, 1.4, _sits_up) else 0.0
	# (who is not hurt gets up out of the slide: a skater who has slipped sits before he has stopped, 0.14 to 0.26 s after his hip is down, and has both feet
	# under him 0.74 s later: research/track/measures_real.md, hip_down to sit, sitting to both feet down)
	var out_of := _out_of_slide()
	_slides = _slides + dt if out_of > 0.9 and trunk < out_of and turns < lerpf(2.6, 1.1, smoothstep(0.1, 0.4, (_p1[CHEST].origin - _p1[PELVIS].origin).normalized().y)) and _limbs_low() and _lie > 0.8 and _down > 0.15 and not _sloped and _tuck < 0.15 and _log < 0.15 and _over_w == 0.0 else 0.0
	# (since when he has been at rest, trunk under 0.4 m/s for a seventh of a second)
	# (late in it one who rolls on slowly counts as lying: one who slid down from a ledge by and by was on his feet after 6.2 s)
	_calm_t = _calm_t + dt if trunk < lerpf(0.40, 0.70, clampf((t - 3.2) / 0.5, 0.0, 1.0)) else 0.0
	if _rest_at < 0.0 and _calm_t >= 0.15 and t > 0.3:
		_rest_at = t - _calm_t
		if _rest_1 < 0.0:
			_rest_1 = _rest_at
	# (who then slides or falls on has not come to lie yet)
	_on_again = _on_again + dt if trunk > 1.0 else 0.0
	if _on_again > 0.04:
		_rest_at = -1.0
	# (who rocks or slides on slowly for ever gets up too)
	_weary = _weary + dt if trunk < 1.8 and _lie > 0.5 and t > 1.0 else maxf(0.0, _weary - dt * 2.0)
	if not _slid and _down > 0.06 and _lie > 0.8 and trunk > 2.2:
		_slid = true
		thud.emit(trunk, _p1[CHEST].origin, -1)
	_hurting(dt)
	_settle(dt)
	_bridge(dt)
	_water()
	_ahead()
	_steer(dt)
	_muscles(dt)
	_over_there()
	_board_rolls(dt)
	for i in N + 1:
		var b: RigidBody3D = bodies[i] if i < N else board_body
		_cv[i] = b.linear_velocity
		_cw[i] = b.angular_velocity
		_cc[i] = b.global_position
	_nudge(dt)
	if t > 0.05:
		_board_apart()
	_look -= dt
	if not rising and not hold and t > 0.60 and (slow > 0.06 or _slides > 0.03) and _gather_t <= 0.0 and not sim.stay_down and _left() > (0.75 if _pick.is_empty() else 0.4) and _look <= 0.0:
		_look = 0.035
		_rise()
	if not rising:
		_tip_over(dt)


## No leg of his is up in the air, nor an arm.
func _limbs_low() -> bool:
	var low := minf(_p1[PELVIS].origin.y, _p1[CHEST].origin.y)
	for s in 2:
		var hand := _p1[LLA + 2 * s] * Vector3((1.0 - 2.0 * s) * rig.len_la[s] * 0.5, 0, 0)
		if _p1[LFT + 3 * s].origin.y > low + 0.28 or hand.y > low + 0.21:
			return false
	return true


## So fast (m/s) may he go yet who begins to get up: more after a light fall, and for who is asked to make haste.
func _out_of_slide() -> float:
	if not _waits():
		return 0.9
	return lerpf(0.9, SLIDES_UP, 1.0 if sim.hurried >= 0.0 else 1.0 - smoothstep(3.4, 4.8, hard))


## ... and where he will have stopped by then, from where he is.
func _slides_to() -> Vector3:
	var v := bodies[PELVIS].linear_velocity
	v.y = 0.0
	return v * clampf(v.length() / (2.0 * 5.2 * _ground_k), 0.0, 0.3) if _slides > 0.0 else Vector3.ZERO


## How long until he is back on the board, as far as the simulation says.
func _left() -> float:
	return 9.0 if _waits() else SkaterSim.DOWN_T - sim.bail_t


## No part of him gets to the other side of a face. The engine's faces have two sides and are infinitely thin: what is pressed into one far
## enough is let out on the wrong side of it and held there, and the joint it hangs on is drawn out. One whose middle has gone through in
## this tick is put back where it was, and goes no further that way.
func _kept_out() -> void:
	for i in N:
		var a := _p0[i].origin
		var d := _p1[i].origin - a
		var L := d.length()
		if L < 0.0004 or not wq.ray(a, _p1[i].origin + d * (0.012 / L)):
			continue
		var n := wq.hit_n
		var p: int = PARENT[i]
		if p >= 0 and wq.ray(_p0[p] * (_joint_tp[i] - _centre_tp[p]), a):
			continue           # (it was on the wrong side already: let it come out)
		var b := bodies[i]
		_p1[i] = _p0[i]
		b.global_transform = _p1[i]
		PhysicsServer3D.body_set_state(b.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, _p1[i])
		var v := b.linear_velocity
		b.linear_velocity = v - n * minf(0.0, v.dot(n))
		b.angular_velocity *= 0.5
		put_back += 1
	# (nor do the hands that are thrown out before him go through a thin rail between one tick and the next: the forearm stays on this side of it)
	if _bold > 0.0 and _lie < 0.5:
		for o in 2:
			var i := LLA + 2 * o
			var h := Vector3((1.0 - 2.0 * o) * (rig.len_la[o] + 0.06) * 0.5, 0, 0)
			var a := _p0[i] * h
			var c := _p1[i] * h
			var D := c - a
			var L := D.length()
			if L < 0.01 or not wq.ray(a, c + D * (0.02 / L)) or wq.ray(_p0[i].origin, a):
				continue
			var n := wq.hit_n
			var b := bodies[i]
			_p1[i] = _p0[i]
			b.global_transform = _p1[i]
			PhysicsServer3D.body_set_state(b.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, _p1[i])
			b.linear_velocity -= n * minf(0.0, b.linear_velocity.dot(n))
			b.angular_velocity *= 0.3
			put_back += 1


## What every part of him has met in this tick, and how fast it came at it.
func _feel(dt: float) -> void:
	_shock = maxf(0.0, _shock - dt)
	_went = maxf(_went - 6.0 * dt, maxf(_cv[PELVIS].length(), _cv[CHEST].length()) if _cv.size() > CHEST else 0.0)
	var rubs_ := 0.0
	if _down >= 0.0:
		_down += dt
	for s in 2:
		if _handed[s] >= 0.0:
			_handed[s] += dt
	for i in N + 1:
		var b: RigidBody3D = bodies[i] if i < N else board_body
		_touch[i] += dt
		_quiet[i] = maxf(0.0, _quiet[i] - dt)
		# (a body that is put where he goes meets nothing: what the engine remembers of it is the last tick it fell in)
		if i < N and walk != null or b.freeze:
			continue
		var st := PhysicsServer3D.body_get_direct_state(b.get_rid())
		if st == null:
			continue
		_told[i] += dt
		var came := 0.0
		var imp := 0.0
		var nn := Vector3.ZERO
		var at := b.global_position
		var on_ := ""
		for c in st.get_contact_count():
			var col := st.get_contact_collider_object(c)
			if not col is StaticBody3D:
				continue
			var n := st.get_contact_local_normal(c)
			var p := st.get_contact_local_position(c)
			var k := st.get_contact_impulse(c).length()
			var v: float = -(_cv[i] + _cw[i].cross(p - _cc[i])).dot(n)
			imp += k
			nn += n * (k + 1e-4)
			if v > came:
				came = v
				at = p
			if on_ == "":
				on_ = col.get_meta("surf", "concrete")
			if i < N and k > 0.0:
				var vt := b.linear_velocity
				vt = (vt - n * vt.dot(n)) * (1.0 if i <= CHEST else 0.6)
				if vt.length() > rubs_:
					rubs_ = vt.length()
					scrapes_on = col.get_meta("surf", "concrete")
			if i <= CHEST and k > 0.0:
				var s: String = col.get_meta("surf", "concrete")
				if s != _under:
					_under = s
					_ground()
		if imp <= 0.0:
			continue
		var fresh: bool = _touch[i] > 0.07
		_touch[i] = 0.0
		# (what is told is of what is drawn: the body under the recording that gets him up is not)
		if rising and i < N:
			came *= 1.0 - smoothstep(0.03, 0.25, _rise_w(rise_t))
		if came > 0.3 and (fresh or came > 1.2) and (_told[i] > 0.06 or came > _told_v[i] + 0.15) and _wet[i] == 0:
			_told[i] = 0.0
			_told_v[i] = came
			var n_ := nn.normalized() if nn.length() > 1e-6 else Vector3.UP
			var v_: Vector3 = _cv[i]
			contact.emit({"t": sim.time, "part": i, "name": NAMES[i], "v": _told_of(i, came), "along": (v_ - n_ * v_.dot(n_)).length(), "surf": on_, "at": at})
		# (arms and shoulders take the wall and throw him back off it: he does not stop there and sink)
		if _walled and not _bounced and i in [CHEST, HEAD, LUA, LLA, RUA, RLA] and came > 1.5 and absf(nn.y) < 0.4 * nn.length():
			_bounced = true
			_off_wall = nn.normalized()
			_off_wall_v = clampf(0.75 + 0.14 * came, 0.9, 1.9)
			_off_wall_t = 0.09
		if i < N:
			_met[i] = 0.0 if fresh else _met[i] + dt
			if nn.y > 0.5 * nn.length():
				_rubs(i)
			if came * float(OUCH[i]) > _hurt_v:
				_hurt_v = came * float(OUCH[i])
				_hurt = i
				_hurt_at = b.global_transform.affine_inverse() * at
		if i <= CHEST:
			_gn = nn.normalized() if nn.length() > 1e-6 else _gn
			var sl := _gn.y < 0.94 and _gn.y > 0.3
			var st_ := _gn.y < UP_FROM and _gn.y > 0.3
			if sl != _sloped or st_ != _steep:
				_sloped = sl
				_steep = st_
				_ground()
			if _down < 0.0:
				_down = 0.0
		if i == LLA or i == RLA:
			var s := 0 if i == LLA else 1
			if _handed[s] < 0.0:
				_handed[s] = 0.0
		if i == N:
			# (a softer one just before does not keep a knock quiet)
			if came > 0.9 and (_quiet[i] <= 0.0 or came > _said[i] + 0.6 or (came > 1.2 and _said[i] <= 1.2)):
				_quiet[i] = 0.09
				_said[i] = came
				if _wet[N] == 0:
					board_hit.emit(came, at)
			continue
		if i in [PELVIS, CHEST, HEAD, LUA, RUA]:
			hard = maxf(hard, came)
			if came > 2.6 and i != LUA and i != RUA:
				_shock = 0.14
		# (a softer one just before, that is no slam, does not keep the slam quiet; on what is soft it takes more to be one)
		var slam := 2.7 if on_ in ["grass", "leaves", "gravel"] else 1.5      # (skate_sound.gd: SLAM, SOFT, SOFT_BY)
		if (came > 0.5 and fresh or came > 1.4) and (_quiet[i] <= 0.0 or came > _said[i] + 0.6 or (came > slam and _said[i] <= slam)) and _wet[i] == 0:
			_quiet[i] = 0.10
			_said[i] = came
			thud.emit(_told_of(i, came), at, i)
	scrapes = rubs_ if not rising else 0.0


## How hard it is told to be: an arm that is whipped round him is two kilos of him, and no harder a blow than he goes and what an arm is thrown out with on top of that.
func _told_of(i: int, came: float) -> float:
	return minf(came, _went + 2.6) if i >= LUA and i <= RLA or _bold > 0.0 and i in [LLL, RLL, LFT, RFT] else came


var _went := 0.0                 # how fast his trunk has gone of late
var _rolls := 0.0                # he goes over when he comes down: so far (rad), 0: not
var _rolled := 0.0               # ... so far he has
var _roll_w := 0.0               # ... and he is at it
var _roll_t := -1.0
var _roll_ax := Vector3.ZERO
var _roll_k := 0                  # 1: over his shoulder, 2: as a log
var _over_t := [0.0, 0.0]           # so long a leg has been up over him as he lies
var _lower := [0.0, 0.0]          # ... and is put down
var _drawn_up := [0.0, 0.0]         # a leg is drawn up beside him, along the ground
var _neck_t := 0.0               # so long he has been standing on his neck
var _neck_go := Vector3.ZERO
var _tumbled := 0.0              # so far he has gone over (rad), over anything but his own length
var _sits_up := 0.0
var _bold := 0.0                  # how much of what is new here is for him: who goes slowly falls as he did
var _roll_side := 0.0
var _slack := 0.0                # his limbs go on by themselves: for so long


## The stop of his feet goes through all of him, not in one blow.
func _carry_on(dt: float) -> void:
	if _off_wall_t > 0.0:
		var f_ := minf(dt, _off_wall_t) / 0.09
		_off_wall_t -= dt
		var ax := Vector3.UP.cross(_off_wall)
		for i in N:
			# (what is higher goes more)
			var up_ := clampf((_p1[i].origin.y - _p1[LFT].origin.y) / 1.2, 0.2, 1.2)
			bodies[i].linear_velocity += (_off_wall * (up_ * 0.9 + 0.2) + Vector3.UP * 0.15) * (_off_wall_v * f_)
			if i <= CHEST:
				bodies[i].angular_velocity += ax * (0.9 * f_)
	if _imp_t >= _imp_s:
		return
	var f := minf(dt, _imp_s - _imp_t) / _imp_s
	_imp_t += dt
	var com := Vector3.ZERO
	var mass := 0.0
	for i in N:
		com += _p1[i].origin * MASS[i]
		mass += MASS[i]
	com /= mass
	for i in N:
		bodies[i].linear_velocity += (_imp_v + _imp_w.cross(_p1[i].origin - com)) * f
		bodies[i].angular_velocity += _imp_w * f
		if i <= CHEST:
			bodies[i].angular_velocity = bodies[i].angular_velocity.limit_length(13.0)


## How much what he slides on holds.
func _ground() -> void:
	_ground_k = minf(GROUND.get(_under, 1.0), 1.0 if _steep else 9.0) * (0.34 if _steep else (0.72 if _sloped else 1.0))
	for i in N:
		_mats[i].friction = RUB[i] * _ground_k * (_hold[i] if _hold.size() == N else 1.0)


## A part that comes down on the ground skids on it before it holds: cloth on grit. (All of a blow through a friction that holds at once,
## and a man who falls a metre at four metres a second stands still where he lands.)
func _rubs(i: int) -> void:
	var sp := bodies[i].linear_velocity.length()
	var fast := clampf((sp - 0.8) / 1.5, 0.0, 1.0)
	var h := lerpf(1.0, lerpf(minf(lerpf(SKIDS, 0.95, maxf(_roll_w, smoothstep(1.8, 2.6, _tumbled))) * _ground_k, 0.95), 1.0, smoothstep(0.03, 0.17, _met[i])), fast)
	if i == LFT or i == RFT:
		# (rubber holds: whose soles come down first goes over them)
		h = SOLES if _down < 0.0 else 1.0
	# (whose slide has become slow enough brakes it: heels, hands. On a slope he slides down)
	h *= 1.0 + (0.0 if _steep else 0.8) * clampf((t - 1.1) / 0.8, 0.0, 1.0) * clampf(((1.3 if _sloped and t < 2.6 else 2.6) - sp) / 0.8, 0.0, 1.0)
	# (who sits back on to his seat rubs on all of it)
	h *= 1.0 + 0.16 * _back + 0.04 * (1.0 - _back)
	if absf(h - _hold[i]) > 0.06:
		_hold[i] = h
		_mats[i].friction = RUB[i] * _ground_k * h


## Clothes and skin on the ground: a part that has come to lie stays as it lies. What is still in the air comes down first.
func _settle(dt: float) -> void:
	# (a trunk that is up yet, and nobody sitting, falls over; it does not sink for two seconds)
	var tall := smoothstep(0.14, 0.26, (_p1[CHEST].origin - _p1[PELVIS].origin).dot(_gn)) * (1.0 - _sit) * (1.0 - _gather)
	for i in N:
		var up_ := 0.0
		if i >= LUL:
			up_ = _leg_high[0 if i <= LFT else 1]
		elif i >= LUA:
			up_ = _high[0 if i <= LLA else 1]
		else:
			up_ = tall
		var b := bodies[i]
		var w := b.angular_velocity
		var slow_ := still > 0.02 and up_ < 0.3 and w.length() < 0.7 and b.linear_velocity.length() < 0.35 and acting < 0.02
		_rest_t[i] = _rest_t[i] + dt if slow_ else maxf(0.0, _rest_t[i] - dt * 3.0)
		if _wet[i] == 1:
			continue
		# lightly at first: what is going to fall over does
		var r := _rest_t[i]
		var a := DAMP_A + clampf((still - 0.08) * 6.0, 0.0, 1.2) * (1.0 - up_) + clampf((r - 0.22) * 16.0, 0.0, 5.0) + clampf((r - 0.9) * 40.0, 0.0, 24.0)
		a += clampf((_weary - 1.1) * 5.0, 0.0, 6.0) if _rest_at < 0.0 and not _steep else 0.0
		# (nor does he go on turning over under the recording that gets him up)
		a += 12.0 * clampf(rise_t / 0.05, 0.0, 1.0) if rising and i <= HEAD else 0.0
		if absf(a - b.angular_damp) > 0.05:
			b.angular_damp = a
			b.linear_damp = 0.03 + (minf(a, 8.0) - DAMP_A) * 0.25
		# nothing is thrown about any more; what comes down comes down at its ease
		var c := lerpf(9.0, 2.6, clampf((still - 0.04) / 0.14, 0.0, 1.0)) if still > 0.04 else 99.0
		if still > 0.2:
			c = lerpf(lerpf(2.6, 0.75, clampf((still - 0.2) / 0.2, 0.0, 1.0)), 4.5 if i < LUL else 2.6, up_)
		# (what is up in the air is down before long)
		if i > HEAD:
			c = maxf(c, 6.5 * up_)
		if r > 0.30:
			c = lerpf(0.7, 0.25, clampf((r - 0.30) / 0.20, 0.0, 1.0))
		if acting > 0.0 and still > 0.04:
			c = maxf(c, (1.6 if i <= HEAD else 4.2) * acting)
		elif i <= HEAD:
			c = minf(c, 13.0)
		if w.length() > c:
			b.angular_velocity = w.normalized() * c


## Nobody lies there on his head and his knees with the rest of him in the air: whose trunk is held off everything lets go, slides and comes down.
func _bridge(dt: float) -> void:
	var off := (_down >= 0.0 or t > 1.0 or _lie > 0.8 and slow > 0.14) and slow > 0.08 and not rising and _sit < 0.3 and _wet[PELVIS] == 0 and _gather_t <= 0.0
	if off:
		# (hips and the upper chest as they are drawn)
		off = not wq.touch(anim.global_transform * rig.g[RiderRig.HIPS].origin, 0.185) and not wq.touch(anim.global_transform * rig.g[RiderRig.UCHEST].origin, 0.195)
	var was := _loft
	# (what is not done in a second is not done: he lies as he lies; and who has lain there for a while is not let down any more)
	off = off and _bridged < 1.3 and (_rest_at < 0.0 or t - _rest_at < 0.9)
	_loft = minf(_loft + dt, 1.0) if off else maxf(0.0, _loft - dt * 4.0)
	if _loft > 0.06:
		_bridged += dt
		for i in N:
			_mats[i].friction = 0.10
			bodies[i].angular_damp = DAMP_A
		# (and rolls off what he lies across)
		var along := (_p1[CHEST].origin - _p1[PELVIS].origin).normalized() * (_lead * 64.0 * clampf((_loft - 0.08) / 0.12, 0.0, 1.0))
		for i: int in [PELVIS, CHEST]:
			bodies[i].apply_central_force(Vector3.DOWN * 160.0 * clampf(_loft / 0.15, 0.0, 1.0))
			bodies[i].apply_torque(along * 0.5)
	elif was > 0.06:
		_ground()


## Water carries what is in it and slows it, the body and the board.
func _water() -> void:
	for i in N + 1:
		var b: RigidBody3D = bodies[i] if i < N else board_body
		var w := 0 if sim.water.is_empty() or sim.in_water(b.global_position).is_empty() else 1
		if w == _wet[i] and b.gravity_scale == (WET_G if w == 1 else 1.0):
			continue
		_wet[i] = w
		b.gravity_scale = WET_G if w == 1 else 1.0
		if w == 1:
			b.linear_damp = 2.8
			b.angular_damp = 3.0
		else:
			b.linear_damp = 0.03
			b.angular_damp = DAMP_A if i < N else 0.4


## A man in the air sees to it that his feet come down first and a little before him: arms and legs turn him that way.
func _steer(dt: float) -> void:
	var up_ := (_p1[CHEST].origin - _p1[PELVIS].origin).normalized()
	_aloft_t = _aloft_t + dt if _aloft else 0.0
	if not _aloft or _aloft_t < 0.06 or _tc > 1.5 or _tc < 0.05 or up_.dot(_tn) < 0.3 or _tn.y < 0.5 or _roll_k == 1 and _roll_w > 0.3:
		return
	var cv := bodies[CHEST].linear_velocity
	var fast := -(cv.dot(_tn)) + G * _tc
	if fast < 3.4:
		return
	var go := cv - _tn * cv.dot(_tn)
	# (back the way he came; whose feet were taken from under him far enough for his hands to be there first)
	var to := (_tn - go.limit_length(lerpf(8.0, 2.0, _back)) * (_lean_to / lerpf(8.0, 2.0, _back))).normalized()
	var w := Vector3.ZERO
	for i in N:
		w += bodies[i].angular_velocity * (MASS[i] if i <= CHEST else 0.0)
	w /= MASS[PELVIS] + MASS[CHEST]
	w -= _tn * w.dot(_tn)
	var then := (up_ + w.cross(up_) * _tc).normalized()
	var err := then.cross(to)
	var al := (err * (2.0 / maxf(_tc * _tc, 0.01))).limit_length(9.0) * _cat
	var com := Vector3.ZERO
	var mass := 0.0
	for i in N:
		com += _p1[i].origin * MASS[i]
		mass += MASS[i]
	com /= mass
	for i in N:
		bodies[i].linear_velocity += al.cross(_p1[i].origin - com) * dt
		bodies[i].angular_velocity += al * dt


## When, where and on what the trunk comes down: hips and chest flown on from here.
func _ahead() -> void:
	_tc = 9.0
	for i: int in [CHEST, PELVIS]:
		var a := _p1[i].origin
		var p := a
		var v := bodies[i].linear_velocity
		for k in range(1, 14):
			var s := k * 0.05
			var b := p + v * s + Vector3(0, -0.5 * G * s * s, 0)
			var d := b - a
			var L := d.length()
			if L < 1e-4:
				continue
			if wq.ray(a, b + d * (0.12 / L)):
				var way := maxf(0.0, a.distance_to(wq.hit_pos) - 0.12)
				var when := s - 0.05 + 0.05 * minf(1.0, way / L)
				if when < _tc:
					_tc = when
					_tp = wq.hit_pos
					_tn = wq.hit_n
				break
			a = b


# ---- getting up ----------------------------------------------------------------------------------

func _load_getups() -> void:
	if not _getups.is_empty():
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://anim/getups.json"))
	if not (d is Dictionary):
		return
	var order := []
	for n in d.bones:
		order.append(RiderRig.CORE.find(n))
	_leg = float(rig.len_ul[0]) + float(rig.len_ll[0])
	for c in d.clips:
		var qs: Array = []
		var hip := PackedVector3Array()
		for k in c.q.size():
			var f: Array = c.q[k]
			var row: Array[Quaternion] = []
			row.resize(RiderRig.CORE.size())
			for j in order.size():
				row[order[j]] = Quaternion(f[j * 4], f[j * 4 + 1], f[j * 4 + 2], f[j * 4 + 3]).normalized()
			qs.append(row)
			hip.append(Vector3(c.hip[k][0], c.hip[k][1], c.hip[k][2]) * _leg)
		_knees_in(qs, hip)
		var at_ := _no_whip(qs, hip, float(c.fps))
		# this body's own proportions: hips, back, head, knees or feet on the floor, whichever is lowest
		var low := PackedFloat32Array()
		for k in qs.size():
			low.append(_lowest(qs[k], hip[k]))
		for k in qs.size():
			var sum := 0.0
			var wt := 0.0
			for o in range(-3, 4):
				var w := exp(-o * o / 4.0)
				sum += low[clampi(k + o, 0, low.size() - 1)] * w
				wt += w
			hip[k] = hip[k] - Vector3(0, minf(sum / wt, low[k] + 0.012), 0)
		var pts: Array = []
		for k in qs.size():
			pts.append(_reach(qs[k]))
		# how he lies in every other picture of its beginning (LIE, each as heavy as it counts), and the trunk's bend in every one
		var lie: Array[PackedVector3Array] = []
		for k in range(0, int(qs.size() * 0.40), 2):
			var row := PackedVector3Array()
			for l: Array in LIE:
				row.append(qs[k][l[0]] * (l[1] as Vector3) * float(l[2]))
			lie.append(row)
		var bend: Array[Quaternion] = []
		var up_y := PackedFloat32Array()
		for k in qs.size():
			up_y.append(((qs[k][RiderRig.HIPS] as Quaternion) * Vector3.UP * 0.4 + (qs[k][RiderRig.UCHEST] as Quaternion) * Vector3.UP * 0.6).y)
			bend.append((qs[k][RiderRig.HIPS] as Quaternion).inverse() * (qs[k][RiderRig.UCHEST] as Quaternion))
		# how fast (degrees a second, over a tenth of one) the trunk is turned up from each picture on
		var fast := PackedFloat32Array()
		fast.resize(qs.size())
		var tenth := maxi(1, int(roundf(float(c.fps) * 0.1)))
		for k in range(qs.size() - 1, -1, -1):
			var now := 0.0
			if k + tenth < qs.size():
				var u0: Vector3 = pts[k][1] - pts[k][0]
				var u1: Vector3 = pts[k + tenth][1] - pts[k + tenth][0]
				now = rad_to_deg(u0.angle_to(u1)) / (tenth / float(c.fps))
			fast[k] = maxf(now, fast[k + 1] if k + 1 < qs.size() else 0.0)
		# from which picture on he is on both feet and his hands are off the ground
		var feet_ := qs.size() - 1
		while feet_ > 0:
			var f: PackedVector3Array = pts[feet_ - 1]
			var y := hip[feet_ - 1].y
			if y < 0.44 or minf(f[4].y, f[6].y) + y < 0.18 or maxf(f[8].y, f[11].y) + y > 0.16:
				break
			feet_ -= 1
		# (or from where the one who keyed it says he can go on)
		feet_ = mini(int(roundf(at_[int(c.go)])), qs.size() - 1) if c.has("go") else feet_
		# ... and from which his hips are as high as those of one who stands with his knees bent
		var up_ := 0
		while up_ < qs.size() - 1 and hip[up_].y < 0.70:
			up_ += 1
		_getups.append({"name": c.name, "fps": float(c.fps), "q": qs, "hip": hip, "pts": pts, "fast": fast, "feet": feet_, "up": up_, "up_y": up_y, "lie": lie, "bend": bend})


## Getting up over one foot no knee goes out (Ryan: "this really weird squat position where his knees go way out"): where they are further apart than his hips
## and a hand's breadth, with his hips low, they come in, hips and ankles as they are.
func _knees_in(qs: Array, hip: PackedVector3Array) -> void:
	var n := qs.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for k in n:
		var l := _knee_at(qs[k], hip[k])
		var y := hip[k].y
		out[k] = maxf(0.0, absf((l[0][1] - l[1][1]).dot(l[2])) - 0.290) * smoothstep(0.16, 0.22, y) * (1.0 - smoothstep(0.55, 0.65, y))
	for k in n:
		var by := 0.0
		var wt := 0.0
		for o in range(-4, 5):
			var w := exp(-o * o / 6.0)
			by += w * out[clampi(k + o, 0, n - 1)]
			wt += w
		by = maxf(out[k], by / wt)
		if by < 0.002:
			continue
		var l := _knee_at(qs[k], hip[k])
		for s in 2:
			var H: Vector3 = l[s][0]
			var K: Vector3 = l[s][1]
			var ax: Vector3 = (l[s][2] - H).normalized()
			var d := ax.cross(K - H - ax * (K - H).dot(ax)).dot(l[2])
			if absf(d) < 0.06:
				continue
			var turn := Quaternion(ax, clampf((-0.5 if s == 0 else 0.5) * by / d, -0.175, 0.175))
			for b: int in ([RiderRig.LUL, RiderRig.LLL] if s == 0 else [RiderRig.RUL, RiderRig.RLL]):
				qs[k][b] = (turn * (qs[k][b] as Quaternion)).normalized()


## [left: [hip, knee, ankle], right: the same, across him, to the left]
func _knee_at(q: Array, hips: Vector3) -> Array:
	var l := []
	for s in 2:
		var ul := RiderRig.LUL if s == 0 else RiderRig.RUL
		var ll := RiderRig.LLL if s == 0 else RiderRig.RLL
		var ft := RiderRig.LF if s == 0 else RiderRig.RF
		var H: Vector3 = hips + q[RiderRig.HIPS] * (rig.rest_g[ul].origin - rig.rest_g[RiderRig.HIPS].origin)
		var K: Vector3 = H + q[ul] * (rig.rest_g[ll].origin - rig.rest_g[ul].origin)
		l.append([H, K, K + q[ll] * (rig.rest_g[ft].origin - rig.rest_g[ll].origin)])
	var across: Vector3 = l[0][0] - l[1][0]
	across.y = 0.0
	l.append(across.normalized())
	return l


const SLIDES_UP := 3.8           # m/s
var _slides := 0.0               # he slides no faster than that, for so long
var _to_goal := false
var _rest_1 := -1.0              # when he first came to rest

const THIGHS := 345.0            # degrees a second: a thigh goes no faster in a recording of getting up (it is played a fifth faster and more)
const SHINS := 560.0
const UP_ARMS := 800.0           # ... an arm, and the trunk
const TRUNKS := 150.0
const QUICKER := 1.62            # where nothing of him goes that fast it is played so much quicker than it was recorded

## The recordings were taken one and a third as fast as they were made, and a knee that is drawn up goes at 680 degrees a second in two of them (95 of 100
## pictures of people getting up: under 270). There the recording takes its time. And elsewhere it takes less: from the first movement to upright it was 1.55 s;
## the one whose fall and getting up was measured picture by picture takes 1.13 (research/track/measures_real.md: the slide ends, 0.25 s on he pushes himself
## up, 1.38 s on he is upright), and the critic of round 3 waited four to five seconds. Where every picture of it is now.
func _no_whip(qs: Array, hip: PackedVector3Array, fps: float) -> PackedFloat32Array:
	var n := qs.size()
	var due := PackedFloat32Array()
	due.resize(n)
	due.fill(1.0 / QUICKER)
	var tenth := maxi(1, int(roundf(fps * 0.1)))
	var sits := ((qs[0][RiderRig.HIPS] as Quaternion) * Vector3.BACK).y < 0.5
	for k in range(1, n):
		for b: int in [RiderRig.LUL, RiderRig.RUL]:
			due[k] = maxf(due[k], rad_to_deg(((qs[k - 1][b] as Quaternion) * Vector3.DOWN).angle_to((qs[k][b] as Quaternion) * Vector3.DOWN)) * fps / THIGHS)
		for b: int in [RiderRig.LLL, RiderRig.RLL, RiderRig.LF, RiderRig.RF]:
			due[k] = maxf(due[k], rad_to_deg((qs[k - 1][b] as Quaternion).angle_to(qs[k][b])) * fps / (SHINS if b == RiderRig.LLL or b == RiderRig.RLL else SHINS * 0.72))
		for b: int in [RiderRig.LUA, RiderRig.RUA, RiderRig.LLA, RiderRig.RLA]:
			var ax := Vector3.RIGHT if b == RiderRig.LUA or b == RiderRig.LLA else Vector3.LEFT
			due[k] = maxf(due[k], rad_to_deg(((qs[k - 1][b] as Quaternion) * ax).angle_to((qs[k][b] as Quaternion) * ax)) * fps / UP_ARMS)
		var k1 := mini(k + tenth, n - 1)
		var u0: Vector3 = (qs[k1 - tenth][RiderRig.HIPS] as Quaternion) * Vector3.UP * 0.4 + (qs[k1 - tenth][RiderRig.UCHEST] as Quaternion) * Vector3.UP * 0.6
		var u1: Vector3 = (qs[k1][RiderRig.HIPS] as Quaternion) * Vector3.UP * 0.4 + (qs[k1][RiderRig.UCHEST] as Quaternion) * Vector3.UP * 0.6
		# (one who sits up from his back has the turn into how the recording lies on top of it)
		due[k] = maxf(due[k], rad_to_deg(u0.angle_to(u1)) / (tenth / fps) / (TRUNKS if sits or hip[k].y > 0.14 else TRUNKS * 0.82))
	# (not all at once)
	var slow := PackedFloat32Array()
	slow.resize(n)
	for k in n:
		var sum := 0.0
		var wt := 0.0
		for o in range(-3, 4):
			var w := exp(-o * o / 3.0)
			sum += w * due[clampi(k + o, 0, n - 1)]
			wt += w
		slow[k] = maxf(due[k], sum / wt)
	var to := PackedFloat32Array([0.0])
	for k in range(1, n):
		to.append(to[k - 1] + slow[k])
	var m := int(ceilf(to[n - 1])) + 1
	var q2: Array = []
	var h2 := PackedVector3Array()
	var i := 0
	for j in m:
		var x := minf(float(j), to[n - 1])
		while i < n - 2 and to[i + 1] < x:
			i += 1
		var u := clampf((x - to[i]) / maxf(to[i + 1] - to[i], 0.001), 0.0, 1.0)
		var row: Array[Quaternion] = []
		row.resize(RiderRig.CORE.size())
		for b in row.size():
			row[b] = (qs[i][b] as Quaternion).slerp(qs[i + 1][b], u).normalized()
		q2.append(row)
		h2.append(hip[i].lerp(hip[i + 1], u))
	qs.assign(q2)
	hip.resize(0)
	hip.append_array(h2)
	return to


const RADIUS := {RiderRig.HIPS: 0.105, RiderRig.UCHEST: 0.11, RiderRig.HEAD: 0.02, RiderRig.LLL: 0.055, RiderRig.RLL: 0.055, RiderRig.LF: 0.075, RiderRig.RF: 0.075, RiderRig.LT: 0.02, RiderRig.RT: 0.02}


func _lowest(q: Array[Quaternion], hips: Vector3) -> float:
	var at: Array[Vector3] = []
	at.resize(q.size())
	var low := 9.0
	for i in [RiderRig.HIPS, RiderRig.SPINE, RiderRig.CHEST, RiderRig.UCHEST, RiderRig.NECK, RiderRig.HEAD, RiderRig.LUL, RiderRig.LLL, RiderRig.LF, RiderRig.LT, RiderRig.RUL, RiderRig.RLL, RiderRig.RF, RiderRig.RT]:
		var p: int = rig.parent[i]
		at[i] = hips if i == RiderRig.HIPS else at[p] + q[p] * (rig.rest_g[i].origin - rig.rest_g[p].origin)
		if RADIUS.has(i):
			low = minf(low, at[i].y - float(RADIUS[i]))
	return low


## What needs room while he gets up: bone, how thick, what it hangs on (index into this list), and how much higher or lower than it
## should be the ground may be under it.
const ROOM := [
	[RiderRig.HIPS, 0.11, -1, 0.035], [RiderRig.UCHEST, 0.12, 0, 0.035], [RiderRig.HEAD, 0.09, 1, 0.035],
	[RiderRig.LLA, 0.045, 1, 0.08], [RiderRig.LH, 0.045, 3, 0.10], [RiderRig.RLA, 0.045, 1, 0.08], [RiderRig.RH, 0.045, 5, 0.10],
	[RiderRig.LLL, 0.06, 0, 0.05], [RiderRig.LF, 0.06, 7, 0.10], [RiderRig.LT, 0.03, 8, 0.10], [RiderRig.RLL, 0.06, 0, 0.05], [RiderRig.RF, 0.06, 10, 0.10], [RiderRig.RT, 0.03, 11, 0.10],
]


## How far under the ground the blend may take each before it is lifted back out.
const UNDER := [-0.02, -0.02, -0.04, -0.12, -0.12, -0.12, -0.12, -0.05, -0.06, -0.08, -0.05, -0.06, -0.08]


## Where those are, from the hips, with this body's own lengths.
func _reach(q: Array[Quaternion]) -> PackedVector3Array:
	var at: Array[Vector3] = []
	at.resize(q.size())
	for i in q.size():
		var p: int = rig.parent[i]
		at[i] = at[p] + q[p] * (rig.rest_g[i].origin - rig.rest_g[p].origin) if p >= 0 else Vector3.ZERO
	var out := PackedVector3Array()
	for r: Array in ROOM:
		var b: int = r[0]
		out.append(at[b] if b != RiderRig.HEAD else at[b] + q[b] * Vector3(0, 0.10, 0.02))
	return out


## How far this recording can go from this picture on, turned like this and begun here: the last picture for which there is level
## ground wherever he touches it and nothing else in the way of any of him. -1 if not even the way into it is free.
## `so_far` {k, last, was}: as far as it has come; -2 when it has asked as often as it may in this tick (`most` of wq.queries): the rest of it in the next.
func _clear(c: Dictionary, f0: int, yq: Quaternion, at: Vector3, q: Array[Quaternion], hips: Vector3, so_far: Dictionary, most: int) -> int:
	var pts: Array = c.pts
	var hip: PackedVector3Array = c.hip
	var n := pts.size()
	var k: int = so_far.get("k", f0 + int(0.09 * float(c.fps)))
	var last: int = so_far.get("last", -1)
	var step := maxi(1, int(float(c.fps) / 9.0))
	var here := PackedVector3Array()
	here.resize(ROOM.size())
	var un := _tilt * Vector3.UP
	if _room0.size() != ROOM.size() or _room0_f != Engine.get_physics_frames():
		# what he leans on where he lies is not in his way
		_room0_f = Engine.get_physics_frames()
		_room0.resize(ROOM.size())
		_room_p.resize(ROOM.size())
		var lies := _reach(q)
		for j in ROOM.size():
			var r: float = ROOM[j][1]
			var p := hips + lies[j]
			# (as it is drawn)
			var g: Transform3D = rig.g[ROOM[j][0]]
			_room_p[j] = anim.global_transform * (g.origin + (g.basis * rig.rest_g[ROOM[j][0]].basis.inverse() * Vector3(0, 0.10, 0.02) if ROOM[j][0] == RiderRig.HEAD else Vector3.ZERO))
			p.y = maxf(p.y, _floor + r + 0.02)
			p = _lean_back(p)
			_room0[j] = minf(r, p.distance_to(wq.hit_pos) - 0.012) if wq.touch(p, r + 0.012) else r
	# (where each part of him was a moment before: there must be nothing between there and where it is now)
	var was: PackedVector3Array = so_far.was if so_far.has("was") else _room_p.duplicate()
	while k < n:
		if wq.queries > most:
			so_far.k = k
			so_far.last = last
			so_far.was = was
			return -2
		# (at first he is still mostly where he lies)
		var w := _rise_w((k - f0) / float(c.fps))
		var h := at + yq * Vector3(hip[k].x - hip[f0].x, 0, hip[k].z - hip[f0].z)
		h.y = _floor + hip[k].y
		var mix := PackedVector3Array()
		if w < 1.0:
			# joint by joint, as it is going to be drawn
			var m: Array[Quaternion] = []
			m.resize(q.size())
			for b in q.size():
				var par: int = rig.parent[b]
				var to: Quaternion = yq * (c.q[k][b] as Quaternion)
				m[b] = q[b].slerp(to, w) if par < 0 else (m[par] * (q[par].inverse() * q[b]).slerp((yq * (c.q[k][par] as Quaternion)).inverse() * to, w)).normalized()
			mix = _reach(m)
			h = hips.lerp(h, w)
		for j in ROOM.size():
			var r: float = ROOM[j][1]
			var p: Vector3 = h + (mix[j] if w < 1.0 else yq * (pts[k] as PackedVector3Array)[j])
			var above := p.y - r - _floor
			# (an arm on its way is drawn round what it would be in, and so is a foot that lies against a wall)
			var arm := j >= 3 and j <= 6 and w < 1.0
			var toes := (j == 9 or j == 12) and w < 1.0 or (j == 8 or j == 11) and w < 0.6
			if w < 1.0:
				var u_ := _lean_back(p)
				# (nor do his legs go joint by joint: _rise_legs. Half of those who lay on their front on open ground, a shin up, were turned over for it first)
				if not arm and j < 7 and p.y < _floor + UNDER[j] * _lenient:
					# the way into it would take him through the ground (if there is any there)
					if not _once(u_ + un * 0.45, u_ - un * 0.45) or (wq.hit_pos - u_).dot(un) > -UNDER[j] * _lenient:
						return last
				var x := _crosses(was[j], u_, un, ROOM[j][3])
				if x > 0.04:
					return last
				if x <= 0.0:
					was[j] = u_
			p.y = maxf(p.y, _floor + r + 0.02)
			p = _lean_back(p)
			if w >= 1.0:
				if _crosses(was[j], p, un, ROOM[j][3]) > 0.0:
					return last
				was[j] = p
			here[j] = p
			if above < 0.10 and w > 0.8 and not ROOM[j][0] in [RiderRig.LLA, RiderRig.RLA, RiderRig.LH, RiderRig.RH, RiderRig.UCHEST, RiderRig.HEAD]:
				# he is on the ground here: is it the same ground?
				if not _once(p + un * 0.30, p - un * 0.70) or absf((wq.hit_pos - _foot).dot(un)) > float(ROOM[j][3]):
					return last
			if w < 1.0:
				r = floorf(lerpf(_room0[j], r, w * w) / 0.005) * 0.005
			if not arm and not toes and r > 0.004 and wq.touch(p, r) and (wq.hit_n.dot(un) < 0.7 or (wq.hit_pos - _foot).dot(un) > float(ROOM[j][3]) + 0.015):
				return last
			var o: int = ROOM[j][2]
			if o >= 0 and _once(here[o], p) and (w >= 1.0 or absf((wq.hit_pos - p).dot(wq.hit_n)) > 0.04):
				return last
		if w >= 1.0:
			last = k
		if k == n - 1:
			break
		# (on the way into it in twenty-four steps at most: a ray goes along every one of them)
		k = mini(k + (step if w >= 1.0 else maxi(1, int(ceil(_rise_in * float(c.fps) / 24.0)))), n - 1)
	return last


## Is there anything but the ground he is on between these two places? How deep the second is in it, 0 if there is nothing. (What lies
## against a wall is a little in it.)
func _crosses(a: Vector3, b: Vector3, un: Vector3, off: float) -> float:
	if a.distance_squared_to(b) < 1e-5 or not _once(a, b):
		return 0.0
	var up_ := wq.hit_n.dot(un)
	if absf(up_) >= 0.7 and absf((wq.hit_pos - _foot).dot(un)) <= off + 0.015:
		return 0.0
	return maxf(0.001, absf((wq.hit_pos - b).dot(wq.hit_n)))


## WorldQuery.ray(), asked once (it asks beside a ray that met nothing again, for the seams between two bodies: whoever looks at ninety ways that are
## mostly free asks everything twice).
func _once(a: Vector3, b: Vector3) -> bool:
	wq.queries += 1
	wq._ray.from = a
	wq._ray.to = b
	var r := wq.space.intersect_ray(wq._ray)
	if r.is_empty():
		return false
	wq.hit_pos = r.position
	wq.hit_n = r.normal if (r.normal as Vector3).dot(b - a) <= 0.0 else -(r.normal as Vector3)
	return true


## The bones that say how a body lies, and which way each points in the T-pose.
const LIE := [[RiderRig.HIPS, Vector3.UP, 2.5], [RiderRig.HIPS, Vector3.BACK, 2.0], [RiderRig.UCHEST, Vector3.UP, 2.5], [RiderRig.UCHEST, Vector3.BACK, 2.0], [RiderRig.HEAD, Vector3.BACK, 0.5],
	[RiderRig.LUL, Vector3.DOWN, 2.4], [RiderRig.RUL, Vector3.DOWN, 2.4], [RiderRig.LLL, Vector3.DOWN, 1.2], [RiderRig.RLL, Vector3.DOWN, 1.2],
	[RiderRig.LUA, Vector3.RIGHT, 0.7], [RiderRig.RUA, Vector3.LEFT, 0.7], [RiderRig.LLA, Vector3.RIGHT, 0.4], [RiderRig.RLA, Vector3.LEFT, 0.4]]


## The ground he lies on: level, or a slope he can get up on if it is one as far as he reaches.
func _ground_under() -> bool:
	var at := _p1[PELVIS].origin
	if at.distance_to(_tilt_at) < 0.02:
		return _tilt_ok
	_tilt_at = at
	_tilt = Quaternion.IDENTITY
	_tilt_ok = wq.ray(at + Vector3.UP * 0.5, at - Vector3.UP * 0.6) and wq.hit_n.y > UP_FROM
	if not _tilt_ok:
		return false
	_foot = wq.hit_pos
	_floor = _foot.y
	var n := wq.hit_n
	if n.y > 0.9996:
		return true
	var sum := n
	var same := 0
	for i: int in [CHEST, HEAD, LLL, RLL, LFT, RFT]:
		var p := _p1[i].origin
		if wq.ray(p + n * 0.35, p - n * 0.45) and absf((wq.hit_pos - _foot).dot(n)) < 0.05 and wq.hit_n.dot(n) > 0.985:
			sum += wq.hit_n
			same += 1
	if same >= 3:
		_tilt = Quaternion(RiderRig._arc(Vector3.UP, sum.normalized()))
	elif n.y < 0.96:
		_tilt_ok = false
	return _tilt_ok


## A place as it would be if that ground were level, and the other way round.
func _level(p: Vector3) -> Vector3:
	return p if _tilt == Quaternion.IDENTITY else _foot + _tilt.inverse() * (p - _foot)


func _lean_back(p: Vector3) -> Vector3:
	return p if _tilt == Quaternion.IDENTITY else _foot + _tilt * (p - _foot)


## Looks for the recording, and the place in it, that is most like the way he lies and that there is room for, a few at a time.
func _rise() -> void:
	_load_getups()
	if _getups.is_empty() or _p1.is_empty():
		return
	if not sim.water.is_empty() and not sim.in_water(_p1[PELVIS].origin).is_empty():
		stays = "water"
		return
	if not _ground_under():
		stays = "slope"
		_pull_in()
		return
	var q := _core_q(_p1)
	var hips := _level(_p1[PELVIS].origin + q[RiderRig.HIPS] * (_bone_tp[PELVIS] - _centre_tp[PELVIS]))
	if _tilt != Quaternion.IDENTITY:
		var back := _tilt.inverse()
		for b in q.size():
			q[b] = (back * q[b]).normalized()
	# (there he will lie when he has stopped; where he gets up he will be there)
	var goes_on := _slides_to()
	if goes_on.length() > 0.03 and (not wq.ray(_p1[PELVIS].origin + goes_on + Vector3.UP * 0.3, _p1[PELVIS].origin + goes_on - Vector3.UP * 0.5) or absf(wq.hit_pos.y - _floor) > 0.05 or wq.ray(_p1[PELVIS].origin, _p1[PELVIS].origin + goes_on * 2.0)):
		_slides = 0.0
		stays = "time"
		return
	hips += goes_on
	if hips.distance_to(_ways_at) > (0.14 if _slides > 0.0 else lerpf(0.03, 0.12, clampf(_weary - 2.0, 0.0, 1.0))):
		_ways_for(q, hips)
		_look = 0.0
		return
	# (as many ways as there is time for in a tick: a question takes two to four microseconds)
	var most := wq.queries + 800
	while wq.queries < most and _pick.is_empty() and (_way_i < _ways.size() or not _try.is_empty()):
		if _try.is_empty():
			_try = {"w": _ways[_way_i], "q": q, "hips": hips, "secs": _in_for(_ways[_way_i], q)}
			_way_i += 1
		var w: Array = _try.w
		_rise_in = _try.secs
		var last := _clear(w[1], w[2], Quaternion(Vector3.UP, w[3]), Vector3(_try.hips.x, 0, _try.hips.z) + w[4], _try.q, _try.hips, _try, most)
		if last == -2:
			break
		_try = {}
		if last < 0:
			continue
		var all: bool = last == (w[1].q as Array).size() - 1
		var secs := (last - int(w[2])) / float(w[1].fps)
		if all:
			_pick = [w, last]
		elif secs > _rise_in + 0.15 and secs > _part_secs + 0.12:
			_part_secs = secs
			_part = [w, last]
	if _pick.is_empty() and not _try.is_empty():
		_look = 0.0
		return
	if _pick.is_empty() and _way_i >= _ways.size() and _lenient < 2.0:
		# (whose feet lie up on something takes them down first)
		if _gathers > 0 or _propped(true) < 0.30:
			_lenient = 4.0
			_way_i = 0
	if _pick.is_empty() and _way_i >= _ways.size():
		# no room to get all the way up: he pulls in what hangs over something or lies against it, and if that is no good, as far as there is
		stays = "room"
		if _pull_in():
			return
		if _lenient < 2.0:
			_lenient = 4.0
			_way_i = 0
			_look = 0.0
			return
		if _part.is_empty():
			stays = "room"
			_look = 0.2
			return
		_pick = _part
	if _pick.is_empty():
		_look = 0.0
		return
	var way: Array = _pick[0]
	var need: float = (int(_pick[1]) + 1 - int(way[2])) / float(way[1].fps)
	var rate := lerpf(1.16, 1.05, clampf((hard - 1.8) / 3.5, 0.0, 1.0))
	var trunk_ := maxf(bodies[PELVIS].linear_velocity.length(), bodies[CHEST].linear_velocity.length())
	if _waits():
		# he lies there for a while, and then it takes the time it takes
		var since := t - _rest_at if _rest_at >= 0.0 else -1.0
		# (who is asked to makes haste)
		var haste := sim.hurried >= 0.0
		# (nor does he lie there for long when it has been long already: one who slid down from a ledge by and by was on his feet after 6.2 s)
		var late := clampf((t - 3.2) / 0.4, 0.0, 1.0)
		# (who has come out of a roll on to his seat gets up out of it)
		if not (_slides > 0.03 or _sits_up > 0.5 and still >= 0.12 and trunk_ < 1.2 and hard < 4.7 or since >= (0.08 if haste else lerpf(0.322 + 0.025 * smoothstep(4.4, 4.8, hard) - 0.032 * smoothstep(1.7, 2.0, t), 0.41, late)) and trunk_ < 1.0 and (haste or late >= 1.0 or still + _lain >= lie_for() or since >= lie_for() + 0.12)):
			stays = "time"
			return
	else:
		# an old tape: up on his feet just when it goes on, not before
		var left := _left() - 0.03
		if need / 0.92 < left:
			stays = "time"
			return
		rate = clampf(need / maxf(left, 0.2), 0.85, 2.3)
	_clip = way[1]
	_clip_f = way[2]
	_clip_end = _pick[1]
	_clip_yaw = Quaternion(Vector3.UP, way[3])
	_clip_at = Vector3(hips.x, 0, hips.z) + way[4]
	_to_goal = goes_on != Vector3.ZERO
	_clip_rate = rate
	_legs_t = clampf(_legs_off(way, q) * 1.875 / 4.3, 0.53, 1.0) if _waits() else 0.4
	_clip_lag = maxf(0.15, _legs_t - 0.28)
	need += _clip_lag - 0.15
	_hurry = lerpf(0.34, 0.05, clampf((hard - 1.8) / 3.5, 0.0, 1.0))
	if _waits():
		_clip_rate *= 1.0 + 0.16 * clampf((t - 2.6) / 1.0, 0.0, 1.0) + 0.24 * _bold * smoothstep(1.2, 1.7, t)         # (who has lain there for long)
		# (on his feet within six seconds, whatever it was)
		_clip_rate = clampf((need + 0.3) / maxf(5.7 - t, 1.2), _clip_rate, _clip_rate * 1.35)
		# (and the trunk no faster than trunks are)
		var fast: float = (_clip.fast as PackedFloat32Array)[int(_clip_f)]
		if sim.hurried >= 0.0:
			_clip_rate *= 1.12
		_clip_rate = minf(_clip_rate, 200.0 / maxf(fast, 1.0))
		_hurry = clampf(200.0 / maxf(fast * _clip_rate, 1.0) - 1.0, 0.0, _hurry)
		# (he is up soon after his hands have left the ground)
		_clip_rate = maxf(_clip_rate, 1.09)
	_rise_in = _in_for(way, q, _clip_rate)
	if _waits():
		# (what that makes of it, on its way out of how he lies, is no faster than trunks are either: slower then, as long as he is up in time)
		for k in 2:
			if _in_ok or _clip_rate <= 1.10:
				break
			_clip_rate = maxf(maxf(_clip_rate * 0.88, 1.09), minf(_clip_rate, need / maxf(6.4 - t, 1.2)))
			_rise_in = _in_for(way, q, _clip_rate, _rise_in - 0.1)
		# (or he begins to sit up a little later: not while he is being turned into how the recording lies yet)
		for k in 4:
			if _in_ok:
				break
			_clip_lag += 0.06
			need += 0.06
			_rise_in = _in_for(way, q, _clip_rate)
	rise_t = 0.0
	_rise_s = 0.0
	_rise_lies = _trunk_dir(0.0).y < 0.45
	_uneven.fill(0.0)
	_palm = [0.0, 0.0]
	_hand_n.fill(Vector3.ZERO)
	_qa.clear()
	_qc.clear()
	_arm_q0.clear()
	_arm_t.fill(0.0)                  # (what limbs he was last drawn with, he begins with)
	if _arm_q1.size() == 12:
		for j in 12:
			_arm_q1[j] = rig.g[LIMBS12[j]].basis.orthonormalized().get_rotation_quaternion()
	rising = true


## How high over the ground he lies on the higher of his feet is. `on`: of those that lie up on something. (Who lies on his back with his knees drawn
## up has them in the air.)
func _propped(on := false) -> float:
	var h := 0.0
	for i: int in [LFT, RFT]:
		if not on or _touch[i] < 0.12:
			h = maxf(h, _p1[i].origin.y - _floor)
	return h


## There is no getting up where he lies: he pulls in arms and legs, and rolls over to where there is room. False: that is no good.
func _pull_in() -> bool:
	if _gathers >= 2 or not _waits() or _sit >= 0.5 or t >= LATE - 1.0:
		return false
	# (who has lain there for a while is not turned over any more)
	if _rest_at >= 0.0 and t - _rest_at > 0.60 or _rest_1 >= 0.0 and t - _rest_1 > 0.60:
		return false
	_look = 0.05
	if still <= 0.10:
		return true
	if not _free_place():
		_look = 0.0
		return true
	_gathers += 1
	_sit_t = maxf(_sit_t, SITS)       # (who rolls off what he lies on is on his way to lie there, not to sit)
	if _gathers == 1 or _away.is_finite():
		_gather_t = 0.55 if not _away.is_finite() else 0.9
		_lain += still
		_ways_at = Vector3.INF
		return true
	return false


## The nearest place about him where there is level ground all round, no higher than where he lies, and nothing between here and there
## (_away). Two ways a tick; true when it has looked all round.
func _free_place() -> bool:
	if _free_k == 0:
		_free_best = Vector3.INF
		_free_least = 99.0
	var at := _p1[PELVIS].origin + Vector3.UP * 0.12
	for k in [_free_k, _free_k + 1]:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 12.0)
		for go: float in [0.0, 0.30, 0.55, 0.80, 1.05]:
			if go == 0.0 and k > 0:
				continue
			var c := at + d * go
			if go > 0.0 and wq.ray(at, c + d * 0.15):
				break
			if not wq.ray(c, c - Vector3.UP * 1.3) or wq.hit_n.y < 0.97:
				continue
			var y := wq.hit_pos.y
			var cost := go + 0.35 * maxf(0.0, at.y - 0.25 - y)
			if cost >= _free_least:
				break
			var ok := true
			for j in 8:
				var e := Vector3.FORWARD.rotated(Vector3.UP, TAU * j / 8.0)
				var p := Vector3(c.x, y + 0.35, c.z)
				if wq.ray(p, p + e * 0.72) or not wq.ray(p + e * 0.66 + Vector3.UP * 0.6, p + e * 0.66 - Vector3.UP * 0.6) or absf(wq.hit_pos.y - y) > 0.045:
					ok = false
					break
			if ok:
				_free_least = cost
				_free_best = Vector3(c.x, y, c.z)
				break
	_free_k += 2
	if _free_k < 12:
		return false
	_free_k = 0
	_away = _free_best
	return true


## He rolls over there if it is to his side, and pushes himself if it is not.
func _over_there() -> void:
	if _gather_t <= 0.0 or not _away.is_finite():
		return
	var p := _p1[PELVIS].origin
	var d := Vector3(_away.x - p.x, 0, _away.z - p.z)
	var far_ := d.length()
	if far_ < 0.10:
		return
	d /= far_
	var l := _p1[CHEST].origin - p
	l.y = 0.0
	var side := 1.0 - absf(l.normalized().dot(d)) if l.length() > 0.08 else 0.0
	var v := (bodies[PELVIS].linear_velocity * MASS[PELVIS] + bodies[CHEST].linear_velocity * MASS[CHEST]) / (MASS[PELVIS] + MASS[CHEST])
	var push := clampf((1.1 * clampf(far_ / 0.3, 0.2, 1.0) - v.dot(d)) * 600.0, -60.0, lerpf(430.0, 260.0, side)) * _gather
	var w := (bodies[PELVIS].angular_velocity + bodies[CHEST].angular_velocity) * 0.5
	var ax := Vector3.UP.cross(d)
	var turn := clampf((6.0 - w.dot(ax)) * 30.0, 0.0, 90.0) * side * _gather
	for b: Array in [[PELVIS, 0.5], [CHEST, 0.5]]:
		bodies[b[0]].apply_central_force(d * push * float(b[1]))
		bodies[b[0]].apply_torque(ax * turn * float(b[1]))


## Every recording at the place most like the way he lies, as it is, turned a little to either side, and begun a little further
## from a wall beside him; the likest first.
func _ways_for(q: Array[Quaternion], hips: Vector3) -> void:
	_ways_at = hips
	_ways = []
	_try = {}
	_way_i = 0
	_lenient = 1.0
	_pick = []
	_part = []
	_part_secs = 0.0
	var off := Vector3.ZERO
	# (who lies with his legs up a bank gets up before it)
	for p: Vector3 in [hips, _level(_p1[CHEST].origin), _level(_p1[LLL].origin), _level(_p1[RLL].origin), _level(_p1[LFT].origin), _level(_p1[RFT].origin)]:
		p.y = maxf(p.y, _floor + 0.15)
		if wq.touch(_lean_back(p), 0.14) and wq.hit_n.y < 0.93:
			var d := p - _level(wq.hit_pos)
			d.y = 0.0
			if d.length() > 0.001:
				off += d.normalized()
	var offs: Array[Vector3] = [Vector3.ZERO]
	if off.length() > 0.1:
		for m: float in [0.11, 0.22, 0.38, 0.55]:
			offs.append(off.normalized() * m)
	var lies := PackedVector3Array()
	var heavy := 0.0
	var back_y := (q[RiderRig.HIPS] * Vector3.UP * 0.4 + q[RiderRig.UCHEST] * Vector3.UP * 0.6).y
	for l: Array in LIE:
		lies.append(q[l[0]] * (l[1] as Vector3))
		heavy += float(l[2])
	for c: Dictionary in _getups:
		var here: Array = []
		var rows: Array[PackedVector3Array] = c.lie
		for f2 in rows.size():
			var f := f2 * 2
			var row := rows[f2]
			var sn := 0.0
			var cs := 0.0
			var hi := 0.0
			for j in lies.size():
				var a := row[j]
				var b := lies[j]
				sn += a.z * b.x - a.x * b.z
				cs += a.x * b.x + a.z * b.z
				hi += a.y * b.y
			var yaw := atan2(sn, cs)
			# (what each of them is off, turned round so far that all of it is least)
			var cost := heavy - hi - sqrt(sn * sn + cs * cs)
			# (nor does he begin with his hips where they are not yet)
			cost += 3.0 * maxf(0.0, (c.hip as PackedVector3Array)[f].y - (hips.y - _floor) - 0.05)
			# (nor with them lower than he has them: who is on his hands and knees does not lie down to get up)
			cost += 3.0 * maxf(0.0, (hips.y - _floor) - (c.hip as PackedVector3Array)[f].y - 0.10)
			# (nor with his back up already, who lies on it)
			cost += 16.0 * maxf(0.0, float(c.up_y[f]) - back_y - 0.2)
			# (nor does he take the longer way up where there is a shorter one as good)
			here.append([cost + 5.0 * maxf(0.0, float(c.up) - f) / float(c.fps), f, yaw, cost])
		here.sort_custom(func(a, b): return a[0] < b[0])
		# the likest place, and the likest one well away from that
		var used := [here[0]]
		for h: Array in here:
			if absi(int(h[1]) - int(here[0][1])) >= 9:
				used.append(h)
				break
		for h: Array in used:
			for a: float in [0.0, 0.4, -0.4, 0.8, -0.8]:
				for o in offs.size():
					_ways.append([h[0] + absf(a) * 3.0 + o * 1.0, c, h[1], h[2] + a, offs[o], h[3] + absf(a) * 3.0 + o * 1.2])
	_ways.sort_custom(func(a, b): return a[0] < b[0])
	var most: float = _ways[0][0] + 9.0
	var keep := 0
	while keep < _ways.size() and keep < 90 and _ways[keep][0] <= most:
		keep += 1
	_ways.resize(keep)
	# (and no shin goes over through the air on its way to where the recording has it: an ankle went up 0.4 m and down again in a third of a second)
	var own := [_leg_of(q[RiderRig.HIPS], q[RiderRig.LUL], q[RiderRig.LLL], 0), _leg_of(q[RiderRig.HIPS], q[RiderRig.RUL], q[RiderRig.RLL], 1)]
	for k in mini(keep, 36):
		var w: Array = _ways[k]
		var row: Array = (w[1].q as Array)[int(w[2])]
		var yq := Quaternion(Vector3.UP, float(w[3]))
		var P1: Quaternion = yq * (row[RiderRig.HIPS] as Quaternion)
		for s in 2:
			var b := _leg_of(P1, yq * (row[RiderRig.LUL if s == 0 else RiderRig.RUL] as Quaternion), yq * (row[RiderRig.LLL if s == 0 else RiderRig.RLL] as Quaternion), s)
			var a: Dictionary = own[s]
			var L1: float = rig.len_ul[s]
			var L2: float = rig.len_ll[s]
			var ends := maxf(a.d1.y * L1 + a.d2.y * L2, b.d1.y * L1 + b.d2.y * L2)
			var over := 0.0
			for u: float in [0.3, 0.5, 0.7]:
				var d1 := _between(a.d1, b.d1, u)
				var P: Quaternion = (q[RiderRig.HIPS] as Quaternion).slerp(P1, u)
				var ax := P * _hinge(P.inverse() * d1, lerpf(a.phi, float(a.phi) + wrapf(float(b.phi) - float(a.phi), -PI, PI), u))
				over = maxf(over, d1.y * L1 + d1.rotated(ax, lerpf(a.flex, b.flex, u)).y * L2 - ends)
			w[0] += 24.0 * maxf(0.0, over - 0.06)
	_ways.sort_custom(func(a, b): return a[0] < b[0])


func _rise_w(at: float) -> float:
	var w := clampf(at / _rise_in, 0.0, 1.0)
	return w * w * w * (w * (w * 6.0 - 15.0) + 10.0)


## The body this far into getting up: the falling body `q`, `hips`, taken over by the recording.
func _rise_pose(at: float, q: Array[Quaternion], hips: Vector3) -> Vector3:
	var qs: Array = _clip.q
	var hip: PackedVector3Array = _clip.hip
	var f := clampf(_clip_f + _clip_s(at) * float(_clip.fps) * _clip_rate, 0.0, minf(_clip_end, qs.size() - 1.001))
	var i := int(f)
	var u := f - i
	var w := _rise_w(at)
	if at < 0.40 and _lag_q.size() == q.size():
		var late := 1.0 - smoothstep(0.0, 0.40, at)
		for b in q.size():
			q[b] = (Quaternion.IDENTITY.slerp(_lag_q[b], late) * q[b]).normalized()
	var leans := _tilt != Quaternion.IDENTITY
	if leans:
		var back := _tilt.inverse()
		for b in q.size():
			q[b] = (back * q[b]).normalized()
		hips = _level(hips)
	# joint by joint, and never the other way round from one frame to the next
	var first := _qa.size() != q.size()
	if first:
		_qa.resize(q.size())
		_qc.resize(q.size())
	var rag := q.duplicate()
	var clip: Array[Quaternion] = []
	clip.resize(q.size())
	for b in q.size():
		clip[b] = _clip_yaw * (qs[i][b] as Quaternion).slerp(qs[i + 1][b], u)
	for b in q.size():
		var p: int = rig.parent[b]
		var ra: Quaternion = rag[b]
		var rc: Quaternion = clip[b]
		if p >= 0:
			ra = (rag[p] as Quaternion).inverse() * ra
			rc = clip[p].inverse() * rc
		if first:
			if ra.dot(rc) < 0.0:
				rc = -rc
		else:
			if ra.dot(_qa[b]) < 0.0:
				ra = -ra
			if rc.dot(_qc[b]) < 0.0:
				rc = -rc
		_qa[b] = ra
		_qc[b] = rc
		var m := rc if w >= 1.0 else ra.slerpni(rc, w)
		q[b] = (q[p] * m).normalized() if p >= 0 else m.normalized()
	var h0 := hip[int(_clip_f)]
	var hh := hip[i].lerp(hip[i + 1], u)
	var h := _clip_at + _clip_yaw * Vector3(hh.x - h0.x, 0, hh.z - h0.z)
	h.y = _floor + hh.y
	var h_clip := h
	h = hips.lerp(h, w)
	if w < 1.0:
		# (his legs before the rest of him: they lie like the recording's while it still lies there, and go with it)
		var wl := clampf(at / _legs_t, 0.0, 1.0)
		_rise_legs(q, rag, clip, hips, h_clip, h, wl * wl * wl * (wl * (wl * 6.0 - 15.0) + 10.0))
	if not leans:
		return h
	# on a slope he lies as it leans and stands as men stand, and his feet stay where they are
	_hips_full = _lean_back(h)
	_stand = _tilt.slerp(Quaternion.IDENTITY, 0.75 * smoothstep(0.40, 0.80, (h.y - _floor) / _leg)).normalized()
	var mid := Vector3.ZERO
	for s in 2:
		var ul := RiderRig.LUL if s == 0 else RiderRig.RUL
		var ll := RiderRig.LLL if s == 0 else RiderRig.RLL
		var ft := RiderRig.LF if s == 0 else RiderRig.RF
		mid += q[RiderRig.HIPS] * (rig.rest_g[ul].origin - rig.rest_g[RiderRig.HIPS].origin) + q[ul] * (rig.rest_g[ll].origin - rig.rest_g[ul].origin) + q[ll] * (rig.rest_g[ft].origin - rig.rest_g[ll].origin)
	mid = h + mid * 0.5
	mid.y = _floor
	for b in q.size():
		q[b] = (_stand * q[b]).normalized()
	return _lean_back(mid) + _stand * (h - mid)


## The legs of one who gets up, between how they lie and how the recording has them: a thigh goes round in the level and up or down by itself, the knee bends
## and opens, and which way it bends goes from the one to the other. (Joint by joint a thigh that lies flat and one that is drawn up have between them one
## that is in the ground, and brought out of that it went up behind him and over: 500 to 1300 degrees a second in eleven of twelve falls; people's go at 380.)
func _rise_legs(q: Array[Quaternion], rag: Array[Quaternion], clip: Array[Quaternion], h_rag: Vector3, h_clip: Vector3, h: Vector3, w: float) -> void:
	for s in 2:
		var ul := RiderRig.LUL if s == 0 else RiderRig.RUL
		var ll := RiderRig.LLL if s == 0 else RiderRig.RLL
		var ft := RiderRig.LF if s == 0 else RiderRig.RF
		var to := RiderRig.LT if s == 0 else RiderRig.RT
		var o: Vector3 = rig.rest_g[ul].origin - rig.rest_g[RiderRig.HIPS].origin
		var t1: Vector3 = rig.rest_g[ll].origin - rig.rest_g[ul].origin
		var t2: Vector3 = rig.rest_g[ft].origin - rig.rest_g[ll].origin
		var m_ft := ((q[ll] as Quaternion).inverse() * q[ft]).normalized()
		var m_to := ((q[ft] as Quaternion).inverse() * q[to]).normalized()
		var a := _leg_is(rag, ul, ll, t1, t2)
		var b := _leg_is(clip, ul, ll, t1, t2)
		var d1 := _between(a.d1, b.d1, w)
		var P: Quaternion = q[RiderRig.HIPS]
		var H: Vector3 = h + P * o
		# (no knee deeper than it is at the one end and the other)
		var low := lerpf(h_rag.y + ((rag[RiderRig.HIPS] * o) + (a.d1 as Vector3) * t1.length()).y, h_clip.y + ((clip[RiderRig.HIPS] * o) + (b.d1 as Vector3) * t1.length()).y, w) - 0.01
		if H.y + d1.y * t1.length() < low:
			var up_ := clampf((low - H.y) / t1.length(), -0.999, 0.999)
			var fl := Vector3(d1.x, 0, d1.z)
			if fl.length() > 0.02:
				d1 = (fl.normalized() * sqrt(1.0 - up_ * up_) + Vector3.UP * up_).normalized()
		var phi := lerpf(a.phi, float(a.phi) + wrapf(float(b.phi) - float(a.phi), -PI, PI), w)
		var ax := P * _hinge(P.inverse() * d1, phi)
		var d2 := d1.rotated(ax, lerpf(a.flex, b.flex, w))
		# (nor an ankle: the shin turns up about the knee)
		var k2 := H + d1 * t1.length()
		var deep := lerpf(h_rag.y + ((rag[RiderRig.HIPS] * o) + (a.d1 as Vector3) * t1.length() + (a.d2 as Vector3) * t2.length()).y, h_clip.y + ((clip[RiderRig.HIPS] * o) + (b.d1 as Vector3) * t1.length() + (b.d2 as Vector3) * t2.length()).y, w) - 0.01
		if k2.y + d2.y * t2.length() < deep:
			var fl2 := Vector3(d2.x, 0, d2.z)
			var up2 := clampf((deep - k2.y) / t2.length(), -0.999, 0.999)
			if fl2.length() > 0.05:
				d2 = (fl2.normalized() * sqrt(1.0 - up2 * up2) + Vector3.UP * up2).normalized()
		q[ul] = (Quaternion(d1, lerp_angle(a.t1, b.t1, w)) * _leg_q(d1, ax, t1)).normalized()
		q[ll] = (Quaternion(d2, lerp_angle(a.t2, b.t2, w)) * _leg_q(d2, ax, t2)).normalized()
		q[ft] = (q[ll] * m_ft).normalized()
		q[to] = (q[ft] * m_to).normalized()


## A leg: which way thigh and shin point, how far the knee is bent and which way (against the hips: how far round the thigh from where a leg that swings
## straight there would have it), and how far thigh and shin are turned about themselves beside that.
func _leg_is(b: Array[Quaternion], ul: int, ll: int, t1: Vector3, t2: Vector3) -> Dictionary:
	var qu := b[ul]
	var ql := b[ll]
	return _leg_turned(b[RiderRig.HIPS], qu, ql, t1, t2)


func _leg_of(P: Quaternion, qu: Quaternion, ql: Quaternion, s: int) -> Dictionary:
	var ul := RiderRig.LUL if s == 0 else RiderRig.RUL
	var ll := RiderRig.LLL if s == 0 else RiderRig.RLL
	var ft := RiderRig.LF if s == 0 else RiderRig.RF
	return _leg_turned(P, qu, ql, rig.rest_g[ll].origin - rig.rest_g[ul].origin, rig.rest_g[ft].origin - rig.rest_g[ll].origin)


func _leg_turned(P: Quaternion, qu: Quaternion, ql: Quaternion, t1: Vector3, t2: Vector3) -> Dictionary:
	var d1 := (qu * t1).normalized()
	var d2 := (ql * t2).normalized()
	var flex := d1.angle_to(d2)
	var x := qu * Vector3.RIGHT
	x = (x - d1 * x.dot(d1)).normalized()
	var c := d1.cross(d2)
	var sure := smoothstep(0.14, 0.45, flex)
	var ax := (x * (1.0 - sure) + c.normalized() * sure) if c.length() > 0.001 else x
	if ax.length() < 0.2:
		ax = c
	ax = (ax - d1 * ax.dot(d1)).normalized()
	var dl := P.inverse() * d1
	var zero := _hinge(dl, 0.0)
	return {"d1": d1, "d2": d2, "flex": flex, "phi": zero.signed_angle_to(P.inverse() * ax, dl), "t1": _twist_of(qu, _leg_q(d1, ax, t1), d1), "t2": _twist_of(ql, _leg_q(d2, ax, t2), d2)}


## What a knee turns about (against the hips), when the thigh points along `d` and is turned by `phi` about itself.
static func _hinge(d: Vector3, phi: float) -> Vector3:
	var r := RiderRig._arc(Vector3.DOWN, d)
	return (Quaternion(d, phi) * (Quaternion(r) * Vector3.RIGHT)).normalized()


## From one way of pointing to another: round in the level, and up or down.
static func _between(a: Vector3, b: Vector3, w: float) -> Vector3:
	var fa := Vector2(a.x, a.z)
	var fb := Vector2(b.x, b.z)
	var za := atan2(a.x, a.z) if fa.length() > 0.12 else atan2(b.x, b.z)
	var zb := atan2(b.x, b.z) if fb.length() > 0.12 else za
	var z := lerp_angle(za, zb, w)
	var e := lerpf(asin(clampf(a.y, -1.0, 1.0)), asin(clampf(b.y, -1.0, 1.0)), w)
	var d := Vector3(sin(z) * cos(e), sin(e), cos(z) * cos(e))
	# (one that points down or up is not turned for nothing)
	var s := a.slerp(b, w) if a.dot(b) > -0.98 else d
	return d.slerp(s, 1.0 - smoothstep(0.12, 0.35, minf(fa.length(), fb.length()))).normalized()


## A thigh or a shin that points along `d`, its knee turning about `ax`, turned from the T-pose, where it points along `rest` and the knee turns about x.
static func _leg_q(d: Vector3, ax: Vector3, rest: Vector3) -> Quaternion:
	return (Afoot._bone(d, ax) * Afoot._bone(rest, Vector3.RIGHT).inverse()).normalized()


## ... and how far `q` is turned about `d` from that (radians).
static func _twist_of(q: Quaternion, from: Quaternion, d: Vector3) -> float:
	var r := (q * from.inverse()).normalized()
	return wrapf(2.0 * atan2(Vector3(r.x, r.y, r.z).dot(d.normalized()), r.w), -PI, PI)


const PALM := 0.055              # a wrist is as high over what its palm lies on
var _palm := [0.0, 0.0]


## Feet and hands that are down are drawn on the ground that is there: on a slope where they would be if he leaned with it, and a little
## higher or lower where it is not one plane.
func _plant(hips: Vector3) -> void:
	var leans := _tilt != Quaternion.IDENTITY
	var back := (_tilt * _stand.inverse()).normalized() if leans else Quaternion.IDENTITY
	if not leans:
		_hips_full = hips
	var un := _tilt * Vector3.UP
	var g := rig.g
	for s in 2:
		for leg: bool in [true, false]:
			var e := s + (0 if leg else 2)
			var up_ := (RiderRig.LUL if s == 0 else RiderRig.RUL) if leg else (RiderRig.LUA if s == 0 else RiderRig.RUA)
			var lo_ := (RiderRig.LLL if s == 0 else RiderRig.RLL) if leg else (RiderRig.LLA if s == 0 else RiderRig.RLA)
			var end := (RiderRig.LF if s == 0 else RiderRig.RF) if leg else (RiderRig.LH if s == 0 else RiderRig.RH)
			var full := _hips_full + back * g[end].origin - hips
			var p := hips + full
			var high := (p - _foot).dot(un)
			var w := 1.0 - (smoothstep(0.12, 0.32, high) if leg else smoothstep(0.06, 0.18, high))
			var off := 0.0
			if w > 0.0 and wq.ray(p + un * 0.30, p - un * (maxf(high, 0.0) + 0.16)) and wq.hit_n.dot(un) > 0.7:
				off = clampf((wq.hit_pos - _foot).dot(un), -0.13, 0.15)
			_uneven[e] = move_toward(_uneven[e], off if absf(off) > 0.006 else 0.0, 0.9 * _pic)
			# (a hand he leans on is on the ground, whatever the length of the arms that were recorded: the palm, not the air over it)
			if not leg:
				var down := maxf(0.0, high - PALM) * smoothstep(0.17, 0.11, high) * smoothstep(0.75, 0.55, (hips - _foot).dot(un)) * smoothstep(0.1, 0.4, rise_t)
				_palm[s] = move_toward(_palm[s], down, 1.3 * _pic)
				if _palm[s] > 0.002:
					w = 1.0
			if w <= 0.0 or not leans and absf(_uneven[e]) < 0.002 and (leg or _palm[s] <= 0.002):
				continue
			full += un * (_uneven[e] - (0.0 if leg else float(_palm[s])))
			var a := g[up_].origin
			var b := g[lo_].origin
			var l1 := a.distance_to(b)
			var l2 := b.distance_to(g[end].origin)
			var v := g[end].origin.lerp(full, w) - a
			var d := clampf(v.length(), absf(l1 - l2) + 0.03, (l1 + l2) * 0.9995)
			var n := v.normalized()
			var pole := b - a
			pole -= n * pole.dot(n)
			if pole.length() < 0.004:
				continue
			var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
			var was := g[end]
			_turn_arm(up_, lo_, end, a + n * (l1 * ca) + pole.normalized() * (l1 * sqrt(1.0 - ca * ca)), a + n * d)
			g[end].basis = Basis(Quaternion.IDENTITY.slerp(back, w)) * was.basis
			if leg:
				var toe := RiderRig.LT if s == 0 else RiderRig.RT
				var R := g[end].basis * was.basis.inverse()
				g[toe] = Transform3D(R * g[toe].basis, g[end].origin + R * (g[toe].origin - was.origin))


## Hands and elbows are kept on the floor, not under it: the elbow bends, then the arm lifts.
func _hands_up(floor_y: float, w: float) -> void:
	for s in 2:
		var lo_all := floor_y + 0.045 + minf(0.0, _uneven[2 + s])
		var ua := RiderRig.LUA if s == 0 else RiderRig.RUA
		var la := RiderRig.LLA if s == 0 else RiderRig.RLA
		var ha := RiderRig.LH if s == 0 else RiderRig.RH
		var sh := rig.g[ua].origin
		var el := rig.g[la].origin
		var wr := rig.g[ha].origin
		var lo := lerpf(minf(lo_all, minf(el.y, wr.y)), lo_all, w)
		if wr.y < lo:
			var a1: float = rig.len_ua[s]
			var a2: float = rig.len_la[s]
			var dv := Vector3(wr.x, lo, wr.z) - sh
			var dl := clampf(dv.length(), absf(a1 - a2) + 0.06, (a1 + a2) * 0.999)
			var dn := dv.normalized()
			var out := rig.g[RiderRig.UCHEST].basis.orthonormalized() * Vector3(0.5 * (1.0 if s == 0 else -1.0), 0.3, -0.4)
			var pole := (el - sh) + out * 0.05
			pole = (pole - dn * pole.dot(dn)).normalized()
			var ca := clampf((a1 * a1 + dl * dl - a2 * a2) / (2.0 * a1 * dl), -1.0, 1.0)
			_turn_arm(ua, la, ha, sh + dn * (a1 * ca) + pole * (a1 * sqrt(maxf(0.0, 1.0 - ca * ca))), sh + dn * dl)
			el = rig.g[la].origin
			wr = rig.g[ha].origin
		var lift := 0.0
		for q: Vector3 in [el, wr]:
			var v := q - sh
			var L := maxf(v.length(), 0.05)
			lift = maxf(lift, asin(clampf((lo - sh.y) / L, -1.0, 1.0)) - asin(clampf(v.y / L, -1.0, 1.0)))
		if lift > 0.002:
			var h := Vector3(wr.x - sh.x, 0, wr.z - sh.z) * 0.6 + Vector3(el.x - sh.x, 0, el.z - sh.z)
			if h.length() > 0.02:
				var r := Basis(h.normalized().cross(Vector3.UP), lift)
				_turn_arm(ua, la, ha, sh + r * (el - sh), sh + r * (wr - sh))


## Knees and ankles too: the thigh lifts until the knee is on the floor, then the shin.
func _legs_up(floor_y: float, w: float) -> void:
	for s in 2:
		var ul := RiderRig.LUL if s == 0 else RiderRig.RUL
		var ll := RiderRig.LLL if s == 0 else RiderRig.RLL
		var ft := RiderRig.LF if s == 0 else RiderRig.RF
		var to := RiderRig.LT if s == 0 else RiderRig.RT
		var lo := floor_y + 0.050 + minf(0.0, _uneven[s])
		var kn := rig.g[ll].origin
		var an := rig.g[ft].origin
		lo = lerpf(minf(lo, minf(kn.y, an.y)), lo, w)
		if kn.y < lo:
			_lift_leg(ul, kn, lo, [ul, ll, ft, to])
		an = rig.g[ft].origin
		if an.y < lo:
			_lift_leg(ll, an, lo, [ll, ft, to])


## Turns everything from this joint on about it, upwards, until `end` is at height `lo`.
func _lift_leg(joint: int, end: Vector3, lo: float, chain: Array) -> void:
	var at := rig.g[joint].origin
	var v := end - at
	var flat := Vector3(v.x, 0, v.z)
	if flat.length() < 0.02:
		return
	var L := v.length()
	var a := asin(clampf((lo - at.y) / L, -1.0, 1.0)) - asin(clampf(v.y / L, -1.0, 1.0))
	if a <= 0.0:
		return
	var r := Basis(flat.normalized().cross(Vector3.UP), a)
	for c: int in chain:
		rig.g[c] = Transform3D(r * rig.g[c].basis, at + r * (rig.g[c].origin - at))


## No arm or leg turns faster than one can (degrees a second): as he is to be drawn, and once he has been taken out of what he would be in
## (then no hand and no foot does either).
const LIMBS12 := [RiderRig.LUA, RiderRig.LLA, RiderRig.LH, RiderRig.RUA, RiderRig.RLA, RiderRig.RH, RiderRig.LUL, RiderRig.LLL, RiderRig.LF, RiderRig.RUL, RiderRig.RLL, RiderRig.RF]


func _calm(which: int, at: float, most_arm: float, most_leg: float, most_end: float) -> void:
	var dt := clampf(at - _arm_t[which], 0.0, 0.05)
	var _arm_q := _arm_q0 if which == 0 else _arm_q1
	var fresh := _arm_q.size() != 12
	if fresh:
		_arm_q.resize(12)
	if fresh or _arm_w.size() != 12:
		_arm_w.resize(12)
		_arm_w.fill(Vector3.ZERO)
	for s in 4:
		var arm := s < 2
		var left := s % 2 == 0
		var up_ := (RiderRig.LUA if left else RiderRig.RUA) if arm else (RiderRig.LUL if left else RiderRig.RUL)
		var lo_ := (RiderRig.LLA if left else RiderRig.RLA) if arm else (RiderRig.LLL if left else RiderRig.RLL)
		var end := (RiderRig.LH if left else RiderRig.RH) if arm else (RiderRig.LF if left else RiderRig.RF)
		var chain := [up_, lo_, end]
		if not arm:
			chain.append(RiderRig.LT if left else RiderRig.RT)
		for k in 2 + which:
			var b: int = chain[k]
			var most := deg_to_rad(most_end if k == 2 else (most_arm if arm else most_leg)) * dt
			var q := rig.g[b].basis.orthonormalized().get_rotation_quaternion()
			if not fresh:
				var last: Quaternion = _arm_q[s * 3 + k]
				var a := q.angle_to(last)
				if not rising:
					most = _no_chatter(_arm_w, s * 3 + k, last, q, _last_of_it(a) * (1.0 + (4.0 * float(_high[s]) if arm else 0.0)) * dt)
				if a > most:
					var to := last.slerp(q, most / a)
					var r := Basis(to * q.inverse())
					var at_p := rig.g[b].origin
					for j in range(k, chain.size()):
						# (which way a hand is turned is its own matter)
						var own: bool = which == 1 and k < 2 and j == 2 and arm
						var c: int = chain[j]
						rig.g[c] = Transform3D(rig.g[c].basis if own else r * rig.g[c].basis, at_p + r * (rig.g[c].origin - at_p))
					q = to
			if not rising and not fresh:
				_arm_w[s * 3 + k] = RiderAnimator._log((q * (_arm_q[s * 3 + k] as Quaternion).inverse()).normalized())
			_arm_q[s * 3 + k] = q
			if k == 2 and _end_r.has(b):
				_end_r[b] = (anim.global_transform.basis.get_rotation_quaternion() * q).normalized()
	_arm_t[which] = at


func _turn_arm(ua: int, la: int, ha: int, e2: Vector3, w2: Vector3) -> void:
	var sh := rig.g[ua].origin
	var el := rig.g[la].origin
	var wr := rig.g[ha].origin
	var r1 := Basis(RiderRig._arc((el - sh).normalized(), (e2 - sh).normalized()))
	rig.g[ua].basis = r1 * rig.g[ua].basis
	var r2 := Basis(RiderRig._arc((r1 * (wr - el)).normalized(), (w2 - e2).normalized()))
	rig.g[la] = Transform3D(r2 * r1 * rig.g[la].basis, e2)
	rig.g[ha] = Transform3D(r2 * r1 * rig.g[ha].basis, w2)


const LATE := 3.4                # who is not on his way up so long after the blow is put back on his board soon
const RISE_IN := 0.60
const UP_FROM := 0.90            # the steepest ground a man gets up on as if it were level (26 degrees)


## ... longer the less it is like the way he lies: so long that the trunk, on its way into it and with what it does itself, never turns faster than trunks do
## (the quickest tenth of a second of it). `q`: the way he lies now.
func _in_for(way: Array, q: Array[Quaternion], rate := 1.12, from := 0.0) -> float:
	var secs := maxf(clampf(0.48 + 0.050 * float(way[5]) + 0.12 * acting, 0.55, 1.10), from)
	var h0_: Quaternion = q[RiderRig.HIPS]
	var best := secs
	var least := 99.0
	var lies := (h0_ * (Vector3.UP * 0.4 + (h0_.inverse() * q[RiderRig.UCHEST]) * Vector3.UP * 0.6)).normalized().y < 0.45
	_in_ok = false
	var c: Dictionary = way[1]
	var qs: Array = c.q
	var f0 := int(way[2])
	var yaw := Quaternion(Vector3.UP, float(way[3]))
	var h0: Quaternion = q[RiderRig.HIPS]
	var c0 := (h0.inverse() * q[RiderRig.UCHEST]).normalized()
	var bend: Array[Quaternion] = c.bend
	# (as far as they go, whatever time they are given)
	var to_h: Array[Quaternion] = []
	var to_c: Array[Quaternion] = []
	var lean := PackedFloat32Array()
	for k in 48:
		var fi := mini(f0 + int(_clip_s(k / 30.0) * float(c.fps) * rate), qs.size() - 1)
		to_h.append(yaw * (qs[fi][RiderRig.HIPS] as Quaternion))
		to_c.append(bend[fi])
		lean.append((c.hip as PackedVector3Array)[fi].y / _leg)
	var were := PackedVector3Array()
	were.resize(48)
	while secs < 1.06 or secs == best:
		var most := 0.0
		for k in mini(int(secs * 30.0) + 3, 48):
			var w := clampf(k / 30.0 / secs, 0.0, 1.0)
			w = w * w * w * (w * (w * 6.0 - 15.0) + 10.0)
			var d := (h0.slerp(to_h[k], w) * (Vector3.UP * 0.4 + c0.slerp(to_c[k], w) * Vector3.UP * 0.6)).normalized()
			if _tilt != Quaternion.IDENTITY:
				# (on a slope he lies as it leans and stands as men stand: that is on top of it)
				d = _tilt.slerp(Quaternion.IDENTITY, 0.75 * smoothstep(0.40, 0.80, lean[k] * w)) * d
			were[k] = d
			if k >= 3:
				most = maxf(most, were[k - 3].angle_to(d))
				# (nobody sits up in less than 0.6 s)
				if lies and d.y > 0.75 and k < 19:
					most = maxf(most, 0.36)
				if most >= least:
					break
		# (no slower than it has to be: given a second and a half, one who lay on his back sat up out of it at 250 degrees a second, the recording at 170)
		if most < least:
			least = most
			best = secs
		if most < 0.340:
			_in_ok = true
			break
		secs += 0.1
	return minf(best, 1.5)


var _in_ok := false              # ... and there is such a time


var _da0 := PackedVector3Array()  # where his ankles were drawn in the last two pictures of getting up
var _da1 := PackedVector3Array()
var _pic_frac := 1.0             # where between two ticks he was drawn last, and how long ago that is
var _pic_since := 0.0
var _clip_lag := 0.15            # s: how long the recording waits for his legs to be where it has them


var _legs_t := 0.4               # ... which takes them that long

## How far round thighs and shins have to go from how he lies to how the recording begins (rad).
func _legs_off(way: Array, q: Array[Quaternion]) -> float:
	var row: Array = (way[1].q as Array)[int(way[2])]
	var yaw := Quaternion(Vector3.UP, float(way[3]))
	var most := 0.0
	for b: int in [RiderRig.LUL, RiderRig.RUL, RiderRig.LLL, RiderRig.RLL]:
		most = maxf(most, (q[b] * Vector3.DOWN).angle_to(yaw * ((row[b] as Quaternion) * Vector3.DOWN)) * (1.0 if b == RiderRig.LUL or b == RiderRig.RUL else 0.7))
	return most


## Seconds of the recording so far (warp): it takes a man a moment to begin, and who is not hurt is on his feet sooner once he sits.
func _clip_s(at: float) -> float:
	return at - _clip_lag * (1.0 - exp(-maxf(at, 0.0) / _clip_lag)) + _hurry * maxf(0.0, at - 1.3 - 0.3 * (1.0 - exp(-maxf(at - 1.3, 0.0) / 0.3))) if _waits() else at


## Does the simulation wait until he is up? (One that knows nothing of it has him back on his board at DOWN_T.)
func _waits() -> bool:
	return sim.get("waits") == true


## How long he lies there: longer after a harder fall.
func lie_for() -> float:
	return lerpf(0.31, 0.36, clampf((hard - 2.4) / 2.2, 0.0, 1.0))


## His chest is over his hips, more or less: there is a way he faces.
func _trunk_up() -> bool:
	return _dq1.size() > RiderRig.UCHEST and (_dq1[RiderRig.UCHEST] * Vector3.UP).y > 0.6


## The way his trunk goes as he gets up, `at` this far into it: the falling body, taken over by the recording (as `_in_for` looks at it before).
func _trunk_dir(at: float) -> Vector3:
	var qs: Array = _clip.q
	var f := clampf(_clip_f + _clip_s(at) * float(_clip.fps) * _clip_rate, 0.0, minf(_clip_end, qs.size() - 1.001))
	var i := int(f)
	var bend: Array[Quaternion] = _clip.bend
	var j := mini(i + 1, bend.size() - 1)
	var h := _tilt.inverse() * _p1[PELVIS].basis.get_rotation_quaternion()
	var c := (h.inverse() * _tilt.inverse() * _p1[CHEST].basis.get_rotation_quaternion()).normalized()
	var w := _rise_w(at)
	var to_h: Quaternion = _clip_yaw * (qs[i][RiderRig.HIPS] as Quaternion).slerp(qs[i + 1][RiderRig.HIPS], f - i)
	var d := (h.slerp(to_h, w) * (Vector3.UP * 0.4 + c.slerp((bend[i] as Quaternion).slerp(bend[j], f - i), w) * Vector3.UP * 0.6)).normalized()
	if _tilt != Quaternion.IDENTITY:
		var lean: float = (_clip.hip as PackedVector3Array)[i].y / _leg
		d = _tilt.slerp(Quaternion.IDENTITY, 0.75 * smoothstep(0.40, 0.80, lean * w)) * d
	return d


const TRUNK_MOST := 3.35          # rad/s: the recording and the body it takes over from turn the trunk no faster than that (people getting up: 150 degrees a second, 215 at most)

## So much of the time that passes is his: less while the trunk would be turned up faster than people turn it.
func _trunk_gov(dt: float) -> float:
	if rise_t > 1.4:
		return 1.0
	var d := _trunk_dir(rise_t)
	var g := 1.0
	var rate := d.angle_to(_trunk_dir(rise_t + dt)) / dt
	if rate > TRUNK_MOST:
		g = maxf(TRUNK_MOST / rate, 0.5)
	# (nor does one who lay there sit up in less than 0.6 s)
	if _rise_lies and _rise_s < 0.62:
		g = minf(g, lerpf(1.0, 0.50, smoothstep(0.35, 0.70, d.y)))
	return g


## Is he up again, or is there no getting up from where he is?
func is_up() -> bool:
	if not active or hold:
		return false
	if walk != null:
		return _on or _mode == "up" and _up_t > 0.12 or _mode_t > 4.0
	if rising:
		if not _sent.is_empty() and not _asked and float(_sent.t) < float(_sent.T) + 0.05:
			return false
		if _fetch_i >= 0 and not _asked:
			return false
		# (on his feet, and his board is not where he is on it soon: he is put on it as he comes up)
		if _hop.is_empty() and _got.is_empty() and _hop_soon.is_empty() and (_asked and _shown.y - _floor > ON_FEET or t > UP_BY and _rise_w(rise_t) >= 0.8 and _trunk_up()):
			return true
		return _clip_f + _clip_s(rise_t) * float(_clip.fps) * _clip_rate >= float(_clip_end)
	if _wet[PELVIS] == 1:
		return t > 1.9
	var p := _p1[PELVIS].origin
	if t > 4.8 or t > LATE + 0.9 and _lie > 0.5 and _weary > 0.5:
		return true                  # (he slides or rolls about for too long: a run is two minutes)
	if _aloft_t > 0.3 and bodies[PELVIS].linear_velocity.y < -4.0 and not wq.ray(p, p - Vector3.UP * 80.0):
		return true                  # over the edge of the place: there is nothing to come down on
	# (who finds no room to get up where he lies does not roll about for it: with his legs up a bank one was at it for three seconds)
	if stays == "room" and _rest_1 >= 0.0 and t - _rest_1 > 1.0 and slow > 0.1:
		return true
	return stays in ["room", "slope", "water"] and (still + _lain > lie_for() + 0.3 or _weary > 2.6) and (stays != "room" or (_gathers >= 2 or t > LATE - 1.2) and still > 0.3 or _sit >= 0.5)


## He lies there, gets his breath back, and it hurts: he draws up his legs, holds what took the blow, rolls his head. More after a hard one, and
## before he gets up he is done with it.
func _hurting(dt: float) -> void:
	var much := clampf((_hurt_v - 1.4) / 2.2, 0.0, 1.0)
	_ache = move_toward(_ache, lerpf(0.35, 1.0, much), dt / 0.2)
	_puff = move_toward(_puff, (0.45 + 0.55 * much) * _lie * (1.0 - _wet[PELVIS]), dt / 0.35)
	_breath += dt * TAU * lerpf(0.75, 1.25, much) * (1.0 if _lie > 0.5 else 0.0)
	var can := not hold and still > 0.06 and _gather_t <= 0.0 and _wet[PELVIS] == 0 and not rising and _hurt >= 0 and _loft < 0.1
	_act_t = _act_t + dt if can else maxf(0.0, _act_t - dt * 2.0)
	var to := 0.0
	if can and _act_t > 0.15 + 0.08 * much:
		# (a moment of nothing first; on a slope he would slide on, and between things there is no room for it)
		if acting <= 0.0:
			_cramped = _sloped
			for j in 8:
				var e := Vector3.FORWARD.rotated(Vector3.UP, TAU * j / 8.0)
				for b: int in [PELVIS, CHEST]:
					var o := _p1[b].origin + Vector3.UP * 0.10
					_cramped = _cramped or wq.ray(o, o + e * 0.75) or not wq.ray(o + e * 0.6, o + e * 0.6 - Vector3.UP * 0.5)
		to = 0.0 if _cramped or _sloped else 1.0
	if acting <= 0.0 and to > 0.0:
		_acted = 0.0
		_act_q.clear()
		for i in N:
			_act_q.append(Quaternion.IDENTITY if PARENT[i] < 0 else (_p1[PARENT[i]].basis.get_rotation_quaternion().inverse() * _p1[i].basis.get_rotation_quaternion()).normalized())
	_acted += dt
	acting = move_toward(acting, to, dt / (0.32 if to > acting else 0.35))


## Where the hand `s` goes because it hurts, in the world; INF: nowhere.
func _ouch(s: int, cx: Transform3D, px: Transform3D) -> Vector3:
	var sg := 1.0 - 2.0 * s
	var left := 1.0 if _hurt_at.x >= 0.0 else -1.0          # (which side of the trunk took it)
	match _hurt:
		PELVIS:
			# the hip, with the hand on that side; the other on the ground before him
			# (if that side is uppermost, lower down before him)
			var up_ := smoothstep(0.35, 0.75, px.basis.x.y * sg)
			return px * Vector3(sg * lerpf(0.15, 0.04, up_), lerpf(0.0, -0.02, up_), lerpf(-0.05, 0.14, up_)) if sg == left else Vector3.INF
		CHEST:
			var up_ := smoothstep(0.35, 0.75, cx.basis.x.y * sg)
			return cx * Vector3(sg * lerpf(0.13, 0.03, up_), -0.16, lerpf(0.08, 0.14, up_)) if sg == left else cx * Vector3(sg * 0.06, -0.24, 0.11)
		HEAD:
			return _p1[HEAD] * Vector3(sg * 0.11, 0.05, 0.03)
		LUA, LLA, RUA, RLA:
			var t := 0 if _hurt <= LLA else 1
			var o := 2 * t
			if s == t:
				# that arm is held against him
				return cx * Vector3(sg * 0.08, -0.28, 0.10)
			var elbow := _p1[LLA + o] * (_joint_tp[LLA + o] - _centre_tp[LLA + o])
			return elbow if _hurt == LLA or _hurt == RLA else elbow.lerp(cx * (_joint_tp[LUA + o] - _centre_tp[CHEST]), 0.75)
		_:
			var t := 0 if _hurt <= LFT else 1
			var o := 3 * t
			var knee := _p1[LLL + o] * (_joint_tp[LLL + o] - _centre_tp[LLL + o])
			var sh := cx * (_joint_tp[LUA + 2 * s] - _centre_tp[CHEST])
			var hip_ := _p1[LUL + o] * (_joint_tp[LUL + o] - _centre_tp[LUL + o])
			knee = hip_.lerp(knee, 0.68) + px.basis * Vector3(sg * 0.07, 0.02, 0.05)
			# (if he can reach it; nearer the hip if not)
			return knee if sh.distance_to(knee) < 0.56 else (sh + (px * Vector3(sg * 0.12, -0.10, 0.10) - sh).limit_length(0.5) if s == t else Vector3.INF)


## So long it takes him to go so far: what is further off he runs to.
func _way_secs(d: float) -> float:
	return minf(d, 2.4) / 2.6 + maxf(0.0, d - 2.4) / 3.2


## ... and to turn to it first (half a second more for who turns right round: what he fetched came half a second late).
func _turn_secs(looks: float, at: Vector3, to: Vector3) -> float:
	return 0.10 + 0.5 * absf(wrapf(atan2(to.x - at.x, to.z - at.z) - looks, -PI, PI)) / PI


## Is he on his feet and goes to his board?
func on_his_way() -> bool:
	return active and walk != null and not _on and _mode in ["go", "fetch", "pick"]


## Has he stepped on to his board? (Then he rolls on with it.)
func steps_on() -> bool:
	return walk != null and _on


## The ground he lies or stands on.
func lies_at() -> Vector3:
	return _inside(_under_him(_lies_where()))


## He is told to lie where there is a way to from how he is drawn: not under the thing he lies on or beside. (The prover, round 6: drawn on the rim of a planter, on a step, on a parapet,
## he was told to lie on the ground beside it, a centimetre further on, and under the rim of it.)
func _under_him(p: Vector3) -> Vector3:
	if walk != null or not p.is_finite() or _shown == Vector3.ZERO or active and not rising and _shown.distance_to(_p1[PELVIS].origin) > 0.35 or not wq.ray(_shown, p + Vector3.UP * 0.03):
		return p
	if wq.ray(_shown + Vector3.UP * 0.02, _shown - Vector3.UP * 1.6):
		return wq.hit_pos
	# (nothing there: he is in the air yet, under a thing, and what was found is the top of that)
	return _shown


## The place he is told to lie at is never outside the place: who has fallen over its border lies, as far as the simulation is told, where he went over it, and is put back inside. (The
## prover, round 5: who falls outside the place gets up outside. That was the simulation alone, which is not touched: here it is the body that says where it lies.)
func _inside(p: Vector3) -> Vector3:
	if place.is_empty() or not p.is_finite():
		return p
	if in_place(p, 0.0):
		_in_at = p
		return p
	return _in_at if _in_at.is_finite() and not in_place(p, 1.0) else p


## Is this in the place (its zones' areas, or so near one of them)?
func in_place(p: Vector3, slack: float) -> bool:
	var q := Vector2(p.x, p.z)
	for poly: PackedVector2Array in place:
		if Geometry2D.is_point_in_polygon(q, poly):
			return true
	if slack > 0.0:
		for poly: PackedVector2Array in place:
			for i in poly.size():
				if Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()]).distance_to(q) < slack:
					return true
	return false


func _lies_where() -> Vector3:
	if walk != null and _on:
		return _hop.at
	if soon_up():
		if not _put_at.is_finite():
			_put_at = _lies_now()
			_put_f = _faces_now()
			_put_base = _put_at
			_put_k = 0
		elif rising or walk != null:
			_put_better()
		return _put_at
	_put_at = Vector3.INF
	return _lies_now()


func _lies_now() -> Vector3:
	if walk != null:
		return walk.at
	# (where he is drawn: who asks to be put back while he flies over a kerb lies on the side of it that he is seen on)
	var at := _shown if rising or _shown.distance_to(_p1[PELVIS].origin) < 0.25 else _p1[PELVIS].origin
	if not wq.ray(at + Vector3.UP * 0.3, at - Vector3.UP * 1.6):
		return at
	var g := wq.hit_pos
	return g if rising else _room_by(g)


var _put_n := 0                  # ticks until it is asked again whether there is a way from where he lies to where he would be put back, ...
var _put_base := Vector3.INF     # where he said first that he would be put back, and how many places beside it have been tried
var _put_k := 0
var _put_by := Vector3.ZERO      # ... and so far beside it there is one


## Where there is room to stand beside a post or a wall that is nearer to g than that (who asks to be put back while he falls there rolled on on the far side
## of the post).
func _room_by(g: Vector3) -> Vector3:
	var q := g
	for k in 3:
		if not wq.touch_capsule(q + Vector3.UP * 0.34, q + Vector3.UP * 1.45, 0.27):
			break
		var off := Vector3(q.x - wq.hit_pos.x, 0, q.z - wq.hit_pos.z)
		var far := off.length()
		if far < 0.02 or far > 0.28:
			return g
		q += off * ((0.285 - far) / far)
	if q != g:
		if wq.touch_capsule(q + Vector3.UP * 0.34, q + Vector3.UP * 1.45, 0.26) or wq.ray(g + Vector3.UP * 0.5, q + Vector3.UP * 0.5):
			return g
		if not wq.ray(q + Vector3.UP * 0.3, q - Vector3.UP * 0.3) or absf(wq.hit_pos.y - g.y) > 0.05:
			return g
		q = wq.hit_pos
	# (he is asked to be put back at once, beside something: not round a corner that nobody could come round)
	if sim.hurried < 0.0 or not wq.touch_capsule(q + Vector3.UP * 0.34, q + Vector3.UP * 1.45, 0.62):
		return q
	_put_n -= 1
	if _put_n <= 0:
		_put_n = 10
		_put_by = Vector3.ZERO
		if not _way_on(q):
			for k in 6:
				var c := q + Vector3(0.32, 0, 0).rotated(Vector3.UP, TAU * k / 6.0)
				if wq.touch_capsule(c + Vector3.UP * 0.34, c + Vector3.UP * 1.45, 0.26) or wq.ray(q + Vector3.UP * 0.5, c + Vector3.UP * 0.5) \
						or not wq.ray(c + Vector3.UP * 0.3, c - Vector3.UP * 0.3) or absf(wq.hit_pos.y - q.y) > 0.05:
					continue
				if _way_on(c):
					_put_by = c - q
					break
	var by := q + _put_by
	if _put_by != Vector3.ZERO and (wq.touch_capsule(by + Vector3.UP * 0.34, by + Vector3.UP * 1.45, 0.24) or wq.ray(q + Vector3.UP * 0.5, by + Vector3.UP * 0.5)):
		return q
	return by


## Where he would roll on from here has been worked out, ahead, and nobody could come there from here (round a corner, through between two things): from a
## step beside it, then, if there is room for that, four at the most.
func _put_better() -> void:
	var m: Dictionary = sim._near
	if _put_k > 5 or m.is_empty() or not m.done or (m.best as Dictionary).is_empty() or ((m.key as Array)[0] as Vector3).distance_to(_put_at) > 0.002 or _ball_way(_put_at, m.best.pos):
		return
	while _put_k < 6:
		var c := _put_base + Vector3(0.32, 0, 0).rotated(Vector3.UP, TAU * _put_k / 6.0)
		_put_k += 1
		if not (wq.touch_capsule(c + Vector3.UP * 0.34, c + Vector3.UP * 1.45, 0.26) or wq.ray(_put_base + Vector3.UP * 0.5, c + Vector3.UP * 0.5)) \
				and wq.ray(c + Vector3.UP * 0.3, c - Vector3.UP * 0.3) and absf(wq.hit_pos.y - _put_base.y) < 0.05:
			_put_at = wq.hit_pos
			return
	_put_k = 9
	_put_at = _put_base


## Is there room for a head from a to b, at the height of his knees, his hips or his shoulders?
func _ball_way(a: Vector3, b: Vector3) -> bool:
	if a.distance_to(b) < 0.02:
		return true
	for h: float in [0.5, 0.95, 1.4]:
		if not wq.touch(a + Vector3.UP * h, 0.14) and wq.sweep(a + Vector3.UP * h, b - a, 0.14) > 0.99:
			return true
	return false


## Can somebody come from q to where he would be put back if he lay there: is there room for a head, at the height of his knees, his hips or his shoulders?
func _way_on(q: Vector3) -> bool:
	var to: Dictionary = sim.spot_if(q, Vector3.ZERO)
	return to.is_empty() or _ball_way(q, to.pos)


## Is he about to be put back on his board where he is, with a cut? (From then on he says the same place, to the millimetre, until he is.)
func soon_up() -> bool:
	if not active or hold or sim.stay_down or not _waits():
		return false
	if walk != null:
		return _mode == "up"
	if rising:
		if not _hop.is_empty() or not _got.is_empty() or not _hop_soon.is_empty():
			return false
		return _clip_f + _clip_s(rise_t) * float(_clip.fps) * _clip_rate > minf(float(_clip_end) - 10.0, float(_clip.up) - 7.0) and _rise_w(rise_t) >= 0.8
	return stays in ["room", "slope", "water"] and (still + _lain > lie_for() or _weary > 2.3 or stays == "room" and _rest_1 >= 0.0 and t - _rest_1 > 0.85)


## The way he faces when he is getting up: along the ground. Zero: he lies (who is put straight back on goes on the way he went).
func faces() -> Vector3:
	if walk != null and _on:
		# (what the simulation makes of it is the way he rolls)
		return (_hop.dir as Vector3).rotated(Vector3.UP, -SkaterSim.CHEST_OFF if sim.left_foot_front() else SkaterSim.CHEST_OFF)
	return _put_f if _put_at.is_finite() and soon_up() else _faces_now()


func _faces_now() -> Vector3:
	if walk != null:
		return Vector3(sin(walk.yaw), 0, cos(walk.yaw))
	if not rising or _rise_w(rise_t) < 0.8:
		return Vector3.ZERO
	var q := (anim.global_transform.basis * rig.g[RiderRig.UCHEST].basis).orthonormalized().get_rotation_quaternion() * _rest_q[RiderRig.UCHEST].inverse()
	var f := q * Vector3.BACK
	f.y = 0.0
	if f.length() > 0.8:
		return f.normalized()
	# (bent over as he comes up he looks at the ground: the way he faces when he is up)
	f = _clip_yaw * ((_clip.q[mini(int(_clip.up) + 3, (_clip.q as Array).size() - 1)][RiderRig.UCHEST] as Quaternion) * Vector3.BACK)
	f.y = 0.0
	return f.normalized() if f.length() > 0.3 else Vector3.ZERO


# ---- on foot ---------------------------------------------------------------------------------

const WALKS := 3.0               # slower than that he steps off and runs it out; hardly anybody falls at a walk
const ROLLS_OUT := 0.40          # m/s2 for every m/s (it rolls for two seconds)
const BEHIND := 0.15             # his hips behind the middle of the board as he comes on to it, and beside it: the foot that pushes is not on the deck
const BESIDE := 0.21
const ROLLS_BY := 7.4            # so long after the fall he is on his board again if he goes after it (he is on his feet long before); at 7.5 the simulation
                                 # puts him there, wherever he is (SkaterSim.WAIT_T): in the middle of the step on to it that was seen
const GOES_ON := 0.975           # the steepest ground he walks on (13 degrees)
const DOWN := 0.16               # a kerb he steps up on foot
const DOWN_ := 0.34              # ... and a ledge he steps down
const GO_SECS := 1.9              # from his feet to his board and on to it: what takes longer is cut
const GO_HASTE := 1.0            # ... if he is asked to make haste
const GO_BY := 4.6                # ... and this long after the fall at the latest
const ON_FEET := 0.72             # so high his hips are over the ground then (he stands on both feet, his knees bent)
const UP_BY := 3.3                # nobody is longer about it than that: who still lies or sits then is put on his board
var _by_t := GO_BY
var go_secs := GO_SECS           # (tests: he goes however far it is)
var go_by := GO_BY
var _hop_soon := {}              # as he comes up: where he is going to step on to it
const HOP := 0.36                # so long the board takes to come under his foot
const REACH := 8.0               # as far as that he goes after his board


## As he is drawn: every bone turned from the T-pose, in the world.
func _drawn_all() -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	var X := anim.global_transform
	for i in RiderRig.CORE.size():
		out.append(((X * rig.g[i]).basis.orthonormalized().get_rotation_quaternion() * _rest_q[i].inverse()).normalized())
	return out


## Slow enough, upright, his feet over level ground, and level ground before him with nothing on it?
func _can_step_off(cs: Array[Vector3], v: Vector3, v0: Vector3, into: Vector3) -> bool:
	if hold or sim.stay_down or not _waits() or why == "Test" or why.begins_with("In the") or why == "Wedged in":
		return false
	var flat := Vector3(v0.x, 0, v0.z)
	var sp := flat.length()
	if sp > WALKS or maxf(absf(v.y), absf(v0.y)) > 3.4 or Vector3(v.x, 0, v.z).length() > WALKS + 0.8:
		return false
	if (cs[CHEST] - cs[PELVIS]).normalized().y < 0.72:
		return false
	var feet := (cs[LFT] + cs[RFT]) * 0.5
	if not wq.ray(feet + Vector3.UP * 0.25, feet - Vector3.UP * 0.32) or wq.hit_n.y < 0.95:
		return false
	var at := wq.hit_pos
	if wq.touch_capsule(at + Vector3.UP * 0.26, at + Vector3.UP * 1.35, 0.21):
		return false
	# (and what is under his hips is what is under his feet)
	if not wq.ray(cs[PELVIS] + Vector3.UP * 0.1, cs[PELVIS] - Vector3.UP * 1.6) or absf(wq.hit_pos.y - at.y) > 0.10:
		return false
	if cs[PELVIS].y - at.y < 0.48 or not sim.water.is_empty() and not sim.in_water(at + Vector3.DOWN * 0.1).is_empty():
		return false
	var go := flat
	if into != Vector3.ZERO:
		go -= into * go.dot(into)
	var d := go / maxf(go.length(), 0.01)
	if go.length() <= 0.3:
		return _level_(at)
	# (the way the board went, and the way he is going himself)
	var hv := Vector3(v.x, 0, v.z)
	if hv.length() > 0.5 and hv.angle_to(d) > 0.2 and not _free_way(at, at + hv.normalized() * (hv.length_squared() / 6.4 + 0.60)):
		return false
	return _free_way(at, at + d * (sp * sp / 6.4 + 0.75))


## Level ground all round within a step.
func _level_(p: Vector3) -> bool:
	for k in 6:
		var e := p + Vector3(0.45, 0, 0).rotated(Vector3.UP, TAU * k / 6.0)
		if not wq.ray(e + Vector3.UP * 0.9, e - Vector3.UP * 0.4) or absf(wq.hit_pos.y - p.y) > 0.08:
			return false
	return true


## Nothing between here and there that a man on foot would run into, trip over or fall down.
func _free_way(a: Vector3, b: Vector3, wide := 0.35) -> bool:
	var d := b - a
	d.y = 0.0
	var L := d.length()
	if L < 0.02:
		return true
	d /= L
	var l := d.cross(Vector3.UP) * minf(0.22, wide * 0.8)
	for h: float in [0.19, 0.65, 1.15, 1.6]:
		for k: float in [-1.0, 0.0, 1.0]:
			if wq.ray(a + l * k + Vector3.UP * h, Vector3(b.x, a.y, b.z) + l * k + Vector3.UP * h):
				return false
	# (what is lower than that is level: a kerb, not a rail)
	for k: float in [-1.0, 0.0, 1.0]:
		var o := a + l * k + Vector3.UP * 0.06
		var e := Vector3(b.x, a.y, b.z) + l * k + Vector3.UP * 0.06
		if wq.ray(o, e):
			var on_ := wq.hit_pos + d * 0.30
			if o.distance_to(wq.hit_pos) > L - 0.30 or not wq.ray(on_ + Vector3.UP * 0.4, on_ - Vector3.UP * 0.10) or wq.hit_pos.y - a.y < 0.02:
				return false
	var n := maxi(1, int(ceil(L / 0.20)))
	var y := a.y
	var off := 9.0                  # how far behind him what he has stepped down from is
	for i in range(1, n + 1):
		var p := Vector3(a.x, y, a.z) + d * (L * i / n)
		if not wq.ray(p + Vector3.UP * 0.35, p - Vector3.UP * 0.60) or wq.hit_n.y < 0.96 or wq.hit_pos.y - y > DOWN or y - wq.hit_pos.y > DOWN_:
			return false
		# (down a kerb or a ledge, or up one, once)
		if absf(y - wq.hit_pos.y) > 0.09:
			if off < 8.0:
				return false
			off = 0.0
		y = wq.hit_pos.y
		off += L / n
		if off < 0.50:
			continue
		# (ground under both his feet)
		for k: float in [-0.75, 0.75]:
			var e := p + l * k
			if not wq.ray(Vector3(e.x, y + 0.35, e.z), Vector3(e.x, y - 0.35, e.z)) or absf(wq.hit_pos.y - y) > 0.09:
				return false
		# (he has shoulders, and arms that swing)
		if wq.touch_capsule(Vector3(p.x, y + 0.10 + wide, p.z), Vector3(p.x, y + 1.60, p.z), wide):
			return false
		if not sim.water.is_empty() and not sim.in_water(wq.hit_pos + Vector3.DOWN * 0.1).is_empty():
			return false
	return true


func _begin_walk(q0: Array[Quaternion], h0: Vector3, v: Vector3, on: Array, wild: float, mode: String, turns: Array[Vector3], secs: float, feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO], feet_v := [Vector3.ZERO, Vector3.ZERO]) -> void:
	for b in bodies:
		b.freeze = true
		b.collision_layer = 0
		b.collision_mask = 0
	var X := anim.global_transform
	walk = Afoot.new()
	_carried_out = Vector3.ZERO
	_walk_off = Vector3.ZERO
	_throw_t = -1.0
	walk.begin(rig, wq, q0, h0, [X * rig.g[RiderRig.LF].origin + feet[0], X * rig.g[RiderRig.RF].origin + feet[1]], v, on, wild, turns, secs, _age, feet_v)
	_mode = mode
	_mode_t = 0.0
	_put_bodies()


func _step_off(vs: Array[Vector3], v0: Vector3, ws: Array[Vector3]) -> void:
	var v := vs[PELVIS]
	var q0 := _drawn_all()
	var X := anim.global_transform
	# (he goes on as he is going)
	var go := Vector3(v.x, 0, v.z) if not _hits else Vector3(v0.x, 0, v0.z) * 0.3
	# (the board goes on, or out from under him, and does not throw him)
	board_body.angular_velocity *= 0.12
	board_body.linear_velocity *= 0.45
	if why == "Looped out of the manual":
		go *= 0.7
	var on: Array = []
	var bx := anim.board.global_transform
	for b: int in [RiderRig.LF, RiderRig.RF]:
		# (on a board that lies flat under it)
		var l := bx.affine_inverse() * (X * rig.g[b].origin)
		on.append(board_body if bx.basis.y.normalized().y > 0.90 and l.y > 0.08 and l.y < 0.30 and absf(l.x) < 0.20 and absf(l.z) < 0.50 else null)
	var turns: Array[Vector3] = []
	for b in q0.size():
		var p := b
		while p >= 0 and _bone.find(p) < 0:
			p = rig.parent[p]
		turns.append(ws[_bone.find(p)] if p >= 0 else ws[PELVIS])
	turns[RiderRig.SPINE] = ws[PELVIS].lerp(ws[CHEST], 0.30)
	turns[RiderRig.CHEST] = ws[PELVIS].lerp(ws[CHEST], 0.68)
	turns[RiderRig.NECK] = ws[CHEST].lerp(ws[HEAD], 0.45)
	go = go.limit_length(WALKS + 0.8)
	_begin_walk(q0, X * rig.g[RiderRig.HIPS].origin + v * _age, Vector3(go.x, v.y, go.z), on, 1.0, "off", turns, 0.32, [vs[LFT] * _age, vs[RFT] * _age])
	walk.feet[0].V = vs[LFT]
	walk.feet[1].V = vs[RFT]


## He gets up, and as soon as he is on his feet he goes after his board, if there is a way to it and he is on it soon; if not he is put on it as he comes up
## ("with nothing pressed is what you have to bring down": 5.7 s from the fall until he rolls in round 3, the games' 1.6).
func _then_go() -> void:
	if not _waits() or hold or sim.stay_down or not rising or _asked and _hop_soon.is_empty():
		return
	var f := _clip_f + _clip_s(rise_t) * float(_clip.fps) * _clip_rate
	if _clip_end < (_clip.q as Array).size() - 1 or (_tilt * Vector3.UP).y < GOES_ON:
		why_not = "slope" if (_tilt * Vector3.UP).y < GOES_ON else "no room to stand up"
		_asked = _shown.y - _floor > ON_FEET
		return
	if _shown.y - _floor < 0.58:
		return
	# (nor out of a crouch: he stands up first, all but a hand's breadth. He went off with both knees bent by 75 degrees, and shuffled so for a second)
	var ready := f >= float(_clip.feet) and (_shown.y - _floor >= 0.88 or f >= float(_clip_end) - 6.0)
	if not _sent.is_empty() and float(_sent.t) < float(_sent.T):
		return
	var q0 := _drawn_all()
	var fw := q0[RiderRig.UCHEST] * Vector3.BACK
	var at := Vector3(_shown.x, _floor, _shown.z)
	if wq.ray(_shown, _shown - Vector3.UP * 1.6):
		at.y = wq.hit_pos.y
	if not _asked:
		# (who is asked to make haste does not go to his board for two seconds: one tap had him on it a second and a half later than none)
		_by_t = clampf(t + go_secs, go_by - 0.7, go_by) if sim.hurried < 0.0 else t + minf(go_secs, GO_HASTE)
		_hop_soon = _way_to_board(at, atan2(fw.x, fw.z))
		if not _wb.is_empty():
			_hop_soon = {}
			return
		# (a board that rolls yet may come to rest before he is up)
		_asked = ready or why_not != "the board still rolls"
		if not _hop_soon.is_empty() and t + _way_secs(at.distance_to(_hop_soon.at)) + _turn_secs(atan2(fw.x, fw.z), at, _hop_soon.at) + 0.40 > _by_t:
			_hop_soon = {}
			why_not = "too late (%.1f, %.1f m)" % [t, at.distance_to(board_body.global_position)]
	if _hop_soon.is_empty() or not ready:
		return
	_hop = _hop_soon
	_hop_soon = {}
	var turns: Array[Vector3] = []
	turns.resize(q0.size())
	turns.fill(Vector3.ZERO)
	if _dq0.size() == q0.size() and _dt1 > _dt0 + 0.004:
		for b in q0.size():
			turns[b] = RiderAnimator._log((q0[b] * _dq0[b].inverse()).normalized()) / (_dt1 - _dt0)
	# (he does not stop for it: the step is the one he is in the middle of)
	var i := clampi(int(f), 1, (_clip.q as Array).size() - 2)
	var hip: PackedVector3Array = _clip.hip
	var gv: Vector3 = _clip_yaw * ((hip[i + 1] - hip[i - 1]) * (0.5 * float(_clip.fps) * _clip_rate))
	# (he is drawn some way between two ticks: this much behind the end of this one)
	_age = clampf((1.0 - _pic_frac) * TICK + _pic_since, 0.0, 0.05)
	gv = Vector3(gv.x, 0, gv.z).limit_length(1.6)
	var fv := [Vector3.ZERO, Vector3.ZERO]
	if _da0.size() == 2 and _dt1 > _dt0 + 0.004:
		for k in 2:
			fv[k] = (_da1[k] - _da0[k]) / (_dt1 - _dt0)
	_begin_walk(q0, _shown + gv * _age, gv, [null, null], 0.0, "go", turns, 0.60, [(fv[0] as Vector3) * _age, (fv[1] as Vector3) * _age] as Array[Vector3], fv)


## Will it lie where he can go to it? (One that rolls off, or lies on another height, is not waited for.)
func _soon_lies(at: Vector3) -> bool:
	var p := board_body.global_position
	var v := board_body.linear_velocity
	v.y = 0.0
	var to := p + v * 0.8
	return v.length() < 2.0 and absf(p.y - at.y) < DOWN_ and Vector2(to.x - at.x, to.z - at.z).length() < 4.5 and not wq.ray(at + Vector3.UP * 0.5, Vector3(p.x, at.y + 0.5, p.z))


## Is a thing as big as a board, there, in the picture?
func _in_picture(p: Vector3) -> bool:
	var l := filmer.global_transform.affine_inverse() * p
	if l.z > -0.12:
		return false
	var tv := -l.z * tan(deg_to_rad(filmer.fov) * 0.5)
	return absf(l.y) < tv + 0.32 and absf(l.x) < tv * 1.9 + 0.40


## His board has gone out of the picture, and too far off or where he cannot go: while he gets up, who films him rolls it back to him, from
## where nothing of it is seen, past him, to where he can step on to it and go on. One place a tick is looked at.
func _send_board(dt: float) -> void:
	if not _sent.is_empty():
		_sent.t = float(_sent.t) + dt
		var x := clampf(float(_sent.t) / float(_sent.T), 0.0, 1.0)
		board_body.global_transform = Transform3D(_sent.basis, (_sent.from as Vector3).lerp(_sent.to, 1.0 - (1.0 - x) * (1.0 - x)))
		return
	if _send_k < 0 or rise_t < _rise_in + 0.05 or filmer == null or not filmer.is_inside_tree() or not _waits() or hold or sim.stay_down:
		return
	if _wet[N] == 1 or _clip_end < (_clip.q as Array).size() - 1 or (_tilt * Vector3.UP).y < 0.996:
		_send_k = -1
		return
	# where he is going to stand, and how long that takes
	var feet: int = _clip.feet
	var hip: PackedVector3Array = _clip.hip
	var h := _clip_at + _clip_yaw * hip[feet]
	var at := Vector3(h.x, _floor, h.z)
	var left := (feet - _clip_f) / float(_clip.fps) / _clip_rate - rise_t
	var fw: Vector3 = _clip_yaw * ((_clip.q[feet][RiderRig.UCHEST] as Quaternion) * Vector3.BACK)
	# (it comes past when he is up on his feet, nearly, and not over his legs)
	if left > 1.25:
		return
	if t + maxf(left, 0.8) + 1.0 > go_by:
		_send_k = -1
		return
	if _send_k == 0 and (_in_picture(board_body.global_position) or not _way_to_board(at, atan2(fw.x, fw.z), true).is_empty()):
		_send_k = -1
		return
	const WAYS := [0.6, -0.6, 0.9, -0.9, 1.25, -1.25, 1.6, -1.6]
	if _send_k >= WAYS.size() or left < 0.35:
		_send_k = -1
		return
	var a: float = WAYS[_send_k]
	_send_k += 1
	var c := filmer.global_position
	if not wq.ray(c, c - Vector3.UP * 2.6) or wq.hit_n.y < 0.985 or absf(wq.hit_pos.y - at.y) > 0.05:
		_send_k = -1
		return
	var S := wq.hit_pos
	var u := Vector3(at.x - S.x, 0, at.z - S.z)
	var far := u.length()
	if far < 1.2 or far > 5.0:
		_send_k = -1
		return
	u /= far
	S -= u * 0.15
	var n := 0
	while _in_picture(S + Vector3.UP * 0.1) and n < 3:
		S -= u * 0.35
		n += 1
	var d := u.rotated(Vector3.UP, a)
	var T := at + d * 1.05
	if n == 3 and _in_picture(S + Vector3.UP * 0.1) or not wq.ray(T + Vector3.UP * 0.3, T - Vector3.UP * 0.3) or absf(wq.hit_pos.y - at.y) > 0.03:
		return
	T.y = wq.hit_pos.y
	if Geometry3D.get_closest_point_to_segment(at, S, T).distance_to(at) < 0.42:
		return
	for b: int in [RiderRig.HIPS, RiderRig.HEAD, RiderRig.LLL, RiderRig.RLL, RiderRig.LF, RiderRig.RF, RiderRig.LH, RiderRig.RH]:
		var j := anim.global_transform * rig.g[b].origin
		var on_ := Vector3(j.x, at.y, j.z)
		if j.y - at.y < 0.45 and Geometry3D.get_closest_point_to_segment(on_, S, T).distance_to(on_) < 0.30:
			return
	if wq.touch(S + Vector3.UP * 0.14, 0.10):
		return
	# level all the way, and nothing on it
	var w := (T - S).normalized()
	var r := w.cross(Vector3.UP) * 0.11
	for k: float in [-1.0, 1.0]:
		for y: float in [0.06, 0.14]:
			var e0 := S + r * k + Vector3.UP * y
			var e1 := T + r * k + Vector3.UP * y
			if wq.ray(e0, e1) or wq.ray(e1, e0):
				return
	for i in 10:
		var p := S.lerp(T, (i + 0.5) / 10.0)
		if not wq.ray(p + Vector3.UP * 0.2, p - Vector3.UP * 0.2) or absf(wq.hit_pos.y - p.y) > 0.03:
			return
	if _way_to(at, T, atan2(fw.x, fw.z), board_body.global_transform, true).is_empty():
		return
	board_body.freeze = true
	board_body.collision_layer = 0
	board_body.collision_mask = 0
	_sent = {"from": S, "to": T, "basis": Basis(Vector3.UP.cross(w), Vector3.UP, w), "t": 0.0, "T": clampf(left, 0.8, 1.2)}
	board_body.global_transform = Transform3D(_sent.basis, S)
	_b0 = board_body.global_transform
	_b1 = _b0
	board_hit.emit(0.8, S)


## Where the board is, can he run there and roll on from there? {at, dir, from, s}, or nothing. One place at it is looked at a tick: while _wb is not
## empty there are more. `all`: all of them at once.
func _way_to_board(at: Vector3, look: float, all := false) -> Dictionary:
	if board_body.linear_velocity.length() > 0.6 and not board_body.freeze or _wet[N] == 1:
		why_not = "the board still rolls" if _wet[N] == 0 else "the board is in the water"
		_wb = {}
		return {}
	var x := board_body.global_transform
	var u := Vector3(at.x - x.origin.x, 0, at.z - x.origin.z).limit_length(1.0)
	# (one that lies too near to something, or on a slope, he draws to him with the foot)
	const AT := [0.0, 0.35, 0.65, -0.30]
	if _wb.is_empty() or float(_wb.t) < t - 0.1:
		_wb = {"k": 0, "first": "", "away": Vector3.ZERO, "t": t}
	_wb.t = t
	while int(_wb.k) < AT.size():
		var k: float = AT[int(_wb.k)]
		_wb.k = int(_wb.k) + 1
		var away: Vector3 = _wb.away
		var o := x.origin + u * k
		if k < 0.0:
			# (from what it lies beside)
			if away == Vector3.ZERO:
				break
			o = x.origin + away * 0.30
		if k != 0.0 and (k > 0.0 and u.length() < 0.8 or wq.ray(x.origin + Vector3.UP * 0.14, o + Vector3.UP * 0.14)):
			continue
		var asked_ := false
		if not wq.ray(o + Vector3.UP * 0.35, o - Vector3.UP * 0.5) or wq.hit_n.y < 0.985:
			why_not = "the board is on a slope"
		elif k != 0.0 and absf(wq.hit_pos.y - x.origin.y) > 0.16:
			why_not = "another height"
		else:
			asked_ = true
			var way := _way_to(at, wq.hit_pos, look, x)
			if not way.is_empty():
				_wb = {}
				return way
		if _wb.first == "":
			_wb.first = why_not
			if why_not == "no room at the board" and Vector2(wq.hit_n.x, wq.hit_n.z).length() > 0.5:
				_wb.away = Vector3(wq.hit_n.x, 0, wq.hit_n.z).normalized()
		if why_not.begins_with("far"):
			break
		if asked_ and not all and int(_wb.k) < AT.size():
			return {}
	why_not = _wb.first
	_wb = {}
	return {}


func _way_to(at: Vector3, B: Vector3, look: float, x: Transform3D, few := false) -> Dictionary:
	var to := Vector3(B.x - at.x, 0, B.z - at.z)
	var far := to.length()
	why_not = ""
	if far > REACH:
		why_not = "far (%.1f m)" % far
	elif B.y - at.y > DOWN + 0.02 or at.y - B.y > DOWN_ + 0.02:
		why_not = "another height (%.2f)" % (B.y - at.y)
	elif not _stands_there(B):
		why_not = "no room at the board"
	elif wq.touch_capsule(at + Vector3.UP * 0.50, at + Vector3.UP * 1.40, 0.28):
		why_not = "no room where he is"
	if why_not != "":
		return {}
	var no := {"room": 0, "lies": 0, "way": 0, "spot": 0}
	var near_ := far < 0.40
	var base := to / far if not near_ else Vector3(sin(look), 0, cos(look))
	var want := SkaterSim.BACK_V * (2.2 if sim.fell_again else 1.3) + 0.6
	var best := {}
	var cost := 99.0
	var asks := 0
	for a: float in [0.0, 0.22, -0.22, 0.45, -0.45, 0.7, -0.7] + ([] if few else [1.0, -1.0, 1.4, -1.4, 1.9, -1.9]) + ([2.5, -2.5, PI] if near_ else []):
		var d := base.rotated(Vector3.UP, a)
		var b := B
		var c := absf(a)
		if c >= cost:
			continue
		var room := sim._room(b, d, SkaterSim.BACK_FAR)
		if room < want:
			no.room += 1
			continue
		c += 0.5 * (1.0 - room / SkaterSim.BACK_FAR)
		if c >= cost:
			continue
		if not _lies_there(b, d):
			no.lies += 1
			continue
		if not _free_round(at, b, d):
			no.way += 1
			continue
		# (it is asked three times at most: it looks at a thousand places)
		asks += 1
		if asks > 3:
			break
		# (the simulation may know a better way from there, one with more room: then that, if he can come that way)
		var got := _spot(b, d)
		if got.is_empty() or (got.pos as Vector3).distance_to(b) > 0.03 or d.angle_to(got.fwd) > 0.5:
			no.spot += 1
			continue
		if d.angle_to(got.fwd) > 0.01:
			d = got.fwd
			# (and there is as much ground before it as there is the other way)
			if sim._room(b, d, SkaterSim.BACK_FAR) < want:
				no.room += 1
				continue
			if not _free_round(at, b, d) or not _lies_there(b, d):
				continue
			var again := _spot(b, d)
			if again.is_empty() or (again.pos as Vector3).distance_to(b) > 0.03 or d.angle_to(again.fwd) > 0.02:
				continue
		cost = c
		best = {"at": b, "dir": d, "from": x, "s": 0 if sim.left_foot_front() else 1}
	if best.is_empty():
		why_not = "no way (%s)" % no
	return best


const ENDS := 0.36               # so far from its middle the end of a board is that he treads on or takes
const PICK := 0.62               # so long it takes to have it in the hand, at one second a second
const PICK_PACE := 0.76
const HIGH := 0.85               # so high a board may lie that he takes


## There is no stepping on to it where it lies. Can he get to one end of it, take it up, and is there a place near by where he can put it down and
## roll on? A few places every tick; {}: not found yet (_fetch_i >= 0) or nowhere (_fetch_i < 0).
func _fetch(at: Vector3, looks: float) -> Dictionary:
	var x := board_body.global_transform
	const ROUND := [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2]
	if _via_i >= 0:
		# is there a way round what is between him and it? one way a tick, the nearest first
		var B := x.origin
		var to := Vector3(B.x - at.x, 0, B.z - at.z)
		var L := to.length()
		if _via_i >= 12 or L < 0.6 or L > REACH:
			_via_i = -1
			return {}
		var off: float = [0.8, 1.4, 2.1][_via_i / 4]
		var W := at + to * (0.35 if _via_i % 4 < 2 else 0.68) + to.normalized().cross(Vector3.UP) * off * (1.0 if _via_i % 2 == 0 else -1.0)
		_via_i += 1
		if not wq.ray(W + Vector3.UP * 0.4, W - Vector3.UP * 0.5) or wq.hit_n.y < 0.97:
			return {}
		W = wq.hit_pos
		if absf(W.y - at.y) > 0.10 or not _free_way(at, W):
			return {}
		if wq.ray(B + Vector3.UP * 0.35, B - Vector3.UP * 0.5):
			var was := why_not
			var way := _way_to(W, wq.hit_pos, atan2(to.x, to.z), x, true)
			why_not = was
			if not way.is_empty() and t + _way_secs(at.distance_to(W) + W.distance_to(B)) + 0.6 < ROLLS_BY:
				way.via = W
				_hop = way
				_via_i = -1
				_fetch_i = -1
				why_not = ""
		return {}
	if _fetch_i < 2 * ROUND.size():
		# where he stands to take it: two of them a tick
		for n in 2:
			var e := 1.0 if _fetch_i < ROUND.size() else -1.0
			var a: float = ROUND[_fetch_i % ROUND.size()]
			_fetch_i += 1
			var E := x * Vector3(0, 0.10, ENDS * e)
			var od := Vector3(x.basis.z.x, 0, x.basis.z.z) * -e
			if od.length() < 0.4:
				od = Vector3(E.x - at.x, 0, E.z - at.z)
			od = od.normalized().rotated(Vector3.UP, a)
			var f := Vector3(E.x, at.y, E.z) - od * 0.33
			if not wq.ray(f + Vector3.UP * 0.5, f - Vector3.UP * 0.5) or wq.hit_n.y < 0.97:
				_fetch_why[0] += 1
				continue
			f = wq.hit_pos
			if E.y - f.y < -0.05 or E.y - f.y > HIGH or absf(f.y - at.y) > DOWN_:
				_fetch_why[1] += 1
				continue
			# (nothing between him and it, nor over it: what lies under something is not taken up through it)
			if wq.ray(f + Vector3.UP * 0.95, E + Vector3.UP * 0.10) or wq.ray(E + Vector3.UP * 0.12, E + Vector3.UP * 0.85) or wq.ray(x.origin + Vector3.UP * 0.16, x.origin + Vector3.UP * 0.55):
				_fetch_why[2] += 1
				continue
			# (nor anything low where his shins are)
			if wq.touch_capsule(f + Vector3.UP * 0.42, f + Vector3.UP * 1.45, 0.22) or wq.touch_capsule(f + Vector3.UP * 0.19, f + Vector3.UP * 0.42, 0.14):
				_fetch_why[3] += 1
				continue
			if not sim.water.is_empty() and not sim.in_water(f + Vector3.DOWN * 0.1).is_empty():
				continue
			if f.distance_to(at) > 0.10 and not _free_way(at, f, 0.26):
				_fetch_why[4] += 1
				continue
			_fetch_f.append([f.distance_to(at) + 0.35 * absf(a), f, E, od, e, x.basis.y.y > 0.80 and E.y - f.y < 0.22 and absf(a) < 1.0])
			if _fetch_i >= 2 * ROUND.size():
				break
		if _fetch_i >= 2 * ROUND.size():
			_fetch_f.sort_custom(func(p, q): return p[0] < q[0])
			if _fetch_f.is_empty():
				_fetch_i = -1
				why_not += "; cannot get at it %s" % str(_fetch_why)
		return {}
	# where he puts it down: from the place that is nearest, two a tick
	var take: Array = _fetch_f[0]
	var F: Vector3 = take[1]
	const FAR := [0.0, 0.55, 1.0, 1.6, 2.3]
	for n in 2:
		var i := _fetch_i - 2 * ROUND.size()
		if i >= FAR.size() * 10 or _fetch_n > 4:
			_fetch_i = -1
			why_not += "; nowhere to put it down (%d asked)" % _fetch_n
			return {}
		_fetch_i += 1
		var s: float = FAR[i / 10]
		var u := (take[3] as Vector3).rotated(Vector3.UP, TAU * (i % 10) / 10.0)
		if s == 0.0 and i % 10 > 0:
			continue
		var D := F + u * (s + 0.35)
		if not wq.ray(D + Vector3.UP * 0.4, D - Vector3.UP * 0.5) or wq.hit_n.y < 0.985:
			continue
		D = wq.hit_pos
		if absf(D.y - F.y) > 0.10 or not _stands_there(D):
			continue
		var want := SkaterSim.BACK_V * (2.2 if sim.fell_again else 1.3) + 0.6
		for k in (1 if s > 0.0 else 8):
			for a: float in ([0.0, 0.6, -0.6, 1.2, -1.2] if s > 0.0 else [TAU * k / 8.0]):
				var d := u.rotated(Vector3.UP, a)
				# (put down right before him, it is not one that rolls back past him or that he would have to get to the other side of: it came down through his legs)
				var l_ := d.cross(Vector3.UP)
				if s == 0.0 and (d.dot(u) < -0.3 or (_beside(D, d) - D).dot(u) > 0.08 or absf((F - D).dot(d)) < 0.55 and (F - D).dot(l_) * (_beside(D, d) - D).dot(l_) < -0.01):
					continue
				if sim._room(D, d, SkaterSim.BACK_FAR) < want or not _lies_there(D, d) or not _free_round(F, D, d):
					continue
				_fetch_n += 1
				if _fetch_n > 5:
					break
				var got := _spot(D, d)
				if got.is_empty() or (got.pos as Vector3).distance_to(D) > 0.03 or d.angle_to(got.fwd) > 0.02:
					continue
				var secs := 0.2 + _turn_secs(looks, at, F) + _way_secs(at.distance_to(F)) + PICK / PICK_PACE + F.distance_to(D) / 2.0 + 0.75
				if t + secs > ROLLS_BY + 0.05:
					why_not += "; too late to carry it"
					_fetch_i = -1
					return {}
				_fetch_i = -1
				why_not = ""
				return {"F": F, "E": take[2], "face": take[3], "end": take[4], "stomp": take[5], "D": D, "dir": d, "s": 0 if sim.left_foot_front() else 1, "t": 0.0, "from": x}
	return {}


## Where his hips are when the first foot is on it.
func _beside(b: Vector3, d: Vector3) -> Vector3:
	return b - d * BEHIND + d.rotated(Vector3.UP, -PI * 0.5 if sim.left_foot_front() else PI * 0.5) * BESIDE


## He comes to it from behind: round, not straight.
func _free_round(at: Vector3, b: Vector3, d: Vector3) -> bool:
	var P := _beside(b, d)
	var M := P - d * minf(Vector2(P.x - at.x, P.z - at.z).length() * 0.42, 0.55)
	return _free_way(at, M) and _free_way(Vector3(M.x, at.y, M.z), P)


## Where he would roll on if he stood on his board there, along d: told in whole millimetres, as Session._lies() tells it.
func _spot(b: Vector3, d: Vector3) -> Dictionary:
	var f := d.rotated(Vector3.UP, -SkaterSim.CHEST_OFF if sim.left_foot_front() else SkaterSim.CHEST_OFF)
	var a := roundf(atan2(f.x, f.z) * 1000.0) / 1000.0
	var p := (b * 1000.0).round()
	# (who steps on rolls: he is not put there)
	var still_ := sim.lies_still
	sim.lies_still = false
	var out := sim.spot_if(Vector3(p.x / 1000.0, p.y / 1000.0, p.z / 1000.0), Vector3(sin(a), 0, cos(a)))
	sim.lies_still = still_
	return out


## Room for a board there that points along d.
func _lies_there(p: Vector3, d: Vector3) -> bool:
	for h: float in [0.07, 0.13]:
		var o := p + Vector3.UP * h
		if wq.ray(o, o + d * 0.46) or wq.ray(o, o - d * 0.46) or wq.ray(o + d * 0.4, o + d.cross(Vector3.UP) * 0.2) or wq.ray(o + d * 0.4, o - d.cross(Vector3.UP) * 0.2):
			return false
	return true


func _stands_there(p: Vector3) -> bool:
	for k in 4:
		var e := p + Vector3(0.34, 0, 0).rotated(Vector3.UP, k * PI * 0.5 + 0.4)
		if not wq.ray(e + Vector3.UP * 0.5, e - Vector3.UP * 0.3) or absf(wq.hit_pos.y - p.y) > 0.03:
			return false
	# (with a knee out to the side)
	return not wq.touch_capsule(p + Vector3.UP * 0.46, p + Vector3.UP * 1.40, 0.31)


func _walk(dt: float) -> void:
	_mode_t += dt
	_up_t = _up_t + dt if _mode == "up" else 0.0
	_puff = move_toward(_puff, 0.8, dt / 0.5)
	_breath += dt * TAU * 1.1
	_b0 = _b1
	_b1 = board_body.global_transform
	_feel(dt)
	var face := walk.yaw
	var want := Vector3.ZERO
	match _mode:
		"off":
			if walk.v.length() > 0.5:
				face = atan2(walk.v.x, walk.v.z)
			if walk.v.length() < 0.7 and walk.t > 0.45:
				if _hop.is_empty() and (fmod(_mode_t, 0.2) < dt or not _wb.is_empty()):
					_hop = _way_to_board(walk.at, walk.yaw)
					if not _hop.is_empty() and t + _way_secs(walk.at.distance_to(_hop.at)) + _turn_secs(walk.yaw, walk.at, _hop.at) + 0.40 > go_by:
						_hop = {}
						why_not = "too late (%.1f, %.1f m)" % [t, walk.at.distance_to(board_body.global_position)]
				if not _hop.is_empty():
					_mode = "go"
					_mode_t = 0.0
				elif walk.stands() and _mode_t > 0.6 and (board_body.linear_velocity.length() < 0.5 or _mode_t > 1.2):
					_mode = "up"
		"fetch":
			# to the end of it
			var to := Vector3(_got.F.x - walk.at.x, 0, _got.F.z - walk.at.z)
			var far := to.length()
			var u := to / maxf(far, 0.001)
			var off := absf(wrapf(atan2(u.x, u.z) - walk.yaw, -PI, PI)) if far > 0.35 else 0.0
			want = u * clampf(far * 3.4, 0.0, lerpf(2.4, 3.5, smoothstep(0.9, 1.8, far)) if sim.hurried >= 0.0 else lerpf(2.4, 3.3, smoothstep(2.0, 3.6, far))) * clampf(1.6 - off, 0.2, 1.0)
			face = atan2(u.x, u.z) if far > 0.45 else atan2(_got.face.x, _got.face.z)
			if far < 0.17 and walk.v.length() < 0.9 and absf(wrapf(atan2(_got.face.x, _got.face.z) - walk.yaw, -PI, PI)) < 0.5 or far < 0.25 and _mode_t > 3.0:
				_mode = "pick"
				_mode_t = 0.0
				_carry = 1
				_throw_t = -1.0
				_carried_out = Vector3.ZERO
				_got.from = board_body.global_transform
				board_body.freeze = true
				board_body.collision_layer = 0
				board_body.collision_mask = 0
				if _got.stomp:
					walk.put(1 - int(_got.s), (_got.E as Vector3) + Vector3.UP * 0.035, atan2(_got.face.x, _got.face.z), 0.24)
			elif _mode_t > 4.0:
				why_not = "stopped on the way to take it"
				_mode = "up"
		"pick":
			face = atan2(_got.face.x, _got.face.z)
			_got.t = float(_got.t) + dt * PICK_PACE          # (no faster than people bend down and come up again)
			if float(_got.t) >= PICK:
				# on with it to where there is room
				_carry = 2
				_mode = "go"
				_mode_t = 0.0
				_hop = {"at": _got.D, "dir": _got.dir, "from": _got.from, "s": 0 if sim.left_foot_front() else 1}
				walk.feet[1 - int(_got.s)].must = Vector3.INF
		"go":
			var B: Vector3 = _hop.at
			var d: Vector3 = _hop.dir
			var P := _beside(B, d)
			var to := Vector3(P.x - walk.at.x, 0, P.z - walk.at.z)
			var far := to.length()
			var past := (walk.at - P).dot(d)
			var aim := to - d * minf(far * 0.42, 0.5) if far > 0.6 else to + d * 0.25
			if _hop.has("via"):
				# (round what is between)
				aim = Vector3(_hop.via.x - walk.at.x, 0, _hop.via.z - walk.at.z)
				far = aim.length() + 2.0
				past = -1.0
				if aim.length() < 0.40:
					_hop.erase("via")
			var u := aim.normalized() if aim.length() > 0.05 else d
			# (who looks the other way turns round first)
			var off := absf(wrapf(atan2(u.x, u.z) - walk.yaw, -PI, PI))
			# (who is asked to hurry runs, as far as there is way for it)
			var pace := lerpf(2.7, 3.7, smoothstep(0.8, 1.7, far)) + 0.2 * smoothstep(2.2, 3.4, far) if sim.hurried >= 0.0 else lerpf(2.7, 3.5, smoothstep(2.0, 3.6, far))
			want = u * pace * clampf(1.45 - off, 0.08, 1.0)
			# (and not faster round a corner than he can turn)
			if walk.v.length() > 0.6:
				want *= clampf(1.3 - 0.8 * walk.v.angle_to(u), 0.3, 1.0)
			face = atan2(u.x, u.z)
			var tau := far / maxf(walk.v.length(), 1.1)
			var left := sim.left_foot_front()
			if tau < 0.28:
				# side on to it, as he is going to ride (no sooner: turned before his foot is on it he crossed his legs)
				var side := d.rotated(Vector3.UP, -0.5 if left else 0.5)
				face = atan2(side.x, side.z)
			# (what he carries he throws down before him, and then steps on to it: not through his legs as he does)
			if _carry == 2 and tau < 0.95:
				_carry = 3
				_throw_t = 0.0
				_hop.from = board_body.global_transform
			if _carry >= 2 and tau < 0.60:
				want *= 0.3
			if tau < 0.44 and _hop_t < 0.0 and _carry < 2 and (not _in_its_way() or past > -0.04 or _mode_t > 1.0 and walk.v.length() < 0.6) and (_step_is_free(B + d * 0.215) or tau < 0.22 or walk.v.length() < 0.6):
				_hop_t = 0.0
				_hop.from = board_body.global_transform
				_carry = 0
				board_body.freeze = true
				board_body.collision_layer = 0
				board_body.collision_mask = 0
				var toe := d.rotated(Vector3.UP, -1.15 if left else 1.15)
				var deck := B + d * 0.215 + Vector3.UP * 0.108
				walk.put(_hop.s, deck, atan2(toe.x, toe.z), clampf(maxf(tau, deck.distance_to(walk.feet[_hop.s].p) / 3.0), 0.28, 0.50))
			if _hop_t >= 0.0:
				_hop_t += dt
				_board_under(_hop_t / HOP)
			var f: Dictionary = walk.feet[_hop.s]
			# (the other one goes to its place on it, and not first beside the one that is there and then back)
			var after: Dictionary = walk.feet[1 - int(_hop.s)]
			if _hop_t > 0.10 and after.must == Vector3.INF and (not f.swing or float(f.u) > 0.70):
				var heel := d.rotated(Vector3.UP, -1.40 if left else 1.40)
				walk.put(1 - int(_hop.s), B - d * 0.205 + Vector3.UP * 0.108, atan2(heel.x, heel.z), 0.42)
			if _hop_t >= HOP and (not f.swing and (past > -0.06 or far < 0.18) or t > 7.46):
				_on = true
		"up":
			pass
	# (nor does it go on for ever)
	if _mode in ["go", "fetch", "pick"] and _hop_t < 0.0 and t > minf(ROLLS_BY, _by_t + 0.9) - 0.40:
		why_not = "too long on the way"
		_hop = {}
		_mode = "up"
		_lets_it_fall()
	# (nobody walks through anything: where he cannot go on he stays)
	if walk.v.length() > 0.2 and not _on:
		# (along it, not into it)
		var f_ := walk.at + walk.v.normalized() * 0.06
		# (his shins go round what is low, too: a corner he cuts they went through; what he steps up is lower than that)
		for k: int in 2:
			if not (wq.touch_capsule(f_ + Vector3.UP * 0.44, f_ + Vector3.UP * 1.40, 0.24) if k == 0 else wq.touch_capsule(f_ + Vector3.UP * 0.35, f_ + Vector3.UP * 0.47, 0.18)):
				continue
			var n_ := Vector3(wq.hit_n.x, 0, wq.hit_n.z)
			if n_.length() > 0.3:
				n_ = n_.normalized()
				walk.v -= n_ * minf(walk.v.dot(n_), 0.0)
				want -= n_ * minf(want.dot(n_), 0.0)
		# (he leans, and his knees go before him)
		for h: float in [0.5, 1.0, 1.6]:
			if walk.v.length() > 0.5 and wq.ray(walk.at + Vector3.UP * h, walk.at + Vector3.UP * h + walk.v.normalized() * 0.46):
				var n_ := Vector3(wq.hit_n.x, 0, wq.hit_n.z)
				if n_.length() > 0.3:
					n_ = n_.normalized()
					walk.v -= n_ * minf(walk.v.dot(n_), 0.0)
					want -= n_ * minf(want.dot(n_), 0.0)
	if walk.v.length() > 0.3 and walk.t > 0.35 and not _on:
		var w_ := walk.at + walk.v.normalized() * 0.08
		if wq.touch_capsule(w_ + Vector3.UP * 0.48, w_ + Vector3.UP * 1.40, 0.15):
			walk.v = Vector3.ZERO
			want = Vector3.ZERO
			_stuck += dt
			if _mode == "go" and (_hop_t < 0.0 or _stuck > 0.15):
				_hop = {}
				_hop_t = -1.0
				_mode = "up"
				why_not = "stopped on the way"
				_lets_it_fall()
	var bf := board_body.global_transform
	walk.boards.clear()
	walk.hold_s = int(_got.s) if not _got.is_empty() else -1
	var held := smoothstep(0.10, 0.34, float(_got.t)) if _carry == 1 else (1.0 if _carry == 2 else (1.0 - smoothstep(0.0, 0.14, _throw_t) if _carry == 3 else 0.0))
	walk.hold_w = held if _carry > 0 else move_toward(walk.hold_w, 0.0, dt / 0.22)
	walk.hold_at = 1.0 - smoothstep(0.40, PICK, float(_got.t)) if _carry == 1 else 0.0
	var deep := clampf((0.78 - _take_at(0.36).y + walk.at.y) / 0.75, 0.0, 1.0) if _carry == 1 else 0.0
	walk.stoop = move_toward(walk.stoop, deep * smoothstep(0.02, 0.26, float(_got.t)) * (1.0 - smoothstep(0.40, 0.60, float(_got.t))) if _carry == 1 else 0.0, dt * 2.7)
	if _carry == 1:
		walk.hold_to = _take_at(float(_got.t)) + Vector3.UP * 0.06
	if _hop_t < 0.0 and _carry == 0 and Vector2(bf.basis.z.x, bf.basis.z.z).length() > 0.5:
		walk.boards.append(Transform3D(Basis(Vector3.UP, atan2(bf.basis.z.x, bf.basis.z.z)), bf.origin))
	if not _hop.is_empty() and (_carry == 0 or _mode == "go"):
		walk.boards.append(Transform3D(Basis(Vector3.UP, atan2(_hop.dir.x, _hop.dir.z)), _hop.at))
	walk.step(dt, want, face)
	for hit: Array in walk.stepped:
		var on_deck: bool = _hop_t >= 0.0 and hit[0] == _hop.s
		contact.emit({"t": sim.time, "part": LFT if hit[0] == 0 else RFT, "name": "foot", "v": hit[1], "along": 0.0, "surf": "wood" if on_deck else _under, "at": hit[2]})
		thud.emit(hit[1], hit[2], LFT if hit[0] == 0 else RFT)
	if _carry == 3:
		_throw_t += dt
		_board_thrown(_throw_t / THROW)
		if _throw_t >= THROW:
			_carry = 0
			board_hit.emit(1.8, _hop.at)
	elif _carry > 0:
		_board_carried()
	elif _throw_t >= 0.0 and _hop_t < 0.0:
		# (it lies where he is going to step on to it)
		_b1 = board_body.global_transform
	elif _hop_t < 0.0:
		_board_rolls(dt)
		_board_apart()
		_tip_over(dt)
		_cv[N] = board_body.linear_velocity
		_cw[N] = board_body.angular_velocity
		_cc[N] = board_body.global_position
	_put_bodies()


## What he has in his hand, or has just thrown down, and is not going to step on to any more.
func _lets_it_fall() -> void:
	if _carry == 0:
		return
	_carry = 0
	_throw_t = -1.0
	board_body.freeze = false
	board_body.collision_layer = LAYER_BOARD
	board_body.collision_mask = LAYER_WORLD
	_loose = true
	PhysicsServer3D.body_set_state(board_body.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, board_body.global_transform)
	PhysicsServer3D.body_set_state(board_body.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, walk.v)


## How the board comes up while he takes it: he treads on one end (if it lies on its wheels on the ground) and the other comes up to his hand;
## or his hand takes the near end and lifts it.
func _picked(tt: float) -> Transform3D:
	var a: Transform3D = _got.from
	var e: float = _got.end
	var to_: Vector3 = _got.face
	# upright before him, the end he trod on down, the other one up, deck to him
	var z := (Vector3.UP * 0.97 - to_ * 0.10).normalized() * -e
	var y := -to_
	y = (y - z * y.dot(z)).normalized()
	var B1 := Basis(y.cross(z), y, z).orthonormalized()
	var u := smoothstep(0.18, 0.42, tt) if _got.stomp else smoothstep(0.26, 0.52, tt)
	var q := a.basis.orthonormalized().get_rotation_quaternion().slerp(B1.get_rotation_quaternion(), u)
	var pivot := Vector3(0, 0.12, 0.40 * e)
	# (the end that is trodden on goes down to the ground, and is where it turns about)
	var P0 := a * pivot
	# (on the slope it lies on, which is higher there than where he stands: put down at his own height it was pushed out of the slope, through his leg)
	var P1 := Vector3((_got.E as Vector3).x, maxf(walk.at.y, (_got.E as Vector3).y - 0.10 * a.basis.y.y if _got.stomp else -INF) + 0.05, (_got.E as Vector3).z)
	if not _got.stomp:
		# in the hand: it hangs by the near end
		P0 = a * pivot
		P1 = walk.at + to_ * 0.30 + Vector3.UP * 0.88
		var zd := (Vector3.UP * 0.97 + to_ * 0.10).normalized() * e
		var yd := -to_
		yd = (yd - zd * yd.dot(zd)).normalized()
		var qd := Basis(yd.cross(zd), yd, zd).orthonormalized().get_rotation_quaternion()
		if (_got.E as Vector3).y - walk.at.y > 0.26:
			# (from something it lies on: the near end is lifted, the far one stays where it is until the board stands, and then comes away over the edge. Let hang from
			# the near end at once it went down through what it lay on, 62 cm)
			var far_ := Vector3(0, 0.12, -0.40 * e)
			var qf := a.basis.orthonormalized().get_rotation_quaternion().slerp(qd, smoothstep(0.22, 0.46, tt))
			var f0 := a * far_
			var f1 := P1 - Basis(qd) * (pivot - far_)
			var o := f0.lerp(f1, smoothstep(0.40, 0.56, tt))
			o.y = lerpf(f0.y, f1.y, smoothstep(0.50, 0.62, tt)) + 0.05 * sin(PI * smoothstep(0.36, 0.60, tt))
			return Transform3D(Basis(qf), o - Basis(qf) * far_)
		q = a.basis.orthonormalized().get_rotation_quaternion().slerp(qd, u)
	var P := P0.lerp(P1, u)
	var b := Basis(q)
	return Transform3D(b, P - b * pivot)


## Where the hand is that takes it: at the edge of the deck by the upper truck.
func _take_at(tt: float) -> Vector3:
	var e: float = _got.end
	var x := _picked(tt)
	var grip := Vector3(0, 0.10, -0.24 * e) if _got.stomp else Vector3(0, 0.10, 0.36 * e)
	return x * grip


## In his hand: from upright before him to hanging at his side, by the upper truck.
func _board_carried() -> void:
	var e: float = _got.end
	var s: int = _got.s
	var sg := 1.0 - 2.0 * s
	var out := Quaternion(Vector3.UP, walk.yaw) * Vector3(sg, 0, 0)
	var fw := Quaternion(Vector3.UP, walk.yaw) * Vector3.BACK
	var top := -e if _got.stomp else e            # which end is up
	var z := (Vector3.UP * 0.96 + fw * 0.26).normalized() * top
	var y := (out - z * out.dot(z)).normalized()
	var b := Basis(y.cross(z), y, z).orthonormalized()
	var hand := walk.joint(RiderRig.LH if s == 0 else RiderRig.RH)
	var palm := hand - Vector3.UP * 0.07
	var side := Transform3D(b, palm + out * 0.058 - b * Vector3(0, 0.10, 0.22 * top))
	var x := side
	if _carry == 1:
		var w := smoothstep(0.42 if (_got.E as Vector3).y - walk.at.y <= 0.26 or bool(_got.stomp) else 0.55, PICK, float(_got.t))
		var p := _picked(float(_got.t))
		var q := p.basis.orthonormalized().get_rotation_quaternion().slerp(b.get_rotation_quaternion(), w)
		var bb := Basis(q)
		# (about the hand that has it)
		var g := Vector3(0, 0.10, 0.22 * top)
		# (and round his leg to his side, not through it)
		x = Transform3D(bb, (p * g).lerp(side * g, w) + (out * 0.17 + fw * 0.07) * sin(PI * w) - bb * g)
	# (nothing of it is in the ground while it turns)
	var low := 9.0
	for p: Vector3 in B_AT:
		low = minf(low, (x * p).y)
	x.origin.y += maxf(0.0, walk.at.y + 0.02 - low)
	board_body.global_transform = x
	_b1 = x


const THROW := 0.38              # s

## Down before him: it falls as things fall, and turns as it does, a little way off his legs.
func _board_thrown(x: float) -> void:
	x = clampf(x, 0.0, 1.0)
	var a: Transform3D = _hop.from
	var d: Vector3 = _hop.dir
	var z := d if a.basis.z.dot(d) > 0.0 else -d
	var to := Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z).orthonormalized(), _hop.at)
	var off := Vector3(a.origin.x - walk.at.x, 0, a.origin.z - walk.at.z)
	var o := a.origin.lerp(to.origin, x)
	o.y = lerpf(a.origin.y, to.origin.y, x * x)
	o += (off.normalized() * 0.10 + d * 0.10) * sin(PI * x)
	var b := Transform3D(Basis(a.basis.orthonormalized().get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), smoothstep(0.0, 0.9, x))), o)
	var low := 9.0
	for p: Vector3 in B_AT:
		low = minf(low, (b * p).y)
	b.origin.y += maxf(0.0, to.origin.y - 0.005 - low)
	board_body.global_transform = b
	_b1 = b


## Is there nothing between the foot that goes on to the deck first and the deck? (A corner he comes round: a step or two later there is not.)
func _step_is_free(deck: Vector3) -> bool:
	var p: Vector3 = walk.feet[_hop.s].p
	for h: float in [0.10, 0.24]:
		if wq.ray(Vector3(p.x, walk.at.y + h, p.z), Vector3(deck.x, walk.at.y + h, deck.z)):
			return false
	return true


## Does the foot that stays on the ground stand where the board is going to be?
func _in_its_way() -> bool:
	var f: Dictionary = walk.feet[1 - int(_hop.s)]
	var l := Transform3D(Basis(Vector3.UP, atan2(_hop.dir.x, _hop.dir.z)), _hop.at).affine_inverse() * ((f.to if f.swing else f.p) as Vector3)
	return absf(l.x) < 0.14 and absf(l.z) < 0.46


## The board comes under his foot: turned over if it lies on its back, along the way he goes, off the ground a little as he flicks it round.
func _board_under(x: float) -> void:
	var u := smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))
	var a: Transform3D = _hop.from
	var d: Vector3 = _hop.dir
	var z := d if a.basis.z.dot(d) > 0.0 else -d
	var to := Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z).orthonormalized(), _hop.at)
	# (round, and over along its length: not end over end)
	var q0 := a.basis.orthonormalized().get_rotation_quaternion()
	var zf := a.basis.z if absf(a.basis.z.normalized().y) < 0.9 else a.basis.y * -signf(a.basis.z.y)
	var y0 := atan2(zf.x, zf.z)
	var lies := (Quaternion(Vector3.UP, y0).inverse() * q0).normalized()
	var over := lies.angle_to(Quaternion.IDENTITY)
	var o := a.origin.lerp(to.origin, u)
	# (it has turned, and is down again, before his legs are there)
	var w := smoothstep(0.0, 0.75, clampf(x, 0.0, 1.0))
	o.y += sin(PI * w) * (0.02 + 0.12 * clampf(over / PI, 0.0, 1.0))
	# (turned over, it goes over a little way off the leg he stands on)
	o += d.rotated(Vector3.UP, PI * 0.5 if sim.left_foot_front() else -PI * 0.5) * 0.11 * sin(PI * w) * clampf(over / 1.5, 0.0, 1.0)
	board_body.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, lerp_angle(y0, atan2(z.x, z.z), w)) * lies.slerp(Quaternion.IDENTITY, w)), o)
	_b1 = board_body.global_transform


## The bodies of the fall go with him, so that whoever asks where a part is gets an answer.
func _put_bodies() -> void:
	for i in N:
		_p0[i] = _p1[i]
		var qb: Quaternion = walk.q[_bone[i]]
		var c := walk.hips - qb * (_bone_tp[PELVIS] - _centre_tp[PELVIS])
		if i > 0:
			# (joint to joint, as they hang together)
			var p: int = PARENT[i]
			c = _p1[p] * (_joint_tp[i] - _centre_tp[p]) + qb * (_centre_tp[i] - _joint_tp[i])
		_p1[i] = Transform3D(Basis(qb), c)
		bodies[i].global_transform = _p1[i]
		bodies[i].linear_velocity = walk.v


func _show_walk(frac: float) -> void:
	var d := walk.drawn(frac)
	var q: Array[Quaternion] = d[0]
	_breathe(q)
	_chain(q, d[1])
	_lean_off(q, d[1])
	_ends_out(0.012, true)
	rig.write_all()
	var bx := _b0.interpolate_with(_b1, frac)
	if _carry > 0:
		bx.origin += _drawn_off * (1.0 - clampf(float(_got.t) / 0.2, 0.0, 1.0)) if _carry == 1 else Vector3.ZERO
		# (nor is it carried through a step or a wall, or through him)
		var wide := _board_out(bx)
		wide += _off_limbs(Transform3D(bx.basis, bx.origin + wide)).limit_length(0.14)
		_carried_out = _carried_out.lerp(wide, 0.45)
		bx.origin += _carried_out if _carried_out.length() > 0.004 else Vector3.ZERO
		bx = _off_him(bx, 0.24)
		# (and not far into the ground for that)
		var deep := _board_out(bx)
		bx.origin += deep.normalized() * maxf(0.0, deep.length() - 0.05)
	elif _hop_t < 0.0:
		bx.origin -= _b_fix * (1.0 - smoothstep(0.0, 0.10, t + (frac - 1.0) * TICK))
		bx.origin += _board_out(bx)
		bx = _draw_off(bx)
		if _drawn_off.length() > 0.004:
			bx.origin += _board_out(bx)
	else:
		bx.origin += _drawn_off * (1.0 - clampf(_hop_t / HOP, 0.0, 1.0))
		# (the leg he stands on is not turned through)
		var by_ := 1.0 - smoothstep(0.55, 0.95, _hop_t / HOP)
		_carried_out = _carried_out.lerp(_off_limbs(bx).limit_length(0.10) * by_, 0.45)
		bx.origin += _carried_out * by_
		if by_ > 0.2:
			bx = _off_him(bx, 0.16)
		# (nor is it brought through an edge)
		bx.origin += _board_out(bx)
	anim.board.global_transform = bx


## Who walks close by a wall leans away from it: trunk, shoulders and head are out of it, his feet where they were.
func _lean_off(q: Array[Quaternion], hips: Vector3) -> void:
	var X := anim.global_transform
	var from := X * rig.g[RiderRig.HIPS].origin
	var most := Vector3.ZERO
	for b: Array in [[RiderRig.UCHEST, 0.165], [RiderRig.LUA, 0.075], [RiderRig.RUA, 0.075], [RiderRig.HEAD, 0.115]]:
		var o := _out(from, X * rig.g[b[0]].origin + (Vector3.UP * 0.07 if b[0] == RiderRig.HEAD else Vector3.ZERO), b[1])
		o.y = 0.0
		if o.length() > most.length():
			most = o
	_walk_off = _walk_off.lerp(most.limit_length(0.20), 1.0 - exp(-_pic / 0.06))
	var far := _walk_off.length()
	if far < 0.004:
		return
	var R := Quaternion(Vector3.UP.cross(_walk_off / far).normalized(), atan(far / 0.46))
	var half := Quaternion.IDENTITY.slerp(R, 0.5)
	for b in [RiderRig.SPINE, RiderRig.CHEST, RiderRig.UCHEST, RiderRig.NECK, RiderRig.HEAD, RiderRig.LSH, RiderRig.LUA, RiderRig.LLA, RiderRig.LH, RiderRig.RSH, RiderRig.RUA, RiderRig.RLA, RiderRig.RH]:
		q[b] = ((half if b in [RiderRig.SPINE, RiderRig.HEAD] else R) * q[b]).normalized()
	_chain(q, hips)


var _walk_off := Vector3.ZERO    # how far he leans off it, eased


## What is in a leg of his all the same is out of it in this picture, a few centimetres and no further than `most` from where it is carried.
func _off_him(bx: Transform3D, most: float) -> Transform3D:
	for k in 3:
		var more := _off_limbs(bx)
		if more.length() < 0.014:
			break
		# (as far as there is room for it)
		var to := (_carried_out + _board_room(bx, more.limit_length(0.06))).limit_length(most)
		bx.origin += to - _carried_out
		_carried_out = to
	return bx


## Every bone from the hips out.
func _chain(q: Array[Quaternion], hips: Vector3) -> void:
	_shown = hips
	var root := Transform3D(Basis.IDENTITY, hips)
	anim.global_transform = root
	_put_bone(RiderRig.HIPS, Transform3D(Basis(q[RiderRig.HIPS]), Vector3.ZERO))
	for i in ORDER:
		var par: int = rig.parent[i]
		_put_bone(i, Transform3D(Basis(q[i]), rig.g[par] * (rig.rest_g[par].affine_inverse() * rig.rest_g[i].origin)))


## He is about to roll again: if his foot is on the board that is where he rolls from, what is drawn goes on from how he is. True: no cut.
func goes_on(pos: Vector3, fwd: Vector3) -> bool:
	left_on = {}
	if walk == null or not _on or pos.distance_to(_hop.at) > 0.12 or fwd.angle_to(_hop.dir) > 0.15:
		return false
	var X := anim.global_transform
	var w: Array[Vector3] = []
	for b in walk.q.size():
		w.append((RiderAnimator._log((walk.q[b] * walk.q_was[b].inverse()).normalized()) / TICK).limit_length(14.0))
	var av: Array[Vector3] = []
	for s in 2:
		var f: Dictionary = walk.feet[s]
		av.append((f.v as Vector3) if f.swing else Vector3.ZERO)
	left_on = {"av": av, "q": _drawn_all(), "w": w, "hips": X * rig.g[RiderRig.HIPS].origin, "ankles": [X * rig.g[RiderRig.LF].origin, X * rig.g[RiderRig.RF].origin], "t": 0.0, "v": walk.v, "s": _hop.s}
	return true


const UP_T := 0.72                # s: so long is he drawn coming up on to it who is put on his board where he lies (round 6)
const UP_FAR := 1.9               # m: ... if it is no further off than that, with nothing between


## He is put on his board (asked twice, or late): is it so near, and nothing between, that he can be drawn coming up on to it from how he is drawn now? Then it is no cut. (The pair
## judges of round 5, three of three: "hard cut from lying on his face to riding between two frames". Nothing over the picture and nothing dark: two older panels, t38.)
func comes_up(pos: Vector3) -> bool:
	if not active or not _waits() or not left_on.is_empty() or _wet.has(1):
		return false
	var X := anim.global_transform
	var hips: Vector3 = X * rig.g[RiderRig.HIPS].origin
	if Vector3(hips.x - pos.x, 0, hips.z - pos.z).length() > UP_FAR or hips.y - pos.y > 1.6 or hips.y - pos.y < -0.8:
		return false
	for k: float in [0.35, 0.80]:
		if wq.ray(hips + Vector3.UP * 0.12, pos + Vector3.UP * k):
			return false
	var v := Vector3.ZERO
	var w := Vector3.ZERO
	if not rising and walk == null and not bodies[0].freeze:
		v = bodies[PELVIS].linear_velocity
		w = bodies[PELVIS].angular_velocity
	elif walk != null:
		v = walk.v
	left_on = {"up": true, "q": _drawn_all(), "hips": hips, "ankles": [X * rig.g[RiderRig.LF].origin, X * rig.g[RiderRig.RF].origin], "v": v.limit_length(5.0), "w": w.limit_length(7.0), "t": 0.0,
		"board": anim.board.global_transform.orthonormalized(), "bt": 0.0, "bT": [0.0, clampf(hips.distance_to(anim.board.global_position) / 5.7, 0.28, 0.52)]}
	_chain_from(pos, hips, v)
	return true


var _rag_q: Array[Quaternion] = []      # how he lay, under the recording, when he was drawn last
var _rag_h := Vector3.ZERO
const SLIDE_ON := 0.13            # s: ... he slides on (two thirds of it over in so long)
const CHAIN_T := 0.47             # s: so long he gets up as he does by himself, only quicker, before he steps on to his board
const CHAIN_RATE := 1.5
const CHAIN_ON := 0.62            # s: ... and so long he needs for that
const UP_ALL := 1.09              # s: both


## Who lies there, or is getting up already, goes on getting up (the recorded ways: hands, a knee, a foot), and steps on to his board out of that. (Round 7: "from lying flat to squatting on the
## board: he floats up and the board slides under him". What is drawn is up to a second behind the simulation; who pushes is not held up, he is drawn the quicker.)
func _chain_from(pos: Vector3, hips: Vector3, v: Vector3) -> void:
	if walk != null or _p1.is_empty() or _getups.is_empty() or Vector3(v.x, 0, v.z).length() > 3.6 or absf(v.y) > 1.8 or Vector3(hips.x - pos.x, 0, hips.z - pos.z).length() > 1.3:
		return
	if not _ground_under() or absf(_floor - pos.y) > 0.14:
		return
	# (who slides yet slides on for a moment)
	var slides := Vector3(v.x, 0, v.z) if not rising else Vector3.ZERO
	if slides.length() > 0.3 and wq.ray(hips + Vector3.UP * 0.1, hips + Vector3.UP * 0.1 + slides * (SLIDE_ON + 0.12)):
		return
	var q := _core_q(_p1)
	var h := _p1[PELVIS].origin + q[RiderRig.HIPS] * (_bone_tp[PELVIS] - _centre_tp[PELVIS])
	if rising and _rag_q.size() == q.size():
		q = _rag_q.duplicate()
		h = _rag_h
	if not rising:
		if _aloft or _lie < 0.8 or h.y - _floor > 0.42:
			return
		q = left_on.q
		h = hips
		var lq: Array[Quaternion] = q.duplicate()
		var lh := _level(h)
		if _tilt != Quaternion.IDENTITY:
			var back := _tilt.inverse()
			for b in lq.size():
				lq[b] = (back * lq[b]).normalized()
		if _ways.is_empty() or lh.distance_to(_ways_at) > 0.10:
			_ways_for(lq, lh)
		if _ways.is_empty():
			return
		# (the way up that ends near where his board is, and looking as he will on it)
		var toe := sim.fwd.rotated(Vector3.UP, -1.0 if sim.left_foot_front() else 1.0)
		var all: Array = []
		for k in mini(_ways.size(), 24):
			var w: Array = _ways[k]
			var c: Dictionary = w[1]
			var f1 := _kneels_at(c, int(w[2]))
			var Y := Quaternion(Vector3.UP, float(w[3]))
			var hp: PackedVector3Array = c.hip
			var end := Vector3(lh.x, 0, lh.z) + slides * SLIDE_ON + (w[4] as Vector3) + Y * Vector3(hp[f1].x - hp[int(w[2])].x, 0, hp[f1].z - hp[int(w[2])].z)
			var looks: Vector3 = Y * ((c.q as Array)[f1][RiderRig.HIPS] as Quaternion) * Vector3.BACK
			all.append([float(w[0]) + 5.0 * (f1 - int(w[2])) / float(c.fps) + 4.0 * Vector3(end.x - pos.x, 0, end.z - pos.z).length() + 2.0 * absf(Vector2(looks.x, looks.z).angle_to(Vector2(toe.x, toe.z))), w, f1])
		all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		# (the first of them, of four, that there is room for until he kneels)
		var best: Array = []
		_rise_in = 0.52
		for k in mini(all.size(), 4):
			var w: Array = all[k][1]
			var so_far := {}
			var last := _clear(w[1], w[2], Quaternion(Vector3.UP, w[3]), Vector3(lh.x, 0, lh.z) + slides * SLIDE_ON + w[4], lq, lh + slides * SLIDE_ON, so_far, wq.queries + 480)
			if last >= int(all[k][2]) or last == -2 and int(so_far.k) >= mini(int(all[k][2]) - 1, int(w[2]) + 17):
				best = w
				break
		if best.is_empty():
			return
		_clip = best[1]
		_clip_f = best[2]
		_clip_end = (best[1].q as Array).size() - 1
		_clip_yaw = Quaternion(Vector3.UP, float(best[3]))
		_clip_at = Vector3(lh.x, 0, lh.z) + (best[4] as Vector3)
		_to_goal = false
		_clip_rate = clampf((_kneels_at(_clip, int(_clip_f)) - _clip_f) / float(_clip.fps) / 0.66, 1.0, 1.75)
		_clip_lag = 0.10
		_hurry = 0.30
		# ("a split-legged pose on the way up", two judges of three of round 7: the legs go over sooner; 0.42)
		_legs_t = 0.28
		_rise_in = 0.52
		rise_t = 0.0
		_rise_s = 0.0
		_uneven.fill(0.0)
		_palm = [0.0, 0.0]
		_hand_n.fill(Vector3.ZERO)
		_qa.clear()
		_qc.clear()
		_lag_q.clear()
		_arm_q0.clear()
		_arm_t.fill(0.0)
		if _arm_q1.size() == 12:
			for j in 12:
				_arm_q1[j] = rig.g[LIMBS12[j]].basis.orthonormalized().get_rotation_quaternion()
	# (as quick as it has to be: on one knee and one foot when he steps on to it)
	var f_now := _clip_f + _clip_s(rise_t) * float(_clip.fps) * _clip_rate
	var knee := _kneels_at(_clip, int(_clip_f))
	left_on.chain = {"q": q, "hips": h, "t": 0.0, "slides": slides, "pos": pos, "was": hips, "knee": knee, "rate": clampf(maxf(knee - f_now, 0.0) / float(_clip.fps) / maxf(_clip_rate, 0.5) / (CHAIN_T - 0.04), 1.0, 1.7) if rising else CHAIN_RATE, "at": _arm_t[1] if rising else rise_t}
	left_on.bT = [0.16, 0.67]


## The frame of a recorded way up in which his hips are as high as those of one who kneels on one knee.
func _kneels_at(c: Dictionary, from: int) -> int:
	var hip: PackedVector3Array = c.hip
	for f in range(from, hip.size()):
		if hip[f].y >= 0.43:
			return f
	return hip.size() - 1


## He gets up as he does, only quicker (true); then it is done, and he steps on from there (false).
func _gets_up_to_it(dt: float) -> void:
	var c: Dictionary = left_on.chain
	c.t = float(c.t) + dt
	var quick := _quick()
	var rate: float = c.rate
	rise_t += dt * rate * quick
	c.at = float(c.at) + dt
	var X := anim.global_transform
	var q: Array[Quaternion] = (c.q as Array[Quaternion]).duplicate()
	_pic = dt
	rising = true
	var hips := _rise_pose(rise_t, q, c.hips)
	_shown = hips
	var root := Transform3D(Basis.IDENTITY, hips)
	anim.global_transform = root
	_put_bone(RiderRig.HIPS, Transform3D(Basis(q[RiderRig.HIPS]), Vector3.ZERO))
	for i in ORDER:
		var par: int = rig.parent[i]
		_put_bone(i, Transform3D(Basis(q[i]), rig.g[par] * (rig.rest_g[par].affine_inverse() * rig.rest_g[i].origin)))
	var leans := _tilt != Quaternion.IDENTITY
	var flat := Transform3D.IDENTITY
	_plant(hips)
	if leans:
		flat = Transform3D(Basis(_tilt.inverse()), _foot + _tilt.inverse() * (hips - _foot) - hips)
		for i in RiderRig.CORE.size():
			rig.g[i] = flat * rig.g[i]
	_legs_up(_floor - root.origin.y, smoothstep(0.0, 0.12, rise_t))
	_hands_up(_floor - root.origin.y, smoothstep(0.0, 0.12, rise_t))
	if leans:
		flat = flat.affine_inverse()
		for i in RiderRig.CORE.size():
			rig.g[i] = flat * rig.g[i]
	_calm(0, c.at, 1100.0, 1000.0, 1200.0)
	_out_of_it(1.0)
	_calm(1, c.at, 1150.0, 1050.0, 1000.0)
	_ends_out(0.018)
	rising = false
	anim.global_transform = X
	# (whom the simulation has moved on meanwhile, because he pushes, is not left behind)
	var on := (sim.pos - (c.pos as Vector3)) * smoothstep(0.0, 1.0, float(c.t) / CHAIN_T)
	on += (c.slides as Vector3) * SLIDE_ON * (1.0 - exp(-float(c.t) / SLIDE_ON))
	var D := X.affine_inverse() * Transform3D(Basis.IDENTITY, hips + on)
	for i in RiderRig.CORE.size():
		rig.g[i] = D * rig.g[i]
	rig.write_all()
	var h: Vector3 = X * rig.g[RiderRig.HIPS].origin
	var v := (h - (c.was as Vector3)) / maxf(dt, 0.004)
	c.was = h
	if float(c.t) * quick >= CHAIN_T + 0.06 or _clip_f + _clip_s(rise_t) * float(_clip.fps) * _clip_rate >= float(c.knee) and float(c.t) > 0.16 or sim.state != SkaterSim.S.RIDE:
		var lo: Dictionary = left_on
		left_on = {"up": true, "q": _drawn_all(), "hips": h, "ankles": [X * rig.g[RiderRig.LF].origin, X * rig.g[RiderRig.RF].origin], "v": v.limit_length(1.6), "w": Vector3.ZERO, "t": 0.0, "Tmin": CHAIN_ON, "lift": lerpf(0.02, 0.09, smoothstep(0.24, 0.38, h.y - on.y - _floor)),
			"board": lo.board, "bt": lo.bt, "bT": lo.bT, "by": lo.get("by", (lo.board as Transform3D).origin.y)}


## Who pushes (or is off the ground again) is drawn the quicker.
func _quick() -> float:
	return 1.0 + 1.3 * smoothstep(0.5, 1.8, Vector3(sim.vel.x, 0, sim.vel.z).length()) + (1.1 if sim.state != SkaterSim.S.RIDE else 0.0)


## His board comes to him along the ground, on its wheels, if it lies near: on its wheels first, and down on to the ground; then it rolls, lengthwise, and turns as it comes to a stop.
func _board_comes(dt: float) -> void:
	left_on.bt = float(left_on.bt) + dt * _quick()
	var b0: Transform3D = left_on.board
	var b1 := anim.board.global_transform
	var off := b1.origin - b0.origin
	if off.length() >= 3.0:
		return
	var tb: float = left_on.bt
	var t0: float = (left_on.bT as Array)[0]
	var t1: float = (left_on.bT as Array)[1]
	var kb := smoothstep(0.0, 1.0, clampf((tb - t0) / maxf(t1 - t0, 0.01), 0.0, 1.0))
	if kb >= 1.0:
		return
	var kr := smoothstep(0.0, 0.20, tb)
	var q_b := b0.basis.get_rotation_quaternion()
	var up0 := q_b * Vector3.UP
	var up1 := b1.basis.y.normalized()
	var over_ := up0.angle_to(up1)
	var ax := up0.cross(up1)
	ax = ax.normalized() if ax.length() > 0.30 else (q_b * Vector3.BACK) * (1.0 if ax.dot(q_b * Vector3.BACK) >= 0.0 else -1.0)
	var flat_ := (Quaternion(ax, over_) * q_b).normalized()
	var part_ := (Quaternion(ax, over_ * kr) * q_b).normalized()
	# (which way it points: along its way while it rolls, and then as he rides)
	var turn := 0.0
	var f0 := flat_ * Vector3.BACK
	f0 -= up1 * f0.dot(up1)
	var f1 := b1.basis.z.normalized()
	var end := f0.normalized().signed_angle_to(f1 - up1 * f1.dot(up1), up1)
	var way := off - up1 * off.dot(up1)
	if way.length() > 0.35:
		var a := f0.normalized().signed_angle_to(way.normalized(), up1)
		if absf(a) > PI * 0.5:
			a -= signf(a) * PI
		# (the shorter way round to how he rides: either end may be the nose of it as it rolls, but not in the end)
		turn = lerpf(a * smoothstep(0.0, 0.22, kb), end, smoothstep(0.62, 1.0, kb))
	else:
		turn = end * kb
	var bq := (Quaternion(up1, turn) * part_).normalized()
	var o := b0.origin.lerp(b1.origin, kb)
	o.y = lerpf(b0.origin.y, b1.origin.y, kr) + 0.10 * sin(PI * kr) * clampf(over_ / PI, 0.0, 1.0)
	# (on the ground that is there)
	if wq.ray(b1.origin + Vector3.UP * 0.3, b1.origin - Vector3.UP * 0.4):
		var over := b1.origin.y - wq.hit_pos.y
		if wq.ray(Vector3(o.x, b1.origin.y + 0.5, o.z), Vector3(o.x, b1.origin.y - 0.9, o.z)) and wq.hit_n.y > 0.8:
			o.y = lerpf(o.y, wq.hit_pos.y + over, kr)
	# (up a kerb and down one no quicker than a wheel goes)
	left_on.by = move_toward(float(left_on.get("by", b0.origin.y)), o.y, 3.2 * dt)
	o.y = float(left_on.by)
	anim.board.global_transform = Transform3D(Basis(bq).scaled(b1.basis.get_scale()), o)


## Comes up on to his board: the hips over it and the feet on to it first, deep in the knees, then up.
func _come_up(dt: float) -> void:
	left_on.t = float(left_on.t) + dt * _quick()
	var t_ := float(left_on.t)
	if not left_on.has("T"):
		# (longer, the further it is: nobody's hips go faster than five and a half metres a second)
		var off_: Vector3 = anim.global_transform * rig.g[RiderRig.HIPS].origin - (left_on.hips as Vector3)
		left_on.T = maxf(maxf(float(left_on.get("Tmin", UP_T)), 0.0 if left_on.has("Tmin") else float((left_on.bT as Array)[1]) / 0.52), 0.46 * Vector3(off_.x, 0.0, off_.z).length() + 0.10 * maxf(0.0, absf(off_.y) - 0.6))
	var u := t_ / float(left_on.T)
	if u >= 1.0:
		left_on = {}
		return
	var X := anim.global_transform
	var now := _drawn_all()
	var h1: Vector3 = X * rig.g[RiderRig.HIPS].origin
	var ank: Array[Vector3] = [X * rig.g[RiderRig.LF].origin, X * rig.g[RiderRig.RF].origin]
	var base := (ank[0].y + ank[1].y) * 0.5
	var goes := 1.0 - exp(-t_ / 0.07)
	var h0: Vector3 = (left_on.hips as Vector3) + (left_on.v as Vector3) * 0.07 * goes
	h0.y = maxf(h0.y, minf(float((left_on.hips as Vector3).y), base + 0.05))
	var dip := 1.0 - smoothstep(0.38, 0.75, h0.y - base)
	# how he is turned: from how he was to how he rides, bent over it on the way
	var bend := dip * sin(PI * clampf(u / 0.95, 0.0, 1.0))
	var to_h := (Quaternion((now[RiderRig.HIPS] * Vector3.RIGHT).normalized(), deg_to_rad(38.0) * bend) * now[RiderRig.HIPS]).normalized()
	var q0: Array[Quaternion] = left_on.q
	if not left_on.has("d"):
		var d_: Array[Vector3] = []
		for b in now.size():
			var p: int = rig.parent[b]
			var r1 := now[b] if p >= 0 else to_h
			var r0 := q0[b]
			if p >= 0:
				r1 = (now[p].inverse() * r1).normalized()
				r0 = (q0[p].inverse() * r0).normalized()
			var rel := (r0 * r1.inverse()).normalized()
			d_.append(RiderAnimator._log(rel if rel.w >= 0.0 else -rel))
		left_on.d = d_
		left_on.first = 0 if (ank[0] - (left_on.ankles[0] as Vector3)).length() <= (ank[1] - (left_on.ankles[1] as Vector3)).length() else 1
	var d: Array[Vector3] = left_on.d
	var q: Array[Quaternion] = now.duplicate()
	for b in q.size():
		var p: int = rig.parent[b]
		if p < 0:
			q[b] = (RiderAnimator._exp((left_on.w as Vector3) * 0.06 * goes * (1.0 - smoothstep(0.0, 0.5, u))) * RiderAnimator._exp(d[b] * (1.0 - smoothstep(0.0, 0.56, u))) * to_h).normalized()
			continue
		var a := 1.0 - (smoothstep(0.08, 0.74, u) if b >= RiderRig.LSH and b <= RiderRig.RH else smoothstep(0.04, 0.70, u))
		q[b] = (q[p] * (RiderAnimator._exp(d[b] * a) * (now[p].inverse() * now[b]).normalized())).normalized()
	# where his hips are
	var k := smoothstep(0.0, 0.58, u)
	var hips := h0.lerp(h1, k)
	hips.y = lerpf(lerpf(h0.y, lerpf(h1.y, base + (0.31 if left_on.has("Tmin") else 0.37), dip), smoothstep(0.0, 0.46, u)), h1.y, smoothstep(0.41 if left_on.has("Tmin") else 0.46, 1.0, u))
	# the feet: the nearer one first, over the ground, and down on to it
	for s in 2:
		var ul := RiderRig.LUL if s == 0 else RiderRig.RUL
		var ll := RiderRig.LLL if s == 0 else RiderRig.RLL
		var kf := smoothstep(0.03, 0.42 if left_on.has("Tmin") else 0.46, u) if s == int(left_on.first) else (smoothstep(0.20, 0.68, u) if left_on.has("Tmin") else smoothstep(0.16, 0.66, u))
		var A := ((left_on.ankles[s] as Vector3) + (left_on.v as Vector3) * 0.07 * goes).lerp(ank[s], kf)
		A.y = maxf(A.y, minf(float((left_on.ankles[s] as Vector3).y), base)) + (float(left_on.lift) if left_on.has("Tmin") else 0.12) * sin(PI * kf) * (1.0 - kf * 0.4)
		var l1 := float(rig.len_ul[s])
		var l2 := float(rig.len_ll[s])
		var H := hips + q[RiderRig.HIPS] * (rig.rest_g[ul].origin - rig.rest_g[RiderRig.HIPS].origin)
		# (a leg that is thrown up or lies behind him swings round his hip, and is not drawn through it)
		if not left_on.has("l%d" % s):
			left_on["l%d" % s] = (left_on.ankles[s] as Vector3) - H
		var l0: Vector3 = left_on["l%d" % s]
		var l_ := ank[s] - H
		var wide := smoothstep(0.9, 1.7, l0.angle_to(l_)) * (1.0 - kf)
		if wide > 0.0:
			var axis_ := l0.cross(l_)
			axis_ = axis_.normalized() if axis_.length() > 0.05 else (q[RiderRig.HIPS] * Vector3.RIGHT)
			A = A.lerp(H + l0.normalized().rotated(axis_, l0.angle_to(l_) * kf) * lerpf(l0.length(), l_.length(), kf), wide)
			A.y = maxf(A.y, minf(float((left_on.ankles[s] as Vector3).y), base))
		var K := H + q[ul] * Vector3(0, -l1, 0)
		var dd := A - H
		var D := clampf(dd.length(), absf(l1 - l2) + 0.05, (l1 + l2) * 0.999)
		var n := dd.normalized()
		var pole := (K - H) - n * (K - H).dot(n)
		var out_ := q[RiderRig.HIPS] * Vector3(0.35 if s == 0 else -0.35, 0.0, 1.0)
		pole = pole.normalized() * 0.5 * (1.0 - bend) + (out_ - n * out_.dot(n)).normalized() * (0.35 + bend)
		pole -= n * pole.dot(n)
		if pole.length() < 0.01:
			pole = q[RiderRig.HIPS] * Vector3.BACK
		pole = pole.normalized()
		var poles: Array = left_on.get("poles", [Vector3.ZERO, Vector3.ZERO])
		var old: Vector3 = (poles[s] as Vector3) - n * (poles[s] as Vector3).dot(n)
		if old.length() < 0.05:
			# (the first: where his knee is)
			old = (K - H) - n * (K - H).dot(n)
		if old.length() > 0.02:
			var round_ := old.normalized().signed_angle_to(pole, n)
			var most_ := 13.0 * maxf(dt, 0.004)
			if absf(round_) > most_ and u < 0.97:
				pole = old.normalized().rotated(n, signf(round_) * most_)
		poles[s] = pole
		left_on.poles = poles
		var ca := clampf((l1 * l1 + D * D - l2 * l2) / (2.0 * l1 * D), -1.0, 1.0)
		var K2 := H + n * (l1 * ca) + pole * (l1 * sqrt(1.0 - ca * ca))
		var t1: Vector3 = rig.rest_g[ll].origin - rig.rest_g[ul].origin
		var t2: Vector3 = rig.rest_g[RiderRig.LF if s == 0 else RiderRig.RF].origin - rig.rest_g[ll].origin
		var his := _leg_is(now, ul, ll, t1, t2)
		# (never the other way round from one picture to the next)
		var tws: Array = left_on.get("tws", [[INF, INF], [INF, INF]])
		for j in 2:
			var is_: float = his["t%d" % (j + 1)]
			if is_finite(tws[s][j]):
				is_ += TAU * roundf((float(tws[s][j]) - is_) / TAU)
			his["t%d" % (j + 1)] = is_
			tws[s][j] = is_
		left_on.tws = tws
		var tw := smoothstep(0.35, 1.0, u)
		var foot := RiderRig.LF if s == 0 else RiderRig.RF
		var kn := smoothstep(0.80, 1.0, u)
		# (and at the end it is his leg as he rides, knee and all)
		var qu := (Quaternion((K2 - H).normalized(), float(his.t1) * tw) * Afoot._bone(K2 - H, pole.cross(n))).normalized()
		var ql := (Quaternion((H + n * D - K2).normalized(), float(his.t2) * tw) * Afoot._bone(H + n * D - K2, pole.cross(n))).normalized()
		qu = qu.slerp(now[ul], kn)
		ql = ql.slerp(now[ll], kn)
		# (... and at the beginning as it was, turned about itself and all; by and by)
		if not left_on.has("e%d" % s):
			left_on["e%d" % s] = [RiderAnimator._log(_short((q0[ul] * qu.inverse()).normalized())), RiderAnimator._log(_short((q0[ll] * ql.inverse()).normalized())), RiderAnimator._log(_short((q0[foot] * now[foot].inverse()).normalized()))]
		var e: Array = left_on["e%d" % s]
		var was_ := 1.0 - smoothstep(0.0, 0.66, u)
		q[ul] = (RiderAnimator._exp((e[0] as Vector3) * was_) * qu).normalized()
		q[ll] = (RiderAnimator._exp((e[1] as Vector3) * was_) * ql).normalized()
		# (and no thigh or shin turns faster than 1200 degrees a second)
		var last: Array = left_on.get("leg%d" % s, [q0[ul], q0[ll]])
		for j in 2:
			var b_ := ul if j == 0 else ll
			var an := (last[j] as Quaternion).angle_to(q[b_])
			var most := deg_to_rad(1200.0) * maxf(dt, 0.004)
			if an > most:
				q[b_] = (last[j] as Quaternion).slerp(q[b_], most / an).normalized()
		left_on["leg%d" % s] = [q[ul], q[ll]]
		q[foot] = (RiderAnimator._exp((e[2] as Vector3) * (1.0 - kf)) * now[foot]).normalized()
		var toe := RiderRig.LT if s == 0 else RiderRig.RT
		q[toe] = (q[foot] * (RiderAnimator._exp(d[toe] * (1.0 - kf)) * (now[foot].inverse() * now[toe]).normalized())).normalized()
	# in the frame the rider is drawn in
	var Xi := X.affine_inverse()
	rig.g[RiderRig.HIPS] = Xi * Transform3D(Basis(q[RiderRig.HIPS]) * Basis(_rest_q[RiderRig.HIPS]), hips)
	for i in ORDER:
		var par: int = rig.parent[i]
		var o: Vector3 = rig.g[par] * (rig.rest_g[par].affine_inverse() * rig.rest_g[i].origin)
		rig.g[i] = Transform3D(Xi.basis * Basis(q[i]) * Basis(_rest_q[i]), o)
	rig.write_all()

static func _short(a: Quaternion) -> Quaternion:
	return a if a.w >= 0.0 else -a


const HAND := 0.36


## Called with the rider as he is drawn on his board again, for a moment after that: goes over from how he came on to it.
func go_over(dt: float) -> void:
	if left_on.is_empty():
		return
	if left_on.has("up"):
		if left_on.has("chain"):
			_gets_up_to_it(dt)
		else:
			_come_up(dt)
		if left_on.has("up"):
			_board_comes(dt)
		return
	left_on.t = float(left_on.t) + dt
	var w := 1.0 - smoothstep(0.0, HAND, left_on.t)
	if w <= 0.0:
		left_on = {}
		return
	var X := anim.global_transform
	var now := _drawn_all()
	var h1 := X * rig.g[RiderRig.HIPS].origin
	var ank: Array[Vector3] = [X * rig.g[RiderRig.LF].origin, X * rig.g[RiderRig.RF].origin]
	if not left_on.has("off"):
		left_on.off = (left_on.hips as Vector3) + (left_on.v as Vector3) * dt - h1
		# (they have come as far as he has since then: without that both feet stood still in this one picture, and the one on the board slid 5 cm back on it)
		var on_ := (left_on.v as Vector3) * dt
		left_on.aoff = [(left_on.ankles[0] as Vector3) + on_ - ank[0], (left_on.ankles[1] as Vector3) + on_ - ank[1]]
	var q0: Array[Quaternion] = (left_on.q as Array[Quaternion]).duplicate()
	var w1: Array[Vector3] = left_on.w
	for b in q0.size():
		q0[b] = (RiderAnimator._exp(w1[b] * 0.06 * (1.0 - exp(-float(left_on.t) / 0.06))) * q0[b]).normalized()
	var q: Array[Quaternion] = now.duplicate()
	# (never the other way round from one picture to the next, however far apart they are)
	var fresh := not left_on.has("r1")
	if fresh:
		left_on.r1 = now.duplicate()
		left_on.r0 = now.duplicate()
	for b in q.size():
		var p: int = rig.parent[b]
		var r1 := now[b]
		var r0 := q0[b]
		if p >= 0:
			r1 = (now[p].inverse() * r1).normalized()
			r0 = (q0[p].inverse() * r0).normalized()
		if fresh:
			if r1.dot(r0) < 0.0:
				r0 = -r0
		else:
			if r1.dot(left_on.r1[b]) < 0.0:
				r1 = -r1
			if r0.dot(left_on.r0[b]) < 0.0:
				r0 = -r0
		left_on.r1[b] = r1
		left_on.r0[b] = r0
		var r := r1.slerpni(r0, w).normalized()
		q[b] = r if p < 0 else (q[p] * r).normalized()
	if fresh:
		left_on.tw = {}
	Afoot.arms(q, now, q0, w, left_on.tw)
	var hips: Vector3 = h1 + (left_on.off as Vector3) * w
	# the foot that is on it stays on it, the other comes after
	for s in 2:
		var ul := RiderRig.LUL if s == 0 else RiderRig.RUL
		var ll := RiderRig.LLL if s == 0 else RiderRig.RLL
		var k := w if s == int(left_on.s) else w * w
		var A := ank[s] + (left_on.aoff[s] as Vector3) * k
		if s != int(left_on.s):
			A.y += 0.07 * pow(sin(PI * clampf(float(left_on.t) / HAND, 0.0, 1.0)), 2.0)
			# (it goes on as it was going)
			A += ((left_on.av[s] as Vector3) - (left_on.v as Vector3)) * float(left_on.t) * exp(-float(left_on.t) / 0.09)
		var l1 := float(rig.len_ul[s])
		var l2 := float(rig.len_ll[s])
		var H := hips + q[RiderRig.HIPS] * (rig.rest_g[ul].origin - rig.rest_g[RiderRig.HIPS].origin)
		var K := H + q[ul] * Vector3(0, -l1, 0)
		var d := A - H
		var D := clampf(d.length(), absf(l1 - l2) + 0.05, (l1 + l2) * 0.999)
		var n := d.normalized()
		var pole := (K - H) - n * (K - H).dot(n)
		if pole.length() < 0.01:
			pole = q[RiderRig.HIPS] * Vector3.BACK
		pole = pole.normalized()
		# (the knee of a leg that is nearly straight does not go over to the other side in a picture)
		var poles: Array = left_on.get("poles", [Vector3.ZERO, Vector3.ZERO])
		var old: Vector3 = (poles[s] as Vector3) - n * (poles[s] as Vector3).dot(n)
		if old.length() > 0.05:
			var round_ := old.normalized().signed_angle_to(pole, n)
			var most_ := lerpf(17.0, 60.0, smoothstep(0.86, 1.0, float(left_on.t) / HAND)) * maxf(dt, 0.004)
			if absf(round_) > most_:
				pole = old.normalized().rotated(n, signf(round_) * most_)
		poles[s] = pole
		left_on.poles = poles
		var ca := clampf((l1 * l1 + D * D - l2 * l2) / (2.0 * l1 * D), -1.0, 1.0)
		var K2 := H + n * (l1 * ca) + pole * (l1 * sqrt(1.0 - ca * ca))
		var fq := q[RiderRig.LF if s == 0 else RiderRig.RF]
		# (and turned about themselves, in the end, as the rider has them: a thigh turned by 42 degrees in the last picture of it)
		var t1: Vector3 = rig.rest_g[ll].origin - rig.rest_g[ul].origin
		var t2: Vector3 = rig.rest_g[RiderRig.LF if s == 0 else RiderRig.RF].origin - rig.rest_g[ll].origin
		var his := _leg_is(now, ul, ll, t1, t2)
		# (never the other way round from one picture to the next: at half a turn a thigh was turned by 34 degrees in a picture)
		var tws: Array = left_on.get("tws", [[INF, INF], [INF, INF]])
		for j in 2:
			var is_: float = his["t%d" % (j + 1)]
			if is_finite(tws[s][j]):
				is_ += TAU * roundf((float(tws[s][j]) - is_) / TAU)
			his["t%d" % (j + 1)] = is_
			tws[s][j] = is_
		left_on.tws = tws
		q[ul] = (Quaternion((K2 - H).normalized(), float(his.t1) * (1.0 - w)) * Afoot._bone(K2 - H, pole.cross(n))).normalized()
		q[ll] = (Quaternion((H + n * D - K2).normalized(), float(his.t2) * (1.0 - w)) * Afoot._bone(H + n * D - K2, pole.cross(n))).normalized()
		q[RiderRig.LF if s == 0 else RiderRig.RF] = fq
	# in the frame the rider is drawn in
	var Xi := X.affine_inverse()
	rig.g[RiderRig.HIPS] = Xi * Transform3D(Basis(q[RiderRig.HIPS]) * Basis(_rest_q[RiderRig.HIPS]), hips)
	for i in ORDER:
		var par: int = rig.parent[i]
		var o: Vector3 = rig.g[par] * (rig.rest_g[par].affine_inverse() * rig.rest_g[i].origin)
		rig.g[i] = Transform3D(Xi.basis * Basis(q[i]) * Basis(_rest_q[i]), o)
	rig.write_all()


# ---- muscles -----------------------------------------------------------------------------------

## What a person does with himself in a fall, and how hard: a try to save it while there is time, hands out for what is coming, giving
## when it comes, small while he tumbles, loose when he slides and lies.
const SITS := 0.75               # s: who sat down hard sits so long, and then goes over on to his back


func _muscles(dt: float) -> void:
	var cx := _p1[CHEST]
	var cq := cx.basis.get_rotation_quaternion()
	var px := _p1[PELVIS]
	var cw := bodies[CHEST].angular_velocity
	var pw := bodies[PELVIS].angular_velocity
	var cv := bodies[CHEST].linear_velocity
	var sp := maxf(cv.length(), bodies[PELVIS].linear_velocity.length())
	# is the trunk on anything?
	var since := 9.0
	for i: int in [PELVIS, CHEST, HEAD, LUA, RUA]:
		since = minf(since, _touch[i])
	if sp < 1.2 and (_down >= 0.0 or slow > 0.25 and t > 0.8):
		# (he may lie on a thigh and an elbow, or have come down on his feet and stayed there)
		for i: int in ([LUL, RUL, LLA, RLA, LLL, RLL] if _down >= 0.0 and _tumbled < 3.6 else [LUL, RUL, LLA, RLA, LLL, RLL, LFT, RFT]):
			since = minf(since, _touch[i])
	var aloft := since > 0.07 and (_down < 0.0 or _tc > 0.10)
	_aloft = aloft
	_lie = move_toward(_lie, 0.0 if aloft else 1.0, dt / 0.07)
	var reach := 1.0 - smoothstep(0.28, 0.42, _tc) if aloft else 0.0
	_out_for = move_toward(_out_for, reach, dt / 0.08)
	var n := _gn.lerp(_tn, 1.0 if _tc < 1.0 and aloft else 0.0)
	n = n.normalized() if n.length() > 0.1 else Vector3.UP
	# how he turns: all of him over, or about his own length
	var both := (cw * MASS[CHEST] + pw * MASS[PELVIS]) / (MASS[CHEST] + MASS[PELVIS])
	var bu := both.normalized() if both.length() > 0.2 else Vector3.ZERO
	var spin := maxf(0.0, minf(cw.dot(bu), pw.dot(bu)))
	var roll := absf(bu.dot((cx.origin - px.origin).normalized())) * spin
	var over := sqrt(maxf(0.0, spin * spin - roll * roll))
	var tight := clampf(maxf((sp - 1.5) / 3.5, (spin - 1.8) / 4.0), 0.0, 1.0)
	_tight = lerpf(_tight, tight, 1.0 - exp(-dt / 0.06))
	# how he lies, or will when he comes down: on his front (1), his side (0) or his back (-1); and is it his head that is down
	var tau := minf(_tc, 0.45) * 0.8 if aloft else 0.0
	var aq := (RiderAnimator._exp(cw.limit_length(9.0) * tau) * cq).normalized()
	var front := -(aq * Vector3.BACK).dot(n)
	var inv := -(aq * Vector3.UP).dot(n)
	var fore := clampf(0.5 + front * 1.6, 0.0, 1.0)
	fore *= 1.0 - 0.8 * _back * clampf(1.0 - front * 2.0, 0.0, 1.0)
	var wp := smoothstep(0.30, 0.80, front)
	var wb := smoothstep(0.30, 0.80, -front)
	wb = maxf(wb, _back * clampf(1.0 - front * 2.0, 0.0, 1.0) if aloft else 0.0)
	wp = minf(wp, 1.0 - wb)
	var ws := 1.0 - wp - wb
	# going over on his head he makes a ball of himself, and stays one while he goes over: it is the back of the shoulder that comes first
	var going := clampf((over - 2.2) / 2.5, 0.0, 1.0)
	var ball := smoothstep(0.10, 0.55, inv) * going
	# (and who comes down on his hands or his head with all of him over them makes one too, and goes over the shoulder: he does not stand there on them with
	# both legs up, and folds. "stands on his hands with both legs up", the critic of round 3)
	var dives := smoothstep(0.40, 0.75, inv) if aloft and _tc < 0.60 else 0.0
	_dive = move_toward(_dive, dives, dt / 0.12)
	ball = maxf(ball, 0.9 * dives)
	# he goes over: who is being pitched over curls up for it before he is down and goes over the shoulder that leads; who has come down flat is turned across the way he
	# goes and rolls on as a log does. So far as _plan has it, or until he is slow; then his limbs are let go of
	var v_flat := cv - n * cv.dot(n)
	var go_f := v_flat.length()
	var p_ax := n.cross(v_flat / go_f) if go_f > 0.5 else Vector3.ZERO
	if _rolls > 0.0 and _roll_t < 0.0 and not rising and go_f > 3.2 and _sit < 0.2:
		if _lie < 0.3 and t > 0.05 and t < 0.8 and both.dot(p_ax) > 1.8 and (aq * Vector3.UP).dot(n) < 0.80 and front > -0.1:
			_roll_k = 1
			_roll_t = 0.0
			_rolled = 0.0
			_roll_ax = p_ax.rotated(n, _lead * 0.45)
		elif _lie > 0.6 and since < 0.05 and n.y > 0.85 and t > 0.12:
			_roll_k = 2
			_roll_t = 0.0
			_rolled = 0.0
	if _roll_t >= 0.0:
		_roll_t += dt
		if _roll_k == 1 and _lie > 0.8 and front > 0.75 and inv < 0.05:
			_roll_k = 2            # (it has become nothing: he is on his belly)
		var by := _roll_ax if _roll_k == 1 else p_ax
		_rolled += maxf(0.0, both.dot(by)) * dt
		# (nobody stops half way, on his head)
		var done := smoothstep(_rolls - 1.2, _rolls, _rolled) * (1.0 - smoothstep(0.15, 0.40, inv))
		_roll_w = smoothstep(0.0, 0.06, _roll_t) * (1.0 - done) * (1.0 - smoothstep(1.0, 1.3, _roll_t)) * smoothstep(1.4, 2.4, go_f) * (1.0 - smoothstep(0.55, 0.75, _aloft_t))
		if _roll_w <= 0.01 and _roll_t > 0.2:
			_rolls = 0.0
			_roll_t = -1.0
			_roll_w = 0.0
			_slack = 0.30
		if _roll_k == 1:
			ball = maxf(ball, 0.92 * _roll_w)
	_slack = maxf(0.0, _slack - dt)
	# (so far he has gone head over heels; who comes out of that sitting or on his knees gets up out of it)
	_tumbled += over * dt if not rising and _bold > 0.0 else 0.0
	# (nobody stays on his neck with his hips over him: who has come so far and turns no further lets go of his legs and goes on over, or down where his hips are)
	var up_now := (cx.origin - px.origin).normalized()
	_neck_t = _neck_t + dt if _bold > 0.0 and not aloft and not rising and up_now.dot(n) < -0.30 and over < lerpf(2.6, 4.4, clampf(_neck_t / 0.1, 0.0, 1.0)) else maxf(0.0, _neck_t - 3.0 * dt)
	var off_neck := smoothstep(0.02, 0.10, _neck_t)
	if off_neck > 0.0:
		if go_f > 0.8:
			_neck_go = v_flat / go_f
		var hips_ := px.origin - cx.origin
		hips_ -= n * hips_.dot(n)
		var to_n := _neck_go if _neck_go != Vector3.ZERO and hips_.dot(_neck_go) > (-0.35 if go_f > 1.0 else -0.16) else hips_.normalized()
		var ax_n := n.cross(to_n)
		# (whose feet are down before him does not go over that way, whatever pushes him: he stood on his neck for 0.7 s. Then to the side, below)
		var tn := ax_n * clampf((4.8 - both.dot(ax_n)) * 42.0, 0.0, 220.0) * off_neck * (1.0 - smoothstep(0.26, 0.40, _neck_t))
		bodies[CHEST].apply_torque(tn * 0.5)
		bodies[PELVIS].apply_torque(tn * 0.5)
	_tuck = move_toward(_tuck, maxf(ball, going if _tuck > 0.4 else 0.0) * clampf((sp - 0.8) / 1.2, 0.0, 1.0), dt / (0.09 if ball > _tuck else 0.22))
	_tuck = maxf(_tuck, _gather)
	# rolling like a log: long and narrow
	_log = move_toward(_log, maxf(clampf((roll - 2.5) / 3.0, 0.0, 1.0), 0.75 * _roll_w if _roll_k == 2 else 0.0) * _lie * (1.0 - _tuck), dt / 0.12)
	# ... and who goes over at speed goes on going over: he rolls out of it as long as there is speed in it, over the shoulder or along himself
	var d_ := cv - n * cv.dot(n)
	if _lie > 0.5 and d_.length() > 1.8:
		var far := d_.length()
		d_ /= far
		var ax := n.cross(d_)
		var u_ := (cx.origin - px.origin).normalized()
		var on := _tuck * clampf((far - 1.8) / 1.5, 0.0, 1.0)
		if _roll_w > 0.05 and _roll_k == 1:
			var tq := _roll_ax * clampf((minf(9.4, 1.7 * far) - both.dot(_roll_ax)) * 32.0, 0.0, 230.0) * _roll_w
			# (over the shoulder that leads, and not over his face)
			var xl_ := cq * Vector3.RIGHT * _lead
			xl_ -= n * xl_.dot(n)
			if _rolled < 1.2 and xl_.length() > 0.25:
				tq += n * clampf(atan2(xl_.cross(d_).dot(n), xl_.dot(d_)) * 90.0 - both.dot(n) * 22.0, -95.0, 95.0) * _roll_w * (1.0 - smoothstep(0.6, 1.2, _rolled))
			bodies[CHEST].apply_torque(tq * 0.6)
			bodies[PELVIS].apply_torque(tq * 0.4)
		elif _roll_w > 0.05:
			# across the way he goes, and then over and over
			var flat_u := u_ - n * u_.dot(n)
			var al_ := absf(flat_u.dot(ax))
			# (which way round: that does not change its mind while he lies straight along)
			if _roll_side == 0.0 or al_ > 0.35:
				_roll_side = signf(flat_u.dot(ax)) if al_ > 0.12 else _lead
			var to_ax := ax * _roll_side
			var turn_ := atan2(flat_u.cross(to_ax).dot(n), flat_u.dot(to_ax)) if flat_u.length() > 0.25 else 0.0
			var tq := n * clampf(turn_ * 190.0 - both.dot(n) * 20.0, -190.0, 190.0) * (1.0 - 0.6 * al_)
			tq += ax * clampf((minf(9.0, 1.7 * far) - both.dot(ax)) * 26.0, 0.0, 160.0) * smoothstep(0.35, 0.80, al_)
			bodies[CHEST].apply_torque(tq * 0.6 * _roll_w)
			bodies[PELVIS].apply_torque(tq * 0.4 * _roll_w)
		elif on > 0.05:
			var tq := ax * clampf((minf(8.2, 1.2 * far) - both.dot(ax)) * 36.0, 0.0, 150.0) * on
			bodies[CHEST].apply_torque(tq * 0.6)
			bodies[PELVIS].apply_torque(tq * 0.4)
		on = _log * clampf((far - 1.8) / 1.5, 0.0, 1.0) * clampf(1.6 - 2.4 * absf(u_.dot(d_)), 0.0, 1.0)
		if on > 0.05:
			var l := u_ * signf(u_.dot(ax))
			var tq := l * clampf((minf(9.5, 2.1 * far) - both.dot(l)) * 9.0, 0.0, 46.0) * on
			bodies[CHEST].apply_torque(tq * 0.6)
			bodies[PELVIS].apply_torque(tq * 0.4)
	# on his front and straight, sliding: nobody stays so. One shoulder is drawn in and he goes over it, across the way he slides, and small
	var flat_v := cv - n * cv.dot(n)
	var plank := wp > 0.55 and _lie > 0.9 and _tuck < 0.25 and _log < 0.25 and _gather_t <= 0.0 and both.length() < 2.8 and flat_v.length() > 0.9 and flat_v.length() < 7.0 and _over_w == 0.0 and not rising
	_plank = _plank + dt if plank else maxf(0.0, _plank - dt * 2.0)
	if _plank > 0.09 and _over_n < 2 and _turn_s == 0.0:
		var xl := cq * Vector3.RIGHT
		xl -= n * xl.dot(n)
		var fd := flat_v.normalized()
		_turn_s = signf(xl.dot(fd)) if absf(xl.dot(fd)) > 0.12 else _lead
		_turn_t = 0.0
		_over_n += 1
	if _turn_s != 0.0:
		_turn_t += dt
		var go_ := flat_v.length()
		_over_w = smoothstep(0.0, 0.10, _turn_t) * (1.0 - smoothstep(0.50, 0.72, _turn_t)) * clampf((go_ - 0.3) / 0.8, 0.0, 1.0)
		if _turn_t > 0.72 or go_ < 0.3 and _turn_t > 0.2 or aloft:
			_turn_s = 0.0
			_over_w = 0.0
			_plank = 0.0
		elif go_ > 0.2:
			var fd := flat_v / go_
			var xl := cq * Vector3.RIGHT * _turn_s
			xl -= n * xl.dot(n)
			var ua := (cx.origin - px.origin).normalized()
			var yaw_ := atan2(xl.cross(fd).dot(n), xl.dot(fd)) if xl.length() > 0.25 else 0.0
			var tq := n * clampf(yaw_ * 130.0 - both.dot(n) * 26.0, -110.0, 110.0)
			# (round himself: over the shoulder that goes before)
			var rl := ua * -_turn_s
			tq += rl * clampf((lerpf(3.4, 6.2, clampf(go_ / 4.0, 0.0, 1.0)) - both.dot(rl)) * 17.0, 0.0, 74.0)
			bodies[CHEST].apply_torque(tq * 0.58 * _over_w)
			bodies[PELVIS].apply_torque(tq * 0.42 * _over_w)
	# who lies on his front and has nearly stopped does not lie there like a plank: one knee comes up beside him, along the ground
	var prone_ := wp > 0.55 and _lie > 0.9 and _tuck < 0.25 and _log < 0.25 and _gather_t <= 0.0 and flat_v.length() < 2.2 and not rising and not aloft
	if prone_ and _prone == 0.0:
		_prone_s = _turn_s if _turn_s != 0.0 else (1.0 if _bent(0) >= _bent(1) else -1.0)
	_prone = move_toward(_prone, 1.0 if prone_ else 0.0, dt / (0.42 if prone_ else 0.20))
	_prone_t = _prone_t + dt if _prone > 0.0 else 0.0
	# feet first and fast: the legs take what they can of it
	var gear := smoothstep(2.0, 3.6, -cv.dot(n)) * smoothstep(0.25, 0.7, (px.basis * Vector3.UP).dot(n)) if aloft else 0.0
	_gear = move_toward(_gear, gear * (1.0 - _tuck), dt / 0.06)
	var hold_up := _gear * smoothstep(0.10, 0.25, _aloft_t) * (1.0 - smoothstep(0.05, 0.14, minf(_touch[LFT], _touch[RFT])))
	if hold_up > 0.02:
		# and the hips keep his back up
		var u := (cx.origin - px.origin).normalized()
		var go := cv - n * cv.dot(n)
		# (his feet stop and he does not; and legs that fold bend a man over them)
		var over_ := cq * Vector3.BACK
		over_ -= n * over_.dot(n)
		var to := (n + (go.limit_length(8.0) * 0.03 + over_.limit_length(1.0) * 0.40 if _back == 0.0 else go.limit_length(8.0) * -0.02)).normalized()
		var tw := (cw + pw) * 0.5
		tw -= u * tw.dot(u)
		var tq := (u.cross(to) * 520.0 - tw * 46.0).limit_length(480.0) * hold_up
		bodies[CHEST].apply_torque(tq * 0.62)
		bodies[PELVIS].apply_torque(tq * 0.38)
		bodies[LUL].apply_torque(tq * -0.5)
		bodies[RUL].apply_torque(tq * -0.5)
	# sat down and nearly stopped: he stays sitting
	var upright := (cx.origin - px.origin).normalized()
	if _sit_t > 0.15 and _sit < 0.4 and _sit_t < SITS:
		_sit_t = SITS             # (who has sat and gone over does not sit up again)
	var sit := 1.0 if (_sit_t < SITS or _hurt_v < 2.6 and _sit > 0.0) and _lie > 0.9 and _touch[PELVIS] < 0.5 and upright.dot(n) > (0.30 if _sit > 0.5 else 0.50) and sp < (2.7 if _sit > 0.5 else 1.9) and _tuck < 0.1 and n.y > 0.8 else 0.0
	_sit = move_toward(_sit, sit, dt / (0.06 if sit > _sit else 0.25))
	# (or leans back on his arms: he does not sink on to his back first)
	_sits_up = maxf(_sit, _lie * smoothstep(0.10, 0.24, upright.dot(n)) * smoothstep(0.35, 0.65, -front) * (1.0 - smoothstep(1.2, 1.8, sp))) * smoothstep(3.2, 4.2, _tumbled)
	_sit_t = _sit_t + dt if _sit > 0.5 or _sit_t >= SITS else maxf(0.0, _sit_t - dt * 0.5)
	# (who sat down hard does not stay so: he goes over on to his back)
	# (who comes out of a roll sitting does: he gets up out of it)
	var sinks := smoothstep(0.16, 0.75, _sit_t) * clampf((_hurt_v - 2.2) / 1.6, 0.0, 1.0) * (1.0 - smoothstep(3.2, 4.2, _tumbled))
	if _sit > 0.02:
		var ahead_ := cq * Vector3.BACK
		ahead_ -= n * ahead_.dot(n)
		var to_ := (n - ahead_.limit_length(1.0) * lerpf(0.22, 2.6, sinks)).normalized()
		var sw := (cw + pw) * 0.5
		var tw_ := sw.dot(upright)
		sw -= upright * tw_
		var st := (upright.cross(to_) * lerpf(620.0, 160.0, sinks) - sw * lerpf(lerpf(66.0, 120.0, clampf(_sit_t / 0.8, 0.0, 1.0)), 190.0, smoothstep(3.2, 4.2, _tumbled))).limit_length(lerpf(150.0, 260.0, clampf(sp / 1.5, 0.0, 1.0))) * _sit
		# (nor does he turn round on his seat)
		bodies[CHEST].apply_torque(st * 0.75 - upright * tw_ * 5.0 * _sit)
		bodies[PELVIS].apply_torque(st * 0.25 - upright * tw_ * 4.0 * _sit)
	# in a heap, his hips over his shoulders: he does not stay so, he goes over to the side he leans to
	_heap = move_toward(_heap, 1.0 if _lie > 0.9 and (px.origin - cx.origin).dot(n) > 0.12 and upright.dot(n) < -0.25 and sp < 3.0 and _tuck < 0.3 else 0.0, dt / 0.12)
	if _heap > 0.0:
		var l_ := px.basis.x
		var ax_ := px.origin - cx.origin
		ax_ -= n * ax_.dot(n)
		if ax_.length() > 0.04:
			ax_ = ax_.normalized()
			var high_ := l_.dot(n)
			var way_ := signf(high_ * ax_.cross(l_).dot(n)) if absf(high_) > 0.04 else _lead
			var side_ := _heap * (1.0 + 1.2 * smoothstep(0.26, 0.44, _neck_t))
			bodies[PELVIS].apply_torque(ax_ * way_ * 55.0 * side_)
			bodies[CHEST].apply_torque(ax_ * way_ * 30.0 * side_)
	_run += dt * 11.5
	for s in 2:
		_wind[s] += dt * 10.0 * (1.0 if fore > 0.4 else -1.0)
	var want: Array[Quaternion] = []
	var k: PackedFloat32Array = []
	want.resize(N)
	k.resize(N)
	want[PELVIS] = Quaternion.IDENTITY
	# --- the back
	var spine := lerpf(lerpf(4.0, 24.0 * wb + 10.0 * ws - 2.0 * wp, _out_for), lerpf(22.0, 30.0, _bold) * wb + lerpf(14.0, 24.0, _bold) * ws - lerpf(lerpf(6.0, 2.0, _bold), lerpf(20.0, 18.0, _bold), _tight) * wp, _lie)
	spine = lerpf(lerpf(spine, 22.0, _sit), 38.0, maxf(_tuck, 0.9 * hold_up * (1.0 - _back)))
	var turn := -_lead * lerpf(0.0, 30.0, _out_for * (1.0 - _lie)) * (1.0 if front > -0.3 else -1.0)
	if acting > 0.0:
		spine = lerpf(spine, lerpf(14.0, 32.0, _ache) + 5.0 * sin(_breath * 0.5), acting)
		# (and off his front on to his side, to be able to hold it)
		var over_ := upright * (_lead * 42.0 * acting * smoothstep(0.35, 0.8, _ache) * smoothstep(0.25, 0.6, front) * smoothstep(0.15, 0.6, _acted))
		bodies[CHEST].apply_torque(over_ * 0.55)
		bodies[PELVIS].apply_torque(over_ * 0.45)
	want[CHEST] = _rx(spine) * Quaternion(Vector3.UP, deg_to_rad(turn))
	k[CHEST] = lerpf(0.85, lerpf(lerpf(lerpf(0.20, 0.34, _bold), lerpf(0.70, 0.72, _bold), _tight), 0.8, _sit), _lie)
	k[CHEST] = lerpf(k[CHEST], 0.8, acting * _ache)
	# --- the head is kept away from what comes
	var g := cq.inverse() * -n
	# (chin in if it is the back of his head that comes; who goes down on his front looks up)
	var chin := 1.0 - wp * (1.0 - _tuck)
	var away := -Vector3(g.x, 0, g.z) * (1.0 - chin * smoothstep(0.30, 0.75, g.y)) + Vector3(-0.35 * _lead, 0, 1.0) * chin * smoothstep(0.25, 0.75, g.y)
	var close := clampf(_out_for + _lie * clampf(sp / 1.2, 0.0, 1.0), 0.0, 1.0)
	var tilt := deg_to_rad(54.0) * clampf(away.length(), 0.0, 1.0) * close
	want[HEAD] = Quaternion(Vector3.UP.cross(away).normalized(), tilt) if away.length() > 0.05 and tilt > 0.01 else Quaternion.IDENTITY
	k[HEAD] = lerpf(0.5, 1.0, close) * lerpf(1.0, 0.22, _lie * (1.0 - clampf(sp / 1.0, 0.0, 1.0)))
	# (who comes to lie on his front turns his face to the side; whom it hurts does not keep his head still)
	var up_look := wp * _lie * close
	if up_look > 0.01:
		want[HEAD] = (want[HEAD] as Quaternion).slerp(Quaternion(Vector3.UP, deg_to_rad(-40.0 * _lead)) * _rx(-40.0), up_look)
		k[HEAD] = lerpf(k[HEAD], 1.6, up_look)
	var aside := wp * _lie * (1.0 - close)
	if aside > 0.01:
		want[HEAD] = (want[HEAD] as Quaternion).slerp(Quaternion(Vector3.UP, deg_to_rad(-55.0 * _lead)) * _rx(-16.0), aside)
		k[HEAD] = maxf(k[HEAD], 1.0 * aside)
	var chin_ := maxf(_roll_w if _roll_k == 1 else 0.0, maxf(maxf(_dive * _bold, off_neck), _bold * smoothstep(0.05, 0.40, inv) if aloft and _tc < 0.6 else 0.0))
	if chin_ > 0.01:
		# (chin on his chest, and the ear to the shoulder that does not lead)
		want[HEAD] = (want[HEAD] as Quaternion).slerp(Quaternion(Vector3.BACK, deg_to_rad(24.0) * _lead) * _rx(44.0), chin_)
		k[HEAD] = maxf(k[HEAD], 1.8 * chin_)
	if acting > 0.01:
		var roll_ := Quaternion(Vector3.UP, deg_to_rad(22.0 * sin(_breath * 0.62 + 1.0))) * _rx(16.0)
		want[HEAD] = (want[HEAD] as Quaternion).slerp(roll_, acting * (1.0 - aside))
		k[HEAD] = maxf(k[HEAD], 0.5 * acting)
	# (and what neither does is kept off it by the neck: as long as he slides his face does not go along on the ground; people who slide on their front have it up)
	if _lie > 0.15 and sp > 0.35 and wp > 0.10:
		var hq_ := _p1[HEAD].basis.get_rotation_quaternion()
		var looks_ := hq_ * Vector3.BACK
		var nose := _p1[HEAD].origin + hq_ * Vector3(0, 0.005, 0.065)
		if wq.touch(nose, 0.075):
			var from_ := nose - wq.hit_pos
			var dist_ := from_.length()
			var lift_ := from_ / dist_ if dist_ > 0.004 else (wq.hit_n if wq.hit_n.length_squared() > 0.5 else Vector3.UP)
			if looks_.dot(lift_) < -0.2:
				var wt_ := clampf((0.075 - dist_) / 0.040, 0.0, 1.0) * smoothstep(0.35, 0.9, sp) * (1.0 - smoothstep(0.2, 0.6, _tuck))
				var axis_ := looks_.cross(lift_)
				if axis_.length() > 0.05:
					bodies[HEAD].apply_torque(axis_.normalized() * NECK_LIFT * wt_)
					bodies[CHEST].apply_torque(-axis_.normalized() * NECK_LIFT * wt_)
				bodies[HEAD].apply_central_force(lift_ * 150.0 * wt_)
				bodies[CHEST].apply_central_force(-lift_ * 150.0 * wt_)
	# --- the legs
	# (his feet were taken from under him: when his back comes down they go on up)
	var kick := 0.0
	if _down >= 0.0 and _kick > 0.0:
		kick = _kick * smoothstep(0.02, 0.07, _down) * (1.0 - smoothstep(0.22, 0.34, _down)) * smoothstep(0.45, 0.80, -front)
	for s in 2:
		var sg := 1.0 if s == 0 else -1.0
		var o := 3 * s
		var first := sg == _lead
		var ph := _run + (0.0 if first else PI)
		# running for it; held out for what comes; trailing while he slides
		var hip := lerpf(22.0 + 34.0 * sin(ph), 72.0 * wb + (30.0 if first else 44.0) * ws + lerpf(10.0 if first else 24.0, 22.0 if first else 38.0, _bold) * wp, _out_for)
		var knee := lerpf(48.0 + 34.0 * sin(ph + 1.0), 58.0 * wb + (50.0 if first else 64.0) * ws + lerpf(36.0 if first else 56.0, 54.0 if first else 76.0, _bold) * wp, _out_for)
		# (nor are they held still while he comes down)
		var kicks := sin(_run * 0.62 + (0.0 if first else 2.4)) * _out_for * (1.0 - _lie) * (1.0 - 0.5 * _gear) * smoothstep(0.10, 0.35, t)
		hip += lerpf(17.0, 14.0, _bold) * kicks
		knee += lerpf(21.0, 17.0, _bold) * kicks
		kicks = sin(_run * 0.55 + (0.0 if first else 2.0)) * clampf((sp - 0.6) / 1.3, 0.0, 1.0)
		# (nobody lies laid out: 0.55 to 0.97 of how long they are stood up, 0.69 in the middle, tools/falls/real_rest.py)
		hip = lerpf(hip, lerpf(14.0 if first else 40.0, 36.0 if first else 58.0, _bold) * wb + lerpf(30.0 if first else 48.0, 52.0 if first else 70.0, _bold) * ws + lerpf(4.0 if first else 18.0, 8.0 if first else 24.0, _bold) * wp, _lie)
		knee = lerpf(knee, lerpf(26.0 if first else 80.0, 64.0 if first else 94.0, _bold) * wb + lerpf(40.0 if first else 66.0, 70.0 if first else 92.0, _bold) * ws + lerpf(12.0 if first else 26.0, 16.0 if first else 38.0, _bold) * wp, _lie)
		hip += 14.0 * kicks * _lie
		knee += 22.0 * kicks * _lie
		# (who comes down on his front at speed: his legs fly up behind him, and come down again)
		var fly := wp * clampf((sp - 3.6) / 1.6, 0.0, 1.0) * (clampf(_down / 0.03, 0.0, 1.0) * exp(-maxf(_down, 0.0) / 0.26) if _down >= 0.0 else 0.0) * (1.0 - _tuck)
		hip = lerpf(hip, 72.0 if first else 80.0, _sit)
		knee = lerpf(knee, 40.0 if first else 58.0, _sit)
		# (nor is he still in it as long as he slides)
		hip += 9.0 * kicks * _sit * _bold
		knee += 13.0 * kicks * _sit * _bold
		hip = lerpf(hip, 98.0 if first else 82.0, kick)
		knee = lerpf(knee, 76.0 if first else 92.0, kick)
		# (a leg that stands up in the air while he slides or lies there on his back or his side folds: the shin comes down first, and the leg with it)
		var folds: float = float(_leg_fold[s]) * (1.0 - _over_w) * (1.0 - kick)
		hip = lerpf(hip, 30.0 if first else 44.0, folds)
		knee = lerpf(knee, 92.0 if first else 104.0, folds)
		# (... and both that are up over one who lies on his back come down, the knees bent, the feet to the ground: nobody lies there like a beetle)
		_over_t[s] = _over_t[s] + dt if float(_leg_high[s]) > 0.3 and wp < 0.6 and sp < 3.5 else maxf(0.0, float(_over_t[s]) - 3.0 * dt)
		var lower := smoothstep(0.02, 0.14, float(_over_t[s])) * _bold * smoothstep(-0.50, -0.28, up_now.dot(n)) * (1.0 - _sit) * (1.0 - _over_w) * (1.0 - acting) * (1.0 - kick)
		_lower[s] = lower
		hip = lerpf(hip, -4.0 if first else 10.0, lower)
		knee = lerpf(knee, 78.0 if first else 92.0, lower)
		hip = lerpf(hip, lerpf(12.0 if first else 22.0, 28.0 if first else 42.0, _bold), _log)
		knee = lerpf(knee, lerpf(20.0 if first else 36.0, 50.0 if first else 68.0, _bold), _log)
		hip = lerpf(hip, 84.0 if first else 64.0, _tuck)
		knee = lerpf(knee, 96.0 if first else lerpf(76.0, 96.0, _bold), _tuck)
		hip = lerpf(hip, 96.0 if first else 80.0, _dive)
		knee = lerpf(knee, 110.0 if first else 94.0, _dive)
		# (the leg on the side he goes over is drawn up more)
		# (as long as he is on his front no shin stands up in the air)
		hip = lerpf(hip, lerpf(70.0 if sg == _turn_s else 42.0, 56.0 if sg == _turn_s else 20.0, wp), 0.85 * _over_w)
		knee = lerpf(knee, lerpf(92.0 if sg == _turn_s else 66.0, 78.0 if sg == _turn_s else 26.0, wp), 0.85 * _over_w)
		hip = lerpf(hip, 24.0 if first else 34.0, _gear)
		knee = lerpf(knee, 32.0 if first else 44.0, _gear)
		# (nor are they held still for long while he waits for the ground: half a second in the air and more)
		var tread := sin(_run * 0.62 + (0.0 if first else 2.4)) * _gear * (1.0 - _lie) * smoothstep(0.14, 0.34, _tc) * (smoothstep(0.40, 0.60, t) if _down < 0.0 else 0.0)
		hip += 12.0 * tread
		knee += 15.0 * tread
		hip -= (16.0 if first else 26.0) * fly
		knee = maxf(knee, lerpf(knee, 84.0 if first else 106.0, fly))
		if lower > 0.0 and _log > 0.0:
			# (rolling on as a log, too)
			hip = lerpf(hip, 20.0 if first else 30.0, lower * _log)
			knee = lerpf(knee, 92.0 if first else 100.0, lower * _log)
		want[LUL + o] = Quaternion(Vector3.BACK, deg_to_rad(lerpf(11.0, 6.0, _tuck)) * sg) * _rx(-hip)
		if _over_w > 0.0 and sg == _turn_s:
			# (... but the knee comes up out beside him along the ground, the shin flat)
			want[LUL + o] = (want[LUL + o] as Quaternion) * Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, deg_to_rad(52.0) * sg), wp * _over_w)
		want[LLL + o] = _rx(knee)
		# (on his front one leg is drawn up beside him, along the ground, as he slides and as he comes to lie: nobody lies straight)
		var beside := wp * _lie * (1.0 - _tuck) * (1.0 - _over_w) * (1.0 - acting) * (1.0 - _log) * _bold
		# (nor does he let go of them before he has come to rest: they would be drawn straight by the ground)
		_drawn_up[s] = maxf(beside, 0.9 * ws * _bold * _lie * (1.0 - _tuck) * (1.0 - _sit) * (1.0 - _over_w) * (1.0 - acting))
		if beside > 0.01:
			want[LUL + o] = (want[LUL + o] as Quaternion).slerp(Quaternion(Vector3.BACK, deg_to_rad(46.0 if first else 26.0) * sg) * _rx(-24.0 if first else -14.0) * Quaternion(Vector3.UP, deg_to_rad(60.0 if first else 38.0) * sg), beside * 0.9)
			want[LLL + o] = (want[LLL + o] as Quaternion).slerp(_rx(76.0 if first else 54.0), beside * 0.9)
		want[LFT + o] = _rx(lerpf(8.0, 24.0, _lie))
		var kl := lerpf(lerpf(0.75, 0.9 * wb + 0.7 * ws + 0.6 * wp, _out_for), lerpf(lerpf(0.06, 0.30, _bold), lerpf(lerpf(0.28, 0.42, _bold), lerpf(0.45, 0.52, _bold), _log), _tight), _lie)
		kl = maxf(kl, lerpf(0.16, 0.42, wp) * _lie * clampf((sp - 0.6) / 1.2, 0.0, 1.0))
		kl = maxf(kl, 0.50 * beside * (1.0 if first else 0.8))
		kl = maxf(kl, 1.7 * fly)
		# (who sits and has stopped leaves his legs where they are)
		kl = lerpf(kl, lerpf(0.05, 0.22, clampf((sp - 0.4) / 1.0, 0.0, 1.0)), _sit) * (1.0 - 0.85 * _heap)
		kl = lerpf(kl, 1.1, kick)
		kl = maxf(kl, 0.95 * folds)
		kl = maxf(kl, 1.0 * lower)
		kl = lerpf(kl, lerpf(0.65, 1.35, maxf(_roll_w if _roll_k == 1 else 0.0, maxf(off_neck, _bold * smoothstep(0.0, 0.4, inv)))), _tuck)
		kl = lerpf(kl, 0.85, _dive)
		kl = lerpf(kl, 0.70, _over_w)
		kl = lerpf(kl, 1.9, _gear)
		if acting > 0.0:
			# it hurts: the leg that took it is drawn up, or the upper one
			var mine_ := (s == 0) == (_hurt <= LFT) if _hurt >= LUL else ((s == 0) == (_hurt_at.x >= 0.0) if _hurt == PELVIS else first)
			# (on his front he draws it up beside him and not under him: the knee out, and no shin up in the air)
			var ha := lerpf(lerpf(16.0, 34.0, _ache), lerpf(40.0, 68.0, _ache), float(mine_)) * (1.0 - 0.85 * wp)
			var kn := lerpf(lerpf(lerpf(26.0, 46.0, _ache), lerpf(74.0, 98.0, _ache), float(mine_)), lerpf(10.0, 24.0, float(mine_)), smoothstep(0.2, 0.8, wp))
			want[LUL + o] = (want[LUL + o] as Quaternion).slerp(Quaternion(Vector3.BACK, deg_to_rad(lerpf(7.0, lerpf(9.0, 20.0, float(mine_)), wp)) * sg) * _rx(-ha) * Quaternion(Vector3.UP, deg_to_rad(28.0) * wp * float(mine_) * sg), acting)
			want[LLL + o] = (want[LLL + o] as Quaternion).slerp(_rx(kn), acting)
			kl = lerpf(kl, 0.95 if mine_ else 0.45, acting)
		if _prone > 0.0 and sg == _prone_s:
			var pr := smoothstep(0.0, 1.0, _prone) * wp
			want[LUL + o] = (want[LUL + o] as Quaternion).slerp(Quaternion(Vector3.BACK, deg_to_rad(22.0) * sg) * _rx(-54.0) * Quaternion(Vector3.UP, deg_to_rad(48.0) * sg), pr)
			want[LLL + o] = (want[LLL + o] as Quaternion).slerp(_rx(62.0), pr)
			# (and lets go of it again: one who lay over a ledge rocked on that foot for three seconds and a half, t05)
			kl = lerpf(kl, 0.62, pr * (1.0 - smoothstep(0.9, 1.6, _prone_t)))
		k[LUL + o] = kl
		k[LLL + o] = kl
		k[LFT + o] = lerpf(0.8, 0.4, _lie)
		# (one that is in the air when the rest lies there comes down: to the ground, if it is a wall he leans on)
		var foot := (_p1[LLL + o] * Vector3(0, -rig.len_ll[s] * 0.5, 0) - px.origin).dot(n if n.y > 0.5 else Vector3.UP) + 0.11
		_leg_high[s] = smoothstep(0.17, 0.30, foot) * _lie * (1.0 - _tuck)
		# (let go of, a leg that stands straight up stays there, like a pole: he puts it down. Not one that lies on something)
		_leg_up[s] = smoothstep(0.42, 0.62, foot) * _lie * (1.0 - _tuck) if _touch[LFT + o] > 0.15 and _touch[LLL + o] > 0.15 else 0.0
		_leg_fold[s] = smoothstep(0.32, 0.50, foot) * smoothstep(0.10, 0.45, _open(s)) * _lie * (1.0 - _tuck) * (1.0 - wp) * (1.0 - acting) * clampf((sp - 0.5) / 0.7, 0.0, 1.0) if _touch[LFT + o] > 0.10 and _touch[LLL + o] > 0.10 else 0.0
	# --- the arms
	var small_ := maxf(maxf(_tuck, _log * 0.9), _over_w * 0.85)
	for s in 2:
		var sg := 1.0 if s == 0 else -1.0
		var o := 2 * s
		var first := sg == _lead
		# going round, to stay up
		var dir := Vector3(sg * 0.62, cos(_wind[s] + 0.9 * s), sin(_wind[s] + 0.9 * s))
		var a: Array = [_arm(dir.normalized(), s, 0.0), deg_to_rad(38.0)]
		if _out_for > 0.01:
			var b := _arm_to(s, _hand_goal(s, cx, aq, cv, n, fore, first), cx, 0.93)
			a = _arm_mix(a, b, _out_for)
		var ka := lerpf(0.75, 1.55, _out_for)
		# (one that is still in the air when the rest lies there is put down)
		var sh := cx * (_joint_tp[LUA + o] - _centre_tp[CHEST])
		var high := (_p1[LLA + o] * Vector3(sg * 0.14, 0, 0) - sh).dot(n)
		_high[s] = smoothstep(0.0, 0.08, high) * _lie * (1.0 - small_)
		# (nor does a forearm stand on its elbow beside him when he has come to lie: it falls over, outwards)
		var wrist := _p1[LLA + o].basis * Vector3(sg * (rig.len_la[s] + 0.10) * 0.5, 0, 0)
		var stands := smoothstep(0.13, 0.22, wrist.dot(n) * 2.0) * smoothstep(0.05, 0.2, still) * _lie * (1.0 - small_) * (1.0 - acting)
		if stands > 0.01 and not rising:
			bodies[LLA + o].apply_force(((cq * Vector3.RIGHT * sg) - n).normalized() * 9.0 * stands, wrist)
		if _lie > 0.01:
			# small while he turns over, down on the ground while he slides
			var small: Array = [_arm(Vector3(sg * 0.50, -0.80, 0.30), s, 58.0), deg_to_rad(104.0)]
			if _tuck > 0.01 and _cover > 0.4:
				# going over, his arms are round his head
				small = _arm_mix(small, _arm_to(s, cx * Vector3(sg * 0.11, 0.39, 0.12), cx, 0.97, Vector3(sg * 0.55, -0.1, 1.0)), _tuck * _cover)
			var down := _arm_to(s, _hand_down(s, cx, n), cx, 0.97)
			if wp > 0.01:
				# on his front the forearms are under his face, and the elbows out
				down = _arm_mix(down, _arm_to(s, cx * Vector3(sg * 0.07, 0.29, 0.13), cx, 0.97, Vector3(sg * 1.0, -0.35, 0.25)), wp * (1.0 - _sit))
			if _sit > 0.01:
				# on the ground beside him and a little behind
				var o2 := cx.basis * Vector3(sg, 0, 0)
				o2 -= n * o2.dot(n)
				var f2 := cx.basis * Vector3.BACK
				f2 -= n * f2.dot(n)
				var at := sh - n * ((sh - px.origin).dot(n) + 0.02) + o2.limit_length(1.0) * 0.13 - f2.limit_length(1.0) * (0.20 if first else 0.10)
				down = _arm_mix(down, _arm_to(s, at, cx, 0.98), _sit)
			# (one that has come to lie across him stays there: the hand on his belly)
			var hl := cx.basis.inverse() * (_p1[LLA + o] * Vector3(sg * rig.len_la[s] * 0.5, 0, 0) - cx.origin)
			var mine := clampf((0.14 - hl.x * sg) / 0.14, 0.0, 1.0) * clampf((hl.z - 0.02) / 0.08, 0.0, 1.0) * smoothstep(0.35, 0.7, -front) * (1.0 - _sit) * clampf(1.6 - sp, 0.0, 1.0)
			if mine > 0.01:
				down = _arm_mix(down, _arm_to(s, cx * Vector3(-0.03 * sg, -0.20, 0.155), cx, 0.97), mine)
			var c := _arm_mix(down, small, small_)
			a = _arm_mix(a, c, _lie)
			var kd := maxf(lerpf(0.30, 0.60, maxf(small_, _tight * 0.5)), 1.15 * _high[s])
			# (one he lies on cannot get there: it is let go)
			var off := (a[0] as Quaternion).angle_to((cq.inverse() * _p1[LUA + o].basis.get_rotation_quaternion()).normalized())
			_limp[s] = smoothstep(0.9, 1.5, off) * _lie * (1.0 - small_) * clampf(1.0 - (sp - 1.0) / 2.0, 0.0, 1.0)
			_limp[s] *= (1.0 - _sit) * (1.0 - mine) * (1.0 - _high[s])
			# (one that has come to lie on the other side of him stays there too: it is not swung back over him in an arc)
			_limp[s] = maxf(_limp[s], clampf((-0.02 - hl.x * sg) / 0.10, 0.0, 1.0) * smoothstep(0.35, 0.7, -front) * _lie * (1.0 - small_) * (1.0 - _sit) * (1.0 - _high[s]) * clampf(1.6 - sp, 0.0, 1.0))
			kd = maxf(kd, 0.55 * wp * clampf((sp - 0.5) / 1.5, 0.0, 1.0))
			ka = lerpf(ka, lerpf(lerpf(kd, 0.04, _limp[s]), 0.26, _sit), _lie)
			if acting > 0.0:
				# (what is held in the air, away from him, for longer than a moment is let down again)
				var hat := _p1[LLA + o] * Vector3(sg * rig.len_la[s] * 0.5, 0, 0)
				var up_by := hat.y - maxf((cx * (_joint_tp[LUA] - _centre_tp[CHEST])).y, (cx * (_joint_tp[RUA] - _centre_tp[CHEST])).y)
				var vh_ := bodies[LLA + o].linear_velocity + bodies[LLA + o].angular_velocity.cross(hat - _p1[LLA + o].origin) - cv
				var on_him := minf(hat.distance_to(Geometry3D.get_closest_point_to_segment(hat, px.origin, cx.origin)), hat.distance_to(Geometry3D.get_closest_point_to_segment(hat, cx.origin, _p1[HEAD].origin)))
				if up_by > 0.04 and vh_.length() < 0.30 and on_him > 0.19:
					_arm_no[s] = float(_arm_no[s]) + TICK
				elif float(_arm_no[s]) < 0.05:
					_arm_no[s] = 0.0
			if acting > 0.0 and float(_arm_no[s]) < 0.05:
				var to := _ouch(s, cx, px)
				# (who sits does not hold his hands up)
				if to.is_finite() and (_sit < 0.3 or to.y - px.origin.y < 0.16):
					# (on his back, one that lies out to the side comes down along him first, on the ground, and not over him through the air)
					var ua := cx.basis.inverse() * (_p1[LUA + o].basis * Vector3(sg, 0, 0))
					to = to.lerp(cx * Vector3(sg * 0.32, -0.38, 0.0), smoothstep(-0.80, -0.50, ua.y) * smoothstep(0.35, 0.7, -front))
					# (and not into what he lies on or against)
					var from_ := cx * (_joint_tp[LUA + o] - _centre_tp[CHEST])
					if wq.ray(from_, to + (to - from_).limit_length(0.05)):
						to = wq.hit_pos + wq.hit_n * 0.055
					a = _arm_mix(a, _arm_to(s, to, cx, 0.97), acting)
					ka = lerpf(ka, lerpf(0.8, 0.25, wp), acting * (1.0 - 0.6 * _limp[s]))
		# what has taken the weight gives, one arm more than the other
		if _handed[s] >= 0.0 and _lie < 1.0:
			var give := smoothstep(0.05, 0.14, _handed[s])
			ka = lerpf(ka, ka * (0.45 if first else 0.75), give * (1.0 - _lie))
		want[LUA + o] = a[0]
		want[LLA + o] = Quaternion(Vector3(sg, 0, 0).cross(Vector3.BACK), a[1])
		k[LUA + o] = ka
		k[LLA + o] = ka
	# the head is kept out of it: in the last moment all of him pulls it away
	var hv := bodies[HEAD].linear_velocity
	var hp0 := _p1[HEAD].origin
	if hv.length() > 1.8 and wq.ray(hp0, hp0 + hv * 0.20 + hv.normalized() * 0.10):
		var hn := wq.hit_n
		var into_ := -hv.dot(hn)
		var gap_ := (hp0 - wq.hit_pos).dot(hn) - 0.11
		if into_ > 1.9 and gap_ > -0.02:
			var th := maxf(gap_ / into_, 0.012)
			var f := minf(lerpf(6.0, 13.0, clampf((into_ - 3.8) / 1.4, 0.0, 1.0)) * (into_ - 1.6) / th, lerpf(1500.0, 560.0, clampf((th - 0.03) / 0.06, 0.0, 1.0)) * (1.0 + clampf((into_ - 4.5) / 2.0, 0.0, 1.0))) * lerpf(1.0 - smoothstep(0.55, 0.90, inv), 1.0, clampf((into_ - 3.8) / 1.4, 0.0, 1.0))
			bodies[HEAD].apply_central_force(hn * f)
			bodies[PELVIS].apply_central_force(hn * f * -0.7)
			bodies[CHEST].apply_central_force(hn * f * -0.3)
	# what a hand on the ground holds goes straight up the arm
	for s in 2:
		var sg := 1.0 - 2.0 * s
		var o := 2 * s
		if _touch[LLA + o] > 0.03 or _handed[s] < 0.0 or _handed[s] > 0.6:
			continue
		var sh := cx * (_joint_tp[LUA + o] - _centre_tp[CHEST])
		var hp := _p1[LLA + o] * Vector3(sg * (rig.len_la[s] + 0.06) * 0.5, 0, 0)
		var d := sh - hp
		var L := d.length()
		if L < 0.12 or L > 0.66 or d.dot(n) < 0.35 * L:
			continue
		var u := d / L
		var vs := cv + cw.cross(sh - cx.origin)
		var vh := bodies[LLA + o].linear_velocity + bodies[LLA + o].angular_velocity.cross(hp - _p1[LLA + o].origin)
		var near := -(vs - vh).dot(u)
		if near <= 0.0:
			continue
		var f := minf(near * lerpf(170.0, 115.0, _bold), 680.0) * (0.75 if sg == _lead else 1.0) * smoothstep(0.12, 0.26, L)
		bodies[CHEST].apply_force(u * f, sh - cx.origin)
		bodies[LLA + o].apply_force(-u * f, hp - _p1[LLA + o].origin)
	# a hard blow knocks it all loose for a moment, and at rest there is nothing left to do
	var loose := lerpf(1.0, 0.45, clampf(_shock / 0.14, 0.0, 1.0))
	if still > 0.1:
		loose *= lerpf(1.0, 0.03, clampf((still - 0.1) / 0.3, 0.0, 1.0))
	loose *= 1.0 - 0.95 * clampf(_loft / 0.15, 0.0, 1.0)
	loose = maxf(maxf(loose, 0.75 * _sit), maxf(0.9 * _gather, 0.5 * acting))
	# (into a wall there is no time to lose: the arms come up at once)
	if _slack > 0.0:
		loose *= lerpf(1.0, 0.45, smoothstep(0.0, 0.10, _slack))
	var start_ := smoothstep(0.0, 0.05 if _walled else 0.13, t)
	var unwind := smoothstep(0.0, 0.34, t)
	if _lie > 0.3 or t > 0.35:
		_no_whips()
	for i in range(1, N):
		var p: int = PARENT[i]
		var qp := _p1[p].basis.get_rotation_quaternion()
		var qc := _p1[i].basis.get_rotation_quaternion()
		var start := unwind if i == CHEST else start_
		var to: Quaternion = _rel0[i].slerp(want[i], start) if start < 1.0 else want[i]
		if acting > 0.0 and _act_q.size() == N:
			# (what he does because it hurts begins as he lies, and slowly)
			# (an arm that is in the air as it begins is not held there)
			var soon := 0.28 if i >= LUA and i <= RLA and _high[0 if i <= LLA else 1] > 0.2 or (i == LUL or i == RUL) and _leg_up[0 if i == LUL else 1] > 0.2 else 0.7
			to = _act_q[i].slerp(to, smoothstep(0.0, soon, _acted))
		var rel := (qp.inverse() * qc).normalized()
		var err := RiderAnimator._log((to * rel.inverse()).normalized())
		var w := bodies[i].angular_velocity - bodies[p].angular_velocity
		var tone: float = k[i] * loose
		if i == HEAD:
			tone = k[i] * maxf(loose, 0.8)
		elif i >= LUA and i <= RLA:
			var hs := 0 if i <= LLA else 1
			tone = k[i] * lerpf(loose, 1.0, _high[hs] * (1.0 - _limp[hs]))
		elif i >= LUL:
			# (the knee lets the shin down, the hip lets the leg fall)
			var lh: float = _leg_high[0 if i <= LFT else 1]
			var lf: float = _leg_fold[0 if i <= LFT else 1]
			tone = maxf(tone, maxf(maxf(0.12 * lh, 0.95 * lf), 0.6 * float(_lower[0 if i <= LFT else 1]))) if i == LLL or i == RLL else lerpf(tone, minf(tone, 0.06), lh * (1.0 - acting))
			if i == LUL or i == RUL:
				tone = maxf(tone, maxf(float(_leg_up[0 if i == LUL else 1]), 0.60 * lf))
				tone = maxf(tone, 0.5 * float(_lower[0 if i == LUL else 1]))
			# (the one that comes up beside him does so also when he lies still)
			if _prone > 0.0 and (_prone_s > 0.0) == (i <= LFT) and i != LFT and i != RFT:
				tone = maxf(tone, k[i] * 0.85 * (1.0 - smoothstep(0.7, 1.0, _prone_t)))
			elif i != LFT and i != RFT and not rising:
				# (... who lies there with hips and chest. Who is held up off the ground by knees and hands is not held there by them)
				tone = maxf(tone, k[i] * 0.8 * float(_drawn_up[0 if i <= LFT else 1]) * (1.0 - (smoothstep(0.35, 0.60, still) if _touch[PELVIS] < 0.25 and _touch[CHEST] < 0.25 else smoothstep(0.0, 0.10, slow))) * (1.0 - lh))
		var kk: float = STIFF[i] * tone
		var dd: float = minf(DAMP[i] * (0.22 + 0.60 * tone), DAMP_MOST[i] + (3.0 * _gear if i == LUL or i == RUL else 0.0))
		# not more in one step than what it turns can take, or it rattles: little about its own length, more the other ways
		var tq: Vector3 = qp * (err * kk) - w * dd
		var ga := kk * dt * dt + dd * dt
		var ax := _p1[i].basis.x if i >= LUA and i <= RLA else _p1[i].basis.y
		var tw1 := ax * tq.dot(ax)
		tq = (tq - tw1) / (1.0 + ga * EASE_S[i]) + tw1 / (1.0 + ga * EASE_T[i])
		if EASE_P[i] > 0.0:
			var pa := _p1[p].basis.y
			tq -= pa * (tq.dot(pa) * (1.0 - (1.0 + ga * EASE_S[i]) / (1.0 + ga * EASE_P[i])))
		tq = tq.limit_length(MOST[i] * maxf(1.0, tone))
		if i in [LLA, RLA, LLL, RLL]:
			tq += _stop(i, qp, rel, w, dt)
		elif i == LUL or i == RUL:
			tq += _apart(i, qp, rel, w, dt)
		bodies[i].apply_torque(tq)
		bodies[p].apply_torque(-tq)


## No forearm is whipped about faster than they go: arms came down at ten metres a second on one who had all but stopped. What is too
## much, as it is seen from the trunk, is taken off by and by, and the trunk has it.
func _no_whips() -> void:
	var cx := _p1[CHEST]
	var cv := bodies[CHEST].linear_velocity
	var cw := bodies[CHEST].angular_velocity
	# (while all of him goes fast, so do they)
	var share := 0.36 * (1.0 - smoothstep(2.4, 4.4, cv.length()))
	# (the thighs of one who is thrown over: they do not fold over him faster than people's do, 323 degrees a second at most: tools/falls/real_fold.py)
	var limit_ := maxf(_bold, smoothstep(0.02, 0.20, maxf(_tuck, _dive))) * smoothstep(0.08, 0.16, t)
	if limit_ > 0.0:
		for i: int in [LUL, RUL]:
			var past := bodies[i].angular_velocity - bodies[PELVIS].angular_velocity
			var bends := _p1[i].basis.x
			var closing := -past.dot(bends)
			if closing > 5.2:
				bodies[i].angular_velocity += bends * ((closing - 5.2) * 0.30 * limit_)
	if share <= 0.0:
		return
	for i: int in [LLA, RLA]:
		var rel := bodies[i].linear_velocity - cv - cw.cross(_p1[i].origin - cx.origin)
		var over := rel.length() - WHIP
		if over > 0.0:
			var j: Vector3 = rel.normalized() * (-over * share * float(MASS[i]))
			bodies[i].apply_central_impulse(j)
			bodies[CHEST].apply_central_impulse(-j)
		# (nor turned: the hand is at the end of it)
		var spin := bodies[i].angular_velocity - cw
		var fast := spin.length() - 9.5
		if fast > 0.0:
			bodies[i].angular_velocity -= spin.normalized() * fast * share
		# (... and that does not go faster than 3 m/s past the rest of him, both together)
		var arm := _p1[i].basis * Vector3((1.0 if i == LLA else -1.0) * (rig.len_la[0] * 0.5 + 0.06), 0, 0)
		var past := bodies[i].linear_velocity + bodies[i].angular_velocity.cross(arm) - cv - cw.cross(_p1[i].origin + arm - cx.origin)
		if past.length() > WHIP + 0.3:
			var dw := arm.cross(past.normalized() * (past.length() - WHIP - 0.3)) / arm.length_squared()
			bodies[i].angular_velocity -= dw * share
	# (nor does a whole leg come down on the ground faster than a hip lets it)
	for i: int in [LUL, RUL]:
		var spin := bodies[i].angular_velocity - bodies[PELVIS].angular_velocity
		var fast := spin.length() - 6.5
		if fast > 0.0:
			bodies[i].angular_velocity -= spin.normalized() * fast * share


const NECK_LIFT := 22.0            # Nm: what the muscles of a neck can do
const WHIP := 2.4                # m/s


## How open a knee is (1: straight, 0: bent by a right angle and more).
func _open(s: int) -> float:
	return 1.0 - clampf(_p1[LUL + 3 * s].basis.y.angle_to(_p1[LLL + 3 * s].basis.y) / (PI * 0.5), 0.0, 1.0)


## How far a hip is bent (radians; to the front or out to the side).
func _bent(s: int) -> float:
	return _p1[PELVIS].basis.y.angle_to(_p1[LUL + 3 * s].basis.y)


func _rx(a: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, deg_to_rad(a))


## An upper arm that points along `dir` (in the chest's frame), turned in by `turn` degrees about itself.
func _arm(dir: Vector3, s: int, turn: float) -> Quaternion:
	var sg := 1.0 - 2.0 * s
	var tdir := Vector3(sg, 0, 0)
	return (Quaternion(tdir, dir.normalized()) * Quaternion(Vector3.RIGHT, deg_to_rad(-turn))).normalized()


func _arm_mix(a: Array, b: Array, w: float) -> Array:
	return [(a[0] as Quaternion).slerp(b[0], w), lerpf(a[1], b[1], w)]


## Upper arm (from the chest) and elbow (radians) that bring the wrist to `target`, the elbow where elbows go, and never quite straight.
func _arm_to(s: int, target: Vector3, cx: Transform3D, most: float, pole := Vector3.ZERO) -> Array:
	var sg := 1.0 - 2.0 * s
	var a1: float = rig.len_ua[s]
	var a2: float = rig.len_la[s]
	var sh := cx * (_joint_tp[LUA + 2 * s] - _centre_tp[CHEST])
	var v := cx.basis.inverse() * (target - sh)
	if v.length() < 0.05:
		v = Vector3(sg, -1, 0.5) * 0.2
	var L := clampf(v.length(), 0.17, (a1 + a2) * most)
	var d := v.normalized()
	var zn := Quaternion(Vector3(sg, 0, 0), d) * Vector3.BACK
	var e := -(zn - d * zn.dot(d)) if pole == Vector3.ZERO else pole - d * pole.dot(d)
	e = e.normalized() if e.length() > 0.05 else Vector3(0, 0, -1)
	var ca := clampf((a1 * a1 + L * L - a2 * a2) / (2.0 * a1 * L), -1.0, 1.0)
	var u := (d * ca + e * sqrt(1.0 - ca * ca)).normalized()
	var f := (d * L - u * a1).normalized()
	var z := f - u * f.dot(u)
	z = z.normalized() if z.length() > 0.02 else (zn - u * zn.dot(u)).normalized()
	var x := u * sg
	var q := Basis(x, z.cross(x), z).orthonormalized().get_rotation_quaternion()
	return [q, acos(clampf(u.dot(f), -1.0, 1.0))]


## Where a hand goes for what is coming: on it, under where the shoulder is going to be, a little further the way he goes.
func _hand_goal(s: int, cx: Transform3D, aq: Quaternion, cv: Vector3, n: Vector3, fore: float, first: bool) -> Vector3:
	var sg := 1.0 - 2.0 * s
	var tau := minf(_tc, 0.45) * 0.75
	var c := cx.origin + cv * tau + Vector3(0, -0.5 * G * tau * tau, 0)
	var sh := c + aq * (_joint_tp[LUA + 2 * s] - _centre_tp[CHEST])
	var on := sh - n * (sh - _tp).dot(n)
	var up := aq * Vector3.UP
	var left := aq * Vector3.RIGHT
	up -= n * up.dot(n)
	left -= n * left.dot(n)
	var go := cv - n * cv.dot(n)
	if absf(n.y) < 0.5:
		return on + Vector3.UP * 0.22 - left * sg * 0.08 - cv * tau * 0.85 + n * 0.05
	# (upright, that is before him and not under him)
	var tall := clampf((aq * Vector3.UP).dot(n) * 1.3 - 0.2, 0.0, 1.0) * clampf((sh - on).length() / 0.6, 0.0, 1.0) * (1.0 - _back)
	var h := on + up * lerpf(0.06, 0.18, fore) + left * sg * (0.02 if first else 0.13) + go.limit_length(1.0) * lerpf(0.06, 0.50, tall)
	# as it is from here, not from there
	return h - cv * tau * 0.85 - n * 0.13


## Where a hand that is in the air comes down: the arm laid out along the ground, before him if he lies on his side.
func _hand_down(s: int, cx: Transform3D, n: Vector3) -> Vector3:
	var o := 2 * s
	var sg := 1.0 - 2.0 * s
	var hand := _p1[LLA + o] * Vector3(sg * (rig.len_la[s] - 0.10) * 0.5 + sg * 0.05, 0, 0)
	var sh := cx * (_joint_tp[LUA + o] - _centre_tp[CHEST])
	var out := cx.basis * Vector3(sg, 0, 0)
	out -= n * out.dot(n)
	var ahead := cx.basis * Vector3.BACK
	ahead -= n * ahead.dot(n)
	# the ground is under the lower of the two
	var base := minf(_p1[CHEST].origin.dot(n) - 0.10, sh.dot(n) - 0.04)
	var on := sh + n * (base - sh.dot(n) - 0.02)
	var from := hand - sh
	from -= n * from.dot(n)
	var el := _p1[LLA + o] * Vector3(-sg * (rig.len_la[s] + 0.10) * 0.5, 0, 0) - sh
	el -= n * el.dot(n)
	var way := from + el * 1.5
	way = way.normalized() if way.length() > 0.08 else out
	var side := smoothstep(0.45, 0.80, ahead.length())
	if side > 0.0:
		way = (way * (1.0 - side) + ahead.normalized() * side).normalized()
	# as far out as it is, or with the elbow nearly straight
	var far := maxf(from.length(), lerpf(0.51, 0.46, side))
	var h := on + way * far
	# ... beside him, not through him
	if out.length() > 0.25:
		out = out.normalized()
		var beside := (h - cx.origin).dot(out)
		if beside < 0.34 and side < 0.5:
			var along := cx.basis * Vector3.UP
			along -= n * along.dot(n)
			if (h - cx.origin).dot(along.normalized() if along.length() > 0.2 else Vector3.ZERO) < 0.30:
				h += out * (0.34 - beside)
	return h


## Thighs do not go apart further than thighs do, nor far through one another.
func _apart(i: int, qp: Quaternion, rel: Quaternion, w: Vector3, dt: float) -> Vector3:
	var sg := 1.0 if i == LUL else -1.0
	var d := rel * Vector3.DOWN
	var a := asin(clampf(d.x * sg, -1.0, 1.0))
	var over := maxf(0.0, a - deg_to_rad(lerpf(28.0, 16.0, _lie))) + minf(0.0, a + deg_to_rad(14.0))
	if over == 0.0:
		return Vector3.ZERO
	var ax := d.cross(Vector3(-sg, 0, 0))
	if ax.length() < 0.1:
		return Vector3.ZERO
	ax = (qp * ax.normalized())
	# (the hips between them weigh little for their size: not more in one step than they can take)
	return ax * clampf((over * 1300.0 - w.dot(ax) * 10.0) / (1.0 + (1300.0 * dt * dt + 10.0 * dt) * 22.0), -340.0, 340.0)


## Elbows and knees do not go past straight, nor get there at full speed.
func _stop(i: int, qp: Quaternion, rel: Quaternion, w: Vector3, dt: float) -> Vector3:
	var arm := i == LLA or i == RLA
	var ax := Vector3.RIGHT
	if rel.w < 0.0:
		rel = -rel
	var s := rel.x
	if arm:
		var sg := 1.0 if i == LLA else -1.0
		ax = Vector3(0, -sg, 0)
		s = rel.y * -sg
	var a := 2.0 * atan2(s, rel.w)
	var wax := (qp * ax).normalized()
	var om := w.dot(wax)                        # positive: bending
	var lo := deg_to_rad(60.0 if arm else 40.0)
	var tq := 0.0
	var c := 0.0
	var h := 0.0
	if a < lo:
		var u := clampf((lo - a) / lo, 0.0, 1.0)
		if om < 0.0:
			c = u * (9.0 if arm else 14.0)
			tq -= om * c
		var end := deg_to_rad(12.0 if arm else 8.0)
		if a < end:
			h = 70.0 if arm else 320.0
			tq += (end - a) * h
	var hi := deg_to_rad(126.0)
	if a > hi:
		h = 60.0 if arm else 150.0
		tq -= (a - hi) * h
		if om > 0.0:
			c = 1.5 if arm else 6.0
			tq -= om * c
	# (not more in one step than the two bones can take, or it rattles)
	tq /= 1.0 + (h * dt * dt + c * dt) * (70.0 if arm else 20.0)
	return wax * clampf(tq, -190.0, 190.0)


# ---- the board -----------------------------------------------------------------------------------

## A board does not stay standing on its nose.
func _tip_over(dt: float) -> void:
	var b := board_body.global_transform.basis
	var up_end := absf(b.z.y) > 0.55 and board_body.linear_velocity.length() < 0.6 and board_body.angular_velocity.length() < 1.2
	_tip_t = _tip_t + dt if up_end else 0.0
	if _tip_t > 0.15:
		var axis := b.z.cross(Vector3.UP)
		if axis.length() < 0.05:
			axis = b.x
		board_body.apply_torque(-axis.normalized() * signf(b.z.y) * 2.4)


var _drawn_off := Vector3.ZERO
var _plank := 0.0                # s: for so long he has slid on his front, straight
var _prone := 0.0                # how far a knee has come up beside him, and which
var _prone_s := 0.0
var _prone_t := 0.0
var _turn_s := 0.0               # ... and goes over his shoulder: the left (1) or the right (-1), so long yet, how much, and how often
var _turn_t := 0.0
var _over_w := 0.0
var _over_n := 0
var _gathered := 0.0             # s: for so long nothing has moved while he pulls himself together
var _b_hang_t := 0.0             # s: for so long it has hung across something
var _b_slips := 0.0              # s: for so long yet it slips off a bar that it is hooked on with its trucks (nothing holds it meanwhile)
var _loose := false              # it and he do not touch any more: he lies on it or against it, and it is going out from under him
var _off_u := Vector3.ZERO       # the way his board goes out from under him, when that was looked for, and when it was last in him
var _off_t := -9.0
var _off_seen := -9.0


## His flesh, and the deck of the board.
const FLESH := [[RiderRig.HIPS, RiderRig.UCHEST, 0.112], [RiderRig.LUL, RiderRig.LLL, 0.080], [RiderRig.RUL, RiderRig.RLL, 0.080], [RiderRig.LLL, RiderRig.LF, 0.058], [RiderRig.RLL, RiderRig.RF, 0.058],
	[RiderRig.LF, RiderRig.LT, 0.026], [RiderRig.RF, RiderRig.RT, 0.026], [RiderRig.LUA, RiderRig.LLA, 0.050], [RiderRig.RUA, RiderRig.RLA, 0.050], [RiderRig.LLA, RiderRig.LH, 0.044], [RiderRig.RLA, RiderRig.RH, 0.044], [RiderRig.NECK, RiderRig.HEAD, 0.095], [RiderRig.HEAD, -1, 0.090]]
const CROWN := Vector3(0, 0.155, 0.02)


## The board is not in him, as he is drawn: it gives way, along what it lies on.
func _board_apart() -> void:
	if _wet[N] == 1 or _hop_t >= 0.0 or not _sent.is_empty():
		return
	var bx := board_body.global_transform
	if _loose and bx.origin.distance_to(_shown) > 1.5 and not board_body.freeze:
		_loose = false
		board_body.collision_layer = LAYER_BOARD
		board_body.collision_mask = LAYER_WORLD | LAYER_BODY
	var go := _board_room(bx, _off_limbs(bx).limit_length(0.026))
	if go.length() < 0.001:
		return
	# (and what else of him it lies against does not hold it there)
	if not _loose and t > 0.10 and _touch[N] < 0.3 and not board_body.freeze:
		_loose = true
		board_body.collision_layer = 0
		board_body.collision_mask = LAYER_WORLD
	bx.origin += go
	PhysicsServer3D.body_set_state(board_body.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, bx)
	board_body.global_transform = bx
	var v := board_body.linear_velocity
	var u := go.normalized()
	# (what is drawn is there already)
	_drawn_off -= u * clampf(_drawn_off.dot(u), 0.0, go.length())
	# (seen from him: what goes along with him goes on)
	var rel: Vector3 = v - (walk.v if walk != null else (Vector3.ZERO if bodies[PELVIS].freeze else bodies[PELVIS].linear_velocity))
	if rel.dot(u) < 0.4:
		v += u * minf(0.4 - rel.dot(u), 1.2)
		PhysicsServer3D.body_set_state(board_body.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, v)
		# (that is no blow)
		_cv[N] = v
	_cc[N] = bx.origin


## How far the deck of a board there has to go to be out of the deepest limb that it is in.
func _off_limbs(bx: Transform3D) -> Vector3:
	if bx.origin.distance_squared_to(_shown) > 2.4:
		return Vector3.ZERO
	var X := bx.affine_inverse() * anim.global_transform
	var most := 0.003
	var away := Vector3.ZERO
	var mid := Vector3.ZERO
	var limb := Vector3.ZERO
	var through := Vector3.ZERO
	for l: Array in FLESH:
		var a := X * rig.g[l[0]].origin
		var b: Vector3 = X * (rig.g[l[1]].origin if l[1] >= 0 else rig.g[RiderRig.HEAD].origin + rig.g[RiderRig.HEAD].basis.orthonormalized() * (_rest_q[RiderRig.HEAD].inverse() * CROWN))
		# (who has come to lie on it does not stay on it)
		var r: float = float(l[2]) + (0.035 if int(l[0]) == RiderRig.HIPS and slow > 0.10 and t > 0.4 else 0.0)
		# (nowhere near it)
		if minf(a.y, b.y) > 0.16 + r or maxf(a.y, b.y) < -r or minf(a.x, b.x) > 0.11 + r or maxf(a.x, b.x) < -0.11 - r or minf(a.z, b.z) > 0.43 + r or maxf(a.z, b.z) < -0.43 - r:
			continue
		# one that goes through the deck, from over it to under it: out over the nearer edge
		if (a.y - 0.11) * (b.y - 0.11) < 0.0 and absf(a.y - b.y) > 0.06:
			var x_ := a.lerp(b, (0.11 - a.y) / (b.y - a.y))
			var out_x := 0.100 + r - absf(x_.x)
			var out_z := 0.415 + r - absf(x_.z)
			if minf(out_x, out_z) > 0.004:
				var by := Vector3(-signf(x_.x) * out_x, 0, 0) if out_x < out_z else Vector3(0, 0, -signf(x_.z) * out_z)
				if minf(out_x, out_z) > through.length():
					through = by
					mid = x_
					limb = b - a
				continue
		# (from the limb to what of the deck is nearest to it: thirty points of the deck left an ankle between them, 2.5 cm deep)
		for k in 13:
			var c := a.lerp(b, k / 12.0)
			var z := clampf(c.z, -0.412, 0.412)
			var p := Vector3(clampf(c.x, -0.095, 0.095), 0.100 + maxf(0.0, absf(z) - 0.25) * 0.32, z)
			var d := p.distance_to(c)
			if r - d > most:
				most = r - d
				# (one whose middle is in the wood: up or down, whichever side of it the limb is on)
				away = (p - c) / d if d > 0.002 else Vector3(0, -signf((a + b).y * 0.5 - p.y), 0)
				mid = c
				limb = b - a
	if through == Vector3.ZERO and away == Vector3.ZERO:
		return away
	var go := bx.basis * away
	var lies := _touch[N] < 0.25 or rising or walk != null
	if lies and absf(bx.basis.y.normalized().y) > 0.75 and (through != Vector3.ZERO or go.y < 0.5):
		# (it lies on something: not into it and not off it; but what lies on his foot is lifted by it)
		var way := _way_off(bx)
		if way.length() > 0.002 or board_body.linear_velocity.length() < 0.25:
			return way
	# (one that stands on end or tumbles: out of him the nearest way, not into the ground)
	go = bx.basis * through if through != Vector3.ZERO else go.normalized() * (most + 0.003)
	if lies:
		go.y = maxf(go.y, 0.0)
		if go.length() < 0.006 and board_body.linear_velocity.length() >= 0.25:
			# (a limb comes down across one that goes along under it: out from under it, to the side it has its middle on)
			var along := bx.basis * limb
			along.y = 0.0
			var side := along.cross(Vector3.UP)
			if side.length() > 0.05:
				side = side.normalized()
				go = side * (0.03 if (bx.basis * (Vector3(0, 0.1, 0) - mid)).dot(side) >= 0.0 else -0.03)
	return go


## Which way, along what it lies on, and how far a board there has to go to be out from under him: the shortest way there is room for, looked for
## ten times a second, and otherwise the way it has begun.
func _way_off(bx: Transform3D) -> Vector3:
	var X := bx.affine_inverse() * anim.global_transform
	var parts: Array[Array] = []
	for l: Array in FLESH:
		var a := X * rig.g[l[0]].origin
		var b: Vector3 = X * (rig.g[l[1]].origin if l[1] >= 0 else rig.g[RiderRig.HEAD].origin + rig.g[RiderRig.HEAD].basis.orthonormalized() * (_rest_q[RiderRig.HEAD].inverse() * CROWN))
		var r: float = float(l[2]) + (0.035 if int(l[0]) == RiderRig.HIPS and slow > 0.10 and t > 0.4 else 0.0)
		# (as much of it as is at the height of its middle, and of its ends, which are turned up: [from, to, the ends only])
		for band: Array in [[0.104 - r, 0.096 + r, false], [0.096 + r, 0.141 + r, true]]:
			var lo: float = band[0]
			var hi: float = band[1]
			if maxf(a.y, b.y) < lo or minf(a.y, b.y) > hi:
				continue
			var k0 := 0.0
			var k1 := 1.0
			if absf(b.y - a.y) > 0.01:
				var ka := (lo - a.y) / (b.y - a.y)
				var kb := (hi - a.y) / (b.y - a.y)
				k0 = clampf(minf(ka, kb), 0.0, 1.0)
				k1 = clampf(maxf(ka, kb), 0.0, 1.0)
			var p := a.lerp(b, k0)
			var q := a.lerp(b, k1)
			if minf(p.x, q.x) > 0.8 or maxf(p.x, q.x) < -0.8 or minf(p.z, q.z) > 1.1 or maxf(p.z, q.z) < -1.1:
				continue
			var v := Vector2(q.x - p.x, q.z - p.z)
			if not band[2]:
				parts.append([Vector2(p.x, p.z), v, 0.095 + r + 0.004, 0.412 + r + 0.004])
			else:
				for cz: float in [-0.35, 0.35]:
					parts.append([Vector2(p.x, p.z - cz), v, 0.095 + r * 0.8, 0.062 + r * 0.8])
	if parts.is_empty():
		return Vector3.ZERO
	var now := t
	var l0 := bx.basis.inverse() * _off_u
	if _off_u == Vector3.ZERO or now > _off_t + 0.10 or now < _off_t:
		_off_t = now
		var best := 99.0
		var u := Vector3.ZERO
		# (the way it is going anyway, seen from him, is the shorter one)
		var goes: Vector3 = board_body.linear_velocity - (walk.v if walk != null else bodies[PELVIS].linear_velocity.lerp(bodies[CHEST].linear_velocity, 0.3))
		if board_body.freeze or rising:
			goes = Vector3.ZERO
		for k in 12:
			var e := Vector2.from_angle(TAU * k / 12.0)
			var far := _clear_of(parts, e, 1.2)
			var s := far
			var w := bx.basis * Vector3(e.x, 0, e.y)
			w.y = 0.0
			if s >= 1.2 or w.length() < 0.1:
				continue
			w = w.normalized()
			s -= clampf(goes.dot(w) * 0.16, -0.35, 0.35)
			s += 0.12 * (1.0 - clampf(w.dot(_off_u), -1.0, 1.0)) if _off_u != Vector3.ZERO and now < _off_seen + 0.5 else 0.0
			if s < best and _board_room(bx, w * far).length() > far - 0.04:
				best = s
				u = w
		_off_u = u
		l0 = bx.basis.inverse() * u
	_off_seen = now
	if _off_u == Vector3.ZERO:
		return Vector3.ZERO
	return _off_u * (_clear_of(parts, Vector2(l0.x, l0.z).normalized(), 1.2) + 0.004)


## How far a deck goes that way until none of these is in it.
func _clear_of(parts: Array[Array], e: Vector2, most: float) -> float:
	var s := 0.0
	for k in 12:
		var d := 0.0
		for p: Array in parts:
			var hx: float = p[2]
			var hz: float = p[3]
			var o: Vector2 = (p[0] as Vector2) - e * s
			var v: Vector2 = p[1]
			# does the line cross the oblong?
			var k0 := 0.0
			var k1 := 1.0
			var hit := true
			for ax in 2:
				var h := hx if ax == 0 else hz
				if absf(v[ax]) < 1e-5:
					hit = hit and absf(o[ax]) < h
					continue
				var ka := (-h - o[ax]) / v[ax]
				var kb := (h - o[ax]) / v[ax]
				k0 = maxf(k0, minf(ka, kb))
				k1 = minf(k1, maxf(ka, kb))
			if not hit or k0 >= k1:
				continue
			# (so far till it has left it behind: the part of it in there, the furthest end of it that way)
			for kk: float in [k0, k1]:
				var x := o + v * kk
				var ox := (hx + x.x * signf(e.x)) / absf(e.x) if absf(e.x) > 0.02 else 99.0
				var oz := (hz + x.y * signf(e.y)) / absf(e.y) if absf(e.y) > 0.02 else 99.0
				d = maxf(d, minf(ox, oz))
		if d < 0.0015:
			return s
		s += d
		if s >= most:
			return most
	return s


## As far that way as there is room for all of it.
func _board_room(bx: Transform3D, go: Vector3) -> Vector3:
	var L := go.length()
	if L < 0.0005:
		return go
	var u := go / L
	var most := L
	for p: Vector3 in B_AT:
		var o := bx * p
		if wq.ray(o, o + u * (most + 0.03)):
			most = maxf(0.0, o.distance_to(wq.hit_pos) - 0.03)
	return u * most


## ... as it is drawn: at once, as far as its own breadth.
func _draw_off(bx: Transform3D) -> Transform3D:
	var was := bx.origin
	for k in 7:
		var go := _off_limbs(bx)
		if go == Vector3.ZERO:
			break
		bx.origin += go
	# (between two legs the nearest way out of the one is the way into the other: the nearest place, then, where it is in neither)
	if walk == null and bx.origin != was and board_body.linear_velocity.length() > 0.25 and _off_limbs(bx).length() > 0.012:
		for far: float in [0.12, 0.22, 0.34, 0.48, 0.64]:
			var best := -9.0
			for k in 8:
				var e := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 8.0)
				var like := e.dot(_drawn_off)
				if like > best and _off_limbs(Transform3D(bx.basis, was + e * far)).length() < 0.008:
					best = like
					bx.origin = was + e * far
			if best > -9.0:
				break
	# (one that goes along with him between his legs is further off than one that lies there)
	bx.origin = was + (bx.origin - was).limit_length(lerpf(0.30, 0.75, smoothstep(1.0, 2.2, board_body.linear_velocity.length())) if walk == null else 0.30)
	# (there in a picture or three, and it comes back from that by and by; not into anything that stands there)
	var off := bx.origin - was
	bx.origin = was
	off = _board_room(bx, off)
	var fast := off.length() > _drawn_off.length()
	if not fast and _drawn_off.length() > 0.004:
		# (it is in him where it is drawn now: another way then, or back, as quickly)
		bx.origin = was + _drawn_off
		fast = _off_limbs(bx) != Vector3.ZERO
	# (not in one picture as he begins to fall: it jumped aside by 15 cm)
	var back := _drawn_off.move_toward(off, (lerpf(7.0, 10.0, smoothstep(0.06, 0.14, t)) if fast else 0.6) * maxf(_pic, 0.004))
	_drawn_off = back
	bx.origin = was + back
	return bx


## Getting up he pushes away a board that stands where his shoes go.
func _nudge(dt: float) -> void:
	if not rising or rise_t < 0.15 or rise_t > 1.9 or t < _off_seen + 0.3:
		return
	var b := board_body.global_transform
	if b.basis.y.y < 0.8 or board_body.linear_velocity.length() > 1.2:
		return
	var d := Vector3(b.origin.x - _shown.x, 0, b.origin.z - _shown.z)
	if d.length() > 0.85:
		return
	var along := Vector3(b.basis.z.x, 0, b.basis.z.z).normalized()
	if along.dot(d) < 0.0:
		along = -along
	board_body.apply_central_force(along * 7.0 * board_body.mass)


const B_AT := [Vector3(0, 0.095, 0), Vector3(0, 0.135, 0.395), Vector3(0, 0.135, -0.395), Vector3(0.095, 0.095, 0.20), Vector3(-0.095, 0.095, 0.20), Vector3(0.095, 0.095, -0.20), Vector3(-0.095, 0.095, -0.20),
	Vector3(0.08, 0.027, 0.18), Vector3(-0.08, 0.027, 0.18), Vector3(0.08, 0.027, -0.18), Vector3(-0.08, 0.027, -0.18)]


## How far the board has to be moved to be in nothing.
func _board_out(xf: Transform3D) -> Vector3:
	var d := Vector3.ZERO
	var mid := xf * B_AT[0]
	if not _b_out.is_finite() or _b_out.distance_to(mid) > 1.6:
		_b_out = mid
	for k in 3:
		var was := d
		var o := _b_out
		for i in B_AT.size():
			d += _out(o, xf * (B_AT[i] as Vector3) + d, 0.010 if i < 7 else 0.026).limit_length(0.15)
			if i == 0:
				o = mid + d
		if d == was:
			break
	if not wq.ray(_b_out, mid + d):
		_b_out = mid + d
	return d.limit_length(0.30)


## A board does not stay balanced on a bar or standing on its edge: it goes over and down.
func _board_falls_off(dt: float) -> void:
	# (one that slides down a bar too)
	var slides := _touch[N] < 0.06 and not rising and board_body.linear_velocity.length() < 4.0 and t > 0.15
	var lying := (slides or board_body.linear_velocity.length() < 0.6 and board_body.angular_velocity.length() < 2.0) and _wet[N] == 0
	_b_rest = minf(_b_rest + dt, 1.0) if lying else maxf(0.0, _b_rest - dt)
	if _b_slips > 0.0:
		_b_slips -= dt
		if board_body.freeze:
			_b_slips = 0.0
		elif _b_slips <= 0.0:
			board_body.collision_mask = LAYER_WORLD | (0 if _loose else LAYER_BODY)
		else:
			# (not all at once: that would be a blow)
			var go := _b_way * smoothstep(0.16, 0.08, _b_slips)
			PhysicsServer3D.body_set_state(board_body.get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, go)
			_cv[N] = go
		return
	if _b_rest < 0.10:
		_b_hangs = false
		return
	var x := board_body.global_transform
	var b := x.basis
	_b_look -= dt
	if _b_look <= 0.0:
		_b_look = 0.04
		var over := true
		for z: float in [-0.34, 0.34]:
			var q := x * Vector3(0, 0.10, z)
			over = over and not wq.ray(q + Vector3.UP * 0.02, q - Vector3.UP * 0.17)
		if over and not _b_hangs:
			# (off to the side it leans to, and a little along itself)
			var side := Vector3(b.x.x, 0, b.x.z)
			_b_way = (side.normalized() * (1.0 if b.x.y < 0.0 else -1.0) if side.length() > 0.2 else Vector3(b.z.x, 0, b.z.z).normalized())
		_b_hangs = over
	_b_hang_t = _b_hang_t + dt if _b_hangs else 0.0
	# (a bar between deck and trucks, in both: no push gets it off that. Off it the way its deck looks, and down)
	if _b_hang_t > 0.45 and not board_body.freeze and board_body.linear_velocity.length() < 0.06 and board_body.angular_velocity.length() < 0.15 and absf(b.x.y) < 0.95 and absf(b.y.y) < 0.87:
		_b_slips = 0.16
		_b_hang_t = 0.0
		_b_way = b.y * signf(b.y.y if absf(b.y.y) > 0.05 else 1.0) * 0.8 + Vector3.UP * 0.35
		board_body.collision_mask = 0
		return
	if _b_hangs and (_touch[N] < 0.06 or rising or board_body.linear_velocity.length() < 0.6):
		# (and the longer it hangs there the more)
		var m := board_body.mass * (1.0 + clampf(_b_hang_t - 0.25, 0.0, 1.0))
		board_body.apply_central_force((_b_way * 5.0 + Vector3.UP * 3.0 + Vector3(b.z.x, 0, b.z.z) * 1.5) * m)
		board_body.apply_torque(b.z * (1.6 if _b_way.dot(b.x) < 0.0 else -1.6) * (1.0 + clampf(_b_hang_t - 0.25, 0.0, 1.0)))
	elif absf(b.x.y) > 0.6 and board_body.linear_velocity.length() < 0.8:
		# on its edge: over on to its wheels or its back
		board_body.apply_torque(b.y.cross(Vector3.UP * (1.0 if b.y.y >= 0.0 else -1.0)).normalized() * 2.2)


## Wheels down it rolls along itself and not across; on its back it scrapes.
func _board_rolls(dt: float) -> void:
	_board_falls_off(dt)
	var b := board_body.global_transform.basis
	var upright := b.y.y > 0.8
	# (on a bank it does not stay: it slides down to the foot of it, and one on its wheels turns downhill and rolls)
	var bank := true
	for z: float in [-0.3, 0.3, 0.0]:
		# (a bank is under all of it, a rail is not)
		var o := _b1 * Vector3(0, 0.1, z)
		bank = bank and wq.ray(o + Vector3.UP * 0.1, o - Vector3.UP * 0.25) and wq.hit_n.y < 0.985 and wq.hit_n.y > 0.5
	_board_mat.friction = 0.04 if upright else (0.10 if bank else 0.45)
	if bank and _touch[N] < 0.06 and board_body.linear_velocity.length() < 2.5:
		var dh := Vector3(wq.hit_n.x, 0, wq.hit_n.z).normalized()
		var zh := Vector3(b.z.x, 0, b.z.z)
		if zh.length() > 0.3:
			zh = zh.normalized()
			board_body.apply_torque(Vector3.UP * 0.45 * (zh.cross(dh).y * signf(zh.dot(dh) if absf(zh.dot(dh)) > 0.02 else 1.0)))
		if not upright:
			board_body.apply_central_force((dh - wq.hit_n * dh.dot(wq.hit_n)).normalized() * 1.2 * board_body.mass)
	if upright and wq.ray(_b1.origin + Vector3.UP * 0.06, _b1.origin - Vector3.UP * 0.05):
		var v := board_body.linear_velocity
		var side := b.x
		var sv := v.dot(side)
		board_body.apply_central_force(-side * clampf(sv / dt, -7.0, 7.0) * board_body.mass)
		# (and it rolls out: with nobody on it, it is not to be gone by the time he is up)
		var fv := v - side * sv
		if fv.length() > 0.05:
			board_body.apply_central_force(-fv.normalized() * minf(0.20 + ROLLS_OUT * fv.length(), fv.length() / dt) * board_body.mass)


# ---- drawing -----------------------------------------------------------------------------------

## Rotation of every CORE bone (from the T-pose) that a set of part transforms implies.
func _core_q(p: Array[Transform3D]) -> Array[Quaternion]:
	var q: Array[Quaternion] = []
	q.resize(RiderRig.CORE.size())
	var pq: Array[Quaternion] = []
	for i in N:
		pq.append(p[i].basis.get_rotation_quaternion())
	q[RiderRig.HIPS] = pq[PELVIS]
	q[RiderRig.SPINE] = pq[PELVIS].slerp(pq[CHEST], 0.30)
	q[RiderRig.CHEST] = pq[PELVIS].slerp(pq[CHEST], 0.68)
	q[RiderRig.UCHEST] = pq[CHEST]
	q[RiderRig.NECK] = pq[CHEST].slerp(pq[HEAD], 0.45)
	q[RiderRig.HEAD] = pq[HEAD]
	q[RiderRig.LSH] = pq[CHEST]
	q[RiderRig.RSH] = pq[CHEST]
	q[RiderRig.LUA] = pq[LUA]
	q[RiderRig.LLA] = pq[LLA]
	q[RiderRig.LH] = pq[LLA]
	q[RiderRig.RUA] = pq[RUA]
	q[RiderRig.RLA] = pq[RLA]
	q[RiderRig.RH] = pq[RLA]
	q[RiderRig.LUL] = pq[LUL]
	q[RiderRig.LLL] = pq[LLL]
	q[RiderRig.LF] = pq[LFT]
	q[RiderRig.LT] = pq[LFT]
	q[RiderRig.RUL] = pq[RUL]
	q[RiderRig.RLL] = pq[RLL]
	q[RiderRig.RF] = pq[RFT]
	q[RiderRig.RT] = pq[RFT]
	return q


const ORDER := [RiderRig.SPINE, RiderRig.CHEST, RiderRig.UCHEST, RiderRig.NECK, RiderRig.HEAD, RiderRig.LSH, RiderRig.LUA, RiderRig.LLA, RiderRig.LH, RiderRig.RSH, RiderRig.RUA, RiderRig.RLA, RiderRig.RH, RiderRig.LUL, RiderRig.LLL, RiderRig.LF, RiderRig.LT, RiderRig.RUL, RiderRig.RLL, RiderRig.RF, RiderRig.RT]


## Once per drawn frame while falling.
func show_body(frac: float) -> void:
	_pic_frac = snappedf(frac, 1.0 / 4096.0)
	_pic_since = 0.0
	if walk != null:
		_show_walk(frac)
		return
	var p: Array[Transform3D] = []
	for i in N:
		p.append(_p0[i].interpolate_with(_p1[i], frac))
	var q := _core_q(p)
	var fade := 1.0 - smoothstep(0.0, 0.16, t + (frac - 1.0) * TICK)
	if fade > 0.0 and _fix_q.size() == q.size():
		# joint by joint, from the hips out
		var was := q.duplicate()
		for i in q.size():
			var par: int = rig.parent[i]
			var f := Quaternion.IDENTITY.slerp(_fix_q[i], fade)
			q[i] = (was[i] * f).normalized() if par < 0 else (q[par] * (was[par].inverse() * was[i]).normalized() * f).normalized()
	_breathe(q)
	_no_faster(q, t + (frac - 1.0) * TICK)
	var hips := p[PELVIS].origin + q[RiderRig.HIPS] * (_bone_tp[PELVIS] - _centre_tp[PELVIS])
	hips -= _shift_fade * (1.0 - smoothstep(0.0, 0.10, t + (frac - 1.0) * TICK))
	if rising:
		_rag_q = q.duplicate()
		_rag_h = hips
		hips = _rise_pose(rise_t + (frac - 1.0) / 120.0, q, hips)
	_shown = hips
	var root := Transform3D(Basis.IDENTITY, hips)
	anim.global_transform = root
	var inv := root.affine_inverse()
	# positions: chained from the hips, and then every part where it is: a joint under a blow gives by a centimetre or two, and a back
	# that is bent in one place is drawn bent in three
	var hold_on := 1.0 - fade if not rising else 1.0 - _rise_w(rise_t + (frac - 1.0) * TICK)
	_put_bone(RiderRig.HIPS, inv * Transform3D(Basis(q[RiderRig.HIPS]), hips))
	for i in ORDER:
		var par: int = rig.parent[i]
		var local := rig.rest_g[par].affine_inverse() * rig.rest_g[i].origin
		_put_bone(i, Transform3D(Basis(q[i]), rig.g[par] * local))
		var part := _bone.find(i)
		if part <= 0:
			continue
		var pb := rig.g[par].basis.orthonormalized()
		if not rising:
			var off := inv * (p[part] * (_bone_tp[part] - _centre_tp[part])) - rig.g[i].origin
			_offs[part] = pb.inverse() * off.limit_length(0.05 if part < HEAD else (0.03 if part == HEAD else 0.018))
		var d: Vector3 = pb * _offs[part] * hold_on
		if part == CHEST or part == HEAD:
			_taken[0 if part == CHEST else 1] = d.length()
		if part == CHEST:
			rig.g[RiderRig.SPINE].origin += d * 0.30
			rig.g[RiderRig.CHEST].origin += d * 0.66
		elif part == HEAD:
			rig.g[RiderRig.NECK].origin += d * 0.5
		rig.g[i].origin += d
	if rising:
		var leans := _tilt != Quaternion.IDENTITY
		var flat := Transform3D.IDENTITY
		_plant(hips)
		if leans:
			flat = Transform3D(Basis(_tilt.inverse()), _foot + _tilt.inverse() * (hips - _foot) - hips)
			for i in RiderRig.CORE.size():
				rig.g[i] = flat * rig.g[i]
		_legs_up(_floor - root.origin.y, smoothstep(0.0, 0.12, rise_t))
		_hands_up(_floor - root.origin.y, smoothstep(0.0, 0.12, rise_t))
		if leans:
			flat = flat.affine_inverse()
			for i in RiderRig.CORE.size():
				rig.g[i] = flat * rig.g[i]
		_calm(0, rise_t + (frac - 1.0) / 120.0, 900.0, 820.0, 1050.0)
		_out_of_it(1.0)
		_calm(1, rise_t + (frac - 1.0) / 120.0, 1000.0, 900.0, 1000.0)
		_ends_out(0.018)
		_dq0 = _dq1
		_dt0 = _dt1
		_dq1 = _drawn_all()
		_da0 = _da1
		_da1 = PackedVector3Array([root * rig.g[RiderRig.LF].origin, root * rig.g[RiderRig.RF].origin])
		_dt1 = rise_t + (frac - 1.0) / 120.0
	else:
		_out_of_it(1.0 if _hits else clampf((t + (frac - 1.0) * TICK) / 0.035, 0.0, 1.0))
		# (and of one who lies there no limb jumps from one picture to the next, whatever it is taken out of)
		_calm(1, t + (frac - 1.0) * TICK, 0.0, 0.0, 0.0)
		# (nor is it led through anything for that; and while he is still going it is in nothing by more than what gives)
		_ends_out(lerpf(0.028, 0.018, clampf(_calm_w * 4.0, 0.0, 1.0)))
		_at_rest()
		# (a knee that gives backwards under a blow, or for what its shin is taken out of, is drawn straight)
		for l: Array in [[RiderRig.LUL, RiderRig.LLL, RiderRig.LF], [RiderRig.RUL, RiderRig.RLL, RiderRig.RF]]:
			var h_ := rig.g[l[0]].origin
			var th := rig.g[l[1]].origin - h_
			var sh := rig.g[l[2]].origin - rig.g[l[1]].origin
			var back_ := th.signed_angle_to(sh, rig.g[l[0]].basis.orthonormalized().get_rotation_quaternion() * _rest_q[l[0]].inverse() * Vector3.RIGHT)
			if back_ < 0.0 and back_ > -0.35:
				var n_ := (th + sh).normalized()
				rig.g[l[1]].origin = h_ + n_ * th.dot(n_)
	rig.write_all()
	var bx := _b0.interpolate_with(_b1, frac)
	# (the board too; and one that is held in something is helped out of it)
	bx.origin -= _b_fix * (1.0 - smoothstep(0.0, 0.10, t + (frac - 1.0) * TICK))
	var bd := _board_out(bx) * clampf((t + (frac - 1.0) * TICK) / 0.06, 0.0, 1.0)
	bx.origin += bd
	_b_in = _b_in + 1 if bd.length() > 0.012 else 0
	if _b_in > 3 and t > 0.1:
		_b_in = 0
		var x := board_body.global_transform
		x.origin += bd * 0.7
		PhysicsServer3D.body_set_state(board_body.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, x)
		board_body.global_transform = x
	if _wet[N] == 0 and _sent.is_empty():
		bx = _draw_off(bx)
		if _drawn_off.length() > 0.004:
			bx.origin += _board_out(bx)
	anim.board.global_transform = bx


## Who has come to rest, with all of him, does not twitch: from then on no bone turns by more than a degree from one picture to the next,
## or, if he does something, back the way it has just come; until he slides or falls on.
func _at_rest() -> void:
	var now := _drawn_all()
	var raw := now.duplicate()
	var had := _g_q.size() == now.size()
	var goes := maxf(bodies[PELVIS].linear_velocity.length(), bodies[CHEST].linear_velocity.length())
	var acts := acting + _gather > 0.02 or _lain > 0.0 and still < 0.25
	if goes > 1.0 or _rest_at < 0.0 and goes > 0.40:
		_g_n = 0
	var turned := 0.0
	var ws: Array[Vector3] = []
	if had:
		for b in now.size():
			var w := RiderAnimator._log((now[b] * _g_q[b].inverse()).normalized())
			ws.append(w)
			var back: float = minf(w.length(), _g_w[b].length()) if w.dot(_g_w[b]) < 0.0 else 0.0
			turned = maxf(turned, maxf(w.length() - deg_to_rad(6.6), back) if acts else w.length())
		if _g_n >= 6:
			# (a picture of a sixtieth of a second; one that is later may show more)
			var k := clampf(_pic * 60.0, 0.5, 3.0)
			var most := deg_to_rad(0.96) * k
			var any := false
			for b in now.size():
				var lim := most
				if acts:
					lim = most if ws[b].dot(_g_w[b]) < 0.0 else deg_to_rad(7.6) * k
				# (one that slides on by and by is not left behind by it: through a bench he slid down from it as he had lain on it)
				if goes > 0.55:
					lim = maxf(lim, minf((ws[b].length() - deg_to_rad(8.0)) * 0.25, deg_to_rad(4.0) * k))
				if ws[b].length() > lim:
					now[b] = (RiderAnimator._exp(ws[b].limit_length(lim)) * _g_q[b]).normalized()
					ws[b] = ws[b].limit_length(lim)
					any = true
			if any:
				var g := rig.g
				var locals: Array[Vector3] = []
				for i in ORDER:
					locals.append((g[rig.parent[i]] as Transform3D).affine_inverse() * g[i].origin)
				g[RiderRig.HIPS].basis = Basis(now[RiderRig.HIPS]) * Basis(_rest_q[RiderRig.HIPS])
				for j in ORDER.size():
					var i: int = ORDER[j]
					g[i] = Transform3D(Basis(now[i]) * Basis(_rest_q[i]), g[rig.parent[i]] * locals[j])
				# (but not into what he lies on)
				_ends_out(0.024, true)
				now = _drawn_all()
				for b in now.size():
					ws[b] = RiderAnimator._log((now[b] * _g_q[b].inverse()).normalized())
		elif turned <= deg_to_rad(1.0):
			_g_n += 1
		else:
			_g_n = 0
	else:
		ws.resize(now.size())
		ws.fill(Vector3.ZERO)
	_g_q = now
	_g_w = ws
	# (how far he is drawn behind how he lies: he gets up from how he is drawn)
	_lag_q.resize(now.size())
	for b in now.size():
		_lag_q[b] = (now[b] * (raw[b] as Quaternion).inverse()).normalized()


var _lag_q: Array[Quaternion] = []


## He is out of breath: the chest goes up and down.
func _breathe(q: Array[Quaternion]) -> void:
	if _puff <= 0.0:
		return
	var b := sin(_breath) * _puff * (1.0 - _rise_w(rise_t) if rising else 1.0)
	var back := _rx(-1.5 * b)
	for i: int in [RiderRig.CHEST, RiderRig.UCHEST]:
		q[i] = (q[i] * back).normalized()
	q[RiderRig.UCHEST] = (q[RiderRig.UCHEST] * back).normalized()
	q[RiderRig.NECK] = (q[RiderRig.NECK] * _rx(1.2 * b)).normalized()


## No joint turns faster than one can, whatever a blow does to it, and when he lies there they come to rest.
func _no_faster(q: Array[Quaternion], at: float) -> void:
	var dt := clampf(at - _rel_t, 0.0, 0.05)
	_pic = dt
	_rel_t = at
	var first := _rel.size() != q.size()
	if first:
		_rel.resize(q.size())
		_seen_q.resize(q.size())
		_seen_w.resize(q.size())
		_seen_w.fill(Vector3.ZERO)
	# (and who slides on a little does not start all over)
	var goes := maxf(bodies[PELVIS].linear_velocity.length(), bodies[CHEST].linear_velocity.length())
	_calm_w = maxf(clampf((still - 0.06) / 0.14, 0.0, 1.0), _calm_w - dt / lerpf(1.4, 0.35, clampf((goes - 0.5) / 0.5, 0.0, 1.0)))
	var calm := _calm_w
	var was := q.duplicate()
	for i in q.size():
		var par: int = rig.parent[i]
		var r: Quaternion = q[i] if par < 0 else ((was[par] as Quaternion).inverse() * (was[i] as Quaternion)).normalized()
		if par >= 0:
			if not first:
				var most := 1500.0 if i == RiderRig.LUA or i == RiderRig.RUA else 1000.0
				var a := r.angle_to(_rel[i])
				most = deg_to_rad(most) * dt
				if a > most:
					r = _rel[i].slerp(r, most / a).normalized()
			q[i] = (q[par] * r).normalized()
		if calm > 0.0 and not first and i != RiderRig.LT and i != RiderRig.RT:
			# (the toes go with the foot; the more it lags the faster; the last of it is slow, whatever joints it goes through)
			var a := _seen_q[i].angle_to(q[i])
			var up_ := 0.0
			if i in [RiderRig.LUA, RiderRig.LLA, RiderRig.LH]:
				up_ = _high[0]
			elif i in [RiderRig.RUA, RiderRig.RLA, RiderRig.RH]:
				up_ = _high[1]
			var most := _no_chatter(_seen_w, i, _seen_q[i], q[i], _last_of_it(a) * (1.0 + 4.0 * float(up_)) * dt)
			if a > most:
				q[i] = _seen_q[i].slerp(q[i], most / a).normalized()
				r = q[i] if par < 0 else ((q[par] as Quaternion).inverse() * (q[i] as Quaternion)).normalized()
		elif (i == RiderRig.HIPS or i == RiderRig.UCHEST) and not first:
			# (nobody is turned over from one picture to the next)
			var a := _seen_q[i].angle_to(q[i])
			if a > 15.5 * dt:
				q[i] = _seen_q[i].slerp(q[i], 15.5 * dt / a).normalized()
				r = q[i] if par < 0 else ((q[par] as Quaternion).inverse() * (q[i] as Quaternion)).normalized()
		if not first:
			_seen_w[i] = RiderAnimator._log((q[i] * _seen_q[i].inverse()).normalized())
		_rel[i] = r
		_seen_q[i] = q[i]


## Lying there nothing goes back and forth: what would turn back the way it has just come, does so slowly. How far it may go this time.
func _no_chatter(turned: Array[Vector3], k: int, last: Quaternion, to: Quaternion, most: float) -> float:
	var pulls := _gather > 0.0 or _lain > 0.0
	if _calm_w < 0.15 and not pulls or turned[k].length_squared() < 1e-6:
		return most
	var d := RiderAnimator._log((to * last.inverse()).normalized())
	return minf(most, deg_to_rad(0.6 if not pulls else 0.95)) if d.dot(turned[k]) < 0.0 else most


## How fast (rad/s) what is still `a` away from where it is going to lie goes there, when he lies.
func _last_of_it(a: float) -> float:
	var more := maxf(0.0, rad_to_deg(a) - 15.0) * 20.0 * (1.0 - clampf((still - 0.14) / 0.10, 0.0, 1.0))
	# (who pulls in his arms and legs begins from where they are drawn: what lags does not catch up in one picture)
	return deg_to_rad(minf(lerpf(6000.0, lerpf(57.0 + more, 420.0, acting), _calm_w), 380.0 if _lain > 0.0 or _gather > 0.0 else 6000.0))


## Nothing of him is drawn in the ground, in a wall or through anything: what a blow has pushed in is brought out again, from the hips
## out. Each joint is looked at from the one before it, which is outside by then, and the hips from where they were drawn last.
func _out_of_it(w: float) -> void:
	if w <= 0.0:
		return
	var X := anim.global_transform
	var Xi := X.affine_inverse()
	var g := rig.g
	# hips, and all of him with them
	var hips := X * g[RiderRig.HIPS].origin
	if not _out_at.is_finite() or _out_at.distance_to(hips) > 0.9:
		_out_at = hips
	var all := Vector3.ZERO
	for k in 2:
		var o := _out_at
		for p: Vector3 in [hips, X * g[RiderRig.SPINE].origin, X * g[RiderRig.LUL].origin, X * g[RiderRig.RUL].origin]:
			var first := p == hips
			var d := _out(o, p + all, 0.104 if first else (0.100 if p == X * g[RiderRig.SPINE].origin else 0.071))
			all += d.limit_length(0.30)
			if first:
				o = hips + all
	if rising:
		# (who kneels or stands in it is raised: a leg that stands straight up can be tilted out this way or that, and would be, one after
		# the other)
		for l: Array in STANDS:
			var a := X * g[l[0]].origin + all
			var b := X * g[l[1]].origin + all
			var d := _out(a, b, float(l[2]))
			if d != Vector3.ZERO:
				var v := (b - a).normalized()
				var n := d.normalized()
				if v.dot(n) < 0.0:
					all += (d * (1.0 - smoothstep(0.30, 0.55, (v - n * v.dot(n)).length()))).limit_length(0.08)
	if all != Vector3.ZERO:
		all *= w
		for i in RiderRig.CORE.size():
			g[i].origin += Xi.basis * all
	hips += all
	# (if they are not outside now, it is the last place that is)
	if not wq.ray(_out_at, hips):
		_out_at = hips
	# chest: the joints give a little, and for the rest of it the back bends
	var was: Array[Transform3D] = []
	if w < 1.0:
		was = g.duplicate()
	_give = maxf(0.0, 0.039 - 0.72 * _taken[0])
	for k in 3:
		var any := false
		for b: int in [RiderRig.CHEST, RiderRig.UCHEST, RiderRig.LUA, RiderRig.RUA]:
			var arm := b == RiderRig.LUA or b == RiderRig.RUA
			var d := _out(X * g[RiderRig.UCHEST].origin if arm else hips, X * g[b].origin, 0.043 if arm else 0.109).limit_length(0.20)
			if d != Vector3.ZERO:
				any = true
				_lean(RiderRig.SPINE, g[b].origin, Xi.basis * d, ABOVE, true)
		if not any:
			break
	# head: so does the neck
	var chest := X * g[RiderRig.UCHEST].origin
	var neck0 := g[RiderRig.NECK]
	var head0 := g[RiderRig.HEAD]
	_give = maxf(0.0, 0.039 - _taken[1])
	for k in 2:
		for h: Vector3 in [Vector3(0, 0.07, 0.01), Vector3(0, 0.10, 0.012)]:
			var crown := g[RiderRig.HEAD].origin + g[RiderRig.HEAD].basis * (rig.rest_g[RiderRig.HEAD].basis.inverse() * h)
			var d := _out(chest, X * crown, 0.090).limit_length(0.20)
			if d != Vector3.ZERO:
				_lean(RiderRig.NECK, crown, Xi.basis * d, NECK_UP, false)
	for i in was.size():
		if g[i] != was[i]:
			g[i] = was[i].interpolate_with(g[i], w)
	# (what is bent is not bent through anything: from where it was drawn, through the wall it is being kept out of, run 88 of the prover's session of round 4: head
	# through terrace/Undercroft wall, the neck of one who hung against its edge bent to the other side of it in one picture)
	var head1 := X * g[RiderRig.HEAD].origin
	if _head_at.is_finite() and g[RiderRig.HEAD] != head0 and wq.ray(_head_at, head1) and not wq.ray(_head_at, X * head0.origin):
		g[RiderRig.NECK] = neck0
		g[RiderRig.HEAD] = head0
		head1 = X * head0.origin
	# (a blow pulls the trunk apart by ten centimetres and more for a picture or two, and it is drawn as one piece: what is drawn of the head is then where the head itself is not.
	# It is kept on its side of the wall: as far on as it gets from where it was drawn)
	if _head_at.is_finite() and t < 0.30 and wq.ray(_head_at, head1):
		for f: float in [0.66, 0.4, 0.2, 0.0]:
			var c_ := _head_at.lerp(head1, f)
			if not wq.ray(_head_at, c_) or f == 0.0:
				if c_.distance_to(head1) < 0.30:
					var by := Xi.basis * (c_ - head1)
					g[RiderRig.NECK].origin += by * 0.4
					g[RiderRig.HEAD].origin += by
					head1 = c_
				break
	_head_at = head1
	for s in 2:
		_limb_out(X, Xi, chest, RiderRig.LUA if s == 0 else RiderRig.RUA, RiderRig.LLA if s == 0 else RiderRig.RLA, RiderRig.LH if s == 0 else RiderRig.RH, -1, 0.043, 0.035, w)
		_limb_out(X, Xi, hips, RiderRig.LUL if s == 0 else RiderRig.RUL, RiderRig.LLL if s == 0 else RiderRig.RLL, RiderRig.LF if s == 0 else RiderRig.RF, RiderRig.LT if s == 0 else RiderRig.RT, 0.071, 0.049, w)


## Arms and legs as they are drawn once nothing of them turns faster than it can: what is deeper than `most` in anything is brought back to
## that, seen from the shoulder (the hip), so that no limb is led into or through something because it lags.
func _ends_out(most: float, arms_only := false) -> void:
	var X := anim.global_transform
	var Xi := X.affine_inverse()
	var g := rig.g
	for s in (2 if arms_only else 4):
		var arm := s < 2
		var left := s % 2 == 0
		var up_ := (RiderRig.LUA if left else RiderRig.RUA) if arm else (RiderRig.LUL if left else RiderRig.RUL)
		var lo_ := (RiderRig.LLA if left else RiderRig.RLA) if arm else (RiderRig.LLL if left else RiderRig.RLL)
		var end := (RiderRig.LH if left else RiderRig.RH) if arm else (RiderRig.LF if left else RiderRig.RF)
		var toe := -1 if arm else (RiderRig.LT if left else RiderRig.RT)
		var a := X * g[up_].origin
		var b := X * g[lo_].origin
		var c := X * g[end].origin
		var tip := X * g[toe].origin if toe >= 0 else c + (X.basis * (g[end].basis * (rig.rest_g[end].basis.inverse() * rig.rest_dir[end]))).normalized() * 0.085
		if wq.ray(X * g[RiderRig.UCHEST if arm else RiderRig.HIPS].origin, a):
			continue                  # (the joint itself is behind something: that is another matter)
		var r1 := 0.043 if arm else 0.068
		var r2 := 0.035 if arm else 0.049
		var l1 := a.distance_to(b)
		var l2 := b.distance_to(c)
		if l1 < 0.05 or l2 < 0.05:
			continue
		var b2 := b
		var c2 := c
		var t2 := tip
		_off_n[0] = Vector3.ZERO
		_off_n[1] = Vector3.ZERO
		for k in 3:
			var d := _out(a, b2, r1)
			var m := _out(a, a.lerp(b2, 0.55), r1) * 1.8
			d = d if d.length_squared() >= m.length_squared() else m
			var any := false
			if d.length() > most + 0.001:
				var to := _swing_off(0, a, b2, d.normalized() * minf(d.length() - most, 0.30), l1, b2 - c2)
				c2 += to - b2
				t2 += to - b2
				b2 = to
				_off_n[1] = Vector3.ZERO
				any = true
			d = _out(b2, c2, r2)
			m = _out(b2, b2.lerp(c2, 0.5), r2) * 2.0
			d = d if d.length_squared() >= m.length_squared() else m
			# (the hand or the toes beyond it: the forearm or the shin brings them)
			var f := _out(c2, t2, 0.026) if not wq.ray(b2, c2) else Vector3.ZERO
			if f.length() - 0.008 > d.length():
				d = f.normalized() * (f.length() - 0.008)
			if d.length() > most + 0.001:
				var to := _swing_off(1, b2, c2, d.normalized() * minf(d.length() - most, 0.30), l2, b2 - a)
				t2 += to - c2
				c2 = to
				any = true
			if not any:
				break
		if b2 == b and c2 == c:
			continue
		var was := g[end]
		_turn_arm(up_, lo_, end, Xi * b2, Xi * c2)
		if toe >= 0:
			var R := g[end].basis * was.basis.inverse()
			g[toe] = Transform3D(R * g[toe].basis, g[end].origin + R * (g[toe].origin - was.origin))
		else:
			g[end].basis = was.basis
		if _arm_q1.size() == 12:
			_arm_q1[s * 3] = g[up_].basis.orthonormalized().get_rotation_quaternion()
			_arm_q1[s * 3 + 1] = g[lo_].basis.orthonormalized().get_rotation_quaternion()
			_arm_q1[s * 3 + 2] = g[end].basis.orthonormalized().get_rotation_quaternion()


const KNEEL := 0.016             # who kneels, kneels on it: a knee and its trousers give by as much
const STANDS := [[RiderRig.LUL, RiderRig.LLL, 0.071 - KNEEL], [RiderRig.RUL, RiderRig.RLL, 0.071 - KNEEL], [RiderRig.LLL, RiderRig.LF, 0.049], [RiderRig.RLL, RiderRig.RF, 0.049]]
const ABOVE := [RiderRig.CHEST, RiderRig.UCHEST, RiderRig.NECK, RiderRig.HEAD, RiderRig.LSH, RiderRig.RSH]
const NECK_UP := [RiderRig.HEAD]
const IN_LIE := 0.010            # a hand or a foot that goes slowly out of what it lies on is in it by no more than this
const ARMS := [[RiderRig.LUA, RiderRig.LLA, RiderRig.LH], [RiderRig.RUA, RiderRig.RLA, RiderRig.RH]]

var _hand_n: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _give := 0.0
var _taken: Array[float] = [0.0, 0.0]


## All that is above a joint moves until `p` is as much further out as `d` says: by what two joints give, and beyond that it is bent over
## at `root`. The arms go with their shoulders as they are.
func _lean(root: int, p: Vector3, d: Vector3, what: Array, arms: bool) -> void:
	var g := rig.g
	var at := g[root].origin
	var s := d.limit_length(_give)
	_give -= s.length()
	var left := d - s
	var R := Basis.IDENTITY
	if left.length() > 0.001:
		var a := p - at
		var b := a + left
		if a.length() > 0.04 and b.length() > 0.04:
			var q := Quaternion(RiderRig._arc(a.normalized(), b.normalized()))
			if q.get_angle() > 0.7:
				q = Quaternion(q.get_axis(), 0.7)
			R = Basis(q)
	g[root] = Transform3D(R * g[root].basis, at + s * 0.5)
	for i: int in what:
		g[i] = Transform3D(R * g[i].basis, at + R * (g[i].origin - at) + s)
	if arms:
		for l: Array in ARMS:
			var go: Vector3 = at + R * (g[l[0]].origin - at) + s - g[l[0]].origin
			for i: int in l:
				g[i].origin += go


const OUT_V := 0.9               # m/s: how fast what brings a leg out of something changes
var _leg_out: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _leg_out_t := [-9.0, -9.0]


## Elbow and wrist (knee and ankle), and the hand or the foot at the end of it, kept as long as they are and turned until they are out.
func _limb_out(X: Transform3D, Xi: Transform3D, body: Vector3, up_: int, lo_: int, end_: int, toe: int, r1: float, r2: float, w: float) -> void:
	var g := rig.g
	var a := X * g[up_].origin
	var b := X * g[lo_].origin
	var c := X * g[end_].origin
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	if l1 < 0.05 or l2 < 0.05:
		return
	if rising and toe >= 0:
		r1 -= KNEEL * smoothstep(0.0, 0.15, rise_t)
	# (a shoulder or a hip that is in something, not beyond it: seen from the middle of him, then)
	var hold_ := a
	if wq.ray(body, a):
		var n_ := wq.hit_n
		if wq.ray(a, a + n_ * ((wq.hit_pos - a).dot(n_) + 0.01)):
			hold_ = body
	var b2 := b
	var c2 := c
	_off_n[0] = Vector3.ZERO
	_off_n[1] = Vector3.ZERO
	for k in 5:
		var d := _out(hold_, b2, r1)
		var m := _out(hold_, a.lerp(b2, 0.55), r1) * 1.8
		d = d if d.length_squared() >= m.length_squared() else m
		if d != Vector3.ZERO:
			var to := _swing_off(0, a, b2, d.limit_length(0.30), l1, b2 - c2)
			c2 += to - b2
			b2 = to
			_off_n[1] = Vector3.ZERO
		var e := _out(b2, c2, r2)
		m = _out(b2, b2.lerp(c2, 0.5), r2) * 2.0
		e = e if e.length_squared() >= m.length_squared() else m
		if e != Vector3.ZERO:
			c2 = _swing_off(1, b2, c2, e.limit_length(0.30), l2, b2 - a)
		if d == Vector3.ZERO and e == Vector3.ZERO:
			break
	if toe >= 0:
		# (and not from one picture to the next another way out of it: a leg between a wall and the ground went to and fro by 5 cm; nor, of one who lies
		# there, round and through all of it to the far side: a shin went half a metre, into the ground, and back in three pictures)
		var k_ := 0 if up_ == RiderRig.LUL else 1
		var db := b2 - b
		var dc := c2 - c
		var known: bool = absf(t - float(_leg_out_t[k_])) < 0.05
		if rising and known:
			db = _leg_out[k_ * 2] + (db - _leg_out[k_ * 2]).limit_length(OUT_V * _pic)
			dc = _leg_out[k_ * 2 + 1] + (dc - _leg_out[k_ * 2 + 1]).limit_length(OUT_V * 1.4 * _pic)
		elif not rising and (dc.length() > 0.30 or db.length() > 0.30):
			db = _leg_out[k_ * 2] if known else db.limit_length(0.12)
			dc = _leg_out[k_ * 2 + 1] if known else dc.limit_length(0.12)
		if db != b2 - b or dc != c2 - c:
			b2 = a + (b + db - a).normalized() * l1
			c2 = b2 + (c + dc - b2).normalized() * l2
		_leg_out[k_ * 2] = db
		_leg_out[k_ * 2 + 1] = dc
		_leg_out_t[k_] = t
	if b2 != b or c2 != c:
		if w < 1.0:
			b2 = a + (b.lerp(b2, w) - a).normalized() * l1
			c2 = b2 + (c.lerp(c2, w) - b2).normalized() * l2
		var was := g[end_]
		_turn_arm(up_, lo_, end_, Xi * b2, Xi * c2)
		if toe >= 0:
			# (the foot goes with the shin, and the toes with it)
			var R := g[end_].basis * was.basis.inverse()
			g[toe] = Transform3D(R * g[toe].basis, g[end_].origin + R * (g[toe].origin - was.origin))
	# the hand lies flat on what it would be in, and the foot is turned at the ankle
	c2 = X * g[end_].origin
	var blind := wq.ray(b2, c2)          # (it is in something itself: the hand only goes on as it was)
	var tip: Vector3
	var rt := 0.028
	if toe >= 0:
		tip = X * g[toe].origin
	else:
		tip = c2 + (X.basis * (g[end_].basis * (rig.rest_g[end_].basis.inverse() * rig.rest_dir[end_]))).normalized() * 0.085
	var t2 := tip
	var L := c2.distance_to(tip)
	if L < 0.03:
		return
	# (a hand that stands on its fingers goes over on to the palm)
	var back := c2 - b2
	var few_ := 0.4
	if toe < 0:
		back = X.basis * (g[end_].basis * (rig.rest_g[end_].basis.inverse() * Vector3.UP))
		few_ = 0.9
	var hn := Vector3.UP
	var least := -1.0
	if rising and toe < 0 and not blind and wq.touch(c2, 0.23):
		# (a hand that comes down to lean on something is laid flat on the way there)
		var h := c2.distance_to(wq.hit_pos)
		hn = (c2 - wq.hit_pos) / h if h > 0.01 else wq.hit_n
		# (and not from one picture to the next on something else)
		var k_ := 0 if end_ == RiderRig.LH else 1
		if _hand_n[k_] != Vector3.ZERO:
			var turns_ := _hand_n[k_].angle_to(hn)
			if turns_ > 9.0 * _pic:
				hn = _hand_n[k_].slerp(hn, 9.0 * _pic / turns_).normalized()
		_hand_n[k_] = hn
		least = lerpf(-1.0, -clampf((h - 0.030) / (L * 2.4), 0.0, 1.0), smoothstep(0.0, 0.30, rise_t))
		var low := least - (t2 - c2).dot(hn) / L
		if low > 0.0:
			t2 = _swing(c2, t2, hn * (low * L), L, back, few_)
	_off_n[1] = Vector3.ZERO
	for k in 0 if blind else 4:
		var d := _out(c2, t2, rt)
		var m := _out(c2, c2.lerp(t2, 0.6), rt) * 1.6
		d = d if d.length_squared() >= m.length_squared() else m
		if d == Vector3.ZERO:
			break
		t2 = _swing_off(1, c2, t2, d.limit_length(0.2), L, back, few_)
	var q := Quaternion.IDENTITY
	if t2 != tip:
		q = Quaternion(RiderRig._arc((Xi.basis * (tip - c2)).normalized(), (Xi.basis * (t2 - c2)).normalized()))
		var ang := q.get_angle()
		var far_ := 1.45 if toe >= 0 else 2.4
		if ang > far_:
			q = Quaternion(q.get_axis(), far_)
		if w < 1.0:
			q = Quaternion.IDENTITY.slerp(q, w)
	if rising and toe < 0 and _end_r.has(end_):
		# (and turns over no faster than a hand does, on top of what it lies on)
		var turned := (X.basis * Basis(q) * g[end_].basis).orthonormalized().get_rotation_quaternion()
		var last: Quaternion = _end_r[end_]
		var a_ := last.angle_to(turned)
		if a_ > 16.0 * _pic:
			turned = last.slerp(turned, 16.0 * _pic / a_)
		var f := (turned * (rig.rest_g[end_].basis.inverse() * rig.rest_dir[end_])).normalized()
		if f.dot(hn) < least:
			var f2 := (_swing(Vector3.ZERO, f, hn * (least - f.dot(hn)), 1.0, turned * (rig.rest_g[end_].basis.inverse() * Vector3.UP), 0.2)).normalized()
			turned = (Quaternion(RiderRig._arc(f, f2)) * turned).normalized()
		if not blind:
			turned = _end_out(turned, c2, (X.basis * g[end_].basis).orthonormalized().inverse() * (tip - c2), rt, back, few_, 0.018)
		a_ = last.angle_to(turned)
		if a_ > 20.5 * _pic:
			turned = last.slerp(turned, 20.5 * _pic / a_).normalized()
		_end_r[end_] = turned
		g[end_].basis = X.basis.inverse() * Basis(turned)
		_end_q.erase(end_)
		return
	# (it goes over into that by and by, slowly of one who lies there)
	if (rising or _calm_w > 0.0) and _end_q.has(end_):
		var a_ := (_end_q[end_] as Quaternion).angle_to(q)
		var most_ := (12.0 if rising else lerpf(60.0, 0.5, _calm_w)) * _pic
		if a_ > most_:
			q = (_end_q[end_] as Quaternion).slerp(q, most_ / a_)
	_end_q[end_] = q
	var r := Basis(q)
	var now := (X.basis * r * g[end_].basis).orthonormalized().get_rotation_quaternion()
	if _calm_w > 0.0 and not rising and _end_r.has(end_):
		var was_: Quaternion = _end_r[end_]
		var a_ := was_.angle_to(now)
		var most_ := _last_of_it(a_) * _pic
		if a_ > most_:
			now = was_.slerp(now, most_ / a_).normalized()
	if _calm_w > 0.0 or rising:
		if not blind:
			now = _end_out(now, c2, (X.basis * g[end_].basis).orthonormalized().inverse() * (tip - c2), rt, back, few_, 0.018 if rising else IN_LIE)
		r = (X.basis.inverse() * Basis(now)) * g[end_].basis.orthonormalized().inverse()
	_end_r[end_] = now
	if r != Basis.IDENTITY:
		g[end_].basis = r * g[end_].basis
		if toe >= 0:
			g[toe] = Transform3D(r * g[toe].basis, g[end_].origin + r * (g[toe].origin - g[end_].origin))


## A hand or a foot that goes slowly out of what it lies on (or over to what it is going to lean on), but is never in it by more than `most`.
func _end_out(now: Quaternion, c: Vector3, tip: Vector3, r: float, hint: Vector3, part: float, most: float) -> Quaternion:
	_off_n[1] = Vector3.ZERO
	for k in 4:
		var at_ := c + Basis(now) * tip
		var d := _out(c, at_, r)
		var m := _out(c, c.lerp(at_, 0.6), r) * 1.6
		d = d if d.length_squared() >= m.length_squared() else m
		if d.length() < most + 0.002:
			break
		var to := _swing_off(1, c, at_, d.normalized() * minf(d.length() - most, 0.2), tip.length(), hint, part)
		now = (Quaternion(RiderRig._arc((at_ - c).normalized(), (to - c).normalized())) * now).normalized()
	return now


var _off_n: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]        # what the knee (the ankle) was pushed off before, and how far that has to be
var _off_o: Array[float] = [0.0, 0.0]


## ... and if that takes it into what it has just been taken out of, a floor and a wall: along the corner, until it is out of both.
func _swing_off(i: int, a: Vector3, q: Vector3, d: Vector3, L: float, hint: Vector3, part := 0.4) -> Vector3:
	var to := _swing(a, q, d, L, hint, part)
	var n := d.normalized()
	var o := (q - a).dot(n) + d.length()
	var n1 := _off_n[i]
	if n1 != Vector3.ZERO and (to - a).dot(n1) < _off_o[i] - 0.003:
		var c := n1.dot(n)
		if absf(c) < 0.95:
			var s := 1.0 - c * c
			var v := n1 * ((_off_o[i] - c * o) / s) + n * ((o - c * _off_o[i]) / s)
			var left := L * L - v.length_squared()
			if left <= 0.0:
				return a + v.normalized() * L
			var t_ := n1.cross(n).normalized()
			return a + v + t_ * (sqrt(left) if (q - a).dot(t_) >= 0.0 else -sqrt(left))
	_off_n[i] = n
	_off_o[i] = o
	return to


## The end of a bone that begins at `a`, turned about it until it is as much further out as `d` says. `hint`: which way, if it stands straight.
func _swing(a: Vector3, q: Vector3, d: Vector3, L: float, hint: Vector3, part := 0.4) -> Vector3:
	var n := d.normalized()
	var v := q - a
	var vn := clampf(v.dot(n) + d.length(), -L, L)
	var vt := v - n * v.dot(n)
	var ht := hint - n * hint.dot(n)
	# (one that stands nearly straight goes the way it would go on, and not now this way and now that)
	var few := L * part - vt.length()
	if few > 0.0 and ht.length() > 0.01:
		vt += ht.normalized() * few
	if vt.length() < 0.01:
		vt = n.cross(Vector3.RIGHT if absf(n.x) < 0.8 else Vector3.UP)
	return a + n * vn + vt.normalized() * sqrt(maxf(0.0, L * L - vn * vn))


## How far a ball has to be moved to be out of everything, `from` being a place that is outside.
func _out(from: Vector3, p: Vector3, r: float) -> Vector3:
	if from.distance_squared_to(p) > 1e-6 and wq.ray(from, p):
		# its middle is under the surface
		var n := wq.hit_n
		return n * ((wq.hit_pos - p).dot(n) + r)
	if not wq.touch(p, r):
		return Vector3.ZERO
	return wq.hit_n * maxf(0.0, r - p.distance_to(wq.hit_pos))


func _put_bone(i: int, x: Transform3D) -> void:
	rig.g[i] = Transform3D(x.basis * Basis(_rest_q[i]), x.origin)


func focus(frac: float) -> Vector3:
	if walk != null:
		return _shown
	if rising:
		return _shown
	return _p0[PELVIS].origin.lerp(_p1[PELVIS].origin, frac)


# ---- for tests -----------------------------------------------------------------------------------

func part_pos(i: int) -> Vector3:
	return bodies[i].global_position


func part_vel(i: int) -> Vector3:
	return bodies[i].linear_velocity


## {ok, gap: worst joint separation, sink: worst depth of a part's centre line below ground, speed: fastest part}
func report() -> Dictionary:
	var gap := 0.0
	var sink := 0.0
	var speed := 0.0
	var who := 0
	var ok := true
	for i in N:
		var x := bodies[i].global_transform
		if not x.origin.is_finite() or not bodies[i].linear_velocity.is_finite():
			ok = false
			continue
		if bodies[i].linear_velocity.length() > speed:
			speed = bodies[i].linear_velocity.length()
			who = i
		if PARENT[i] >= 0:
			var p: int = PARENT[i]
			var a := bodies[p].global_transform * (_joint_tp[i] - _centre_tp[p])
			var b := x * (_joint_tp[i] - _centre_tp[i])
			gap = maxf(gap, a.distance_to(b))
		# a solid surface above the centre of a part that is not above the pelvis line means it is inside something
		if wq.ray(x.origin + Vector3.UP * 0.5, x.origin) and wq.hit_n.y > 0.6:
			sink = maxf(sink, wq.hit_pos.y - x.origin.y)
	return {"ok": ok, "gap": gap, "sink": sink, "speed": speed, "who": who}
