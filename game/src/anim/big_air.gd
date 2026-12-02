extends RefCounted
## Airs off a transition that last (from about 0.9 s) have a path of their own. What RiderAnimator does for an air was made for half a second: stretched over a second and a half it is a
## man sitting in the air, and a hand that goes to the board goes after a board that turns. Here the body is told in the board's own frame, so that a turn turns all of him; a grab is solved
## from the board (the palm has its place on the rail, and shoulder, spine and hips come to it, after their springs and not before); and the air has a course: loaded at the lip, thrown
## off it, shoulders first and hips after them, drawn up, opened over the top, drawn up again, the landing looked for, let down to it.
## How much of him goes by it is `w`: by the air's length as it is known when he leaves (nothing under FROM), and out again into the landing. All of it is in the poses of
## anim/big_air.json (drawn and written by tools/anim/big_air_keys.py).

const FROM := 0.82                     # s: shorter than this it is RiderAnimator's
const FULL := 1.02
const ARRIVE := 0.27                   # s from the press to the palm on the rail ...
const ARRIVE_OF := {"indy": 0.28, "melon": 0.32, "tail": 0.33, "method": 0.35, "nose": 0.33, "lien": 0.37, "mute": 0.37, "crail": 0.38, "stale": 0.44}      # ... each grab at its own time ("one clock in all fifteen": three judges, Nov 28): what lies before him is quickly had, what is behind his leg is not
const HOLD_TO := 0.24                  # s before the wheels: the hand leaves the board ...
const HOLD_OF := {"indy": 0.461, "stale": 0.445, "melon": 0.46, "tail": 0.42, "method": 0.53, "crail": 0.42, "nose": 0.43, "mute": 0.45, "lien": 0.47}      # ... each at its own time: he lets go when he sees the coping, and then the legs reach (in an air of 1.7 s; in a shorter one so much of it)
const OPENS := 0.405                   # s before the wheels: he begins to open for the wall ...
const SPIN_OPENS := 0.33               # s before the wheels: he opens out of a spin ...
const LONGEST := 0.08                  # ... his legs are as long as they get ...
const GIVE := 0.02                     # ... and from there they give by so much (m)
const LOWER := 0.07                    # m: so much lower than another one out of the air over a wall he meets it
const LET_GO := 0.097                  # s: how soon he is out of what he held
const PULLS := 0.50                    # how much further the board goes at the top than its body says (share of the way to it) ...
const PULLS_MOST := 18.0               # ... (degrees), ...
const PULLS_IN := 0.09                 # ... how much nearer he is to it then (share) ...
const PULLS_ROUND := Vector2(9.0, 17.0)   # ... and how far hips and chest are turned against each other (degrees)
const DIP := 0.24                      # rad: the shoulder of the hand that goes to the board dips so far before it is there
const ARM_SHARE := 0.94                # of the arm's length, at the most, between shoulder and rail
const LEAN_FROM := 0.60                # rad between the trunk and the sky: as it is told ...
const LEAN_ROOM := 0.39                # ... and no further than this much more
const LAID := 49.0                     # degrees from level the board has at the top of a big air (RiderAnimator._over_the_top), and man with it ...
const SKY_TILT := 0.20                 # rad: ... and over the top man and board come round by so much more at the most ...
const SKY_SHARE := 0.15                # ... and by this much of the way
const FLAT_MOST := 1.14                # rad from the sky: no further does a trunk go over for a board
const REACH_MOST := 1.22               # rad from the sky: ... nor, for what is still short at the last
var to_hand := 0.0                     # how much he looks for the board his hand goes to
const NECK := 74.0                     # degrees
const DRAWN_UP := 0.16                 # share of the way: so much nearer the board comes to him, in an air that does not turn, as he pulls, ...
const SITS_UP := 15.0                  # degrees: ... and so far his chest comes up
const GRAB_ROLL := 18.0                # degrees: how far man and board swing over, at the top of what he holds in an air that does not turn
const ARM_SWEEP := Vector2(-24.0, 32.0)   # degrees: ... and how far the free arm goes round, from before him to behind him
const SWINGS_OF := {"stale": 0.35, "tail": -0.7}      # ... of which grab less
# ... and how far in one that brings him round: a backside melon (three judges of old against new had that one 3 to 0, and an indy's, a stale's and the arm that goes with them against: "the board is pulled up in
# front of chest and face", "rolls into a ball, the arms disappear"; those are as they were)
const ROUND_OF := {"melon bk": 1.0}
const SITS_OF := {"stale": 0.2}
const ARM_ROUND := 0.6                 # ... and so much of that in one that brings him round
const SPIN_LAY := Vector2(10.0, 15.0)  # degrees: a spin's axis lies over towards the bowl and along the coping by so much ...
const LAY_FROM := Vector2(1.24, 1.34)   # s: ... in an air that lasts so long
const SPIN_BACK := 5.0                 # ... he leans back on it by so much ...
const SPIN_NOSE := 14.0                # ... and has the nose up and the board over on its edge with his legs
const SPIN_EDGE := 12.0
const ROUND_NOSE := 13.0
const ROUND_EDGE := 10.0
const SPIN_KNEES := Vector2(20.0, 10.0)
const HANDS_LOW := -0.26              # m over the shoulder: no higher is a hand for long in a spin (the trunk, held off his knees, lifts it by up to a quarter of a metre)
# An air is not one pose, and no two of them after each other are the same ("every air is the same ball of a body", "hangs all of it in one pose": the last critic and three judges of round 6). `take` is which
# of three ways it is, by the place he leaves at and never the one before. With nothing in his hand: three bodies over the top (keys "air 0" to "air 2", tools/anim/big_air_keys.py) and arms of their
# own. In a spin he holds his board in: he lies over into it, and the board is worked further and given back, each way at its own moment (moves), the free arm as it is told, low and back,
# or up before him. What comes round by itself with a grab, or goes to fakie with one, is told for how it is seen and is the same in all three.
const HELD := 0.0                      # how much of it a spin with a grab has (1: all; 0, as it was: three judges of round 7, on six of them new 4, old 8, equal 6)
const TOP_AT := [0.44, 0.52, 0.46]     # where in an air without a hand on the board its top body is
const AFTER_FLIP := Vector3(0.30, -0.26, 0.31)      # m: what is left of an air after a flip is the way down: how much higher his hips are as he has the board again, over the top, and as he opens
const TO_FAKIE := Vector2(0.11, 40.0)   # m, degrees: how much further one opens over the top whom nothing brings round, and lies back
const HELD_LAY := [Vector3(6.0, 26.0, 4.0), Vector3(0.0, 22.0, 4.0), Vector3(10.0, 18.0, 6.0)]      # degrees: how far the axis of a spin lies over in which he holds his board: towards the bowl, along the coping, back on his own board
const OUT_HIPS := 0.05                 # share of the way: so much further his hips are from the board in that when he is open, ...
const OUT_CHEST := 20.0                # ... so far his chest comes up (degrees; it goes down by IN_CHEST before and after) ...
const IN_CHEST := 4.0
const OUT_MORE := 22.0                 # ... and so much further goes the board, the way to what it is for (degrees), ...
const OUT_SHARE := {"indy": 0.45, "mute": 0.75, "tail": 0.7, "stale": 0.7}      # ... of which grab how much of it (his shins and his knees are in its way) ...
const OUT_MOST := Vector3(62.0, 60.0, 78.0)      # ... and no further than this in all (nose up, nose round, edge up)
const MOVES_OF := {"stale": 0.4, "tail": 0.75}      # of which grab less of all of it
const ARM_BY := [Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.42, -0.32), Vector3(0.0, 0.16, 0.42)]      # where the free arm goes besides (out, up, forward)
const SPOT_UP := 9.0                   # degrees his chest is up as he looks for the wall, out of those two
var lay_g := Vector3.ZERO
var round_t := 0.0                     # s since a spin is round
var flip_to := 0.0                     # s off the lip: until then the board turned over under him
var take := 0
var take_was := -1
var take_told := -1                    # (for tests and for looking at it)
var bare_rv := Vector3.ZERO            # what the legs do with the board in an air without a hand on it: turned (degrees: nose up, nose to the heels, toe edge up), and moved (m)
var bare_o := Vector3.ZERO
var bare_w := 0.0
var bare_on := 1.0
var bare_p := Pose.new()
var lay := 0.0
var long_k := 0.0
var lay_n := Vector3.ZERO
const ROOF := 4.2                      # m over the board that have to be free
const CALM := 0.05                      # of what else lives in him does not, at the top of a grab
const PULL_MOST := 0.11                # m the board comes up to the hand
const CHEST_LATE := 0.13               # s: so late the chest comes out of what he held (the legs 0.055)
## How far each foot is lifted at the heel (degrees, - at the toes), [front, back], when the hand pulls: no shoe is glued flat to the grip by its bolts.
const HEELS := {"indy": [2.0, 14.0], "mute": [13.0, 2.0], "crail": [0.0, 15.0], "method": [-13.0, -2.0], "melon": [-10.0, 5.0], "lien": [-9.0, 6.0], "stale": [5.0, -10.0], "tail": [-8.0, 9.0], "nose": [9.0, -7.0]}

var keys := {}                         # name: [Pose, ...]
var brd := {}                          # name: [[turn, off], ...]
var free := {}                         # name: the course of the arm that is free, seven times [upper arm's height over the horizon, how far round to the front, the forearm's two] (radians)
var swing := {}                        # name: how far man and board swing round the wall's normal at the top of it (radians)
var ck := 0.0                          # where in it he is
var ck_len := 0.0
var bare := 0.0                        # how far the arms go by the course of one who holds nothing, and where in it they are
var bare_ck := 0.0
var free_of := ""                      # of which grab, and how far the arm goes by it
var free_k := 0.0
var cw_was := Quaternion.IDENTITY       # the chest over the board, a picture ago
var cw_has := false
var came_of := ""                      # the last thing he held in this air
var side := ""                         # which side of him an air that brings him round by itself shows at its top (a regular's backside, frontside) ...
var side_w := 0.0                      # ... and how far it is one of those
var lead_src := 0                      # which arm leads when nothing is held (0 the front one)
var gc := 0.0                          # how far the chest is still in what he held: it comes out of it after the legs
var heel := [0.0, 0.0]                 # how far each foot stands on its toes, with the pull of the hand (degrees, - on its heel)
var wind_now := Vector2.ZERO
var hold_to := HOLD_TO
var let_at := -1.0                     # when the hand was last all his, and how far he had gone over for it then
var let_h := Vector3.ZERO
var let_qh := Quaternion.IDENTITY
var let_qc := Quaternion.IDENTITY
var arrive := ARRIVE
var w := 0.0
var len_w := 0.0
var n := 0                             # one of two ways to go over the top
var lead_n := 1.0                      # ... and to which side he opens when nothing turns him
var T := 1.0
var air := false
var live := false                      # the body's springs run
var p := Pose.new()
var kh := Vector3.ZERO                 # hips, in the board's frame
var kh_v := Vector3.ZERO
var kqh := Quaternion.IDENTITY
var kqh_v := Vector3.ZERO
var kqc := Quaternion.IDENTITY
var kqc_v := Vector3.ZERO
var gh0 := Vector3.ZERO
var gqh0 := Quaternion.IDENTITY
var gqc0 := Quaternion.IDENTITY
var has0 := false
var tilt := Quaternion.IDENTITY        # (board's frame) towards level, man and board
var work := Vector3.ZERO               # what the hand does with the board, over that (rotation vector, sprung)
var turn := Vector3.ZERO               # ... both together: the board's turn over what else it does
var work_v := Vector3.ZERO
var off := Vector3.ZERO
var knees_in := Vector2.ZERO            # ... and how far they are turned in, in a spin (degrees)
var knees_up := Vector2.ZERO            # how far the knee of the front leg and of the back one is asked up (- down) in what he holds: where a leg goes to where the toes point, they do not say it
var off_v := Vector3.ZERO
var au := [Vector3.ZERO, Vector3.ZERO]
var au_v := [Vector3.ZERO, Vector3.ZERO]
var al := [Vector3.ZERO, Vector3.ZERO]
var al_v := [Vector3.ZERO, Vector3.ZERO]
var turn_all := 0.0                    # how far he turns in this air (degrees), and which way (+ right)
var turn_to := 1.0
var spin_k := 0.0                      # how much of it is a spin: more than half round
var up_ := 0.0                         # its last third: he opens
const UP_FROM := 0.34                  # rad off the sky, from which on his trunk is held back then
var beg_k := 0.0                       # how he begins is seen in his arms: how much of it, and where they are then
var beg_side := 0.0
var beg_u := [Vector3.ZERO, Vector3.ZERO]
var beg_l := [Vector3.ZERO, Vector3.ZERO]
var turn_sum := 0.0
var look := Vector3.ZERO
var look_side := 0.0                   # over which shoulder he looks
var look_at := Vector2.ZERO            # how far round and how far up, from the chest
var look_on := false
var wh := 0.0
var gb := 0.0                          # how far he is folded for what he holds
var roof := false
var roof_t := 0.0
var q_most := 0.0                      # how far round he is (0 to 1): never back
var pull := Vector3.ZERO               # (board's frame) what the board has come to the hand


func load_keys(path := "res://anim/big_air.json") -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for k: String in d:
		if k == "swing":
			for g: String in d[k]:
				swing[g] = deg_to_rad(d[k][g])
			continue
		if k == "free":
			for g: String in d[k]:
				free[g] = (d[k][g] as Array).map(func(x: Array) -> Array: return x.map(func(y: float) -> float: return deg_to_rad(y)))
			continue
		keys[k] = []
		brd[k] = []
		for e: Dictionary in d[k]:
			keys[k].append(Pose.from_dict(e))
			var b: Array = e.board
			var o: Array = e.off
			var ku: Array = e.get("knees_up", [0.0, 0.0])
			brd[k].append([Vector3(b[0], b[1], b[2]), Vector3(o[0], o[1], o[2]), Vector2(ku[0], ku[1])])


func forget() -> void:
	w = 0.0
	live = false
	has0 = false
	air = false
	take_was = -1
	turn = Vector3.ZERO
	tilt = Quaternion.IDENTITY
	work = Vector3.ZERO
	work_v = Vector3.ZERO
	off = Vector3.ZERO
	off_v = Vector3.ZERO
	pull = Vector3.ZERO


## Before anything else of a picture: whether this is one, how much of it, and what the board does.
func step(an: RiderAnimator, dt: float) -> void:
	var sim: SkaterSim = an.sim
	var on := sim.state == SkaterSim.S.AIR and sim.vert_air
	if not on:
		air = false
		# (hips, trunk and arms are where he had them, and go on from there by the springs they always had; his frame may have been turned round)
		w = 0.0
		wh = 0.0
		live = false
		has0 = false
		beg_k = 0.0
		pull *= exp(-dt / 0.05)
		for i in 2:
			heel[i] = float(heel[i]) * exp(-dt / 0.04) if absf(float(heel[i])) > 0.02 else 0.0
		tilt = tilt.slerp(Quaternion.IDENTITY, 1.0 - exp(-dt / 0.06)) if tilt.get_angle() > 0.002 else Quaternion.IDENTITY
		_board(Vector3.ZERO, Vector3.ZERO, 0.045, dt)
		return
	if sim.flip_id != "":
		flip_to = sim.air_t
	if not air:
		flip_to = 0.0
		air = true
		# (by the place he leaves at, as his arms go: the same again when it is shown again)
		n = 1 if float(an.arm_s[5]) > 0.0 else 0
		len_w = 0.0
		look = Vector3.ZERO
		look_side = 0.0
		look_on = false
		turn_sum = 0.0
		roof_t = 0.0
		q_most = 0.0
		down_hi = -1
		free_of = ""
		came_of = ""
		life_was = [Vector3.ZERO, Vector3.ZERO]
		life_v = [9.0, 9.0]
		life_x = [0.0, 0.0]
		free_k = 0.0
		gc = 0.0
		# (what he held in the air before this one is over: it was taken for something he has held in this one)
		gb = 0.0
		bare_on = 1.0
		bare_w = 0.0
		ck = 0.0
		ck_len = 0.0
		cw_has = false
		lead_n = 1.0 if n % 2 == 0 else -1.0
		# (by the place as well, but never the same as in the air before it)
		take = clampi(int((float(an.arm_s[9]) + 1.0) * 1.5), 0, 2)
		if take == take_was:
			take = (take + 1) % 3
		if take_told >= 0:
			take = take_told
		take_was = take
		side_w = -1.0
		spin_k = 0.0
		up_ = 0.0
	T = sim.air_t + maxf(sim.land_t, 0.0)
	arrive = float(ARRIVE_OF.get(_name(an), ARRIVE)) * lerpf(0.75, 1.0, smoothstep(0.9, 1.5, T))
	hold_to = maxf(float(HOLD_OF.get(_name(an), HOLD_TO)) * minf(T / 1.72, 1.0), 0.22)
	if sim.land_known and sim.air_t < 0.18:
		len_w = smoothstep(FROM, FULL, T)
	elif T < 0.75:
		# (it has become a short one: he comes down on something)
		len_w = minf(len_w, smoothstep(0.55, 0.75, T))
	var goal: float = len_w * smoothstep(0.0, 0.06, sim.air_t) * (1.0 - an.flip_w) * (1.0 - an.come)
	var eyes := goal
	if sim.land_known:
		# (to the wheels it is each grab's own body, and not one for all)
		goal *= smoothstep(0.0, 0.08, sim.land_t) if came_of != "" else smoothstep(0.02, 0.15, sim.land_t)
	# (inside a pipe, or under a ceiling, there is no room for it)
	roof_t -= dt
	if roof_t <= 0.0:
		roof_t = 0.08
		roof = sim.wq.ray(sim.pos + Vector3(0, 0.3, 0), sim.pos + Vector3(0, ROOF, 0))
	if sim.flip_id != "" or roof:
		goal = 0.0
		eyes = 0.0
	# (the head is looking for the ground until it is there)
	wh = lerpf(wh, eyes, 1.0 - exp(-dt / 0.05))
	# (the board is back under his feet: he goes over to it as a body does)
	w = lerpf(w, goal, 1.0 - exp(-dt / ((0.030 if flip_to <= 0.0 or sim.air_t - flip_to > 0.45 else 0.075) if goal > w else 0.045)))
	if w < 0.003:
		w = 0.0
	# --- which way he comes round, and so which side of him is seen
	if side_w < 0.0:
		turn_all = 0.0
	wind_now = _wind(an)
	var sd := smoothstep(60.0, 140.0, turn_all) * smoothstep(300.0, 220.0, turn_all)
	if sd > 0.0 and (side_w <= 0.0 or side == ""):
		side = " bk" if (turn_to > 0.0) == (an.facing > 0.0) else " fr"
	if side_w < 0.0:
		lead_src = (1 if side == " bk" else 0) if sd > 0.5 else n
		side_w = sd
	else:
		side_w = move_toward(side_w, sd, dt / 0.28)
	# --- over the top man and board come round towards level: he is over it and not beside it
	var m: float = an.facing
	var u := clampf(sim.air_t / maxf(T, 0.1), 0.0, 1.0)
	var sky := an.frame_basis.inverse() * Vector3.UP
	var ax := Vector3.UP.cross(sky)
	var to := Quaternion.IDENTITY
	if ax.length() > 0.05:
		to = Quaternion(ax.normalized(), minf(SKY_TILT, SKY_SHARE * Vector3.UP.angle_to(sky)) * smoothstep(0.06, 0.40, u) * smoothstep(0.97, 0.62, u) * w)
	# (and at the top of what he holds the whole line of him swings round a little, so that board and hand are seen from the bowl he comes down into; a turn shows them by itself)
	if an.fold_w > 0.01 and swing.has(_name(an)):
		to = to * Quaternion(Vector3.UP, float(swing[_name(an)]) * m * (smoothstep(0.22, 0.66, an.hold_q) * smoothstep(1.0, 0.72, an.hold_q) - 0.35 * smoothstep(0.0, 0.14, an.hold_q) * smoothstep(0.42, 0.22, an.hold_q)) * smoothstep(0.20, 0.55, long_of(an)) * an.fold_w * w * (1.0 - smoothstep(40.0, 130.0, turn_all)))
	elif an.grab_w < 0.02:
		to = to * Quaternion(Vector3.UP, deg_to_rad(24.0) * lead_n * _top(u) * w * smoothstep(130.0, 40.0, turn_all))
	# (what nothing turns for him he swings himself: in as the hand comes, out over the other edge as he pulls, and back: "the grab pose is held almost still", three judges of the final pairs)
	if an.fold_w > 0.01 and keys.has(_name(an)):
		# (a stale's front leg is what is long about it: it is bent by all of this)
		# (a tail is laid back from already, the board out before him: "sits upright over a level board, a plain squat grab", three judges of old against new)
		# (in a short one it is as it was: his head would be thrown by it, t174)
		var sq := swings(an) * (lerpf(1.0, float(SWINGS_OF["tail"]), laid_tail()) if _name(an) == "tail" else float(SWINGS_OF.get(_name(an), 1.0)))
		if side_w > 0.0:
			sq += held_round(an) * float(ROUND_OF.get(_name(an) + side, 0.0)) * side_w * (1.0 - spin_k)
		if sq != 0.0:
			to = to * Quaternion(Vector3.BACK, deg_to_rad(GRAB_ROLL) * m * (-1.0 if _name(an) in ["melon", "stale", "method", "lien"] else 1.0) * sq * an.fold_w * w)
	# (and the axis he spins about is no pole: it lies over, and he leans round it: "turns like a doll on a stick, squatting with the board flat", three judges of the final pairs)
	# (a short one is turned as far in less time: there is no time for it, his head would be thrown)
	long_k = smoothstep(LAY_FROM.x, LAY_FROM.y, T)
	# (who holds his board in it lies over by what he holds already)
	lay = spin_k * long_k * (1.0 - gb) * (1.0 - smoothstep(0.0, 0.5, an.grab_w)) * w * smoothstep(0.20, 0.50, u) * smoothstep(0.97, 0.68, u)
	if lay > 0.005:
		var out_ := Vector3(sim.land_n.x, 0.0, sim.land_n.z) if sim.land_known else Vector3(sim.takeoff_up.x, 0.0, sim.takeoff_up.z)
		lay_n = lay_n.lerp(out_.normalized(), 1.0 - exp(-dt / 0.10)) if lay_n != Vector3.ZERO and out_.length() > 0.1 else (out_.normalized() if out_.length() > 0.1 else lay_n)
		var inv := an.frame_basis.inverse()
		if lay_n.length() > 0.5:
			var along := -lay_n.cross(Vector3.UP) * turn_to
			to = Quaternion((inv * Vector3.UP.cross(lay_n)).normalized(), deg_to_rad(SPIN_LAY.x) * lay) * Quaternion((inv * Vector3.UP.cross(along)).normalized(), deg_to_rad(SPIN_LAY.y) * lay) * to
		to = Quaternion(Vector3.RIGHT, deg_to_rad(SPIN_BACK) * lay) * to
	else:
		lay_n = Vector3.ZERO
	# (and who holds his board in it lies over as well, as the hand has come)
	var lg := HELD * spin_k * long_k * gb * float(MOVES_OF.get(_name(an), 1.0)) * w * smoothstep(0.16, 0.40, u) * smoothstep(0.95, 0.62, u)
	if lg > 0.005:
		var out2 := Vector3(sim.land_n.x, 0.0, sim.land_n.z) if sim.land_known else Vector3(sim.takeoff_up.x, 0.0, sim.takeoff_up.z)
		if out2.length() > 0.1:
			lay_g = lay_g.lerp(out2.normalized(), 1.0 - exp(-dt / 0.10)) if lay_g != Vector3.ZERO else out2.normalized()
		if lay_g.length() > 0.5:
			var inv2 := an.frame_basis.inverse()
			var along2 := -lay_g.cross(Vector3.UP) * turn_to
			var by: Vector3 = HELD_LAY[take]
			to = Quaternion((inv2 * Vector3.UP.cross(lay_g)).normalized(), deg_to_rad(by.x) * lg) * Quaternion((inv2 * Vector3.UP.cross(along2)).normalized(), deg_to_rad(by.y) * lg) * Quaternion(Vector3.RIGHT, deg_to_rad(by.z) * lg) * to
	else:
		lay_g = Vector3.ZERO
	tilt = tilt.slerp(to, 1.0 - exp(-dt / 0.020)).normalized()
	round_t = round_t + dt if spin_k > 0.5 and q_most > 0.96 and absf(sim.spin_v) < 120.0 and sim.turn_held() == 0 else 0.0
	# --- and what he does with it
	var o := Vector3.ZERO
	var rv := Vector3.ZERO
	var ku := Vector2.ZERO
	if an.grab_w > 0.01 and keys.has(_name(an)):
		var b := _work_of(_name(an))
		var sh := shape(an)
		var pyr: Vector3 = (b[0][0] as Vector3).lerp(b[1][0], sh.x).lerp(b[2][0], sh.y)
		# (and he never holds it still)
		var bq: float = an.t * 9.1 + 2.0 * float(an.arm_s[3])
		# (and as he pulls it goes on, the way it has gone from the hand's coming to the top)
		var fk := 1.0 - maxf(side_w, 0.0) if turn_all < 200.0 else 0.0
		# (a stale's knees would become alike)
		if _name(an) == "stale":
			fk = 0.0
		elif _name(an) == "tail":
			fk *= 1.0 - laid_tail()
		var most_ := PULLS_MOST * (1.0 + 0.5 * fk)
		var more: Vector3 = ((b[1][0] as Vector3) - (b[0][0] as Vector3)) * PULLS * (1.0 + 0.8 * fk) * pulls(an)
		pyr += Vector3(clampf(more.x, -most_, most_), clampf(more.y, -most_, most_), clampf(more.z, -most_, most_))
		var mv := moves(an)
		var far: Vector3 = ((b[1][0] as Vector3) - (b[0][0] as Vector3)).normalized() * OUT_MORE * float(OUT_SHARE.get(_name(an), 1.0)) * mv.y
		for j in 3:
			pyr[j] = clampf(pyr[j] + far[j], minf(pyr[j], -OUT_MOST[j]), maxf(pyr[j], OUT_MOST[j]))
		pyr += Vector3(7.0 * sin(bq), 5.0 * sin(0.8 * bq + 1.0), 6.0 * cos(bq)) * (1.35 if an.grab_pose == "grab_method" else 1.0 + 0.6 * smoothstep(60.0, 160.0, turn_all)) * smoothstep(0.25, 0.5, long_of(an)) * calm(an)
		pyr.y += _lags()
		var qg := Quaternion(Vector3.UP, deg_to_rad(pyr.y * m)) * Quaternion(Vector3.RIGHT, deg_to_rad(pyr.x)) * Quaternion(Vector3.BACK, deg_to_rad(pyr.z * m))
		rv = RiderAnimator._log(qg) * an.fold_w
		o = _led_round(_bodies(_name(an)), b, sh) * an.fold_w
		ku = (b[0][2] as Vector2).lerp(b[1][2], sh.x).lerp(b[2][2], sh.y) * an.fold_w
	else:
		# (drawn up with the knees)
		var mb := (1.0 - spin_k) * bare_w
		rv = Vector3(deg_to_rad(9.0), deg_to_rad(10.0) * lead_n, deg_to_rad(-8.0) * lead_n) * _top(u) * smoothstep(130.0, 40.0, turn_all) * (1.0 - bare_w) + RiderAnimator._log(Quaternion(Vector3.UP, deg_to_rad(bare_rv.y * m)) * Quaternion(Vector3.RIGHT, deg_to_rad(bare_rv.x)) * Quaternion(Vector3.BACK, deg_to_rad(bare_rv.z * m))) * mb
		rv.y += deg_to_rad(_lags() * m)
		if side_w > 0.0 and spin_k < 1.0:
			# (one that only comes round he has in his legs as well, less: it was flat under him all the way)
			var r1 := smoothstep(0.16, 0.36, u) * smoothstep(0.64, 0.46, u)
			var r2 := smoothstep(0.48, 0.64, u) * smoothstep(0.90, 0.76, u)
			rv += Vector3(deg_to_rad(ROUND_NOSE) * (r1 - 0.5 * r2), 0.0, deg_to_rad(ROUND_EDGE) * (r1 - 0.8 * r2) * turn_to) * side_w * (1.0 - spin_k)
		if spin_k > 0.0:
			# (in a spin the legs have it: nose up and over on its edge as he draws in, the other way as he opens)
			var e1 := smoothstep(0.18, 0.38, u) * smoothstep(0.64, 0.44, u)
			var e2 := smoothstep(0.46, 0.64, u) * smoothstep(0.92, 0.76, u)
			rv += Vector3(deg_to_rad(SPIN_NOSE) * (e1 - 0.35 * e2), 0.0, deg_to_rad(SPIN_EDGE) * (e1 - 0.8 * e2) * turn_to) * spin_k * long_k
		o = bare_o * mb
		o.y = lerpf(0.05 * smoothstep(0.10, 0.26, sim.air_t) * smoothstep(0.10, 0.34, sim.land_t) * (1.0 - 0.6 * _top(u)), bare_o.y, mb)
	_board(rv * w, Vector3(o.x * m, o.y, o.z) * w, 0.040, dt)
	knees_up = knees_up.lerp(ku * w, 1.0 - exp(-dt / 0.05))
	# (who is drawn in for a spin has his knees together, the front one in front of the other: with each over its own toes he sat there cross-legged)
	knees_in = knees_in.lerp(SPIN_KNEES * (spin_k * long_k * (1.0 - an.grab_w) * smoothstep(0.10, 0.30, sim.air_t) * smoothstep(0.22, 0.45, sim.land_t if sim.land_known else 1.0)), 1.0 - exp(-dt / 0.06))
	# --- the shoes give with it
	var hs: Array = HEELS.get(_name(an), [0.0, 0.0])
	for i in 2:
		var src := 0 if (i == 0) == (m > 0.0) else 1
		var to_h: float = float(hs[src]) * an.grab_w * w * lerpf(0.35, 1.0, shape(an).x) * (1.0 + 0.16 * sin(an.t * 7.3 + 2.1 * src)) * smoothstep(0.10, 0.26, sim.land_t)
		heel[i] = lerpf(heel[i], to_h, 1.0 - exp(-dt / 0.06))


## From one body to the next the board is led round him, not through his hips (a frontside method: from under his feet to behind his back): as far from them as it is at the two ends.
func _led_round(ks: Array, b: Array, sh: Vector2) -> Vector3:
	var o := (b[0][1] as Vector3).lerp(b[1][1], sh.x).lerp(b[2][1], sh.y)
	var h := (ks[0] as Pose).hips.lerp((ks[1] as Pose).hips, sh.x).lerp((ks[2] as Pose).hips, sh.y)
	var l: Array[float] = []
	for j in 3:
		l.append(((ks[j] as Pose).hips - (b[j][1] as Vector3)).length())
	var want := lerpf(lerpf(l[0], l[1], sh.x), l[2], sh.y)
	var n := (h - o).length()
	return h - (h - o) * minf(want / n, 2.5) if n > 0.04 and n < want else o


## An air that comes round is led by the eyes, then the shoulders; the board is last ("head, shoulders, hips and board turn together, or the head last": three judges): how far it is behind (degrees,
## told: + the nose to the heels).
func _lags() -> float:
	return 12.0 * sin(PI * clampf(q_most, 0.0, 1.0)) * maxf(side_w, 0.0) * (1.0 if side == " bk" else -1.0)


func _board(rv: Vector3, o: Vector3, half: float, dt: float) -> void:
	var r := RiderAnimator.spring_v(work, work_v, rv, half, dt)
	work = r[0] if (r[0] as Vector3).length() > 1e-4 else Vector3.ZERO
	work_v = r[1]
	r = RiderAnimator.spring_v(off, off_v, o, half, dt)
	off = r[0] if (r[0] as Vector3).length() > 1e-5 else Vector3.ZERO
	off_v = r[1]
	turn = RiderAnimator._log((tilt * RiderAnimator._exp(work)).normalized())


## The bodies of one grab, for the air it is in, and what the hand does with the board in them.
func _bodies(g: String) -> Array:
	var ks: Array = keys[g]
	if side_w <= 0.0 or not keys.has(g + side):
		return ks
	var r: Array = []
	for j in ks.size():
		var e: Pose = (ks[j] as Pose).copy()
		e.mix(keys[g + side][j], side_w, true)
		r.append(e)
	return r


func _work_of(g: String) -> Array:
	var b: Array = brd[g]
	if side_w <= 0.0 or not brd.has(g + side):
		return b
	var r: Array = []
	for j in b.size():
		r.append([(b[j][0] as Vector3).lerp(brd[g + side][j][0], side_w), (b[j][1] as Vector3).lerp(brd[g + side][j][1], side_w), (b[j][2] as Vector2).lerp(brd[g + side][j][2], side_w)])
	return r


func long_of(an: RiderAnimator) -> float:
	return an.grab_len + maxf(an.sim.land_t - hold_to, 0.0)


func _name(an: RiderAnimator) -> String:
	return an.grab_pose.trim_prefix("grab_")


func _top(u: float) -> float:
	return smoothstep(0.34, 0.52, u) * smoothstep(0.76, 0.60, u)


## A grab has a shape as the hand has come to the board (gathered), one it is for, at the top, and one he comes out of it with: how far he is in the second, and how far in the third. It is
## built up to the top ("the tweak is there one or two pictures after the lip and then hardly grows": blind judges, Nov 27), with one more pull when he is there ("the shape arrives by about 0.5
## and is then a pose carried through the air": the same judges, Nov 28), hangs, and is given back. What is only touched is not worked.
func shape(an: RiderAnimator) -> Vector2:
	var q: float = an.hold_q
	# (a hand that comes late pulls late)
	var d := clampf((arrive - 0.22) / maxf(long_of(an), 0.5), 0.0, 0.16)
	return Vector2((0.50 * smoothstep(0.12 + d, 0.42 + 0.8 * d, q) + 0.50 * smoothstep(0.44 + 0.6 * d, 0.62 + 0.5 * d, q)) * smoothstep(0.20, 0.55, long_of(an)), smoothstep(0.80, 1.0, q))


## The top is pulled to: a moment of it that is more than what is held on the way there and back ("no accent at the top: nothing tightens, the board is not drawn to the hand": three judges).
func pulls(an: RiderAnimator) -> float:
	var d := clampf((arrive - 0.22) / maxf(long_of(an), 0.5), 0.0, 0.16)
	return smoothstep(0.50 + 0.6 * d, 0.66 + 0.5 * d, an.hold_q) * smoothstep(0.90, 0.78, an.hold_q) * smoothstep(0.40, 0.80, long_of(an)) * maxf(an.grab_w, 0.0) * w


## How far he is drawn in, and how far opened, in a spin he holds his board in (what comes round by itself, or goes to fakie, is told for how it is seen).
func moves(an: RiderAnimator) -> Vector2:
	var q: float = an.hold_q
	var l := smoothstep(0.40, 0.80, long_of(an)) * smoothstep(1.16, 1.50, T) * float(MOVES_OF.get(_name(an), 1.0)) * maxf(an.grab_w, 0.0) * w * spin_k * HELD
	if l < 0.005:
		return Vector2.ZERO
	# (who is round before he has to let go works it once more)
	var last := smoothstep(0.04, 0.24, round_t) * smoothstep(1.02, 0.84, q)
	var way := 2 if take == 1 and (T < 1.5 or _name(an) in ["tail", "stale"]) else take
	match way:
		0:
			return Vector2(0.0, maxf(smoothstep(0.36, 0.64, q) * smoothstep(1.02, 0.76, q), last)) * l
		1:
			return Vector2(smoothstep(0.48, 0.72, q) * smoothstep(1.02, 0.84, q) * (1.0 - last), maxf(maxf(smoothstep(0.10, 0.34, q) * smoothstep(0.60, 0.42, q), 0.9 * smoothstep(0.58, 0.78, q) * smoothstep(1.0, 0.86, q)), last)) * l
	return Vector2(smoothstep(0.14, 0.36, q) * smoothstep(0.66, 0.46, q), maxf(1.1 * smoothstep(0.48, 0.76, q) * smoothstep(0.98, 0.82, q), last)) * l


## An air in which nothing turns is swung: -0.55 as the hand has come, 1 as he pulls, 0 at both ends.
func swings(an: RiderAnimator) -> float:
	var q: float = an.hold_q
	return (smoothstep(0.34, 0.60, q) * smoothstep(1.0, 0.76, q) - 0.55 * smoothstep(0.02, 0.18, q) * smoothstep(0.46, 0.26, q)) * smoothstep(0.35, 0.80, long_of(an)) * (1.0 - smoothstep(40.0, 130.0, turn_all))


## How far a tail is laid back from: in an air that lasts.
func laid_tail() -> float:
	return smoothstep(1.2, 1.5, T)


## ... and in one that comes round so far: not as the hand comes, the turn has him then; out over the edge as he pulls.
func held_round(an: RiderAnimator) -> float:
	var q: float = an.hold_q
	# (in a short one his head would be thrown by it, t174)
	return smoothstep(0.26, 0.56, q) * smoothstep(1.0, 0.70, q) * smoothstep(0.35, 0.80, long_of(an)) * smoothstep(1.05, 1.40, T)


## How much of him goes on living: at the top it is held (as little as tracked people are ever seen to move in the air, t46).
func calm(an: RiderAnimator) -> float:
	return 1.0 - CALM * smoothstep(0.38, 0.48, an.hold_q) * smoothstep(0.80, 0.70, an.hold_q) * gb


## The course of it without a hand on the board.
func _course(an: RiderAnimator) -> void:
	var sim: SkaterSim = an.sim
	var a: float = sim.air_t
	var ks: Array = keys["air"]
	var t1 := 0.05
	var t2 := minf(0.22, 0.20 * T)
	var t3 := 0.52 * T
	# (he opens slowly, from where the hand lets go, is longest a moment before the wheels and gives again as they come: "from full fold to straight legs in one picture, then 0.2 s of waiting", three judges)
	# (out of a backside indy a little sooner: over the nose as he leaves, he is not as deep in it as he was, and there is less to open from)
	var t4 := maxf(T - OPENS - (0.078 if came_of == "indy" and side == " bk" else 0.0), t3 + 0.08)
	var t5 := maxf(T - LONGEST, t4 + 0.08)
	var ts := [0.0, t1, t2, t3, t4, t5]
	var by := [0, 0, 1, 2, 3, 4]
	_told(p, ks, ts, by, a)
	# (with nothing in his hand it is one of three ways over the top, as soon as he is off the lip; from what he has held he comes down as he did)
	bare_on = move_toward(bare_on, 1.0 if came_of == "" and an.grab_len <= 0.0 else 0.0, an._dt / 0.12)
	bare_w = smoothstep(0.14, 0.34, a) * smoothstep(0.98, 1.28, T) * (1.0 - smoothstep(210.0, 300.0, turn_all)) * (1.0 - gb) * smoothstep(0.0, 1.0, bare_on)
	var own: Array = keys["air %d" % take]
	var late_ := smoothstep(0.34, 0.50, flip_to)
	var t3b := maxf(float(TOP_AT[take]) * T, minf(lerpf(flip_to, T, lerpf(0.5, 0.42, late_)), 0.72 * T))
	var ts2 := [0.0, t1, maxf(t2, minf(flip_to + 0.16, 0.6 * T)), t3b, maxf(T - lerpf(0.50, 0.56, late_) * minf(T / 1.7, 1.0), t3b + 0.14 * T), maxf(t5, t3b + 0.14 * T + 0.10)]
	var at_ := _told(bare_p, [ks[0], own[0], own[1], own[2], ks[4]], ts2, by, a, 0.6)
	# (what nothing turns shows nothing of it by itself: he opens further, and lies back on it; a frontside air half of that)
	var fk := maxf(1.0 - smoothstep(60.0, 140.0, turn_all), 0.6 * maxf(side_w, 0.0) if side == " fr" else 0.0) * (at_.y if at_.x == 2.0 else (1.0 - at_.y if at_.x == 3.0 else 0.0)) * smoothstep(0.50, 0.34, flip_to)
	bare_p.hips.y += TO_FAKIE.x * fk
	bare_p.q_chest = (bare_p.q_chest * Quaternion(Vector3.RIGHT, -deg_to_rad(TO_FAKIE.y) * fk)).normalized()
	if flip_to > 0.0:
		# (what is left of an air after a flip is the way down: he is drawn up over the board he has again, and opens once)
		for j in 3:
			bare_p.hips.y += AFTER_FLIP[j] * late_ * (at_.y if at_.x == 1.0 + j else (1.0 - at_.y if at_.x == 2.0 + j else 0.0))
	if bare_w > 0.0:
		p.mix(bare_p, bare_w, true)
	var bs: Array = brd["air %d" % take]
	bs = [[Vector3.ZERO, Vector3.ZERO], bs[0], bs[1], bs[2], [Vector3.ZERO, Vector3.ZERO]]
	bare_rv = (bs[by[int(at_.x)]][0] as Vector3).lerp(bs[by[mini(int(at_.x) + 1, 5)]][0], at_.y)
	bare_o = (bs[by[int(at_.x)]][1] as Vector3).lerp(bs[by[mini(int(at_.x) + 1, 5)]][1], at_.y)
	if sim.land_known:
		p.hips.y -= GIVE * smoothstep(LONGEST, 0.0, sim.land_t)
		# (and the legs do not get as long as they are: "comes in nearly straight-legged", a judge of the final pairs)
		p.hips.y -= lerpf(0.055 if came_of == "" else 0.025, 0.008, spin_k) * smoothstep(0.27, 0.09, sim.land_t)
	if n % 2 == 1:
		# the other arm up, the other way over
		var m0: Vector3 = p.ua[0]
		var m1: Vector3 = p.la[0]
		var sw := smoothstep(0.14, 0.34, a) * smoothstep(0.12, 0.36, sim.land_t)
		p.ua[0] = m0.lerp(p.ua[1], sw).normalized()
		p.la[0] = m1.lerp(p.la[1], sw).normalized()
		p.ua[1] = (p.ua[1] as Vector3).lerp(m0, sw).normalized()
		p.la[1] = (p.la[1] as Vector3).lerp(m1, sw).normalized()


## Where he is between the bodies of a course: which of them he comes from, and how far he is on his way to the next.
func _told(to: Pose, ks: Array, ts: Array, by: Array, a: float, stops := 0.75) -> Vector2:
	var i := 0
	while i < 5 and a >= float(ts[i + 1]):
		i += 1
	to.take(ks[by[i]])
	if i >= 5:
		return Vector2(5.0, 0.0)
	var k := clampf((a - float(ts[i])) / maxf(float(ts[i + 1]) - float(ts[i]), 0.02), 0.0, 1.0)
	var e := lerpf(k, smoothstep(0.0, 1.0, k), stops) if i < 4 else 0.6 * k * k + 0.4 * smoothstep(0.0, 1.0, k)
	to.mix(ks[by[i + 1]], e, true)
	return Vector2(i, e)


## What he is going to do is seen as he leaves the lip ("-0.05 to 0.18 is one picture in all ten airs, nothing announces which air is coming", three judges): who turns throws the arm of that side back
## and up, has the other one across him and leans into it; who comes back as he went up is low over the board with the front arm up before him.
func _begins(an: RiderAnimator) -> void:
	var a: float = an.sim.air_t
	# (into a spin the arms come in at once)
	beg_k = smoothstep(-0.03, 0.02, a) * smoothstep(lerpf(0.34, lerpf(0.16, 0.25, smoothstep(1.28, 1.64, T)), smoothstep(200.0, 330.0, turn_all)), lerpf(0.14, lerpf(0.03, 0.08, smoothstep(1.28, 1.64, T)), smoothstep(200.0, 330.0, turn_all)), a)
	if beg_k < 0.01:
		beg_k = 0.0
		return
	beg_side = turn_to * smoothstep(60.0, 120.0, turn_all)
	var at := beginning(beg_side * an.facing)
	beg_u = [at[0], at[1]]
	beg_l = [at[2], at[3]]
	var r := beg_side * an.facing
	# (over the nose only until the hand goes down: the swing that brings it there is the trunk's)
	var over := smoothstep(0.22, 0.08, a)
	var spins := maxf(smoothstep(200.0, 330.0, turn_all), float(an.sim.turn_held() != 0))
	p.q_chest = (p.q_chest * Quaternion(Vector3.BACK, deg_to_rad(8.0 * r) * beg_k) * Quaternion(Vector3.RIGHT, deg_to_rad(lerpf(16.0, 9.0, spins) - 6.0 * maxf(r, 0.0) - lerpf(13.0, 7.0, spins) * minf(r, 0.0)) * over)).normalized()
	p.q_hips = (p.q_hips * Quaternion(Vector3.RIGHT, deg_to_rad(4.0) * over)).normalized()
	var kf := beg_k * (1.0 - absf(beg_side))
	p.hips.y -= 0.05 * kf
	p.q_chest = (p.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(8.0) * kf)).normalized()
	beg_k *= 0.9


## How much of it is a frontside air.
func front() -> float:
	return maxf(side_w, 0.0) * w if side == " fr" else 0.0


## His arms as he leaves a lip: upper arms and forearms, the front one first. `r`: 1 he turns to his back arm's side, -1 to his front arm's, 0 he does not turn.
static func beginning(r: float) -> Array:
	var none := [Vector3(0.46, 0.58, 0.68), Vector3(0.86, -0.30, -0.42), Vector3(0.10, 0.80, 0.60), Vector3(0.80, -0.10, -0.10)]
	var to := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	if r > 0.0:
		# (the back arm is swung out behind him at the height of his shoulder, the front one goes across him)
		to = [Vector3(0.52, -0.04, 0.85), Vector3(0.86, 0.22, -0.45), Vector3(-0.28, 0.16, 0.94), Vector3(0.82, 0.28, -0.28)]
	else:
		# (frontside the front one leads, high and bent; the back one's elbow is back and down, the hand by his hip: both straight out before him were "a sleepwalker's", three judges)
		to = [Vector3(0.80, 0.58, -0.36), Vector3(0.72, -0.67, 0.12), Vector3(0.50, 0.82, 0.24), Vector3(0.62, -0.60, 0.48)]
	var out := []
	for i in 4:
		out.append((none[i] as Vector3).normalized().lerp((to[i] as Vector3).normalized(), absf(r)).normalized())
	return out


## Nothing in him stands still up there (tracked people in the air: nine parts of them together 1650 degrees a second in the middle, 560 in the stillest fiftieth): the hips go round under
## him, the shoulders over them, each arm in a circle of its own, half a turn after the other.
func _life(an: RiderAnimator, ka: float, late: float) -> void:
	var k := ka * late
	# (the arms' circles begin with the lip: what is thrown up with it would stand still for an eighth of a second at its highest)
	var ka_a := maxf(ka, smoothstep(0.02, 0.16, an.sim.air_t))
	if maxf(k, ka_a) < 0.01:
		_not_alike(smoothstep(0.03, 0.14, an.sim.air_t) * late * (1.0 - gb))
		return
	var ph: float = an.t * 10.7 + 3.0 * float(an.arm_s[6])
	var p2: float = an.t * 7.8 + 3.0 * float(an.arm_s[7])
	k *= calm(an)
	var m_ := k * (0.85 + (0.45 if an.grab_pose in ["grab_method", "grab_lien"] else (0.60 if an.grab_pose == "grab_tail" else 0.22)) * gb)
	# (whom the air brings round is moved by that already; and a hand's breadth of the hips crosses his shins where he is gathered)
	m_ *= 1.0 - 0.06 * gb * smoothstep(60.0, 160.0, turn_all)
	# (who is drawn up once after a flip is: these six centimetres up and down were against it half of the time)
	m_ *= 1.0 - 0.65 * bare_w * smoothstep(0.34, 0.50, flip_to)
	var told := p.hips.y
	p.hips += Vector3(0.024 * sin(p2 + 0.6), 0.062 * sin(ph), 0.066 * cos(ph + 0.35 * sin(p2))) * m_
	# (and nobody folds flat by it: what he holds may have him lower)
	p.hips.y = maxf(p.hips.y, minf(told - 0.05, 0.60))
	k *= 1.0 + 0.30 * gb * smoothstep(60.0, 160.0, turn_all)
	# (who is drawn in for a spin is not held: it is worked round)
	k *= 1.0 + 0.8 * spin_k * (1.0 - gb)
	p.q_chest = Quaternion(Vector3.UP, deg_to_rad(8.0 * sin(p2) * k)) * p.q_chest * Quaternion(Vector3.BACK, deg_to_rad(8.0 * cos(p2 + 0.5) * k)) * Quaternion(Vector3.RIGHT, deg_to_rad(6.0 * sin(ph + 2.0) * k))
	p.q_hips = Quaternion(Vector3.UP, deg_to_rad(-5.0 * sin(p2 - 0.4) * k)) * p.q_hips
	for i in 2:
		# (where the circle and the course are against each other for a tenth of a second the arm stands still under the sky: then the circle is hurried on)
		var left := (i == 0) == (an.facing > 0.0)
		var sky: Vector3 = (an.global_transform.basis * ((an.rig.g[RiderRig.LLA if left else RiderRig.RLA] as Transform3D).origin - (an.rig.g[RiderRig.LUA if left else RiderRig.RUA] as Transform3D).origin)).normalized()
		if life_was[i] != Vector3.ZERO and an._dt > 1e-4:
			life_v[i] = lerpf(life_v[i], (sky - (life_was[i] as Vector3)).length() / an._dt, 0.5)
			life_x[i] += 24.0 * smoothstep(2.6, 1.2, float(life_v[i])) * an._dt * (1.0 - gb) * (1.0 - beg_k)
		life_was[i] = sky
		var q := ph * (1.0 if i == 0 else 0.94) + 0.5 * sin(p2 + i) + PI * i + float(life_x[i])
		p.ua[i] = ((p.ua[i] as Vector3).normalized() + Vector3(0.14 * sin(1.3 * p2 + i) + 0.30 * spin_k * cos(q + 0.8), 0.58 * sin(q) * (1.0 - 0.80 * spin_k), 0.62 * cos(q)) * ka_a * maxf(late, 0.62) * (1.0 - gb)).normalized()
		p.la[i] = ((p.la[i] as Vector3).normalized() + Vector3(0.16 * cos(1.2 * p2 + i) + 0.34 * spin_k * cos(q - 0.2), 0.64 * sin(q - 1.0) * (1.0 - 0.70 * spin_k), 0.70 * cos(q - 1.0)) * ka_a * maxf(late, 0.62) * (1.0 - gb)).normalized()
	# (from the lip on: on their way from what they were there the two are alike for an eighth of a second in a spin, t57)
	_not_alike(maxf(k, smoothstep(0.03, 0.14, an.sim.air_t) * late) * (1.0 - gb))


## No two arms are each other's mirror image.
func _not_alike(k: float) -> void:
	var d := (p.ua[0] as Vector3) - (p.ua[1] as Vector3)
	var short := 0.62 - d.length()
	if short > 0.0 and k > 0.0:
		var way := (d + Vector3(0.0, 0.10, 0.06) * (1.0 if n == 0 else -1.0)).normalized()
		p.ua[0] = ((p.ua[0] as Vector3) + way * 0.5 * short * k).normalized()
		p.ua[1] = ((p.ua[1] as Vector3) - way * 0.5 * short * k).normalized()
		p.la[0] = ((p.la[0] as Vector3) + way * 0.4 * short * k).normalized()
		p.la[1] = ((p.la[1] as Vector3) - way * 0.4 * short * k).normalized()


## A turn of more than half round that he makes by himself: drawn in and wound up for the first half of it, the arm he turns away from across him, the other one thrown up behind; then he
## opens, and stops himself with his arms.
func _spun(an: RiderAnimator, free: float) -> void:
	var k := smoothstep(200.0, 330.0, turn_all) * free
	spin_k = smoothstep(200.0, 330.0, turn_all)
	up_ = 0.0
	if k < 0.01:
		return
	# (drawn in as he leaves the lip, and for all of the turn: "a figure on a rope, upright, legs nearly straight, arms up, at one even speed", three judges of the blind pairs; he opens a quarter of a second
	# before the wall, and the legs reach for it)
	var land: float = an.sim.land_t if an.sim.land_known else 1.0
	# (in a short one, which is turned as far in less time, his head would be thrown: it takes a little longer)
	var long_ := smoothstep(1.28, 1.64, T)
	var drawn := smoothstep(lerpf(0.06, 0.0, long_), lerpf(0.40, 0.14, long_), an.sim.air_t) * smoothstep(SPIN_OPENS - 0.10, SPIN_OPENS + 0.08, land)
	var opened := smoothstep(SPIN_OPENS + 0.08, SPIN_OPENS - 0.10, land) * smoothstep(0.02, 0.14, land)
	var side := 1 if (turn_to > 0.0) == (an.facing > 0.0) else 0      # which arm is on the side he turns to: turning right it is the back one of a regular
	var ks: Array = keys["spin"]
	var head := p.q_head
	for j in 2:
		var e: Pose = (ks[j] as Pose).copy()
		if side == 1:
			# (told for a turn to the front arm's side)
			var u0: Vector3 = e.ua[0]
			var l0: Vector3 = e.la[0]
			e.ua[0] = e.ua[1]
			e.la[0] = e.la[1]
			e.ua[1] = u0
			e.la[1] = l0
		p.mix(e, k * (drawn if j == 0 else opened * 0.85), true)
	# (the last third of the turn is the opening: the trunk comes up and over the board first, the legs stay drawn in a little longer; "bows to the board's level and springs up", "sits back as if in a chair", three judges)
	up_ = k * smoothstep(0.46, 0.70, q_most) * smoothstep(0.85, 0.60, land) * smoothstep(0.18, 0.40, land)
	var op: Pose = ks[1]
	p.q_chest = p.q_chest.slerp(op.q_chest, 0.80 * up_).normalized()
	p.q_hips = p.q_hips.slerp(op.q_hips, 0.80 * up_).normalized()
	p.hips.x = lerpf(p.hips.x, -0.05, 0.85 * up_)
	# (over his feet there is no room for his knees before him, they would go out to the sides as of one who sits cross-legged: he is up a little)
	p.hips.y += 0.13 * up_ * smoothstep(0.75, 0.55, p.hips.y)
	p.hips.z = lerpf(p.hips.z, 0.0, 0.9 * up_)
	# (the head is not drawn in with him: it looks where he goes)
	p.q_head = head.slerp(p.q_head, 0.6 * smoothstep(0.05, 0.40, an.sim.air_t)).normalized()
	# (and the legs reach)
	p.hips.y += 0.025 * k * smoothstep(0.22, 0.06, land)


## How far the shoulders are turned ahead of the board, and the hips (degrees, + to the left).
func _wind(an: RiderAnimator) -> Vector2:
	# (who holds his board is wound as he always was)
	var bare_ := 1.0 - gb
	var sim: SkaterSim = an.sim
	var v: float = sim.spin_v
	var total: float = sim.spin_total + (v * maxf(sim.land_t, 0.0) if sim.turn_held() != 0 else v * absf(v) / 5200.0)
	var done: float = sim.spin_total
	if sim.auto_turn > 1.0 and absf(total) < 30.0 or an.auto_all > 0.0 and absf(total) < 30.0:
		total = maxf(an.auto_all, sim.auto_turn) * sim.auto_turn_dir
		done = total - sim.auto_turn * sim.auto_turn_dir
	# (how far it will be in all changes when the thumb lets go of the turn: not for him in one picture)
	if absf(total) >= 40.0 or absf(turn_sum) > 1.0:
		turn_sum = total if turn_sum == 0.0 else lerpf(turn_sum, total, 1.0 - exp(-an._dt / 0.14))
		total = turn_sum
	var a: float = sim.air_t
	var start := smoothstep(-0.03, 0.04, a)
	turn_all = 0.0
	if absf(total) < 40.0:
		# nothing turns him: he opens to one side and comes back
		var u := clampf(a / T, 0.0, 1.0)
		return Vector2(-6.0 * sin(TAU * (u - 0.12)), 15.0 * sin(TAU * (u - 0.04))) * lead_n * start * smoothstep(0.02, 0.2, sim.land_t)
	q_most = maxf(q_most, clampf(done / total, 0.0, 1.0))
	turn_all = absf(total)
	turn_to = signf(total)
	var amount := lerpf(40.0, lerpf(50.0, 55.0, smoothstep(1.28, 1.64, T) * bare_), smoothstep(200.0, 480.0, absf(total))) * smoothstep(40.0, 150.0, absf(total))
	var c := _along(q_most, bare_)
	var h := _along(clampf(q_most - 0.10, 0.0, 1.0), bare_)
	return Vector2(lerpf(0.48, 0.54, smoothstep(200.0, 330.0, absf(total)) * smoothstep(1.28, 1.64, T) * bare_) * h, c) * (-signf(total) * amount * start)


static func hard_(a: float) -> float:
	return smoothstep(0.02, 0.26, a)


static func _along(q: float, bare_: float) -> float:
	# wound through the first half, open in the second
	var xs := [0.0, 0.18, 0.42, 0.66, 0.88, 1.0]
	var ys := [0.75, 1.0, 0.85, lerpf(0.05, 0.0, bare_), lerpf(-0.60, -0.75, bare_), lerpf(-0.40, -0.45, bare_)]
	for i in 5:
		if q <= float(xs[i + 1]):
			var k := (q - float(xs[i])) / (float(xs[i + 1]) - float(xs[i]))
			return lerpf(ys[i], ys[i + 1], smoothstep(0.0, 1.0, k))
	return ys[5]


## Hips and trunk, in place of what the springs have made of them. Gives back where the head looks.
func body(an: RiderAnimator, gqd: Quaternion, dt: float) -> Quaternion:
	if w <= 0.0:
		to_hand = 0.0
		return gqd
	var sim: SkaterSim = an.sim
	var m: float = an.facing
	var Kq := (an.C.basis.get_rotation_quaternion() * tilt).normalized()
	var Ki := Kq.inverse()
	# (he folds for it at once; when he lets go he opens as a body opens)
	var g_to: float = an.fold_w if keys.has(_name(an)) and an.grab_pose != "" else 0.0
	gb += (g_to - gb) * (1.0 - exp(-dt / (0.030 if g_to > gb else LET_GO)))
	gc = maxf(gb, gc + (g_to - gc) * (1.0 - exp(-dt / CHEST_LATE)))
	var g := gb
	_course(an)
	_begins(an)
	if came_of != "" and sim.land_known and (keys[came_of] as Array).size() > 3:
		# (a man does not come out of a tail grab as he comes out of a method: something of it is left until the wheels are down)
		var was_ := [p.ua[0], p.ua[1], p.la[0], p.la[1]]
		# (its legs are drawn up as long as any man's are: what is left of it is how the hips lie over them, not how long they are)
		var left := 0.85 * smoothstep(0.44, 0.20, sim.land_t)
		var end: Pose = _bodies(came_of)[3]
		var dh := end.hips - (keys["air"][4] as Pose).hips
		# (and not longer: a leg that is straight as the wheels come throws its knee out)
		dh.y = 0.0
		var h_ := p.hips + dh * left
		p.mix(end, left, true)
		p.hips = h_
		for j in 2:
			p.ua[j] = was_[j]
			p.la[j] = was_[2 + j]
	if side_w > 0.0 and sim.land_known:
		# (on the way back to the wall he is up and open, the shoulders ahead of the board: he does not fold over it)
		p.q_chest = (p.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(-15.0 if came_of != "" else -7.0) * side_w * smoothstep(0.52, 0.28, sim.land_t))).normalized()
	if sim.land_known:
		p.q_chest = (p.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(SPOT_UP * (1.0 if came_of == "" else spin_k * HELD) * smoothstep(1.0, 1.3, T) * smoothstep(0.52, 0.34, sim.land_t) * smoothstep(0.10, 0.26, sim.land_t)) * -1.0)).normalized()
	var wd_ := wind_now
	if g > 0.005:
		var ks := _bodies(_name(an))
		var sh := shape(an)
		var held_p: Pose = (ks[0] as Pose).copy()
		held_p.mix(ks[1], sh.x, true)
		held_p.mix(ks[2], sh.y, true)
		came_of = _name(an)
		var was := [p.ua[0], p.ua[1], p.la[0], p.la[1]]
		var qc_ := p.q_chest
		var from_ := p.hips.length()
		p.mix(held_p, g, true)
		if side_w > 0.0:
			# (from what he held to what he has in the air his hips go round the board and not down on it: he was smallest as he let go)
			var at_ := Vector3(off.x * m, off.y, off.z)
			var to_ := p.hips - at_
			var want := lerpf(from_, (held_p.hips - _led_round(ks, _work_of(_name(an)), sh)).length(), g)
			if to_.length() > 0.05 and to_.length() < want:
				p.hips = at_ + to_ * lerpf(1.0, minf(want / to_.length(), 1.5), side_w)
			p.hips = at_ + (p.hips - at_) * (1.0 - PULLS_IN * pulls(an))
		if turn_all < 130.0:
			# (what nothing turns: he goes down to the board with his chest, and at the top it is drawn up to him and he sits up over it)
			var st := (1.0 - smoothstep(40.0, 130.0, turn_all)) * smoothstep(0.35, 0.80, long_of(an)) * (1.0 - laid_tail() if _name(an) == "tail" else float(SITS_OF.get(_name(an), 1.0)))
			var at2 := Vector3(off.x * m, off.y, off.z)
			var q_ := an.hold_q
			p.hips = at2 + (p.hips - at2) * (1.0 - DRAWN_UP * st * pulls(an) + 0.06 * st * smoothstep(0.02, 0.16, q_) * smoothstep(0.46, 0.28, q_))
			p.q_chest = (p.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(SITS_UP) * st * g * (0.7 * smoothstep(0.02, 0.16, q_) * smoothstep(0.46, 0.28, q_) - pulls(an)))).normalized()
			held_p.q_chest = (held_p.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(SITS_UP) * st * g * (0.7 * smoothstep(0.02, 0.16, q_) * smoothstep(0.46, 0.28, q_) - pulls(an)))).normalized()
		var mv := moves(an)
		var at3 := Vector3(off.x * m, off.y, off.z)
		p.hips = at3 + (p.hips - at3) * (1.0 + OUT_HIPS * mv.y)
		var ch_ := Quaternion(Vector3.RIGHT, deg_to_rad(IN_CHEST * mv.x - OUT_CHEST * mv.y) * g)
		p.q_chest = (p.q_chest * ch_).normalized()
		held_p.q_chest = (held_p.q_chest * ch_).normalized()
		# (the legs are let down to the wall first, the chest comes up after them)
		# (and the chest goes first to what he is going to hold: the shoulder drops before the hand is there)
		p.q_chest = qc_.slerp(held_p.q_chest, maxf(gc, smoothstep(0.0, 0.50, an.grab_len / arrive) if an.grab_len > 0.0 and not an.grab_off else 0.0)).normalized()
		# (the one that goes to the board is the hand's affair)
		var ga := 0 if an.grab_side == 0 else 1
		p.ua[ga] = was[ga]
		p.la[ga] = was[2 + ga]
	_spun(an, 1.0 - g)
	_life(an, smoothstep(0.10, 0.28, sim.air_t), lerpf(0.32, 1.0, smoothstep(0.05, 0.24, sim.land_t if sim.land_known else 1.0)))
	var wd := wd_
	# (he leaves with his shoulders turned already: people 33 degrees (18 to 50) against the hips)
	# (and the one whose hand goes back to the tail goes back down with it)
	var to_tail := an.grab_len > 0.0 and _name(an) == "tail"
	wd += Vector2(0.0, -22.0 if beg_side * an.facing < 0.0 else -14.0) * (beg_side * beg_k * (1.0 - smoothstep(40.0, 140.0, absf(sim.spin_v))) * (smoothstep(0.24, 0.08, sim.air_t) if to_tail else 1.0))
	# (what the legs have the board up by, the hips are over it as well: he flies as a stone flies, and the board is drawn up under him; without a hand on it only half: he would stand there on a straight leg)
	var gh := Vector3(p.hips.x * m, p.hips.y, p.hips.z) + tilt.inverse() * Vector3(0.0, an.lift * (1.0 - an.come) * lerpf(0.5, 1.0, an.grab_w), 0.0)
	if g > 0.005:
		# (the shoulder whose hand is on its way to the rail is not turned away from it)
		var sp: Vector3 = an.rig.shoulder(gh, RiderAnimator._mirror(p.q_hips, m), RiderAnimator._mirror(p.q_chest, m), an.grab_hand) - gh
		var gp: Vector3 = tilt.inverse() * (an.board_local * an.grab_point) - gh
		var go := Vector3.UP.cross(sp) * signf(wd.y)
		wd *= 1.0 - g * lerpf(0.35, 0.95, smoothstep(0.1, 0.6, -Vector2(go.x, go.z).normalized().dot(Vector2(gp.x, gp.z).normalized())))
	# (a frontside melon's less of it: it took his free arm across his face)
	wd += Vector2(PULLS_ROUND.x, -PULLS_ROUND.y) * turn_to * pulls(an) * maxf(side_w, 0.0) * (0.5 if side == " fr" and _name(an) == "melon" else 1.0)
	var gqh := Quaternion(Vector3.UP, deg_to_rad(wd.x)) * RiderAnimator._mirror(p.q_hips, m)
	var gqc := Quaternion(Vector3.UP, deg_to_rad(wd.y)) * RiderAnimator._mirror(p.q_chest, m)
	if an.grab_len > 0.0 and not an.grab_off and an.grab_len < arrive:
		# (off the lip: he goes down to the board with that shoulder while it comes up to him)
		var dip := DIP * (2.4 if to_tail else 1.0) * smoothstep(0.0, 0.35, an.grab_len / arrive) * smoothstep(1.0, 0.55, an.grab_len / arrive)
		var sp3: Vector3 = an.rig.shoulder(gh, gqh, gqc, an.grab_hand)
		var way := (tilt.inverse() * (an.board_local * an.grab_point) - gh).slide(gqc * Vector3.UP)
		var ax3 := (gqc * Vector3.UP).cross(way + ((sp3 - gh).slide(gqc * Vector3.UP)).normalized() * 0.2)
		if ax3.length() > 0.05:
			gqc = (Quaternion(ax3.normalized(), dip) * gqc).normalized()
	# the shoulders open to where he comes down, so that the neck does not have to do all of it
	if sim.land_known:
		var to_l: Vector3 = Ki * (an.Bq.inverse() * (sim.land_pos - (an.global_transform * an.hd_end)))
		var axis := (gqc * Vector3.UP).normalized()
		var fl := (gqc * Vector3.BACK).slide(axis)
		to_l = to_l.slide(axis)
		if to_l.length() > 0.15 and fl.length() > 0.15:
			var ang := fl.signed_angle_to(to_l, axis)
			if turn_all > 100.0 and side_w > 0.5 and absf(ang) > 1.2 and signf(ang) != -turn_to:
				# (the way he turns, and not back against it: in a frontside air what he comes down to goes by behind him, from the one side to the other)
				ang -= TAU * signf(ang)
			ang = clampf(ang, -1.3, 1.3)
			# (out of a spin only as he opens: the shoulders do not go on leading past the top)
			ang *= lerpf(1.0, smoothstep(0.64, 0.22, sim.land_t), spin_k)
			ang *= 0.63 * smoothstep(0.90, 0.52, sim.land_t) * smoothstep(0.02, 0.20, sim.land_t) * (smoothstep(0.30, 0.54, q_most) if turn_all > 60.0 else 1.0)
			if g > 0.005:
				# (not the shoulder whose hand is on the rail away from it: he would be rolled into a ball by his own arm)
				var sp2: Vector3 = an.rig.shoulder(gh, gqh, gqc, an.grab_hand) - gh
				var gp2: Vector3 = tilt.inverse() * (an.board_local * an.grab_point) - gh
				var go2 := axis.cross(sp2) * signf(ang)
				ang *= 1.0 - g * lerpf(0.25, 0.92, smoothstep(0.0, 0.5, -go2.slide(axis).normalized().dot(gp2.slide(axis).normalized())))
			gqc = (Quaternion(axis, ang) * gqc).normalized()
	# he stays under the sky with his trunk, as far as a trunk does
	var sky := (Ki * (an.Bq.inverse() * Vector3.UP)).normalized()
	var c := (gqc * Vector3.UP).normalized()
	var a := c.angle_to(sky)
	# (and as a spin opens he is up over his board: LEAN_FROM is for who is thrown about in the air)
	var from := lerpf(LEAN_FROM + 0.10 * g, UP_FROM, up_ * (1.0 - g)) + 0.20 * lay
	if a > from and a < 3.0:
		var room := lerpf(LEAN_ROOM, 0.24, up_ * (1.0 - g))
		var to := from + room * (1.0 - exp(-(a - from) / room))
		var up := RiderRig._arc(c, SkaterSim._turn(c, sky, (a - to) / a))
		gqc = (up * gqc).normalized()
		gqh = (Quaternion.IDENTITY.slerp(up, 0.42) * gqh).normalized()
	if g > 0.005:
		# and the shoulder goes to where the hand gets to the rail: on what he is to do, in the board's frame, where the rail does not run away
		var r0 := _to_rail(an, gh, gqh, gqc, tilt.inverse() * (an.board_local * an.grab_point), an.grab_hand, 0.12)
		gh = gh.lerp(r0[0], g)
		gqh = gqh.slerp(r0[1], g).normalized()
		gqc = gqc.slerp(r0[2], g).normalized()
		# (nobody hangs head down for it)
		var c2 := (gqc * Vector3.UP).normalized()
		var a2 := c2.angle_to(sky)
		if a2 > FLAT_MOST and a2 < 3.1:
			var bk := RiderRig._arc(c2, SkaterSim._turn(c2, sky, (a2 - FLAT_MOST) / a2))
			gqc = (bk * gqc).normalized()
			gqh = (Quaternion.IDENTITY.slerp(bk, 0.35) * gqh).normalized()
	# (gathered: his knees come up to his chest as the hand goes down, and the trunk that is over already does not do it for them)
	gh.y -= 0.016 * smoothstep(0.12, 0.22, sim.air_t) * smoothstep(0.42, 0.27, sim.air_t) * g
	# --- springs, in the board's frame: the turn of it is not theirs to follow
	if not live:
		live = true
		gb = 0.0
		# (what the legs are giving is added to it below: taken over with it, it was in it twice, and his hips went up by it as this came in)
		kh = Ki * (an.h - Vector3(0, an.comp_now, 0))
		kh_v = Ki * an.h_v
		kqh = (Ki * an.qh).normalized()
		kqc = (Ki * an.qc).normalized()
		kqh_v = Vector3.ZERO
		kqc_v = Vector3.ZERO
		has0 = false
	var ff := 1.0 - exp(-dt / 0.03)
	var v_h := (gh - gh0) / maxf(dt, 1e-4) if has0 else Vector3.ZERO
	var v_qh := RiderAnimator._log((gqh * gqh0.inverse()).normalized()) / maxf(dt, 1e-4) if has0 else Vector3.ZERO
	var v_qc := RiderAnimator._log((gqc * gqc0.inverse()).normalized()) / maxf(dt, 1e-4) if has0 else Vector3.ZERO
	gh0 = gh
	gqh0 = gqh
	gqc0 = gqc
	has0 = true
	v_h = v_h.limit_length(3.0) * 0.8 * hard_(sim.air_t)
	v_qh = v_qh.limit_length(7.0) * 0.8 * hard_(sim.air_t)
	v_qc = v_qc.limit_length(8.0) * 0.8 * hard_(sim.air_t)
	var soft := lerpf(0.060, 0.050, smoothstep(0.03, 0.22, sim.air_t))
	var hard := smoothstep(0.0, 0.18, sim.air_t)
	soft = lerpf(soft, 0.044, g)
	# (into a spin he is drawn in at once)
	var in_ := spin_k * smoothstep(0.34, 0.16, sim.air_t)
	var r := RiderAnimator.follow_v(kh, kh_v, gh, v_h, soft * (1.0 - 0.20 * in_), dt, lerpf(58.0, 54.0, hard) + 34.0 * in_)
	kh = r[0]
	kh_v = r[1]
	r = RiderAnimator.follow_q(kqh, kqh_v, gqh, v_qh, soft * 1.1, dt, lerpf(60.0, 105.0, hard))
	kqh = r[0]
	kqh_v = r[1]
	r = RiderAnimator.follow_q(kqc, kqc_v, gqc, v_qc, soft, dt, lerpf(64.0, 108.0, hard))
	kqc = r[0]
	kqc_v = r[1]
	# --- and that is how he is
	var h1 := Kq * kh
	h1.y += an.comp_now
	an.h = (an.h as Vector3).lerp(h1, w)
	an.h_v = (an.h_v as Vector3).lerp(Kq * kh_v, w)
	an.qh = (an.qh as Quaternion).slerp((Kq * kqh).normalized(), w).normalized()
	an.qh_v = (an.qh_v as Vector3).lerp(Kq * kqh_v, w)
	an.qc = (an.qc as Quaternion).slerp((Kq * kqc).normalized(), w).normalized()
	an.qc_v = (an.qc_v as Vector3).lerp(Kq * kqc_v, w)
	for i in 2:
		var src := 0 if (i == 0) == (m > 0.0) else 1
		an.kn[i] = lerpf(an.kn[i], p.knee[src], w * (1.0 - exp(-dt / 0.06)))
	# --- the head
	var lead := -20.0 * turn_to * maxf(side_w, 0.0) * maxf(smoothstep(0.02, 0.14, q_most), 0.6 * smoothstep(0.0, 0.12, sim.air_t)) * smoothstep(0.60, 0.34, q_most) - 14.0 * turn_to * maxf(side_w, 0.0) * pulls(an)
	var hd := (Kq * Quaternion(Vector3.UP, deg_to_rad(1.15 * wd_.y + lead)) * RiderAnimator._mirror(p.q_head, m)).normalized()
	hd = _look(an, _to_the_hand(an, hd))
	# (from up there he looks further down than he does on the ground: the wall is under him)
	var low := lerpf(-0.48, lerpf(-0.54, lerpf(-0.68, -0.72, gb), smoothstep(60.0, 160.0, turn_all)), w)
	if an.grab_len > 0.0 and an.grab_pose != "" and not an.grab_off:
		# (to the board he is about to have he looks as far down as it is)
		low = lerpf(low, -0.92, smoothstep(0.0, 0.14, an.grab_len) * smoothstep(arrive + 0.13, arrive - 0.05, an.grab_len) * w)
	return _neck(an, an._not_below(gqd.slerp(hd, wh * smoothstep(0.02, 0.22, sim.land_t if sim.land_known else 1.0)).normalized(), low, 0.09))


## A neck turns so far against the chest and no further, and what is behind him he looks for over the shoulder he looks over already.
static func _neck(an: RiderAnimator, q: Quaternion) -> Quaternion:
	var chest: Quaternion = an.qc
	var f := (chest.inverse() * q) * Vector3.BACK
	if Vector2(f.x, f.z).length() < 0.12:
		return q
	var y := rad_to_deg(atan2(f.x, f.z))
	var to := clampf(y, -NECK, NECK)
	if absf(y) > 115.0 and absf(an.hy) > 15.0 and signf(y) != signf(an.hy):
		to = NECK * signf(an.hy)
	if absf(to - y) < 0.01:
		return q
	return (chest * Quaternion(Vector3.UP, deg_to_rad(to - y)) * chest.inverse() * q).normalized()


## He looks where his hand goes, until it is there.
func _to_the_hand(an: RiderAnimator, q: Quaternion) -> Quaternion:
	to_hand = 0.0
	if an.grab_len <= 0.0 or an.grab_w <= 0.0 or not (an.sim.grab_id != "" or an.grab_kept):
		return q
	var k: float = 0.98 * smoothstep(0.0, 0.14, an.grab_len) * smoothstep(arrive + 0.13, arrive - 0.05, an.grab_len)
	if k < 0.01:
		return q
	var near: Vector3 = an.qc.inverse() * (an.C * (an.board_local * an.grab_point) - (an.rig.g[RiderRig.HEAD] as Transform3D).origin)
	if near.length() < 0.1:
		return q
	near = near.normalized()
	to_hand = k * w
	var y := clampf(atan2(near.x, near.z), deg_to_rad(-74.0), deg_to_rad(74.0))
	var e := clampf(asin(clampf(near.y, -1.0, 1.0)), -0.90, 0.3)
	return q.slerp((an.qc * Quaternion(Vector3.UP, y) * Quaternion(Vector3.RIGHT, -e)).normalized(), k).normalized()


## From a third of the way on he looks for where he comes down, and keeps his eyes on it.
func _look(an: RiderAnimator, q: Quaternion) -> Quaternion:
	var sim: SkaterSim = an.sim
	if not sim.land_known:
		return q
	var u := clampf(sim.air_t / maxf(T, 0.1), 0.0, 1.0)
	var k := smoothstep(0.26, 0.46, u) * smoothstep(0.02, 0.24, sim.land_t)
	if turn_all > 60.0:
		k *= lerpf(1.0, smoothstep(0.20, 0.40, q_most), smoothstep(60.0, 160.0, turn_all))
	if k < 0.01:
		return q
	var eyes: Vector3 = an.global_transform * (an.rig.g[RiderRig.HEAD] as Transform3D).origin
	var way: Vector3 = sim.vel.slide(sim.land_n)
	var to: Vector3 = (an.Bq.inverse() * (sim.land_pos + way * 0.12 - eyes)).normalized()
	# (what is seen of it changes as a look does)
	look = look.lerp(an.Bq * to, 1.0 - exp(-an._dt / 0.12)).normalized() if look != Vector3.ZERO else an.Bq * to
	to = (an.Bq.inverse() * look).normalized()
	# (over the shoulder, when it is behind him: over the one he looks over already; a neck goes so far and no further)
	var near := an.qc.inverse() * to
	# (who is bent over it already does not put his chin on his chest as well: his face would be gone)
	var bent := smoothstep(0.0, 0.65, -(an.Bq * (an.qc * Vector3.BACK)).y)
	var e := clampf(asin(clampf(near.y, -1.0, 1.0)), lerpf(lerpf(-0.44, lerpf(-0.92, -0.86, gb), smoothstep(60.0, 160.0, turn_all)), -0.50, bent), 0.45)
	var y := atan2(near.x, near.z)
	if turn_all > 100.0 and side_w > 0.5:
		# (over the shoulder that goes first)
		# (straight under him it is on no side)
		var sees := Vector2(near.x, near.z).length() > 0.45
		if absf(y) > 2.3 and (look_side == 0.0 or sees):
			look_side = -turn_to
		elif look_side == 0.0 or sees and absf(y) < 1.6:
			look_side = signf(y)
	elif look_side == 0.0:
		look_side = signf(y) if absf(y) < 2.9 else an.facing
	elif absf(y) < 1.7:
		look_side = signf(y)
	y = minf(absf(y), deg_to_rad(NECK - 6.0)) * look_side
	# (over a shoulder no chin goes down as far as straight ahead: only his cap was to be seen)
	e = maxf(e, lerpf(-0.95, -0.56, smoothstep(0.6, 1.15, absf(y)))) if came_of != "" else e
	if not look_on:
		look_at = Vector2(y, e)
	var go := (Vector2(y, e) - look_at) * (1.0 - exp(-an._dt / 0.07))
	look_at += go.limit_length(7.0 * an._dt)
	look_on = true
	var q_to := (an.qc * Quaternion(Vector3.UP, look_at.x) * Quaternion(Vector3.RIGHT, -look_at.y)).normalized()
	return q.slerp(q_to, k).normalized()


## The arms, in place of what their springs have made of them (chest space, x outward; index 0 left).
func arms(an: RiderAnimator, dt: float) -> void:
	if w <= 0.0:
		return
	var sim: SkaterSim = an.sim
	var m: float = an.facing
	_clock(an, dt)
	# (of one who holds nothing: by how far he is; not while he winds himself round)
	var ua_ := clampf(sim.air_t / maxf(T, 0.1), 0.0, 1.0)
	bare = smoothstep(0.02, 0.16, sim.air_t) * (1.0 - gb) * (1.0 - smoothstep(210.0, 300.0, turn_all)) * (1.0 if came_of == "" else 0.0)
	bare_ck = 5.0 + clampf((HOLD_TO - sim.land_t) / 0.18, 0.0, 1.0) if sim.land_known and sim.land_t < HOLD_TO else clampf(RiderAnimator._path([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(2, 0, 0), Vector3(3, 0, 0), Vector3(4, 0, 0), Vector3(5, 0, 0)], [0.0, 0.17, 0.28, 0.42, 0.66, 1.0 - HOLD_TO / maxf(T, 0.9)], ua_).x, 0.0, 5.0)
	for i in 2:
		var src := 0 if (i == 0) == (m > 0.0) else 1
		var gu: Vector3 = p.ua[src]
		var gl: Vector3 = p.la[src]
		var holder_ := src == (0 if an.grab_side == 0 else 1)
		if an.grab_w > 0.3:
			down_hi = 1 - src if holder_ else src
		var styled := not holder_ and free_k > 0.0 and free.has(free_of)
		if bare > 0.0 and not styled and free.has("lead"):
			# nothing in his hands: one arm leads, the other one is behind him; each has one way to go
			var fb := course_of("lead" if src == lead_src else "trail", bare_ck)
			var ft := course_of("lead %d" % take if src == lead_src else "trail %d" % take, bare_ck)
			for j in 2:
				fb[j] = (fb[j] as Vector3).lerp(ft[j], 1.0 - 0.2 * maxf(side_w, 0.0)).normalized()
			gu = gu.lerp(_under_sky(an, fb[0], i), bare * (1.0 - (an.grab_w if holder_ else 0.0))).normalized()
			gl = gl.lerp(_under_sky(an, fb[1], i), bare * (1.0 - (an.grab_w if holder_ else 0.0))).normalized()
			var qb: float = an.t * 11.2 + 2.0 * float(an.arm_s[4]) + 2.4 * i + 1.6 * float(life_x[src])
			# (in one that comes round less of it: with the turn under them they stood up beside his head)
			var bt := bare * (1.0 - 0.10 * maxf(side_w, 0.0)) * (1.3 if flip_to > 0.0 else 1.0)
			gu = (gu + Vector3(0.0, 0.46 * sin(qb), 0.64 * cos(qb)) * bt).normalized()
			gl = (gl + Vector3(0.0, 0.46 * sin(qb - 1.1), 0.66 * cos(qb - 1.1)) * bt).normalized()
		var winds := smoothstep(200.0, 300.0, turn_all) * (1.0 - an.grab_w) * smoothstep(0.1, 0.25, sim.air_t)
		if winds > 0.0:
			# (wound up they are not held still either)
			var qw: float = an.t * 10.1 + 2.0 * float(an.arm_s[5]) + 2.2 * i
			gu = (gu + Vector3(0.0, 0.22 * sin(qw), 0.25 * cos(qw)) * winds).normalized()
			gl = (gl + Vector3(0.0, 0.26 * sin(qw - 1.1), 0.30 * cos(qw - 1.1)) * winds).normalized()
		if styled:
			# the arm that is free answers what the other one holds: one throw, a way of its own over the top, and down with him
			var fr := course_of(free_of, ck)
			var arm_round := ARM_ROUND * (1.0 - spin_k) if ROUND_OF.has(free_of + side) else 0.0
			arm_round = maxf(arm_round, 0.8 * spin_k * HELD)
			var still_ := maxf(1.0 - smoothstep(40.0, 130.0, turn_all), arm_round) * smoothstep(0.35, 0.80, long_of(an)) if an.grab_w > 0.3 else 0.0
			var rise := -0.50 * still_ * (1.0 - smoothstep(0.14, 0.44, an.hold_q) * smoothstep(0.96, 0.72, an.hold_q))
			var sweep := deg_to_rad(lerpf(ARM_SWEEP.x, ARM_SWEEP.y, smoothstep(0.16, 0.86, an.hold_q))) * maxf(1.0 - smoothstep(40.0, 130.0, turn_all), arm_round) * smoothstep(0.05, 0.20, an.hold_q) * smoothstep(0.35, 0.80, long_of(an)) * (0.6 if free_of == "stale" else 1.0) if an.grab_w > 0.3 else 0.0
			fr[0] = (fr[0] as Vector3).rotated(Vector3.UP, _arm_turns(src, q_most) + sweep)
			fr[1] = (fr[1] as Vector3).rotated(Vector3.UP, 1.3 * _arm_turns(src, q_most - 0.10) + 1.2 * sweep)
			# (and by turns another way: as it is told; low and back; up and before him)
			var by_: Vector3 = (ARM_BY[take] as Vector3) * smoothstep(0.10, 0.34, an.hold_q) * smoothstep(1.0, 0.80, an.hold_q) * smoothstep(0.40, 0.80, long_of(an)) * spin_k * HELD if an.grab_w > 0.3 else Vector3.ZERO
			fr[0] = ((fr[0] as Vector3) + Vector3(0.0, rise, 0.0) + by_).normalized()
			fr[1] = ((fr[1] as Vector3) + Vector3(0.0, 1.2 * rise, 0.0) + 1.1 * by_).normalized()
			if sim.land_known and spin_k > 0.0:
				# (out of a spin it opens with him)
				var op_ := 0.75 * HELD * spin_k * smoothstep(1.0, 1.3, T) * smoothstep(hold_to + 0.02, hold_to - 0.12, sim.land_t) * smoothstep(0.08, 0.24, sim.land_t)
				fr[0] = (fr[0] as Vector3).lerp(WIDE_HI_U, op_).normalized()
				fr[1] = (fr[1] as Vector3).lerp(WIDE_HI_L, op_).normalized()
			gu = gu.lerp(_under_sky(an, fr[0], i), free_k).normalized()
			gl = gl.lerp(_under_sky(an, fr[1], i), free_k).normalized()
			var q: float = an.t * 10.4 + 2.0 * float(an.arm_s[4])
			var live_ := free_k * smoothstep(0.1, 0.8, an.grab_w) * calm(an) * (1.0 - 0.6 * smoothstep(4.7, 5.2, ck)) * (1.0 + 0.9 * smoothstep(60.0, 160.0, turn_all))
			gu = (gu + Vector3(0.0, 0.17 * sin(q), 0.20 * cos(q)) * live_).normalized()
			gl = (gl + Vector3(0.0, 0.24 * sin(q - 1.1), 0.27 * cos(q - 1.1)) * live_).normalized()
		# the hand that held comes down by itself, and so do both of one who has held nothing: one at the height of the shoulder, the other lower, neither over him as the wheels are down
		var coming := smoothstep(0.40, 0.18, sim.land_t) if sim.land_known else 0.0
		if holder_ and came_of != "" and sim.land_known:
			# (the one that held, from where it lets go and not up first)
			coming = maxf(coming, smoothstep(hold_to + 0.02, hold_to - 0.16, sim.land_t))
		coming *= 1.0 - smoothstep(0.0, 0.5, an.grab_w) if holder_ else 1.0 - (free_k if styled else bare)
		if coming > 0.0:
			var high := src == (down_hi if down_hi >= 0 else n % 2)
			var lt := smoothstep(0.27, 0.06, sim.land_t)
			var U: Array = DOWN_HI_U if high else DOWN_LO_U
			var L: Array = DOWN_HI_L if high else DOWN_LO_L
			var wide_ := WIDE * (1.0 if came_of == "" else spin_k * HELD) * smoothstep(1.0, 1.3, T)
			# (opened wide before they come down with him: "opens the arms, lets go, spots the wall, comes in with bent knees")
			U = [(U[0] as Vector3).lerp(WIDE_HI_U if high else WIDE_LO_U, wide_), U[1]]
			L = [(L[0] as Vector3).lerp(WIDE_HI_L if high else WIDE_LO_L, wide_), L[1]]
			if came_of != "" and holder_ and OUT_OF.has(came_of.get_slice(" ", 0)):
				# (the hand that held comes away from the board where it was, each grab's its own way)
				var out_: Array = OUT_OF[came_of.get_slice(" ", 0)]
				lt = smoothstep(0.30, 0.04, sim.land_t)
				U = [(out_[0] as Vector3).lerp(Vector3(0.95, (out_[0] as Vector3).y + 0.10, (out_[0] as Vector3).z * 0.5), wide_), out_[1]]
				L = [(out_[2] as Vector3).lerp(Vector3(0.95, (out_[2] as Vector3).y + 0.14, (out_[2] as Vector3).z * 0.5), wide_), out_[3]]
			gu = gu.lerp(_under_sky(an, (U[0] as Vector3).lerp(U[1], lt).normalized(), i), coming).normalized()
			gl = gl.lerp(_under_sky(an, (L[0] as Vector3).lerp(L[1], lt).normalized(), i), coming).normalized()
		if beg_k > 0.0:
			var kb := beg_k * (1.0 - (maxf(an.grab_w, smoothstep(0.0, 0.3, an.grab_len / arrive)) if holder_ and an.grab_len > 0.0 else 0.0))
			gu = gu.lerp(beg_u[src], kb).normalized()
			gl = gl.lerp(beg_l[src], kb).normalized()
		if holder_ and an.grab_len > 0.0 and _name(an) == "stale":
			# (behind him and down, round the back of the leg: from before him it would have to come through it)
			var kh := front() * smoothstep(0.0, 0.06, an.grab_len) * smoothstep(0.95, 0.55, an.grab_w)
			gu = gu.lerp(Vector3(0.80, 0.02, -0.60), kh).normalized()
			gl = gl.lerp(Vector3(0.60, -0.30, -0.74), kh).normalized()
		# (and no hand is over his head: it goes out)
		for pass_ in 7:
			var wr := gu * float(an.rig.len_ua[i]) + gl * float(an.rig.len_la[i])
			var ww: Vector3 = (an.Bq * an.qc) * Vector3((wr.x + 0.20) * (1.0 if i == 0 else -1.0), wr.y - 0.05, wr.z)
			if wr.y > 0.22 and Vector2(wr.x + 0.20, wr.z).length() < 0.50 or ww.y > 0.22 and Vector2(ww.x, ww.z).length() < 0.52:
				gu = (gu + Vector3(0.22, -0.08, 0.0)).normalized()
				gl = (gl + Vector3(0.26, -0.08, 0.0)).normalized()
			else:
				break
		# (a forearm does not hang from an elbow that is over the shoulder)
		var cw: Quaternion = an.Bq * an.qc
		var os := Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)
		var fw := cw * (gl * os)
		var uw := cw * (gu * os)
		var frees := not holder_ and an.grab_w > 0.3 and coming < 0.3 and not styled
		var wound := winds > 0.5 and coming < 0.3 and not styled
		var plain := bare > 0.5 and not styled and (not holder_ or an.grab_w < 0.05) and coming < 0.3
		if plain and au[i] != Vector3.ZERO and fw.y < 0.12 and (cw * ((au[i] as Vector3) * os)).y > -0.10:
			# (and it does not go down before the elbow does)
			fw.y = lerpf(fw.y, 0.12 + 0.4 * (fw.y - 0.12), smoothstep(-0.10, 0.02, (cw * ((au[i] as Vector3) * os)).y))
			fw = fw.normalized()
			gl = ((cw.inverse() * fw) * os).normalized()
		if plain and al[i] != Vector3.ZERO and uw.y > -0.14:
			# (nor the elbow up before the hand is)
			var hung := smoothstep(0.0, -0.28, (cw * ((al[i] as Vector3) * os)).y)
			if hung > 0.0:
				uw.y = lerpf(uw.y, -0.14, hung)
				uw = uw.normalized()
				gu = ((cw.inverse() * uw) * os).normalized()
		var low := smoothstep(-0.06, 0.14, uw.y) * maxf(0.02 - fw.y, 0.0) * (1.0 if frees else 0.8) if frees or plain or wound and src == 0 else 0.0
		if low > 0.0:
			# (the elbow comes down to it)
			uw.y -= minf(1.8 * low, uw.y + 0.22)
			gu = ((cw.inverse() * uw.normalized()) * os).normalized()
		# (an elbow is bent, more and less by turns: tracked 140 degrees in the middle)
		var bend := gu.angle_to(gl)
		var least := 0.95 + 0.16 * sin(an.t * 8.3 + 2.6 * i)
		if styled:
			least = lerpf(least, 0.50 if free_of == "lien" else 0.72 + 0.20 * maxf(side_w, 0.0) - (0.06 if free_of == "melon" else 0.17) * pulls(an), free_k)
		elif bare > 0.0:
			least = lerpf(least, 0.92 + 0.26 * sin(an.t * 9.3 + 2.6 * i), bare)
		if bend < least:
			# (to the front and out, not up beside the head)
			var ax := gu.cross((gl * 0.5 + Vector3(0.22, 0.10, 0.90)).normalized())
			var own := gu.cross(gl)
			if (styled or bare > 0.0) and own.length() > 0.12:
				# (one that has a course is bent the way it is bent: not stood up from the elbow)
				ax = ax.normalized().lerp(own.normalized(), free_k if styled else bare)
			if ax.length() < 0.06:
				ax = gu.cross(Vector3(0.1, 0.8, 0.6))
			gl = gu.rotated(ax.normalized(), least)
		# (what hangs from an elbow that is up is turned about the upper arm until it does not: as bent as it was)
		uw = cw * (gu * os)
		fw = cw * (gl * os)
		var hangs := smoothstep(-0.14, 0.06, uw.y) * clampf((0.10 - fw.y) / 0.45, 0.0, 1.0) * (1.0 if frees else 0.55) if frees or plain or wound and src == 0 else 0.0
		if hangs > 0.0:
			var cb_ := fw.dot(uw)
			var pp := (fw - uw * cb_)
			var pu := (Vector3.UP - uw * uw.y)
			if pp.length() > 0.05 and pu.length() > 0.05:
				var pn := pp.normalized().lerp(pu.normalized(), hangs)
				if pn.length() > 0.1:
					fw = (uw * cb_ + pn.normalized() * sqrt(maxf(1.0 - cb_ * cb_, 0.0))).normalized()
					gl = ((cw.inverse() * fw) * os).normalized()
		if bare > 0.0 and not styled and (not holder_ or an.grab_w < 0.05):
			# (no hand of one who holds nothing is up beside his head for long: "raised arms held", three judges; he lies over, and what is out to a side is up then)
			uw = cw * (gu * os)
			fw = cw * (gl * os)
			# (off the lip they are thrown)
			var by_lip := bare * smoothstep(0.17, 0.32, sim.air_t)
			for pass_ in 3:
				var up_by := uw.y * float(an.rig.len_ua[i]) + fw.y * float(an.rig.len_la[i]) - HANDS_HIGH
				if up_by <= 0.0:
					break
				uw = (uw - Vector3(0.0, 1.4 * up_by * by_lip, 0.0)).normalized()
				fw = (fw - Vector3(0.0, 1.7 * up_by * by_lip, 0.0)).normalized()
			gu = ((cw.inverse() * uw) * os).normalized()
			gl = ((cw.inverse() * fw) * os).normalized()
		if au[i] == Vector3.ZERO or not air or w < 0.02:
			au[i] = an.ua[i]
			al[i] = an.la[i]
			au_v[i] = an.ua_v[i]
			al_v[i] = an.la_v[i]
		if (styled or bare > 0.5) and cw_has:
			# (it keeps its way over the board: when the chest works under it, it is not taken along; what turns and leans all of him takes it along)
			var turned := Quaternion.IDENTITY.slerp((an.qc.inverse() * an.C.basis.get_rotation_quaternion() * cw_was).normalized(), maxf(free_k if styled else 0.0, bare) * w * (1.0 - smoothstep(50.0, 160.0, absf(sim.spin_v)))).normalized()
			au[i] = (turned * ((au[i] as Vector3) * os)) * os
			al[i] = (turned * ((al[i] as Vector3) * os)) * os
			au_v[i] = (turned * ((au_v[i] as Vector3) * os)) * os
			al_v[i] = (turned * ((al_v[i] as Vector3) * os)) * os
		# (what they begin with is thrown: at once)
		var hurry := 0.0
		var slow := lerpf(lerpf(2.5, 1.0, smoothstep(0.05, 0.32, sim.air_t)), 0.75, beg_k)
		if holder_ and an.grab_len > 0.0 and _name(an) == "stale":
			# (the way round is longer)
			hurry = front() * smoothstep(0.95, 0.55, an.grab_w)
			slow = lerpf(slow, 0.35, hurry)
		# (off the lip one arm is ahead of the other: both at one pace they met half way, alike for an eighth of a second, t57)
		slow *= 1.0 + (0.45 if src == 1 else -0.12) * (1.0 - an.grab_w) * smoothstep(0.42, 0.28, sim.air_t)
		# (into a spin they come in as fast as arms do)
		slow = lerpf(slow, 0.55, spin_k * smoothstep(0.05, 0.12, sim.air_t) * (1.0 - hurry))
		hurry = maxf(hurry, 0.35 * spin_k * smoothstep(0.50, 0.30, sim.air_t))
		var r := RiderAnimator.follow_v(au[i], au_v[i], gu, Vector3.ZERO, 0.070 * slow, dt, lerpf(125.0, 520.0, hurry))
		au[i] = (r[0] as Vector3).normalized()
		au_v[i] = r[1]
		r = RiderAnimator.follow_v(al[i], al_v[i], gl, Vector3.ZERO, 0.080 * slow, dt, lerpf(150.0, 600.0, hurry))
		al[i] = (r[0] as Vector3).normalized()
		al_v[i] = r[1]
		if spin_k > 0.01 and not styled:
			# (a spin's hands are low under the sky, however far he lies over in it: the higher one comes down)
			var kl_ := spin_k * smoothstep(0.24, 0.36, sim.air_t) * smoothstep(0.32, 0.46, sim.land_t if sim.land_known else 1.0) * (1.0 - an.grab_w)
			var u_ := cw * ((au[i] as Vector3) * os)
			var l_ := cw * ((al[i] as Vector3) * os)
			var hi_ := u_.y * float(an.rig.len_ua[i]) + l_.y * float(an.rig.len_la[i]) - HANDS_LOW
			if hi_ > 0.0 and kl_ > 0.0:
				var dn := minf(hi_ * 12.0 * dt, 0.06) * kl_ / 0.28
				u_.y -= 0.8 * dn
				l_.y -= dn
				au[i] = ((cw.inverse() * u_.normalized()) * os).normalized()
				al[i] = ((cw.inverse() * l_.normalized()) * os).normalized()
		var out := smoothstep(0.02, 0.10, sim.air_t)
		var k2 := w * out
		an.ua[i] = (an.ua[i] as Vector3).lerp(au[i], k2).normalized()
		an.la[i] = (an.la[i] as Vector3).lerp(al[i], k2).normalized()
		an.ua_v[i] = (an.ua_v[i] as Vector3).lerp(au_v[i], k2)
		an.la_v[i] = (an.la_v[i] as Vector3).lerp(al_v[i], k2)
	cw_was = (an.C.basis.get_rotation_quaternion().inverse() * an.qc).normalized()
	cw_has = true


## Where in its course the free arm is: 0 as he presses, 1 thrown (it arrives after the trunk), 2 settled, 3 and 4 the beginning and the end of the top, 5 as the hand lets go, 6 as the wheels
## are down. It never goes back.
func _clock(an: RiderAnimator, dt: float) -> void:
	var holds: bool = an.grab_len > 0.0 and an.grab_w > 0.02
	if holds and (an.grab_len < ck_len or _name(an) != free_of):
		ck = 0.0 if free_of == "" or an.grab_len < ck_len else ck
		free_of = _name(an)
	ck_len = an.grab_len if holds else 0.0
	var lt: float = an.sim.land_t if an.sim.land_known else 9.0
	if free_of == "" or not free.has(free_of):
		free_k = 0.0
		return
	var to := ck
	if lt < hold_to:
		to = 5.0 + clampf((hold_to - lt) / 0.18, 0.0, 1.0)
	elif holds:
		var long := maxf(long_of(an), 0.30)
		var h := minf(1.0, long / 0.90)
		var t1 := 0.28 * h
		var t2 := 0.46 * h
		if an.grab_len < t2:
			to = an.grab_len / t1 if an.grab_len < t1 else 1.0 + (an.grab_len - t1) / (t2 - t1)
		else:
			var xs := [minf(0.38, t2 / long), 0.46, 0.70, 1.0]
			to = 5.0
			for j in 3:
				if an.hold_q <= float(xs[j + 1]):
					to = 2.0 + j + clampf((an.hold_q - float(xs[j])) / (float(xs[j + 1]) - float(xs[j])), 0.0, 1.0)
					break
	ck = clampf(maxf(to, ck), ck, ck + 11.0 * dt)
	# (let go of early, it is an arm like the other one again)
	var goal := smoothstep(0.03, 0.35, gb) if holds else (free_k if lt < 0.36 else 0.0)
	free_k = move_toward(free_k, goal, dt / (0.10 if goal > free_k else 0.25))


## The free arm answers the turn: it goes into it ahead of the shoulders, and is left behind by them when they have come round (the angle about the sky for a course's vector: out, up, forward; + takes
## it back. `src`: a regular's left arm or his right one).
func _arm_turns(src: int, q: float) -> float:
	var s := sin(TAU * clampf((q - 0.06) / 0.88, 0.0, 1.0)) * maxf(side_w, 0.0) * (1.0 if side == " bk" else -1.0)
	return -deg_to_rad(16.0) * s * (1.0 if src == 0 else -1.0)


func course_of(g: String, c: float) -> Array:
	var f: Array = free[g]
	var fs: Array = free[g + side] if side_w > 0.0 and free.has(g + side) else f
	var i := clampi(int(c), 0, 5)
	var k := c - i
	var r := []
	for j in 2:
		var e := lerpf(lerpf(f[i][2 * j], f[i + 1][2 * j], k), lerpf(fs[i][2 * j], fs[i + 1][2 * j], k), maxf(side_w, 0.0))
		var z := lerpf(lerpf(f[i][2 * j + 1], f[i + 1][2 * j + 1], k), lerpf(fs[i][2 * j + 1], fs[i + 1][2 * j + 1], k), maxf(side_w, 0.0))
		r.append(Vector3(cos(e) * cos(z), sin(e), cos(e) * sin(z)))
	return r


## A direction told as [out, up, forward] of a chest that stood upright, for the chest as it lies (chest space, x outward).
static func _under_sky(an: RiderAnimator, d: Vector3, i: int) -> Vector3:
	var sg := 1.0 if i == 0 else -1.0
	var inv: Quaternion = an.qc.inverse()
	var up := (inv * (an.Bq.inverse() * Vector3.UP)).normalized()
	var z := Vector3.BACK.slide(up)
	var x := Vector3.RIGHT.slide(up)
	if x.length() < 0.25 and z.length() < 0.25:
		return d
	# (whichever of the two says it better: across the shoulders, or the way the chest faces)
	z = (z if z.length() > x.length() else x.cross(up)).normalized()
	x = up.cross(z)
	var v := x * (d.x * sg) + up * d.y + z * d.z
	return Vector3(v.x * sg, v.y, v.z).normalized()


## The shoulder of the hand `who` comes to where its arm gets to `at`: trunk over, hips a little. [hips, hips' turn, chest's turn]
static func _to_rail(an: RiderAnimator, hd: Vector3, qh_: Quaternion, qc_: Quaternion, at: Vector3, who: int, room: float) -> Array:
	var full: float = float(an.rig.len_ua[who]) + float(an.rig.len_la[who]) + 0.06
	var hips := hd
	var a := qh_
	var b := qc_
	var gone := 0.0
	for i in 14:
		var sp: Vector3 = an.rig.shoulder(hips, a, b, who)
		var dv := at - sp
		var need := dv.length() - full * ARM_SHARE
		if need < 0.001:
			break
		var arm := sp - hips
		var ax := arm.cross(dv)
		if ax.length() > 1e-4:
			var ang := clampf(need / maxf(arm.length(), 0.2) * 0.9, 0.0, 0.13)
			b = (Quaternion(ax.normalized(), ang) * b).normalized()
			a = (Quaternion(ax.normalized(), ang * 0.40) * a).normalized()
		var go := minf(need * 0.30, room - gone)
		gone += go
		hips += dv.normalized() * go
	return [hips, a, b]


## With the trunk as it is now (springs, walls and knees have had their say): what the shoulder is still short of. Once the hand is as good as there it is there.
func reach(an: RiderAnimator, hd: Vector3, qh_: Quaternion, qc_: Quaternion) -> Array:
	if w <= 0.01 or an.grab_w <= 0.02:
		let_at = -1.0
		go_on = false
		return [hd, qh_, qc_]
	# (no way round a knee: what is in the way gives way)
	an.rig.reach_t[an.grab_hand] = RiderRig.REACH
	var r := _to_rail(an, hd, qh_, qc_, an.C * (an.board_local * an.grab_point), an.grab_hand, 0.16)
	# (a hand that lets go does not take him after the board, which goes down to the wall: what he had gone over for it he comes back from in his own time)
	var lets: bool = an.sim.land_known and an.sim.land_t < hold_to or not (an.sim.grab_id != "" or an.grab_kept)
	if lets:
		if let_at < 0.0:
			return [hd, qh_, qc_]
		var b := w * (1.0 - smoothstep(0.0, 0.18, an.t - let_at))
		return [hd + let_h * b, (qh_ * Quaternion.IDENTITY.slerp(let_qh, b)).normalized(), (qc_ * Quaternion.IDENTITY.slerp(let_qc, b)).normalized()]
	var k: float = w * smoothstep(0.24, 1.0, an.grab_w)
	# (for the last of it nobody goes over further than that: the board comes to the hand, see settle)
	var sky: Vector3 = (an.Bq.inverse() * Vector3.UP).normalized()
	var c: Vector3 = (r[2] as Quaternion) * Vector3.UP
	var a := c.angle_to(sky)
	if a > REACH_MOST and a < 3.1:
		r[2] = (RiderRig._arc(c, SkaterSim._turn(c, sky, (a - REACH_MOST) / a)) * (r[2] as Quaternion)).normalized()
	let_at = an.t
	# (how far he goes over for it: as fast as the hand goes there, and no faster than a trunk is thrown)
	let_h = _goes(0, ((r[0] as Vector3) - hd) * k, GOES_H, an._dt)
	let_qh = _turn_of(_goes(1, RiderAnimator._log((qh_.inverse() * (r[1] as Quaternion)).normalized()) * k, GOES_Q, an._dt))
	let_qc = _turn_of(_goes(2, RiderAnimator._log((qc_.inverse() * (r[2] as Quaternion)).normalized()) * k, GOES_Q, an._dt))
	go_on = true
	return [hd + let_h, (qh_ * let_qh).normalized(), (qc_ * let_qc).normalized()]


const GOES_H := 70.0                   # m/s2: what he goes over by for a board that is far from his hand is not begun or ended faster than that (hips) ...
const GOES_Q := 125.0                  # rad/s2: ... and that (pelvis and chest)
var go_on := false
var go_to := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]      # hips (m), pelvis, chest (rad): where it goes to, where it is and how fast, and how far that is from where it goes to
var go_x := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var go_v := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var go_off := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var go_offv := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


static func _turn_of(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion(v / a, a) if a > 1e-6 else Quaternion.IDENTITY


## Where it is told, unless its way would be bent by more than that: then it comes there behind it.
func _goes(i: int, to: Vector3, most: float, dt: float) -> Vector3:
	if not go_on or dt <= 0.0 or dt > 0.1:
		go_to[i] = to
		go_x[i] = to
		go_v[i] = Vector3.ZERO
		go_off[i] = Vector3.ZERO
		go_offv[i] = Vector3.ZERO
		return to
	var e := RiderRig._ease_to(go_off[i], go_offv[i], Vector3.ZERO, 0.035, dt, most)
	go_off[i] = e[0]
	go_offv[i] = e[1]
	var x: Vector3 = to + go_off[i]
	var by := x - ((go_x[i] as Vector3) + (go_v[i] as Vector3) * dt)
	if by.length() > most * dt * dt:
		x += by.limit_length(most * dt * dt) - by
		go_off[i] = x - to
		go_offv[i] = (x - (go_x[i] as Vector3) - to + (go_to[i] as Vector3)) / dt
	go_v[i] = (x - (go_x[i] as Vector3)) / dt
	go_x[i] = x
	go_to[i] = to
	return x


## What the palm is still short of when all is solved, the board comes to it: the legs bring it.
func settle(an: RiderAnimator, dt: float) -> void:
	if w <= 0.01 or an.grab_w < 0.5 or not (an.sim.grab_id != "" or an.grab_kept):
		pull *= exp(-dt / 0.05)
		return
	var who: int = an.grab_hand
	var lo: Vector3 = (an.rig.g[RiderRig.LLA if who == 0 else RiderRig.RLA] as Transform3D).origin
	var ha: Vector3 = (an.rig.g[RiderRig.LH if who == 0 else RiderRig.RH] as Transform3D).origin
	var tip := ha + (ha - lo).normalized() * 0.06
	var at: Vector3 = an.C * (an.board_local * an.grab_point)
	var e: Vector3 = an.C.basis.inverse() * (tip - at)
	# (as far as there is leg left to fold: past that the hips would go up with the board, and the shoulder with them)
	var room := smoothstep(0.02, 0.10, an.leg_spare)
	var step_ := e * ((1.0 - exp(-dt / 0.035)) * w * smoothstep(0.80, 1.0, an.grab_w) * room)
	# (on his way out of it the board goes back as soon as the hand gets there by itself: kept up, the knee was in his chest)
	pull = (pull * exp(-dt / lerpf(0.10, lerpf(0.80, 0.22, shape(an).y), room)) + step_).limit_length(PULL_MOST)


# --- the way down of any other air that lasts half a second --------------------------------------------------------------------------------------------------------------------------

## ... and the arm that held the board: where it is a third of a second before the wheels and as they touch, upper arm and forearm (out, up, forward under the sky).
const OUT_OF := {
	"indy": [Vector3(0.78, -0.36, -0.52), Vector3(0.64, -0.72, -0.26), Vector3(0.84, -0.20, -0.36), Vector3(0.74, -0.56, 0.24)],
	"melon": [Vector3(0.80, -0.26, 0.54), Vector3(0.66, -0.64, 0.40), Vector3(0.70, 0.10, 0.70), Vector3(0.46, -0.34, 0.82)],
	"method": [Vector3(0.70, 0.06, 0.71), Vector3(0.64, -0.58, 0.50), Vector3(0.34, 0.30, 0.89), Vector3(0.30, -0.18, 0.94)],
	"stale": [Vector3(0.52, -0.68, -0.50), Vector3(0.48, -0.85, -0.20), Vector3(0.42, -0.80, 0.40), Vector3(0.38, -0.78, 0.48)],
	"tail": [Vector3(0.80, 0.14, -0.58), Vector3(0.82, -0.36, -0.42), Vector3(0.88, 0.12, -0.46), Vector3(0.92, -0.06, -0.36)],
	"nose": [Vector3(0.72, -0.20, 0.66), Vector3(0.64, -0.66, 0.40), Vector3(0.58, -0.10, 0.80), Vector3(0.50, -0.46, 0.73)],
	"mute": [Vector3(0.66, -0.40, 0.64), Vector3(0.64, -0.70, 0.32), Vector3(0.30, -0.10, 0.95), Vector3(0.34, -0.40, 0.85)],
	"crail": [Vector3(0.80, -0.20, -0.40), Vector3(0.70, -0.66, -0.20), Vector3(0.70, 0.20, -0.20), Vector3(0.80, -0.40, 0.10)],
	"lien": [Vector3(0.78, -0.10, 0.50), Vector3(0.66, -0.62, 0.42), Vector3(0.80, 0.20, 0.50), Vector3(0.60, -0.30, 0.74)],
}
const DOWN_HI_U := [Vector3(0.78, -0.32, 0.54), Vector3(0.66, -0.66, 0.40)]      # the higher arm, [a quarter of a second before the wheels, as they touch]: out, up, forward under the sky
const DOWN_HI_L := [Vector3(0.36, 0.74, 0.58), Vector3(0.48, -0.16, 0.86)]
const DOWN_LO_U := [Vector3(0.76, -0.66, -0.10), Vector3(0.60, -0.82, -0.06)]
const DOWN_LO_L := [Vector3(0.78, -0.30, 0.52), Vector3(0.62, -0.46, 0.62)]
const HANDS_HIGH := -0.08               # m over the shoulder: no higher is a hand that holds nothing (he lies over: what is out to a side is up then)
const WIDE := 0.60                     # how much of it is opened wide first, out of a big air: the higher arm, the lower one
const WIDE_HI_U := Vector3(0.95, 0.10, 0.22)
const WIDE_HI_L := Vector3(0.88, 0.30, 0.34)
const WIDE_LO_U := Vector3(0.92, -0.26, -0.24)
const WIDE_LO_L := Vector3(0.94, -0.04, 0.06)

var dw := 0.0
var life_was := [Vector3.ZERO, Vector3.ZERO]   # where his arms were under the sky, how fast they go there (rad/s), and how far the circle of each has been hurried on
var life_v := [9.0, 9.0]
var life_x := [0.0, 0.0]
var down_hi := -1                     # which arm (0 front, 1 back) comes down the higher one out of a big air: the one that did not hold
var d_hi := 0                          # which arm (0 front, 1 back) is the higher one
var du := [Vector3.ZERO, Vector3.ZERO]
var du_v := [Vector3.ZERO, Vector3.ZERO]
var dl := [Vector3.ZERO, Vector3.ZERO]
var dl_v := [Vector3.ZERO, Vector3.ZERO]

## Tracked people come down with one hand up at the height of the shoulder and over it, the other a third of a metre lower (tools/anim/way_down_people.py); ours had both hanging side by side.
func way_down(an: RiderAnimator, dt: float) -> void:
	var sim: SkaterSim = an.sim
	var goal := 0.0
	if sim.state == SkaterSim.S.AIR and not sim.vert_air and sim.land_known and not an._first:
		var TT := sim.air_t + maxf(sim.land_t, 0.0)
		goal = smoothstep(0.60, 0.67, TT) * smoothstep(0.56, 0.36, sim.land_t) * smoothstep(0.10, 0.24, sim.air_t) * (1.0 - an.grab_w) * (1.0 - an.fold_w) * (1.0 - an.come) * (1.0 - smoothstep(0.25, 0.75, an.flip_w))
		# (whoever still turns has his arms where the turn wants them)
		goal *= 1.0 - smoothstep(120.0, 260.0, absf(sim.spin_v))
		if not an.guess.is_empty() or an.wall_w > 0.05 or not an.walls.is_empty() or an.shell_near or not an.shell.is_empty() or not an.shell_arms.is_empty() or sim.land_n.y < 0.75:
			goal = 0.0
	if goal > 0.0 and dw < 0.01:
		d_hi = 0 if float(an.arm_d.y) >= 0.0 else 1
	dw = lerpf(dw, goal, 1.0 - exp(-dt / (0.030 if goal > dw else 0.025))) if sim.state == SkaterSim.S.AIR else 0.0
	if dw < 0.004:
		dw = 0.0
		return
	var late := smoothstep(0.27, 0.06, sim.land_t)
	for i in 2:
		var src := 0 if (i == 0) == (an.facing > 0.0) else 1
		var high := src == d_hi
		var U: Array = DOWN_HI_U if high else DOWN_LO_U
		var L: Array = DOWN_HI_L if high else DOWN_LO_L
		var q: float = an.t * 11.4 + 2.1 * src + 2.0 * float(an.arm_s[4 + src])
		var sz := 1.0 if high else 1.3
		var gu := (U[0] as Vector3).lerp(U[1], late) + Vector3(0.0, 0.24 * sin(q), 0.36 * cos(q)) * sz
		var gl := (L[0] as Vector3).lerp(L[1], late) + Vector3(0.0, 0.40 * sin(q - 0.9), 0.46 * cos(q - 0.9)) * sz
		gu = _under_sky(an, gu.normalized(), i)
		gl = _under_sky(an, gl.normalized(), i)
		if du[i] == Vector3.ZERO or dw < 0.02:
			du[i] = an.ua[i]
			dl[i] = an.la[i]
			du_v[i] = an.ua_v[i]
			dl_v[i] = an.la_v[i]
		var bend := gu.angle_to(gl)
		var least := 0.82 + 0.20 * sin(an.t * 8.9 + 2.4 * i)
		if bend < least:
			var ax := gu.cross(gl)
			if ax.length() < 0.06:
				ax = gu.cross(Vector3(0.1, 0.8, 0.6))
			gl = gu.rotated(ax.normalized(), least)
		var r := RiderAnimator.follow_v(du[i], du_v[i], gu, Vector3.ZERO, 0.078, dt, 170.0)
		du[i] = (r[0] as Vector3).normalized()
		du_v[i] = r[1]
		r = RiderAnimator.follow_v(dl[i], dl_v[i], gl, Vector3.ZERO, 0.086, dt, 210.0)
		dl[i] = (r[0] as Vector3).normalized()
		dl_v[i] = r[1]
		an.ua[i] = (an.ua[i] as Vector3).lerp(du[i], dw).normalized()
		an.la[i] = (an.la[i] as Vector3).lerp(dl[i], dw).normalized()
		an.ua_v[i] = (an.ua_v[i] as Vector3).lerp(du_v[i], dw)
		an.la_v[i] = (an.la_v[i] as Vector3).lerp(dl_v[i], dw)
