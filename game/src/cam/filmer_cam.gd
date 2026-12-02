class_name FilmerCam
extends Camera3D
## Follows behind him at a middle height (1.4 m over the ground, 3.1 m off, looking 6 degrees down: Ryan, Dec 1; `raised`), calmly, a little to one side,
## round by the side on a ramp so that lip, air and landing are in one picture. Never through a wall,
## never rolled, never faster than a hand can turn it, the whole skater and the landing kept in frame.

const RATE := 1.92               # fastest the picture turns, rad/s (110 degrees)
const STAND_RATE := 2.45          # where he stands and turns on the spot: as quick as he does (140 degrees a second)
const BACK_MOST := 4.0           # and when he has turned back on his way (229 degrees; the games reach 179 to 245)
const MOST := 4.2                # rad/s: and no quicker than that for anything (241 degrees)
const FOLLOW := 0.145             # how late into a turn: 0.3 s behind, as the games measured (0.28, 0.29)
const SIDE := 0.46               # how far round it goes in an air off a wall, in half turns
const LENS := 62.0
const WIDE := 88.0
const R := 0.15                  # room the lens needs around it
const CLEAR := 1.20              # ... and likes to have to either side, so that no wall fills a side of the picture
const BESIDE := 0.60
const FAN: Array[float] = [-2.62, -2.10, -1.57, -1.10, -0.70, -0.35, 0.0, 0.35, 0.70, 1.10, 1.57, 2.10, 2.62, PI]
const AHEAD_I := 6               # the place in FAN that is straight behind
const UPS: Array[float] = [0.0, 0.75, -0.55]
const TILT := 6.0                # rad/s: the quickest it is tilted to keep head and feet in
const LAG := 0.065               # s: what its own spring would leave it behind by
const LOOK_LAG := 0.079          # s: ... and what it looks at
const HEAVE := 168.0             # m/s2: how hard a lens is carried on (2.8 m/s more from one picture to the next, at sixty of them a second)
const STRIDE := 14.0             # m/s: no lens is carried faster than this
# over an edge between: nearer (so many times as far) or higher (m), the cheaper first. Nearer is a filmer who comes along; much higher is a crane.
const OVER_BY: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(1.0, 0.25), Vector2(0.8, 0.3), Vector2(1.0, 0.5), Vector2(0.8, 0.6), Vector2(0.62, 0.5), Vector2(0.55, 0.45), Vector2(0.62, 0.8), Vector2(0.48, 0.6), Vector2(0.8, 1.0),
	Vector2(0.48, 1.0), Vector2(0.62, 1.2), Vector2(0.38, 1.1), Vector2(0.48, 1.4), Vector2(0.8, 1.5), Vector2(0.38, 1.6), Vector2(0.48, 2.0), Vector2(0.8, 2.4)]
const PAN := 2.2                 # rad/s: the quickest the picture is panned,
const OFF := 0.17                # ... as long as that leaves him this near to where he should be in it
const OVER_T := 0.9
const OVER_MOST := 190             # questions: so many it asks about that in a picture,
const MOST_ASKED := 330            # ... and no other way to film him is tried in it when it has asked so many
const LOOKS_OVER := 0.70         # m: no taller than that it stands to see over an edge he is coming to; it comes nearer to it instead
const HOP := 0.23                # m from one picture to the next, when an edge has to be passed
const ROUND := 0.44              # rad: how far round to the open side of an edge he is on it is filmed from (25 degrees),
const HIP := 0.92                # m: ... how high over the ground there, a hand at the hip,
const ROOM := 1.20               # m: ... and how far ahead of him it looks: he has room to go into
const WHEN: Array[float] = [0.0, 0.14, 0.30, 0.52, 0.80]  # seconds ahead at which every way to film him is tried: where he will be, where the lens will be
const WORTH: Array[float] = [1.0, 1.0, 0.92, 0.75, 0.50]  # ... and how much each counts
const ROUND_IT: Array[Vector3] = [Vector3.DOWN, Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3(0.7071, 0, 0.7071), Vector3(0.7071, 0, -0.7071), Vector3(-0.7071, 0, 0.7071), Vector3(-0.7071, 0, -0.7071)]
const SWING_T := 0.22            # s: how soon the lens is (two thirds of it) where it wants to be
const DRAW_IN := 3.2             # m/s: as fast as that it comes nearer for something that will be in the way
const BLIND_W := 2.5             # ... the longer it does, the less it counts what is in the way of coming round
const JUMP_W := 0.5
const FURTHER := 0.8             # m: no further back than that for what else should be in the picture
const HEAD_TOP := 0.61           # of the half of the picture over its middle: no higher than that for the sake of what is under him
const ENOUGH := 2.6              # m: nearer than that he is drawn too large: it counts as something in the way
const HASTE := 170.0             # m/s2: as quickly as that speed for it is gathered
const BACK_OFF := 3.0            # m/s: ... and goes back again, as a man steps back
const BACK_ACC := 9.0            # m/s2: not from one picture to the next
const STANDS := 1.20             # m over his middle: as high as it goes for what it stands on
const TURN_SOON := 0.30          # s: which way he will be going then is the way the picture looks

var sim: SkaterSim
var high := false                # option: from above the head instead of from the hip
var keeps_mid := false           # he is in the middle of it (behind the title, where the words are beside him), not off it for what he comes to
var opt_far := 1.0               # options: so many times as far,
var opt_high := 0.0              # ... m higher,
var opt_lens := 0.0              # ... degrees wider,
var opt_sway := 1.0              # ... a hand that breathes, or none
# how he is filmed, standing and at LOOK_V1: further and from the chest, or nearer, lower and wider (what makes ground fly by)
# --- how high, how far, how steeply (Ryan, Dec 1: "I think if you look at the camera angles from Tony Hawk's Pro Skater, they're a little bit higher than ours. Ours looks a little bit low to the ground,
# which is difficult to kind of see where you're going", and of three heights: "take the middle height"). One number: 0 as low as it was until round 7, 1 1.1 m, 2 1.4 m, 3 1.8 m, 4 as Tony Hawk's (Ryan, Dec 1, 21:2x: "it's like almost nauseating how fast the camera angles move around. Can we look at like what Tony Hawk Pro Skater does", "it also feels like the camera angle is still very low")
var raised := 4.0:
	set(v):
		raised = v
		_raise()
# (slow, usual, fast: so far off, so high over his feet, the lens, what it looks at over them)
const RAISED: Array[Array] = [[3.22, 2.66, 2.31, 1.15, 0.82, 0.74, 61.0, 75.0, 84.0, 0.98, 0.86, 0.87], [2.90, 2.70, 2.60, 1.20, 1.10, 1.06, 66.0, 73.0, 78.0, 1.02, 0.97, 0.95],
	[3.20, 3.10, 3.05, 1.44, 1.40, 1.37, 61.3, 62.2, 66.5, 1.115, 1.09, 1.068], [3.65, 3.60, 3.60, 1.82, 1.80, 1.78, 56.0, 58.5, 62.0, 1.30, 1.29, 1.28],
	[4.20, 4.20, 4.20, 1.90, 1.90, 1.90, 54.0, 54.0, 55.0, 1.235, 1.235, 1.235]]
var look_v0 := 1.5
var look_v1 := 5.2
var look_d0 := 4.20
var look_d1 := 4.20
var look_h0 := 1.90
var look_h1 := 1.90
var look_f0 := 54.0
var look_f1 := 54.0
var look_a0 := 1.235              # m over his feet: what it looks at. Lower, he stands higher in the picture and more ground comes out under it
var look_a1 := 1.235
# ... and quicker still, from look_v2 to look_v3 (none of it while that is 0)
var look_v2 := 5.2
var look_v3 := 9.0
var look_d2 := 4.20
var look_h2 := 1.90
var look_f2 := 55.0
var look_a2 := 1.235
var soft_zone := 0.5             # m: so near to something it begins to slow down (0: not),
var soft_slows := 130.0          # m/s2: ... as quickly as that
var steep_from := 0.34           # rad: more steeply down than that it does not look at who rolls (0: not asked),
var steep_ease := 0.03           # s: (half of it made up for in so long)
var steep_lens := 10.0           # degrees: ... and the lens is so much wider for it
var steep_now := 0.0
var steep_feet0 := 0.55
var steep_feet := 0.88           # ... as long as his feet are that far over the lower edge, in halves of the picture under its middle
var look_balance := 0.80         # ... and on an edge or on two wheels
var balance_lens := 3.0           # degrees: ... so much wider (he is not larger for it)
var balance_in := 0.35            # s: ... in so long
var balances := 0.0
# --- fast (round 7: r10, "no real sense of speed: the camera stays far and level"): while he pushes, and rolling over five metres a second, it is lower, nearer and wider, so that the ground streams by
var speed_on := 0.0
var speed_v0 := 4.6              # m/s: rolling from here
var speed_v1 := 6.0              # ... to here
var speed_h := 0.60              # m over the ground
var speed_d := 0.85              # so near
var speed_fov := 5.0             # degrees wider
var speed_e := 1.0               # (so much of it while an edge is ahead: 0 nothing, 1 all)
var speed_in := 0.7              # s: in over so long
var speed_out := 0.5             # ... and back
var speed_wall := 0.2            # s: ... and where he goes up a wall
var speed_push := 1.0            # while he pushes as if he went so quickly already:
var speed_as := 7.5              # m/s
var speed_hold := 0.9            # s: ... and so long after it
var speed_look := 0.14            # m: ... looking so much lower, so that the ground has more of the picture
var speed_surge := 0.25          # (s: while he pushes it is so much behind)
var speed_all := 0.0             # (1: always, for a test)
var speed_l := 0.0
var speed_w := 0.0
var push_l := 0.0
var push_w := 0.0
var pushed := 9.0
var push_n := 0
var was_push := false
var speed_again := 1.2           # (s: again within so long)
var roll_large := 1.0          # rolling and pushing: so much larger by the lens (the ground streams by at 1.30 heights of the picture a second at 4.5 m/s: t62),
var roll_large_e := 1.0         # ... and where an edge is ahead
var roll_e := 0.0
var roll_l := 0.0
var roll_w := 0.0
# --- an edge, two wheels, for longer than a moment (round 6: "figure small, so trucks on the edge are not seen", "camera far behind"). Nearer and through a longer lens, no lower: lower
# "the top is a thin line, he seems to float on a wall's lip; the ledge ahead is gone" (rounds/06/cam_edge_judges). Off: size alone no panel has seen, and it takes the board out of the crop of the pairs in 0 -> 2 % of the manuals (cam_see)
var close_on := 0.0
var close_after := 0.4           # s: after so long
var close_in := 0.5              # s: in so long
var close_out := 0.5             # s: ... and back in so long
var close_d := 0.95              # ... so near,
var close_lens := 10.0            # degrees: ... so much narrower,
var close_room := 0.025           # (so much more of the height hat to hips may be)
var bends_t := 0.0
var balance_t := 0.0
var close_l := 0.0
var close_w := 0.0
var look_side := 0.0            # rad: how far to his chest side it is filmed from: far enough that the ground he will be on in a second is seen past him
var look_past := 0.0            # m: how far past him on that side it looks: he is off the middle, what he comes to is not behind him
var look_edge := 0.0             # (1) that side is the one the next edge along his way is on
var side_now := 0.22
# --- calm (Ryan, Dec 1: "the camera moves all around super fast and weird. Looked like it would be a little bit hard to follow him if I was actually playing that game")
var calm_tilt := 1.0             # in a hop, over a step, up a bank it does not look up and down after him: what it looks at rises as the lens does, he goes up and down in the picture (0: as it was),
var calm_up := 1.4             # m: ... so far,
var calm_down := 1.0            # ... and so far
var calm_ahead := 0.10           # (as steep as it looks down: so much for every metre)
var head_hop := 0.65             # (as HEAD_TOP, with the raised lens)
var feet_low := 0.59              # (in halves of the picture under its middle: 79.5 % of the way down)
var turn_most := 5.0              # rad/s: whatever else it is turned and tilted for, all together (4.8 degrees in a picture)
var turn_cuts := -1
var calm_w := 0.0
# --- it follows as Tony Hawk's cameras do: round after his way at (angle) / tau, no quicker than loose_cap. 63 percent of a turn in 17 pictures, 90 in 39 (research/measure_games.json: 16.9 and 39.0)
var loose := 1.0                 # (0: tight, as until n352)
var loose_tau := 0.09            # s: at four metres a second and more,
var loose_slow := 0.12           # s: ... at one
var loose_wait := 0.06           # s: ... after so long
var _goals: Array[float] = []
var loose_cap := 2.60            # rad/s: no quicker than that (86 degrees a second, as theirs in a hard carve),
var loose_far := 1.55            # ... and where it is far behind his way (89)
var loose_a := 0.45              # rad: ... from so far behind his way
var loose_b := 1.0               # rad: ... to so far
var loose_round := 2.0           # ... where he has turned right round (115)
var loose_out2 := 2.4
var leash0 := 0.22               # rad: ... so far behind his way it begins to turn as fast as he does,
var leash1 := 0.40               # ... so far it does (0: no leash)
var leash_most := 2.0            # rad/s: ... but no faster than that (a key or a stick turns him with 1.5 at most; what is quicker is a wall, or the beginning of a fall)
var goal_raw := 0.0
var goal_v := 0.0
var loose_out := 1.8             # ... out from behind something
var cover := 0.0
var cover_e := 0.0
var loose_soft := 0.08           # s: the rate begins and ends so softly
var loose_up := 0.40             # s: it rises and sinks after him in so long,
var roof_room := 0.45             # m: ... under a ceiling it is so far under it
var roof_least := 0.95            # m: ... but no lower than that over his feet
var roof_h := 9.0
var loose_in := 2.9              # m: as it goes right round him it is so near
var calm_off := 0.17             # rad: where he is not ridden with, he may be so far from where he is to be in it before it is turned quicker after him,
var calm_after := 0.045            # rad: ... so much more in a picture, at the most (0.06 and 0.09 until round 7: 5.5 and 6.6 degrees with what it is panned anyway),
var pan_most := 4.8              # rad/s: ... and then no quicker than that (5.4 until round 7)
var back_hop := 0.0              # (1: quick behind him again, however slowly he goes, if he has not hopped just now)
var side_keeps := 1.0             # (1) where no edge comes the lens stays on the side it is on, it does not step over to his chest side and back,
var side_gain := 0.20             # ... it steps over only for what is worth so much more from there,
var side_hold := 1.5              # s: ... and not again so soon
var side_most := 1.7             # ... no further than so many times as far as it usually is
var side_was := 0.0
var side_is := 0.0
var aside_soft := 0.12            # s: half of it in so long,
var aside_v := 0.0
var aside_rate := 1.8            # m/s: as slowly the lens steps aside
var edge_round := 0.0           # rad: how far round to the open side of an edge he is on,
var edge_corner := 0.50           # rad: ... where it goes round a corner: its pier is on the other side
var corner_w := 0.0
var corner_by := 0.0
var edge_soft := 0.25            # s: half of it in so long
var edge_high := 1.40            # m: ... and no lower over it than that
var edge_far := 10.0             # m: so far ahead is looked for it
var edge_wide := 0.28            # ... and so far to the side, for a metre ahead
var edge_rate := 4.0             # ... and so soon it is there
var room_quick := 0.12           # s: ... and that, when it comes nearer, in time (as he rides)
var in_time := 0.0
var roomy := 0.22                 # (0.23) hat to hips is no more of the height than that
# an air off a wall, as three judges asked for it (rounds/02/air_camera_judges/verdicts.md): from below, he rises through the picture, the lip stays in it
var air_low := 0.15              # m over the lip: so high the lens is until the peak,
var air_hips := 0.05             # ... and over where he comes down when he does
var air_back := 3.8             # m: so far off it goes as he goes up the wall (his head comes towards it there),
var air_far := 4.1               # m: ... in the air,
var air_more := 0.60             # ... and for every metre over one that he goes up, so much further
var air_lens_w := 82.0           # degrees: the lens as he goes up the wall,
var air_lens_0 := 41.0           # ... no narrower,
var air_lens_1 := 86.0           # ... no wider in the air
var air_from := 0.14             # his cap, in halves of the picture over its middle: as he leaves the lip,
var air_base := 0.76             # the lip, in halves of the picture under its middle: with an eighth of the picture under it, all the way
var air_foot := 0.86             # where he comes down, on the way down
var air_head := 0.61             # ... at the peak,
var air_to := 0.30               # ... and when he comes down
var air_turns := 0.25            # (it begins to go round with him a quarter of a second before the peak, slowly)
var air_ease := 0.5              # s: after such an air it comes back to turning as quickly as ever over so long,
var air_rate := 1.75              # rad/s: ... and no quicker than that until then
var air_after := 0.0             # (so much of it is left, 1 to 0)
var put_t := 0.0                 # s: so long yet it comes round calmly: he was put on his board where he lay, and nothing was cut
var put_tilt := 4.2              # rad/s: (he is put near it: no quicker than that it is tilted)
var put_rate := 2.15             # rad/s: ... no quicker than that (123 degrees a second)
var air_done := 0.60             # ... and is round when so much of the fall is over (the lens is a little later)
var air_in := 1.2                # m: under a ceiling it is so much further off
var air_in_up := 0.45            # ... and so much higher: it looks up at him less, he is before the wall and not before the dark of the roof
var air_roof := 0.0              # (0 to 1: there is one)
var air_aside := 0.0             # rad: so far to the side it goes as he rises, for a post not to stand behind him
var air_aside_most := 0.22
var air_fall := 0.30             # so much of the height he fills at the most, coming down
var air_round := 1.0             # so far round it can go as he comes down, in half turns
var air_close := 0.35            # m: so much nearer than usual it is as he comes down, and half a second after it
var air_late := 0.20             # (it comes nearer so much later in the fall,
var air_off := 0.0               # m: ... and so much less)
var air_up := 0.45               # an air of more than a metre (the same from low, and changed as three more judges asked for it: air_camera_judges_3): so much higher it is at the peak, m,
var air_up_more := 0.15          # ... and so much more as he begins to fall, or where he comes down over it at the peak already
var air_most := 9.0              # m: higher than that over the lip the lip goes out of the picture: he is not the smaller for it
var air_lip_0 := 0.76            # the lip at the peak, in halves of the picture under its middle: in one of a metre and a half,
var air_lip_1 := 0.80            # ... and of three, for him not to be too small in it
var air_cap_0 := 0.62            # his cap there, over its middle: in the one,
var air_cap_1 := 0.64            # ... and the other
var air_room0 := 0.62            # ... (in a small one)
var air_room := 0.63             # ... and never higher in it than that
var grow := 1.0                  # coming down in an air off a wall he grows evenly to what he is at the touch, the lens makes up for the rest (0: not asked),
var grow_to := 0.82              # ... which is so much of how large he is as he rides,
var grow_tall := 0.02            # ... in one of three metres so much less
var grow_from := 1.0             # s before the touch, at the most
var grow_end := 0.0              # (it is so large so long before it)
var grow_most := 0.67            # never quicker than that (logs a second: a quarter in 0.3 s is 0.744),
var grow_less := 0.80            # ... smaller than it was no quicker than that,
var grow_back := 0.10            # ... and right after it than that
var grow_soft := 0.012           # (so softly it begins)
var grow_at := 0.0               # how large he is (log), of that
var grow_on := false
var grow_down := 0.0             # s after the touch it still holds that
var lens_own := 60.0             # degrees: the lens without that
var tip_from := 0.9              # s before he comes down it begins to turn down,
var tip_rate := 0.244            # rad/s: as quickly as that (14 degrees),
var tip_back := 0.30             # ... and back again
var tip_most := 0.209            # rad: no further than that (12 degrees),
var tip_foot := 0.92             # for the foot of the wall to be so far down in the picture, in halves of it,
var tip_cap := 0.62              # ... as long as his cap is no higher than that
var tip_cap0 := 0.63             # ... and until seven tenths of a second before it, than that
var air_tip := 0.0
var foot_at := Vector3.ZERO
var foot_of := Vector3.INF
var air_crop := 0.0               # coming down, in the last of it,
var air_hold := 76.0             # (no wider than that it is held)
var air_crop_t0 := 1.0           # s before he does:
var air_crop_t1 := 0.60
var air_crop_y := 0.50           # (the lens is so wide)
var air_crop_wall := 0.50        # (it is tilted as far as that)
var air_wall := 0.64             # where he comes down, two fifths of the fall on
var air_over_deck := 0.0         # (0 to 1: it is, coming round, over ground higher than where he comes down)
var air_hall := false            # (in the turbine hall: what is behind him there, _lit)
var air_lit := 1.6               # ... and what that is worth
var air_over := 0.0              # (0 to 1: it is not the wall he left)
var air_far_up := 0.45           # m: ... and so much further off than a small one, for a longer lens,
var air_more_up := 0.95          # ... and that for every metre over one
# --- over the lip (round 6): a big air off a wall is not filmed from the bowl any more. The lens goes up with him, over him, and looks down on him, on the lip and on the wall he comes back to
var crest_on := 1.0              # (0: from below, as rounds 2 to 5's judges had it)
var crest_from := 0.75           # m over the lip: in an air that will be higher than that a little,
var crest_all := 1.15            # ... and all of it
var crest_d := 2.9              # m: so far off, level
var crest_up := 0.25             # m over his middle: so high the lens is at the peak,
var crest_down := 0.40           # ... and when he comes down
var crest_wall := 0.70           # m: ... over his middle on the wall already, when he will fly
var crest_by := 1.0             # (all of it when so much of the rise is over)
var crest_size := 0.36           # so much of the picture he is, cap to board
var crest_size_down := 0.31      # (... as he comes down: he is not to shrink after it)
var crest_cap := 0.60            # his cap, in halves of the picture over its middle,
var crest_cap_wall := 0.30       # (... on the wall, as he goes up it,
var crest_cap_down := 0.40       # (... and when he comes down)
var crest_lip := 0.82            # ... the lip no further under it than that,
var crest_land := 0.84           # ... nor where he comes down
var crest_lens := 74.0           # degrees: the lens on the wall
var crest_lo := 62.0             # degrees: the lens no narrower,
var crest_hi := 82.0             # ... nor wider
var crest_rate := 3.0            # (so quickly it comes, at the most, a second)
var crest_back := 0.75            # (... and goes, when he is down)
var crest_roof := INF             # (no higher than that: a ceiling)
var crest_v := 0.0               # m/s: so quickly he will leave the lip
var crest_round := 0.10         # (it begins to go round with him when so much of the rise is over)
var crest_at := 0.0              # so much of the rise is over
var crest_over_d := 4.2           # m: where he comes down somewhere else than on the wall he left: so far off
var crest_over_up := 0.0         # m over his middle,
var crest_over_goes := 0.30       # ... and only so much of the way round before he is down: the wall he left is to stay in the picture
var crest_keep := 0.86            # (the lip, in halves of the picture under its middle, while the tilt is not there yet
var crest_keep_lens := 76.0       # ... no wider than that for it)
var crest_here := 0.0             # 1: under a roof
var crest_flew := false
var crest_y0 := 0.0
var crest_rise := 1.0             # (it is up there when so much of his rise is over, and begins slowly: his is quick at once)
var crest_lag := 0.15              # ... (0: as quickly as he)
var crest_sink := 6.2            # m/s: no quicker than that it comes down
var crest_sunk := INF
var crest_late := 0.0             # m: so much higher it is for it
var crest_edge := Vector3.INF     # the lip under him, or where it ends
var seek_after := 0.25            # s: so long may he lie (or stand) behind something
var seek_rate := 1.9             # rad/s: ... and as quickly as that it goes round to where he is seen
var seek_on := 0.0
var seek_wait := 0.0
var seek_yaw := 0.0
var seek_up := 0.0
var seek_d := 2.5
var lost_t := 0.0
var crest_to := 0.0
var crest_in := 0.0
var crest_tilt := 30.0            # degrees a second: no quicker than that it tilts
var crest_pitch := 0.0
var crest_quick := 0.40          # s: as quickly as that it is framed so
var crest_soft := 0.075           # s: as softly as that it tilts
var air_least := 2.35           # m: no nearer than that in an air off a wall
var crest_l := 0.0
var crest_w := 0.0               # so much of that it is now
var air_on := 0.0                # so much of that it is now (0 to 1)
var air_y0 := 0.14               # where his cap was when he left
var air_yaw := 0.0               # which way it looked
var air_pitch := 0.0             # how far up the picture looks, for an air
var air_pitch_v := 0.0
var air_floor := 0.0             # (where the wall begins)
var air_big := 0.0               # (0 to 1: a second long and more)
var air_top := 0.0               # how high he will have been over the lip
var vert_w := 0.0
var side_up := 0.30              # half turns round, as he goes up fast
var side_more := 0.12             # half turns further round, coming down from an air
var wall_back := 0.5             # ... and to come back the way it came costs that
# he rides, and somebody steers him: the picture looks the way he goes and nowhere else (Ryan, Nov 29: "when you're trying to turn right, sometimes the camera turns the opposite
# direction"; tests/cam_pilot.gd). It does not look from the side, and is not turned for what stands there. The lens behind him is another thing than the picture: it follows in its own
# time and steps aside for a post or a wall; he is off the middle for that. (0: as it was until m48)
var ride_plain := 1.0
var ride_half := 0.05            # s: half of a turn of his the picture makes up for in so long,
var ride_lip := 0.14              # ... and up a wall whose lip he will leave
var ride_late := 0.02            # s: in a turn that lasts it is so much further behind him,
var ride_late_in := 0.20         # ... (one that has lasted so long)
var ride_late_out := 0.20        # ... and over again as soon
var ride_late_v := 3.0           # m/s: (slower than that not)
var ride_late_free := 0.0        # rad/s: (slower turns than that not)
var bent := 0.0
var ride_most := 2.20            # rad/s: ... no quicker than that (126 degrees a second),
var ride_more := 2.26            # ... or that, where he has turned quicker and is far off the middle of it
var ride_keep := 0.15            # s: what a stick forbids it forbids so long after it has been let go
var ride_fan := 0.0             # rad: so far round him the lens goes for what stands there, and no further (nearer, or higher)
var ride_step := 0.0            # m: so far to one side it steps (the one the next edge is seen from), and looks the same way as he goes: what he comes to is seen past him
var ride_calm := 0.20            # s: ... half of what is no turn of his is made up for in so long
var ride_hold := 0.61            # rad: against a stick that is held it turns only when it is further off his way than that (35 degrees),
var ride_back := 0.8             # rad/s: ... and then no quicker than that,
var ride_far := 2.2              # ... or that, where it is so far off it that he does not see where he goes (80 degrees)
var ride_up := 0.64              # ... on what is no steeper than that (its normal's height), and steeper where he will not fly
var rides := 0.0                 # (how much of it, 0 to 1: into and out of it in four tenths of a second)
var lip_will := 0.0              # (0 to 1: up this wall he will leave its lip)
var ride_slow := 2.1             # m/s: slower than that
var ride_least := 2.30           # m: with less room than that behind him
var ride_lens := 0.12            # s: half of a turn of his the lens makes up for in so long, behind the picture,
var ride_lens_on := 0.07         # ... and where he is steered,
var ride_mid := 0.008             # rad: ... as long as he is that near the middle of it
var ride_room := 1.3             # m: so much nearer it has to come where it goes round to, and it goes round as slowly as can be,
var ride_ease := 0.25            # ... so much of as quick as it would: the lens has to come nearer first (he is off the middle then, the picture is not slower)
var begun := 0.0                 # rad: ... and further off the middle in the first pictures, as far as that needs
var begin_t := 0.0               # s: for so long yet it goes no further round than it began
var begin_back := 0.2            # rad/s: as slowly he comes back to the middle
var begin_half := 0.9            # s: ... and comes behind him as soon as that is left of it
var begin_w := 0.0
var ride_fly := 0.80             # ... and up a wall that he will fly off: the picture is an air's from there
var land_for := 0.8              # s: after a landing from 0.8 m and more, until he rolls away, he is nearer to the middle of the picture:
var land_mid := 0.008             # ... as ride_mid,
var land_in := 0.38              # ... as ride_in
var land_out := 0.50             # ... and ride_out
var land_slow := 2.0            # s: and after an air off a wall it comes round no quicker than air_rate for so long
var land_ease := 0.3             # s: ... and begins as slowly as that
var down_t := 9.0
var came := 0.0
var came_t := 0.0
var air_peak := 0.0
var _was_air := false
var hip_side := 2.6              # rad: ... as far off at the most is the way he rolls off for it to go round him on that side (0: never)
var air_final := 9.9             # which way he will roll off where he comes down (9.9: not known)
var ride_lag := 1.8              # rad: ... as far is the lens off it
var ride_long := 2.75            # rad: the long way round him only where the short one is hardly shorter
var begin_lens := 86.0           # degrees: ... as wide as that is the lens until then, with him so far off the middle of it
var begin_soft := 0.12            # s: half of the way behind him in so long,
var begin_near := 2.7            # m: ... and no further off than that until it has come behind him
var begin_room := 1.4            # m: no nearer than that a run begins
var ride_in := 0.60              # of half the picture's width: further out than that and it goes after him, whatever is steered,
var ride_out := 0.72             # ... and further than that at any rate
var view := 0.0                  # which way the picture is to look
var view_v := 0.0
var view_half := 0.04
var ride_land := 0.0             # s: for so long yet it is just down from an air off a wall
var ride_round := false           # (he has come round to go the other way: it is on its way round him)
var rode := 0.0                  # s: for so long yet it is just out of it
var ride_now := false            # (he does)
var tie := 0.0                   # rad: the picture is turned so far from looking at him
var aside := 0.0                 # m: so far to the right it has stepped
var stick := 0.0                 # what is held of the stick: right +
var stick_was := 0.0
var stick_t := 0.0
var wall_from := 0.70            # on a wall steeper than that (its normal's height),
var wall_rate := 1.5             # rad/s: on a wall and over it it turns no quicker than that
var chest_rate := 0.5            # ... how soon from the other one when he has turned round on the board (all of it in 2 divided by this, s)
var surge := 0.12                # s: so much of what he has gained in the last third of a second it is behind: he is pushed away from
var weight := 1.0                # a filmer has knees: so many times what a landing, a push, a carve do to them (_weigh; 0 none)
var steady := 1.0                # what it looks at keeps up with him (1) or trails behind (0)
var swing_in := 0.3              # how much nearer it comes while it goes right round him: he comes back past it, so it is a step aside and a turn, not a run round a circle
var lead := 0.115                # s: how far ahead of itself his head is looked after when he goes up (what tilt_soft is behind by)
var lip_pull := 0.3             # how much of the way to the lip he left is looked to besides
var fair := 1.0                  # what stands between now is no reason for another way: every way begins where the lens is
var drop_slow := 0.13            # s: ... and so slowly it comes down after him
var drop_dist := 4.2              # m: over a drop it comes no nearer than that
var drop_down := 0.18             # m: before a drop it looks so much lower, for every metre of it
var drop_high := 0.85             # m: where he drops in it stands no taller than that on the deck (else it looks steeply down at him)
var drop_near := 2.5             # m: ... and so near,
var drop_lift := 0.70            # m: so much taller it stands then, to see his board over the coping
var look_most := 0.58            # rad: no further to the side than that for an edge
var look_him := 0.42             # m: so wide to either side he stands before things (half of that near his feet),
var edge_room := 0.12            # (so dear it is to have a wall right beside the lens)
var edge_stay := 0.10            # ... and so dear (for a radian) it is to go elsewhere than where it is
var edge_in := 99.0              # m: so far ahead the next edge along his way begins,
var edge_at := 0.0               # ... and so far to the right of it
var edge_pts := PackedVector3Array()   # what is along his way of edges: ahead, to the right, how much it counts
var no_side := 0.0              # (there is no room for a filmer on that side,
var no_side_t := 0.0             # ... for so long yet)
var side_by := 0.22              # rad: ... as far as that to the side
var edge_t := 0.0                # s: for so long it has not been looked for, 
var side_for := 0.0              # ... the side it is filmed from for its sake (0: none), for so long yet (s)
var side_t := 0.0
var on_wall := 0.0               # 1: he is on a wall, or over it
var edge_bends := false          # (it goes round a corner in the next 0.8 s)
var edge_then := Vector3.ZERO     # which way the edge he is on goes in three tenths of a second
var edge_ahead := 1.0            # on an edge what is ahead of him is looked for along the edge, round its corners
var legs_cut := 0.8              # the first picture after a fall, where everything hides his board: what it costs that it hides his knees
var way_back := 1.0              # ... and the way to behind him is the one to behind him
var wall_clear := 0.06           # riding a wall: so far before it is the point of him that it looks from for what comes between, at least
var in_drop := 0.0               # 0 to 1: he drops in (or rolls down the wall he dropped in on): the filmer stays up on the deck until he is out on the flat,
var drop_top := 0.0              # ... which is so high,
var drop_at := Vector3.ZERO      # ... its edge there,
var drop_out := Vector3.ZERO     # ... which way out from it over the wall
var drop_way := Vector3.ZERO     # ... and which way he went
var slow_sp := 0.0
var look_roll := 0.0040          # rad of lean for every m/s2 of a carve
var roll := 0.0
var roll_v := 0.0
var fall_high := 1.3            # m: ... so high over him
var foot_high := 1.0             # m: ... and on foot so high over the ground (0.15 more)
var fall_side := 1.0             # (1) who lies is filmed from beside
var fall_axis := Vector3.ZERO    # from his feet to his head, when he falls (told before update_fall)
var tube := Vector3.ZERO         # inside a pipe: which way it runs
var roof := 3.8                  # m: so far over his feet a pipe has its other side (0: not asked)
var tube_of := Callable()        # of any place: in which pipe is it, which way does that run
var room_of := Callable()         # ... and in what kind of a room a point is

var yaw := 0.0                   # which way it looks at him
var yaw_v := 0.0
var goal_yaw := 0.0              # ... and which way it would, with nothing in the way
var bias := 0.0                  # (so far it is off that)
var follow := FOLLOW             # s: half of a turn is made up for in so long
var back_most := 2.4         # ... quicker than that it does not come round behind him
var back_rate := BACK_MOST       # ... where he is slow: not so quickly (round 7: r09, "the camera swings half round")
var stands_soon := 1.0
var stands_less := 0.22          # m: over a low thing that would hide his legs it is lifted no more than that
var hopped := 9.0
var one_drop := 2.35             # m: popped off a drop of more than that
var one_rate := 1.5              # rad/s: ... it goes round no quicker than that,
var one_hold := 0.25             # s: ... stays there so long when he is down,
var one_back := 1.3              # s: ... and comes back over so long,
var one_walk := 0.45             # rad/s: no quicker than that
var one_turn := 0.0
var one_t := 0.0
var one_was := false
var back_flat := 2.0               # rad/s: slow (three metres a second, none at four and a half), on the level, not just off a bank: 126 degrees a second
var flat_t := 9.0
var flat_w := 0.0
var back_slow := 2.4             # rad/s: ... at a walking pace
var most_v := RATE               # rad/s: the quickest it comes round now
var chest := 1.0                 # which side of the skater the filmer rides on, eased
var ref_y := 0.0                 # height the filmer's feet are at
var ref_v := 0.0
var d_now := 2.3
var d_v := 0.0
var h_now := 1.0
var h_v := 0.0
var reach := 99.0                # how far back there is room
var look := Vector3.ZERO
var look_v := Vector3.ZERO
var eye := Vector3.ZERO
var eye_v := Vector3.ZERO
var lift := 0.0                  # raised (or lowered) to where there is room
var lift_v := 0.0
var body_s := Vector3.UP         # which way his middle is from his feet
var up_s := Vector3.UP           # which way the body stands, eased
var t := 0.0
var go_was := Vector3.ZERO       # m/s: how it went in the last picture
var eye_was := Vector3.ZERO
var legs_y := 0.0                # how far the board is up under him (m)
var carry := Vector3.ZERO        # his way over the ground, smoothed: the lens is carried along with it
var tilt_now := 0.0              # tilted to keep head and feet in the picture,
var tilt_soft := 0.0             # ... and to see in an air where it ends
var tilt_soft_v := 0.0
var orbit := 0                   # going round the side of a ramp: -1, +1, 0 not
var orbit_n := Vector3.ZERO
var went := 0                    # ... lately (for so long yet, s): down again it goes on that way round, not back
var went_t := 0.0
var way := 0                     # turning right round: which way it goes, -1, +1
var dropping := false            # coming down off a wall the camera was beside
var edge_w := 0.0                # how far it has come round for the edge he is on (0 to 1), and down
var edge_v := 0.0
var edge_side := 0               # ... on which side of him: +1 right. It stays there as long as he is on it
var low := 0.0                   # m: how much lower than rolling
var low_v := 0.0
var street_near := 0.0          # m: so much nearer at the pop and at the landing of a trick in the street,
var street_low := 0.0           # m: ... so much lower,
var street_lens := 0.0           # degrees: ... and so much wider
var street_v := 2.5              # m/s: ... of a pop that goes up as quick as that (0.32 m)
var street_w := 0.0
var street_v_is := 0.0
var street_t := 0.0
var along_from := 0.62             # along a wall steeper than that (its normal's height) the lens is so far to the open side,
var along_by := 0.42               # rad
var along_w := 0.0
var along_far := 3.1              # m
var bank_far := 4.2               # m: ... and no further off than that for it
var bank_up := 1.0                # (1: only where he goes up it, not where he goes along it)
var bank_back := 2.6             # m: up a bank that is so steep (1 a wall) it is so much further off
var rest_near := 0.36           # m: where he stands it comes so much nearer over two seconds,
var rest_low := 0.14             # m: ... and so much lower
var rest := 0.0
var dip := 0.0                   # m: so much lower the filmer is in his knees now
var dip_v := 0.0
var dip_go := 0.0                # m/s: how quick that was,
var heaved := 0.0                # ... and by how much the lens has been quickened in this picture
var knees := 0.0                 # m: by so much they want to give,
var crouch := 0.0                # ... and so far it goes down into a carve
var blind_e := 0.0               # blind, eased
var _vel_was := Vector3.ZERO
var _state_was := -1
var _push_was := -1.0
var _own_push := 9.0             # s since the filmer should have pushed too
var _head_a := 9.0               # how high his head was in the picture before
var _first := true
var _air_led := false
var edit_from := INF             # the way it looked before a cut after a fall: the next picture is taken from another side, so that it reads as a cut
var _short := PackedFloat32Array()   # how much of the way back is missing in every direction tried, -1 not known
var _turn := 0
var _asked := 0                  # questions there had been when this picture began
var _odd := false
var _met_at := -1.0              # m: how far from him what cuts the arm of the spot last asked for, -1 nothing
var _best := 0
var _tight := 0.0                # how long there has been no room, 0..1
var _p_head := Vector3.INF       # where the head and the chest are drawn
var _p_chest := Vector3.INF
var _was_down := false
var _cramped := 0.0
var cram_w := INF
var behind_room := 9.0             # m: straight behind him there is so much
var cut_wait := 0.6               # s: with no room at all where it is it comes nearer and goes round so long before it is a cut
var back_t := 0.0                # s: for so long yet he is just up again from where he lay: it goes there, it is not thrown
var drop := 0.0                  # how far down it goes just ahead of him, eased
var drop_v := 0.0
var rise := 0.0                  # how much higher the lens must be to see over the edge of it, eased
var rise_v := 0.0
var pan := 0.0                   # which way the picture looks
var pan_cuts := 0
var over_d := INF                # ... and how near it must come to see him over it
var over_is := 0.0               # how much taller it stands for that,
var over_t := 0.0                # s in which an edge he dropped off may still be between
var hid := 0                     # pictures in which nothing of him was seen, the lens on its way to where he is
var cuts := 0                    # how often there was no way but to cut
var way_p := PackedVector3Array()      # where his middle will be, at WHEN
var way_up := PackedVector3Array()     # ... which way up he is there
var way_turn := PackedFloat32Array()   # ... and by how much his way will have turned by then
var way_ref := PackedFloat32Array()    # ... how high the filmer's feet are then
var soon_v := Vector3.ZERO       # what his way will be in TURN_SOON
var bends := 0.0                 # rad/s: how fast his way turns
var reach_v := 0.0
var _soon_was := 99.0
var _free_t := 0.0               # s: for so long there has been nothing between
var stood := 0.0                 # m: how much higher it is for what it stands on,
var stood_v := 0.0
var high_at := 0.5               # m over and under the middle of him: what must be seen of him besides (less of both when he lies)
var low_at := 0.62
var low_out := 0.0               # ... and so far towards the lens: of somebody who lies, the near side is hidden first
var _way_t := 0.0
var pipe := 0                     # in a pipe: which way along it the picture looks
var _pipe_t := 0.0
var blind_t := 0.0               # s: for so long now
var blind := 0.0                 # 0 to 1: the picture looks elsewhere than he goes
var _head_was := 99.0
var _fell_was := Vector3.INF     # where the body that falls was in the last picture


func _ready() -> void:
	fov = LENS
	near = 0.06
	far = 1200.0


func _raise() -> void:
	var v: Array = RAISED[clampi(int(raised), 0, 4)]
	look_d0 = v[0]
	look_d1 = v[1]
	look_d2 = v[2]
	look_h0 = v[3]
	look_h1 = v[4]
	look_h2 = v[5]
	look_f0 = v[6]
	look_f1 = v[7]
	look_f2 = v[8]
	look_a0 = v[9]
	look_a1 = v[10]
	look_a2 = v[11]


func snap() -> void:
	_first = true
	legs_y = 0.0
	roll = 0.0
	roll_v = 0.0
	tilt_now = 0.0
	bends = 0.0
	_head_was = 99.0
	pipe = 0
	blind = 0.0
	blind_t = 0.0
	over_t = 0.0
	reach_v = 0.0
	_soon_was = 99.0
	_free_t = 0.0
	go_was = Vector3.ZERO
	back_t = 0.0
	went_t = 0.0
	air_on = 0.0
	air_after = 0.0
	air_big = 0.0
	_air_led = false
	in_drop = 0.0
	dip = 0.0
	dip_v = 0.0
	knees = 0.0
	crouch = 0.0
	seek_on = 0.0
	lost_t = 0.0
	_head_a = 9.0
	_goals.clear()
	_state_was = -1
	side_was = 0.0
	side_is = 0.0
	_forget()


static func _spring(x: float, v: float, goal: float, half: float, dt: float) -> Vector2:
	var y := 2.0 * 0.6931 / half
	var j0 := x - goal
	var j1 := v + j0 * y
	var e := exp(-y * dt)
	return Vector2(goal + (j0 + j1 * dt) * e, (v - j1 * y * dt) * e)


## He is behind something, and does not move: after four tenths of a second it looks for a place from which all of him is seen, the nearest to where it is, and goes there (the last critic of
## round 5, picture 323: "the skater is wholly hidden behind two drums ... wanted: the camera to come round").
func _seek(dt: float, at: Array, rests: bool) -> void:
	var n := 0
	for p: Vector3 in at:
		n += int(not sim.wq.ray(eye, p + (eye - p).normalized() * 0.12))
	lost_t = clampf(lost_t + (dt if n + 2 <= at.size() else -2.0 * dt), 0.0, 1.0)
	seek_on = maxf(seek_on - dt, 0.0) if n + 1 >= at.size() or not rests else seek_on
	seek_wait = maxf(seek_wait - dt, 0.0)
	if seek_after <= 0.0 or lost_t < seek_after or not rests or seek_wait > 0.0:
		return
	seek_wait = 0.3
	var mid: Vector3 = at[0]
	var least := INF
	for k in 24:
		var off := (0.26 * ((k + 1) / 2)) * (1.0 if k % 2 == 0 else -1.0)
		for up: float in [0.0, 0.5, 1.1]:
			for far: float in [2.5, 1.8]:
				var c := absf(off) + 0.5 * up + (0.25 if far < 2.0 else 0.0)
				if c >= least:
					continue
				var w := yaw + off
				var lens := mid + Vector3(-sin(w) * far, 0.75 + up, -cos(w) * far)
				if sim.wq.ray(mid, lens) or _lies(lens, 0.2):
					continue
				var gone := 0
				for p: Vector3 in at:
					gone += int(sim.wq.ray(lens, p + (lens - p).normalized() * 0.12))
					if gone > 1:
						break
				c += 0.4 * gone
				if gone <= 1 and c < least:
					least = c
					seek_yaw = wrapf(w, -PI, PI)
					seek_up = up
					seek_d = far
	if least < INF:
		seek_on = 1.2


## While the body is down: stay where the hands already were, let it slide through the frame, look at it.
func update_fall(dt: float, target: Vector3) -> void:
	t += dt
	_asked = sim.wq.queries
	high_at = 0.05
	low_at = 0.48
	low_out = 0.35
	blind = 0.0
	if not _was_down:
		_was_down = true
		var b := global_transform.basis
		yaw = atan2(-b.z.x, -b.z.z)
		yaw_v = 0.0
		goal_yaw = yaw
		way = 0
		var was_lift := lift
		var was_stood := stood
		_forget()
		lift = was_lift
		stood = was_stood
	var r := RiderAnimator.spring_v(look, look_v, target + Vector3.UP * 0.12, 0.09, dt)
	look = _dry(r[0], -0.1)
	look_v = r[1]
	up_s = _ease_up(up_s, Vector3.UP, 1.0 - exp(-dt / 0.1))
	# the way the hands look at it now
	var flat := Vector3(target.x - eye.x, 0, target.z - eye.z)
	if flat.length() > 0.5:
		goal_yaw = atan2(flat.x, flat.z)
	# (not over his feet: from beside him, as somebody walks round)
	var axis := Vector2(fall_axis.x, fall_axis.z)
	if fall_side > 0.0 and axis.length() > 0.8:
		var feet_way := atan2(axis.x, axis.y)          # from his feet to his head: looking that way is looking over his feet
		var off_feet := wrapf(goal_yaw - feet_way, -PI, PI)
		if absf(off_feet) < 1.05:
			var beside := feet_way + (signf(off_feet) if absf(off_feet) > 0.05 else 1.0) * 1.2
			# (not where something stands before him)
			var lens := target + Vector3(-sin(beside), 0, -cos(beside)) * 2.4 + Vector3.UP * 0.9
			var half := target - Vector3(sin(beside), 0, cos(beside)) * 0.2 + Vector3.UP * 0.15
			if seek_after <= 0.0 or not sim.wq.ray(half, lens) and not sim.wq.ray(half - Vector3.UP * 0.2, lens):
				goal_yaw = beside
	follow = 0.20
	most_v = RATE * 0.9
	# (on his feet again he is filmed as from the hip, not from over his head)
	var tall := 0.0
	if sim.wq.ray(target, target + Vector3.DOWN * 1.4):
		tall = clampf(target.y - sim.wq.hit_pos.y - 0.30, 0.0, 0.7)
	var sv := _spring(h_now, h_v, lerpf(fall_high, foot_high, tall / 0.7), 0.22, dt)
	h_now = sv.x
	h_v = sv.y
	# (who falls into water is filmed from above it)
	var low_ref := maxf(target.y - 0.15 - tall, _dry(Vector3(target.x, -999.0, target.z), 0.9).y)
	sv = _spring(ref_y, ref_v, low_ref, 0.12, dt)
	ref_y = sv.x
	ref_v = sv.y
	fov = lerpf(fov, LENS, 1.0 - exp(-dt / 0.5))
	var from := target + Vector3.UP * 0.18
	if sim.wq.ray(from, target + Vector3.UP * 0.55):
		from = target + Vector3.UP * 0.12
	else:
		from = target + Vector3.UP * 0.45
	# (he lies behind something: it comes round, calmly, to where he is seen)
	_seek(dt, [target + Vector3.UP * 0.12, target + fall_axis * 0.30 + Vector3.UP * 0.05, target + fall_axis * 0.50, target - fall_axis * 0.28 + Vector3.UP * 0.05, target - fall_axis * 0.50 + Vector3.UP * 0.1], (target - _fell_was).length() / maxf(dt, 0.001) < 1.0 if _fell_was != Vector3.INF else false)
	_foresee_fall(from, (target - _fell_was) / maxf(dt, 0.001) if _fell_was != Vector3.INF else Vector3.ZERO)
	_fell_was = target
	# an edge he has slid over: it comes over it to see him lie
	var want_d := clampf(flat.length(), 2.3, 3.0)
	var over := _over_him(h_now, want_d)
	if seek_on > 0.0:
		goal_yaw = seek_yaw
		most_v = minf(most_v, seek_rate)
		over = seek_up
		over_d = INF
		want_d = seek_d
	sv = _spring(rise, rise_v, over, 0.07 if seek_on <= 0.0 else 0.16, dt)
	rise = maxf(sv.x, 0.0)
	rise_v = sv.y
	sv = _spring(d_now, d_v, minf(want_d, over_d), 0.10 if over_d < INF else 0.18, dt)
	d_now = sv.x
	d_v = sv.y
	_settle(dt, from)
	global_position = eye + global_transform.basis * _hand()
	if look.distance_to(global_position) > 0.2:
		look_at(look, Vector3.UP)
	# (what it was tilted and leaned by as he fell goes out of the picture, it does not jump out; and the pan goes on from here when he is up again)
	var out := exp(-dt / 0.14)
	rides = 0.0
	tie *= out
	aside *= out
	if absf(tie) > 0.0005:
		global_rotate(Vector3.UP, tie)
	tilt_now *= out
	tilt_soft *= out
	tilt_soft_v = 0.0
	dip *= out
	dip_v = 0.0
	knees = 0.0
	# (off an edge he was low beside: he stands up for who lies)
	low *= exp(-dt / 0.2)
	low_v = 0.0
	edge_w *= out
	edge_v = 0.0
	if absf(tilt_now + tilt_soft) > 0.0005:
		rotate_object_local(Vector3.RIGHT, tilt_now + tilt_soft)
	var rv := _spring(roll, roll_v, 0.0, 0.16, dt)
	roll = rv.x
	roll_v = rv.y
	if absf(roll) > 0.0003:
		rotate_object_local(Vector3.FORWARD, -roll)
	var f := -global_transform.basis.z
	pan = atan2(f.x, f.z)
	pan_cuts = cuts
	_first = false


static func _ease_up(a: Vector3, b: Vector3, k: float) -> Vector3:
	var m := a.lerp(b, k)
	return m.normalized() if a.dot(b) > -0.9 and m.length() > 0.1 else b


## A hand, not a tripod.
func _hand() -> Vector3:
	return Vector3(sin(t * 2.3) + 0.5 * sin(t * 5.1), sin(t * 2.9 + 1.0) + 0.4 * sin(t * 6.7), 0.0) * 0.005 * opt_sway if opt_sway > 0.0 else Vector3.ZERO


## How high a lens may be for what is over it and over the way he goes (a passage, the undercroft): softly down in time, softly up after.
func _roof_over(dt: float) -> float:
	var low := 9.0
	for k in [0, 2, 3, 4]:
		if k >= way_p.size():
			break
		var mid: Vector3 = way_p[k] if k > 0 else sim.pos + sim.up * 0.85
		if sim.wq.ray(mid, mid + Vector3.UP * 2.4):
			low = minf(low, sim.wq.hit_pos.y - (mid.y - 0.85) - roof_room)
	if not _first and sim.wq.ray(eye, eye + Vector3.UP * 1.0):
		low = minf(low, sim.wq.hit_pos.y - (eye.y - h_now) - roof_room)
	low = maxf(low, roof_least)
	if _first:
		roof_h = low
	else:
		roof_h += (low - roof_h) * (1.0 - exp(-dt / (0.26 if low < roof_h else 0.7)))
	return roof_h


func _chest_side() -> float:
	return (-1.0 if sim.goofy else 1.0) * (-1.0 if sim.switched else 1.0)


## Does he stand (braked to a standstill)?
func _still() -> bool:
	return sim.state == SkaterSim.S.RIDE and "stands" in sim and bool(sim.get("stands"))


## Which way the picture should look.
func _goal_yaw(dt: float) -> float:
	var v := sim.vel
	var hv := Vector3(v.x, 0, v.z)
	var dir := Vector3(sim.fwd.x, 0, sim.fwd.z)
	dropping = orbit != 0 and sim.state == SkaterSim.S.RIDE and sim.up.y < 0.82 and v.y <= 0.6
	var sv := Vector3(soon_v.x, 0, soon_v.z)
	if in_drop > 0.5 and not _still():
		dir = drop_way
	elif _still():
		pass                     # he stands: where he faces, whatever he would roll to
	elif sim.state == SkaterSim.S.RIDE and orbit == 0 and sv.length() > 0.5 and (hv.length() < 1.2 or hv.dot(sv) < 0.0) and not (ride_plain > 0.0 and stick != 0.0 and hv.length() > 0.4):
		dir = sv.normalized()    # up a bank and all but at the end of it: which way he will roll then
	elif hv.length() > (1.2 if sim.state != SkaterSim.S.AIR else 0.3):
		# (in the air his way does not turn with the board: a slow hop, the board the other way round, is no reason to go right round him and back)
		dir = hv.normalized()
	elif dropping:
		dir = orbit_n            # off the wall again, whichever way the board points
	elif sim.state == SkaterSim.S.AIR and not sim.vert_air and ride_plain > 0.0 and not _first:
		# (a hop on the spot: he turns under it, the picture does not)
		dir = Vector3(sin(goal_yaw), 0, cos(goal_yaw))
	elif dir.length() > 0.05:
		dir = dir.normalized()
	else:
		dir = Vector3(sin(yaw), 0, cos(yaw))
	if tube != Vector3.ZERO:
		# in a pipe: along it, whichever way he goes, and the same way as long as he goes round and round
		orbit = 0
		var along := v.dot(tube)
		if pipe == 0:
			pipe = int(signf(along)) if absf(along) > 0.8 else (1 if tube.dot(Vector3(sin(yaw), 0, cos(yaw))) > 0.0 else -1)
		_pipe_t = _pipe_t + dt if along * pipe < -1.4 else 0.0
		if along * pipe < -2.8 or _pipe_t > 0.45:
			pipe = -pipe
			_pipe_t = 0.0
		return atan2(tube.x * pipe, tube.z * pipe)
	pipe = 0
	var climbing: bool = sim.state == SkaterSim.S.RIDE and sim.up.y < 0.82 and v.y > 0.6
	var flying: bool = sim.state == SkaterSim.S.AIR and sim.vert_air
	if climbing or flying:
		if orbit == 0:
			var n := Vector3(sim.up.x, 0, sim.up.z) if climbing else Vector3(sim.takeoff_up.x, 0, sim.takeoff_up.z)
			if n.length() > 0.1:
				orbit_n = n.normalized()
				orbit = _orbit_side()
		elif climbing:
			var n2 := Vector3(sim.up.x, 0, sim.up.z)
			if n2.length() > 0.2:
				orbit_n = orbit_n.lerp(n2.normalized(), 0.2).normalized()
	elif not dropping:
		orbit = 0
	if flying and orbit != 0:
		_goes_off()
	if orbit != 0 and not dropping:
		var amount := 0.0
		if flying:
			var v0 := maxf(sim.takeoff_vel.y, 0.5)
			var p := clampf(0.5 * (1.0 - v.y / v0), 0.0, 1.0)
			# no further than beside him: from over the deck the lip hides where he comes down
			amount = lerpf(0.22, SIDE, p * p * (3.0 - 2.0 * p))
			# (and on, on the way down: it has so much less to come round when he is down)
			amount += side_more * smoothstep(0.5, 1.0, p)
			amount = minf(amount, maxf(air_round, 0.22))
		else:
			amount = lerpf(0.42, side_up, clampf((v.y - 1.0) / 5.0, 0.0, 1.0)) * clampf((0.82 - sim.up.y) / 0.82, 0.0, 1.0) * clampf(v.y / maxf(v.length(), 0.1), 0.0, 1.0)
		if flying and air_final < 9.0:
			# (no further than behind the way he rolls off)
			amount = minf(amount, wrapf((air_final - atan2(-orbit_n.x, -orbit_n.z)) * orbit, 0.0, TAU) / PI)
		var beside := atan2(-orbit_n.x, -orbit_n.z) + orbit * PI * amount
		if climbing and ride_plain > 0.0:
			# (up a bank that he will only ride: behind him)
			var h := atan2(dir.x, dir.z)
			return h + wrapf(beside - h, -PI, PI) * lerpf(1.0, maxf(maxf(air_on, lip_will), clampf((ride_up + 0.11 - sim.up.y) / 0.25, 0.0, 1.0)), ride_plain)
		return beside
	if sim.state == SkaterSim.S.GRIND and edge_then != Vector3.ZERO and hv.length() > 1.2:
		dir = edge_then          # round the corner of an edge it begins to go as he comes to it
	var out := atan2(dir.x, dir.z)
	# (along a steep wall he is filmed from a little to the open side, as on an upright one: where it bends away the lens is not behind the bend)
	var side_n := Vector3(sim.up.x, 0, sim.up.z)
	var along: bool = sim.state == SkaterSim.S.RIDE and sim.up.y < along_from and side_n.length() > 0.3 and absf(v.y) < 0.25 * v.length() and hv.length() > 2.0 and in_drop <= 0.0
	along_w = move_toward(along_w, (signf(side_n.dot(dir.cross(Vector3.UP))) if absf(side_n.normalized().dot(dir.cross(Vector3.UP))) > 0.5 else 0.0) if along else 0.0, dt / 0.3) if not _first else 0.0
	out += along_by * along_w * (1.0 if sim.state == SkaterSim.S.RIDE else 0.0)
	if sim.state == SkaterSim.S.WALL:
		# on a wall the filmer rides on the open side of it
		var r := dir.cross(Vector3.UP)
		out += 0.30 * signf(sim.wall_n.dot(r))
	return out


## On an edge: how far round to its open side. A touch is not worth the walk, so it begins a moment after the wheels are on it.
func _on_edge(dt: float) -> void:
	var on: bool = sim.state == SkaterSim.S.GRIND and not sim.stall and tube == Vector3.ZERO
	if on and edge_side == 0:
		edge_side = -sim.grind_side
	var sv := _spring(edge_w, edge_v, smoothstep(0.05, 0.40, sim.grind_t) if on else 0.0, edge_soft if on else maxf(0.20, edge_soft), dt)
	edge_w = clampf(sv.x, 0.0, 1.0) if not _first else 0.0
	edge_v = sv.y if not _first else 0.0
	if not on and edge_w < 0.03:
		edge_side = 0


## ... and down to the hip of somebody who stands on the ground there, but not under the board.
func _down_to_it(dt: float, from: Vector3) -> void:
	var to := 0.0
	if edge_w > 0.02 and not high:
		var usual := ref_y + h_now + rise
		var at := _spot(from, 0.0, low)
		var ground := ref_y
		if sim.wq.ray(at + Vector3.UP * 0.2, at + Vector3.DOWN * 4.0):
			ground = sim.wq.hit_pos.y
		to = clampf(usual - maxf(ground + HIP, ref_y + (edge_high if raised > 0.0 else 0.06)), 0.0, 1.0) * edge_w
	var sv := _spring(low, low_v, to, 0.12 if to > low else 0.20, dt)
	low = clampf(sv.x, 0.0, 1.2) if not _first else 0.0
	low_v = sv.y if not _first else 0.0


func _orbit_side() -> int:
	var face := -orbit_n
	var r := face.cross(Vector3.UP)
	var lat := sim.vel.dot(r)
	var s := 1 if _chest_side() > 0.0 else -1
	if lat < -0.8:
		s = 1
	elif lat > 0.8:
		s = -1
	var from := sim.pos + Vector3.UP * 1.0 + orbit_n * 0.6
	var free := _ball(from, r * s * 3.0, 0.2)
	if free < 0.7 and _ball(from, r * -s * 3.0, 0.2) > free + 0.15:
		s = -s
	# (where it would have to stand up on something to film him as he comes down: the other side, if it is open there; so far round as it is)
	air_round = 1.0
	if sim.state == SkaterSim.S.RIDE:
		air_round = _open_round(s)
		if air_round < 0.5 and absf(lat) < 1.5:
			var other := _open_round(-s)
			if other > air_round + 0.15:
				air_round = other
				s = -s
	return s


## Which way he will roll off where he comes down: round a hip, over a spine it is another than the way he came, and it is nearer round on one side than on the other.
func _goes_off() -> void:
	air_final = 9.9
	if hip_side <= 0.0 or ride_plain <= 0.0 or not sim.land_known or air_on < 0.5:
		return
	var down := sqrt(maxf(sim.vel.y * sim.vel.y + 19.62 * (sim.pos.y - sim.land_pos.y), 1.0))
	var v := Vector3(sim.vel.x, -down, sim.vel.z)
	v -= sim.land_n * v.dot(sim.land_n)
	if Vector2(v.x, v.z).length() < 1.5:
		return
	air_final = atan2(v.x, v.z)
	# (until it begins to turn it can still go round him the other way)
	if _air_goes() > 0.0:
		return
	var off := wrapf(air_final - air_yaw, -PI, PI)
	var s := 1 if off > 0.0 else -1
	if absf(off) < hip_side and s != orbit:
		var r := _open_round(s)
		if r >= 0.3:
			orbit = s
			air_round = r


## How far round it can go on that side of a wall he goes up, in half turns, and stand no higher than he will come down.
func _open_round(s: int) -> float:
	for a: float in [0.56, 0.44, 0.34, 0.26]:
		var h := atan2(-orbit_n.x, -orbit_n.z) + s * PI * a
		var at := sim.pos - Vector3(sin(h), 0, cos(h)) * 5.2
		if not sim.wq.ray(at + Vector3.UP * 4.0, at + Vector3.DOWN * 1.0) or sim.wq.hit_pos.y < sim.pos.y + 0.8:
			return a
	return 0.2


## What is just over the edge ahead of him: how far down it goes (m), and how high over the ground he is on a lens must be to see where
## a jump off that edge ends. The edge is where the ground falls away quicker than a bank would; the jump is flown from there.
func _drop_ahead() -> Vector2:
	if sim.state == SkaterSim.S.AIR and _lands() and not sim.vert_air:
		# in the air it stays what it was until he has come half of the way
		var all := clampf(sim.takeoff_pos.y - sim.land_pos.y, 0.0, 4.0)
		var p := clampf(sim.air_t / maxf(sim.air_t + sim.land_t, 0.05), 0.0, 1.0)
		var far := Vector2(sim.land_pos.x - sim.takeoff_pos.x, sim.land_pos.z - sim.takeoff_pos.z).length()
		return Vector2(all, _over_edge(d_now, all, far)) * (1.0 - smoothstep(0.30, 0.80, p))
	if sim.state != SkaterSim.S.RIDE and sim.state != SkaterSim.S.GRIND or sim.up.y < 0.4:
		return Vector2.ZERO
	var sp := sim.vel.length()
	if sp < 1.5:
		return Vector2.ZERO
	# along the ground he is on, up a bank too, to where he would leave it
	var dir := sim.vel / sp
	# (with his legs loaded he may leave it here and now)
	var here := Vector2.ZERO
	if sim.loading and sim.state == SkaterSim.S.RIDE:
		here = _flown(sim.pos, sim.vel, sim.up, sp, 0.05)
	var n := sim.up
	var last := sim.pos
	var at := 0.0
	for k in 8:
		# a third of a second on from here, flown: is the ground further down than legs reach?
		var fly := last + dir * sp * 0.30 - Vector3.UP * 0.4415
		var from := last + n * 0.55
		var wall: bool = sim.wq.ray(from, fly + Vector3.UP * 0.35)
		if not wall and not sim.wq.ray(fly + Vector3.UP * 0.35, fly - Vector3.UP * 0.28):
			return _more(_flown(last, dir * sp, n, sp, at), here)
		if wall and sim.wq.hit_n.y < 0.4:
			return here
		var step := sp * 0.12
		if sim.wq.ray(from, from + dir * step):
			if sim.wq.hit_n.y < 0.4:
				return here
		elif not sim.wq.ray(from + dir * step, from + dir * step - n * (0.55 + 0.30 + 0.5 * step)) or sim.wq.hit_n.y < 0.4:
			return _more(_flown(last, dir * sp, n, sp, at), here)
		n = sim.wq.hit_n
		last = sim.wq.hit_pos
		dir = dir.slide(n).normalized()
		at += 0.12
	return here


func _more(a: Vector2, b: Vector2) -> Vector2:
	return Vector2(maxf(a.x, b.x), maxf(a.y, b.y))


## Off an edge at `last` that he comes to in `at` seconds: how deep it goes where he comes down, and how high a lens sees that.
func _flown(last: Vector3, v: Vector3, n: Vector3, sp: float, at: float) -> Vector2:
	var p := last + Vector3.UP * 0.12
	v += n * (2.6 if sim.loading else 1.0)
	var rise_v0 := maxf(v.y, 0.0)
	for i in 24:
		var q := p + v * 0.08 + Vector3(0, -4.905 * 0.0064, 0)
		if sim.wq.ray(p, q):
			p = sim.wq.hit_pos
			break
		p = q
		v.y -= 9.81 * 0.08
	var fall := last.y - p.y
	if fall < 0.6 or _wet(p):
		return Vector2.ZERO
	var off := Vector2(p.x - last.x, p.z - last.z).length()
	# (up a bank the lens is late)
	return Vector2(minf(fall, 4.0), _over_edge(d_now + minf(sp * at, sp * 0.4), fall, off) + rise_v0 * 0.10) * clampf((1.05 - at) / 0.45, 0.0, 1.0)


## From so far behind an edge: how high a lens must be to see over it what lies so deep and so far off.
func _over_edge(behind: float, deep: float, off: float) -> float:
	if deep < 0.6:
		return 0.0
	return (0.30 * (behind + off) + (deep - 0.25) * behind) / maxf(off, 0.6)


## How much higher, how much nearer than it would be the lens must be to see him over the edge he has dropped (or is dropping) off, now and in a moment.
func _over_him(stands: float, far_off: float, steps := 4) -> float:
	over_d = INF
	var back := Vector3(sin(yaw), 0, cos(yaw)) * far_off
	var least := INF
	var by := OVER_BY[0]
	var asked := sim.wq.queries
	for o: Vector2 in OVER_BY:
		if sim.wq.queries - asked > OVER_MOST:
			break
		var c := o.y * 0.80 + (1.0 - o.x) * 0.75
		for k in steps:
			if c >= least:
				break
			var p := way_p[k]
			var e := Vector3(p.x, way_ref[k] + stands + o.y, p.z) - back * o.x
			if sim.wq.ray(p, e):
				c += 1.3 * WORTH[k]
			elif sim.wq.ray(p - way_up[k] * low_at - back.normalized() * low_out, e):
				c += 0.4 * WORTH[k]
			elif sim.wq.ray(p, e + Vector3.DOWN * R + back.cross(Vector3.UP).normalized() * R * (0.0 if k == 0 else (1.0 if k == 1 else -1.0))):
				# (an edge close to him that the line only just passes would draw it in)
				c += 0.5 * WORTH[k]
		if c < least:
			least = c
			by = o
	if by.x < 1.0:
		over_d = by.x * far_off
	return by.y


## The edges along his way, as he rolls now: where they begin and the two and a half metres after that, the nearest of them counting most. A sixth of a second
## is soon enough for that.
func _next_edge(dt: float) -> void:
	edge_t += dt
	if edge_t < 0.16 and not _first:
		return
	edge_t = 0.0
	edge_in = 99.0
	edge_pts.clear()
	var best := 99.0
	var h := Vector3(soon_v.x, 0, soon_v.z) if sim.state == SkaterSim.S.RIDE and soon_v.length() > 1.5 else Vector3(sim.vel.x, 0, sim.vel.z)
	var flies: bool = sim.state == SkaterSim.S.AIR and _lands() and not sim.vert_air and sim.land_n.y > 0.9
	if sim.edges == null or h.length() < 1.5 or tube != Vector3.ZERO or not flies and (sim.state != SkaterSim.S.RIDE or sim.up.y < 0.94):
		return
	h = h.normalized()
	var r := h.cross(Vector3.UP)
	# (in the air: from where he comes down)
	var p := sim.land_pos if flies else (way_p[2] - way_up[2] * 0.85 if way_p.size() > 2 else sim.pos)
	var a := p + h * 1.0
	var b := p + h * edge_far
	var w := Vector3(3.0, 0, 3.0)
	var of := {}                     # poly -> [least score, points]
	for id in sim.edges.in_box(a.min(b) - w, a.max(b) + w):
		var poly: int = sim.edges.seg_poly[id]
		if sim.edges.polys[poly].length < 0.8:
			continue
		var s0 := sim.edges.seg_a[id] - p
		var s1 := sim.edges.seg_b[id] - p
		if s0.y > 1.3 and s1.y > 1.3 or s0.y < -1.2 and s1.y < -1.2:
			continue
		# in his own way: x ahead, l to the right; the piece of it that is in front of him and not far to the side
		var x0 := s0.dot(h)
		var x1 := s1.dot(h)
		var l0 := s0.dot(r)
		var l1 := s1.dot(r)
		var k := clampi(int(s0.distance_to(s1) / 0.35), 1, 32)
		for i in k + 1:
			var q := float(i) / k
			var x := lerpf(x0, x1, q)
			if x < 0.4 or x > edge_far:
				continue
			var l := lerpf(l0, l1, q)
			# (what he may turn to counts too)
			if absf(l) > 0.9 + x * edge_wide:
				continue
			if not of.has(poly):
				of[poly] = [99.0, PackedVector2Array(), 99.0]
			of[poly][1].append(Vector2(x, l))
			of[poly][0] = minf(of[poly][0], x + 0.8 * absf(l))
			of[poly][2] = minf(of[poly][2], x)
			if x + 0.8 * absf(l) < best and absf(l) <= 0.9 + x * 0.125:
				best = x + 0.8 * absf(l)
				edge_in = x
				edge_at = l
	# (the next one counts most, then what is nearest to his own line; all the others together less than it)
	var others := 0.0
	for poly: int in of:
		if of[poly][0] > best + 0.01:
			others += 0.8 * exp(-maxf(of[poly][0] - minf(best, 3.0), 0.0) / 8.0)
	for poly: int in of:
		var o: Array = of[poly]
		var pts: PackedVector2Array = o[1]
		var n := 0
		for q in pts:
			n += int(q.x <= o[2] + 2.5)
		var counts := 1.0 if o[0] <= best + 0.01 else 0.8 * exp(-maxf(o[0] - minf(best, 3.0), 0.0) / 8.0) * minf(1.0, 1.0 / others)
		for q in pts:
			if q.x <= o[2] + 2.5:
				edge_pts.append(Vector3(q.x, q.y, counts / n))
	if not edge_pts.is_empty():
		_side_for_edges(p, h, r)


## From which side, and how far to it, most of the edges along his way is seen past him.
func _side_for_edges(p: Vector3, h: Vector3, r: Vector3) -> void:
	var now := side_now * sin(chest * PI * 0.5)
	var own := _chest_side()
	var least := INF
	var stays := INF
	var stays_by := look_side
	var to_for := side_for
	var to_by := side_by
	var d := clampf(d_now, 1.6, 3.4)
	var off_it: float = FAN[_best % FAN.size()]
	if side_t > 0.0 and off_it * side_for < -0.2:
		no_side = side_for
		no_side_t = 2.0
	for k in 8:
		var s := own if k < 4 else -own
		var w := s * lerpf(look_side, look_most, (k % 4) / 3.0)
		var lens := Vector2(-d * cos(w), d * sin(w))
		var c := edge_stay * absf(w - now) + 0.06 * absf(w) + (1.2 if no_side_t > 0.0 and s == no_side else 0.0)
		# (he is to be seen from there too: not a planter between, whose edge it would show)
		for ahead: float in [0.0, 1.6]:
			var feet := p + h * ahead
			var eye_then := feet + h * lens.x + r * lens.y + Vector3.UP * (h_now + 0.05)
			if sim.wq.ray(feet + Vector3.UP * 0.85, eye_then):
				c += 0.35
			elif sim.wq.ray(feet + Vector3.UP * 0.28, eye_then):
				c += 0.20
			# (nor a wall or a block close beside the lens, that would fill a side of the picture)
			for o: Vector3 in [Vector3.ZERO, h * 0.7 - Vector3.UP * 0.5]:
				var beside := r * s * 0.9 + o
				if sim.wq.ray(eye_then, eye_then + beside):
					c += edge_room * (1.0 - sim.wq.hit_pos.distance_to(eye_then) / beside.length())
		for q in edge_pts:
			var off := absf(atan2(q.y - lens.y, q.x - lens.x) + w)
			var wide := (look_him if q.x > 2.0 else lerpf(look_him * 0.65, look_him, q.x * 0.5)) / d
			c += q.z * smoothstep(wide + 0.035, wide - 0.015, off)
		if s == side_was and c < stays:
			stays = c
			stays_by = absf(w)
		if c < least:
			least = c
			to_for = s
			to_by = absf(w)
	# (from one side to the other for what is worth it, and not again at once)
	if side_gain > 0.0 and not _first and side_was != 0.0 and to_for != side_was:
		if stays - least < side_gain or side_is > 0.0:
			to_for = side_was
			to_by = stays_by
		else:
			side_is = side_hold
	side_for = to_for
	side_by = to_by
	side_t = 1.0


## He tips in over a coping: up he stands from now on where the filmer is, not where his wheels are.
func _drops_in(dt: float, target: Vector3) -> void:
	if sim.drop_t >= 0.0 and sim.state == SkaterSim.S.RIDE:
		if in_drop <= 0.0:
			drop_top = target.y
			drop_at = target
			drop_out = Vector3(sim.drop_u.x, 0, sim.drop_u.z).normalized()
			var h := Vector3(sim.vel.x, 0, sim.vel.z)
			drop_way = h.normalized() if h.length() > 0.2 and h.dot(drop_out) > 0.0 else drop_out
		in_drop = 1.0
	elif in_drop > 0.0 and (sim.state != SkaterSim.S.RIDE or sim.up.y > 0.80 or sim.vel.y > 0.4 or _first):
		in_drop = move_toward(in_drop, 0.0, dt / 0.35)


## How far somebody who stands there is upright, for the place of the lens: beside him on a wall, over him on the ground.
func _stands_up(u: Vector3) -> float:
	return maxf(clampf(u.y, 0.0, 1.0), in_drop)


## Where he will be in the next WHEN seconds, and which way he will be going: along the ground as it is and as his way bends, through the air,
## along the edge. What the filmer does now is for that: nobody films what is already over.
func _foresee(dt: float, foot: Vector3) -> void:
	var rides := sim.state == SkaterSim.S.RIDE
	var flies := sim.state == SkaterSim.S.AIR
	var v := sim.body_vel() if flies else sim.vel
	var quick := Vector2(v.x, v.z).length()
	var h := atan2(v.x, v.z)
	if rides and quick > 1.5 and sim.up.y > 0.7:
		if _head_was < 9.0 and not _first:
			bends = lerpf(bends, clampf(wrapf(h - _head_was, -PI, PI) / maxf(dt, 0.001), -4.0, 4.0), 1.0 - exp(-dt / 0.10))
		_head_was = h
	else:
		bends *= exp(-dt / 0.12)
		_head_was = 99.0
	if way_p.size() != WHEN.size():
		way_p.resize(WHEN.size())
		way_up.resize(WHEN.size())
		way_turn.resize(WHEN.size())
		way_ref.resize(WHEN.size())
	var p := foot
	var n := up_s if flies else sim.up
	if sim.drop_t >= 0.0:
		# (over the coping and down the wall)
		n = sim.drop_u
		v = sim.drop_f * maxf(v.length(), 1.8)
	var left := (sim.land_t if sim.land_known else INF) if flies else 0.0
	# (on an edge: along it, round its corners; where it bends by more than he can follow he goes straight on)
	var along := edge_ahead > 0.0 and sim.state == SkaterSim.S.GRIND and not sim.stall and sim.edges != null and sim.grind_poly >= 0 and sim.grind_poly < sim.edges.polys.size()
	edge_then = Vector3.ZERO
	corner_by = 0.0
	var edge_p := Vector3.ZERO
	if along:
		# (only where it goes round: along a straight one, up and down a kink, he is ahead of himself as ever)
		var here := sim.edges.at(sim.grind_poly, sim.grind_s)
		edge_p = here[0]
		var far: Vector3 = _edge_way(sim.vel.length() * WHEN[-1])[1]
		edge_bends = false
		along = absf(wrapf(atan2(far.x, far.z) - atan2(here[1].x * sim.grind_dir, here[1].z * sim.grind_dir), -PI, PI)) > 0.17
		var further: Vector3 = _edge_way(sim.vel.length() * 1.4)[1]
		edge_bends = along or absf(wrapf(atan2(further.x, further.z) - atan2(far.x, far.z), -PI, PI)) > 0.17
		corner_by = absf(wrapf(atan2(further.x, further.z) - atan2(here[1].x * sim.grind_dir, here[1].z * sim.grind_dir), -PI, PI))
	var was := v
	soon_v = v
	way_p[0] = foot + up_s * 0.85
	way_up[0] = up_s
	way_ref[0] = ref_y if not _first else foot.y
	for i in range(1, WHEN.size()):
		var hh := WHEN[i] - WHEN[i - 1]
		was = v
		if left > 0.0:
			var a := minf(hh, left)
			var q := p + v * a + Vector3(0, -4.905 * a * a, 0)
			v.y -= 9.81 * a
			hh -= a
			left -= a
			if left == INF and sim.wq.ray(p + Vector3.UP * 0.3, q):
				p = sim.wq.hit_pos
				n = sim.wq.hit_n if sim.wq.hit_n.y > 0.2 else Vector3.UP
				v = v.slide(n)
				left = 0.0
				hh = 0.0
			else:
				p = q
				n = _ease_up(n, sim.land_n if flies and sim.land_known else Vector3.UP, 0.4)
				if left <= 0.0 and sim.land_known:
					p = sim.land_pos
					n = sim.land_n
					v = v.slide(n)
		if left <= 0.0 and hh > 0.0:
			if not rides and not flies:
				p += v * hh
				if along:
					var then := _edge_way(sim.vel.length() * WHEN[i])
					p = foot + (then[0] - edge_p)
					if i == 2:
						edge_then = Vector3(then[1].x, 0, then[1].z).normalized()
			else:
				if absf(bends) > 0.01:
					v = v.rotated(n, bends * hh * exp(-WHEN[i] / 0.6))
				v = (v + Vector3(0, -9.81, 0).slide(n) * hh).limit_length(14.0)
				var to := p + v * hh
				var over := n * 0.5
				if sim.wq.ray(p + over, to + over):
					var hn := sim.wq.hit_n
					if hn.dot(n) > 0.45:
						p = sim.wq.hit_pos
						v = v.slide(hn).normalized() * v.length()
						n = hn
					else:
						p = sim.wq.hit_pos - over - v.normalized() * 0.3
						v = v.slide(hn) * 0.6
				elif sim.wq.ray(to + over, to - n * (0.4 + 0.25 * v.length() * hh)) and sim.wq.hit_n.dot(n) > 0.4:
					p = sim.wq.hit_pos
					if sim.wq.hit_n.dot(n) < 0.9999:
						n = sim.wq.hit_n
						v = v.slide(n).normalized() * v.length()
				else:
					p = to
					left = INF
		way_p[i] = p + n * 0.85
		way_up[i] = n
		var ref := p.y
		if left > 0.0:
			ref = p.y + 0.3
			if flies and sim.land_known and not sim.vert_air:
				var q := clampf((sim.air_t + WHEN[i]) / maxf(sim.air_t + sim.land_t, 0.05), 0.0, 1.0)
				var line := lerpf(sim.takeoff_pos.y, minf(sim.land_pos.y, sim.takeoff_pos.y + 1.0), q * q * (3.0 - 2.0 * q))
				ref = line + 0.35 * (p.y - line)
			elif flies and sim.vert_air:
				ref = _up_with(p.y)
		if in_drop > 0.0 and WHEN[i] < 0.4:
			ref = lerpf(ref, maxf(ref, drop_top + drop_lift), in_drop)
		way_ref[i] = lerpf(ref_y, ref, 1.0 - exp(-WHEN[i] / 0.16)) if not _first else ref
		if WHEN[i - 1] <= TURN_SOON and WHEN[i] >= TURN_SOON:
			soon_v = was.lerp(v, (TURN_SOON - WHEN[i - 1]) / (WHEN[i] - WHEN[i - 1]))


## Where the edge he is on has got to in so many metres, and which way it goes there: round its corners, on to the next one where they meet. Where it bends by more than he can follow, and
## at its end, he goes straight on (SkaterSim's 38 degrees and 6 cm).
func _edge_way(dist: float) -> Array:
	var poly: int = sim.grind_poly
	var dir: int = sim.grind_dir
	var here := sim.edges.at(poly, sim.grind_s)
	var p: Vector3 = here[0]
	var t: Vector3 = here[1] * float(dir)
	var seg: int = here[2]
	for hop in 40:
		var P: EdgeSet.Poly = sim.edges.polys[poly]
		var to: Vector3 = P.pts[seg + 1] if dir > 0 else P.pts[seg]
		var left := p.distance_to(to)
		if dist <= left:
			return [p + t * dist, t]
		dist -= left
		p = to
		seg += dir
		if seg < 0 or seg > P.pts.size() - 2:
			if P.closed:
				seg = 0 if dir > 0 else P.pts.size() - 2
			else:
				var best := -1
				var best_dir := 1
				var least := 0.66
				for id in sim.edges.near(p):
					var qi: int = sim.edges.seg_poly[id]
					var Q: EdgeSet.Poly = sim.edges.polys[qi]
					if qi == poly or qi == best or Q.closed:
						continue
					for k in 2:
						if (Q.pts[0] if k == 0 else Q.pts[-1]).distance_squared_to(p) > 0.0036:
							continue
						var a := ((Q.pts[1] - Q.pts[0]) if k == 0 else (Q.pts[-2] - Q.pts[-1])).angle_to(t)
						if a < least:
							best = qi
							best_dir = 1 if k == 0 else -1
							least = a
				if best < 0:
					return [p + t * dist, t]
				poly = best
				dir = best_dir
				seg = 0 if dir > 0 else sim.edges.polys[poly].pts.size() - 2
		var N: EdgeSet.Poly = sim.edges.polys[poly]
		var t2 := (N.pts[seg + 1] - N.pts[seg]).normalized() * float(dir)
		if t2.angle_to(t) > 0.66:
			return [p + t * dist, t]
		t = t2
	return [p + t * dist, t]


## ... lying, sliding: where a body goes on to.
func _foresee_fall(from: Vector3, v: Vector3) -> void:
	if way_p.size() != WHEN.size():
		way_p.resize(WHEN.size())
		way_up.resize(WHEN.size())
		way_turn.resize(WHEN.size())
		way_ref.resize(WHEN.size())
	for i in WHEN.size():
		var far := v * 0.35 * (1.0 - exp(-WHEN[i] / 0.35))
		if sim.wq.ray(from, from + far):
			far = (sim.wq.hit_pos - from) * 0.8
		way_p[i] = from + far
		way_up[i] = Vector3.UP
		way_turn[i] = 0.0
		way_ref[i] = ref_y + far.y


## ... and by how much his way will have turned by then.
func _foresee_turn() -> void:
	var flat := Vector2(sim.vel.x, sim.vel.z)
	var h := atan2(flat.x, flat.y)
	way_turn[0] = 0.0
	for i in range(1, WHEN.size()):
		way_turn[i] = way_turn[i - 1]
		if flat.length() > 1.5 and tube == Vector3.ZERO and orbit == 0:
			var d := way_p[i] - way_p[i - 1]
			if Vector2(d.x, d.z).length() > 0.15:
				way_turn[i] = wrapf(atan2(d.x, d.z) - h, -PI, PI)


## Is this point inside the middle part of the picture seen from e towards l?
func _framed(p: Vector3, e: Vector3, inv: Basis, mx: float, my: float) -> bool:
	var q := inv * (p - e)
	var z := -q.z
	if z < 0.2:
		return false
	var tn := tan(deg_to_rad(fov) * 0.5)
	return absf(q.y) <= z * tn * my and absf(q.x) <= z * tn * (16.0 / 9.0) * mx


func update(dt: float, target: Vector3, body_up: Vector3, head_at := Vector3.INF, chest_at := Vector3.INF) -> void:
	t += dt
	# (which way the picture before this looks)
	var fw_was := -global_transform.basis.z
	_asked = sim.wq.queries
	if tube != Vector3.ZERO and not _roofed(sim.pos + sim.up * 0.3, sim.up):
		tube = Vector3.ZERO
	high_at = 0.5
	low_at = 0.62
	low_out = 0.0
	if _was_down and not _first and (air_on > 0.0 or crest_w > 0.0 or crest_to > 0.0):
		# (he fell in an air off a wall, or going up to one: that is over)
		air_on = 0.0
		air_after = 0.0
		air_big = 0.0
		_air_led = false
		grow_on = false
		tilt_soft = 0.0
		tilt_soft_v = 0.0
		crest_l = 0.0
		crest_w = 0.0
		crest_to = 0.0
		crest_in = 0.0
	back_t = 1.6 if _was_down and not _first else maxf(back_t - dt, 0.0)
	_was_down = false
	_fell_was = Vector3.INF
	# his body is filmed, not the board that his legs bring up under it (which is where his feet are, and above the ground)
	legs_y = sim.legs_at(Engine.get_physics_interpolation_fraction()) if sim.state == SkaterSim.S.AIR else legs_y * exp(-dt / 0.09)
	var deck := target
	target.y -= legs_y
	_p_head = head_at
	_p_chest = chest_at
	up_s = body_up if _first else _ease_up(up_s, body_up, 1.0 - exp(-dt / 0.06))
	var stand := lerpf(1.0, clampf(up_s.y, -1.0, 1.0), 1.0)
	var air: bool = sim.state == SkaterSim.S.AIR
	var sp := sim.vel.length()
	slow_sp = lerpf(slow_sp, sp, 1.0 - exp(-dt / 0.35)) if not _first else sp
	# (he pushes again and again: not the one push)
	var pushes: bool = sim.state == SkaterSim.S.RIDE and sim.push_t >= 0.0
	if pushes and not was_push:
		push_n = push_n + 1 if pushed < speed_again else 1
	was_push = pushes
	pushed = 0.0 if pushes else pushed + dt
	if pushed > speed_again or _first:
		push_n = 0
	var pace_ok: bool = speed_on > 0.0 and sim.state == SkaterSim.S.RIDE and sim.manual == 0 and sim.up.y > 0.94 and tube == Vector3.ZERO and not high and in_drop <= 0.0 and over_t <= 0.0
	# (up a wall in half a second: he will fly off it, and it is not near then, 2.2 m in an air)
	var wall_soon: bool = sim.state == SkaterSim.S.RIDE and (sim.up.y <= 0.94 and sim.vel.y > 0.6 or sim.vel.length() > 4.0 and way_up.size() > 4 and minf(way_up[3].y, way_up[4].y) < 0.90) or air and sim.vert_air
	pace_ok = pace_ok and not wall_soon
	var going: bool = push_n >= 2 and pushed < speed_hold or speed_all > 0.0
	push_l = move_toward(push_l, speed_push * smoothstep(1.2, 2.4, sp) if pace_ok and going else 0.0, dt / (speed_wall if wall_soon else (speed_in if going else speed_out))) if not _first else 0.0
	push_w = smoothstep(0.0, 1.0, push_l) * speed_on
	var look_sp := lerpf(sp, maxf(sp, speed_as), push_w)
	# (off an edge, in a hop and just down from it: not where he rolls up a bank and back; there three judges wanted it as early as it was, rounds/07/cam_judges, p10)
	hopped = 0.0 if sim.state == SkaterSim.S.GRIND or air and not sim.vert_air else hopped + dt
	back_rate = minf(lerpf(back_slow, BACK_MOST, maxf(smoothstep(2.0, 4.0, sp), smoothstep(0.6, 1.0, hopped) * back_hop)), back_most) if not _first else back_most
	var fast := smoothstep(look_v0, look_v1, look_sp)
	var faster := smoothstep(look_v2, look_v3, look_sp) if look_v3 > look_v2 else 0.0
	var want_d := (((3.5 + 0.10 * sp) if high else lerpf(lerpf(look_d0, look_d1, fast), look_d2, faster)) + clampf((sp - slow_sp) * lerpf(surge, speed_surge, push_w), -0.05, 0.35)) * opt_far
	# (on an edge and on two wheels it comes nearer: there nothing has to be seen further off; he is as large in the picture as in the games, and more)
	balances = move_toward(balances, 1.0 if sim.state == SkaterSim.S.GRIND and not sim.stall or sim.state == SkaterSim.S.RIDE and sim.manual != 0 else 0.0, dt / (balance_in if not _first else 0.001))
	want_d *= lerpf(1.0, look_balance, smoothstep(0.0, 1.0, balances))
	# (rolling and pushing he stands lower since his knees give more: through so much longer a lens, for he is to fill a third of the height as before: camera_test. Not nearer: nearer he
	# hides the edge he comes to (t62))
	roll_l = move_toward(roll_l, 1.0 if sim.state == SkaterSim.S.RIDE and sim.manual == 0 and sim.up.y > 0.9 else 0.0, dt / 0.5) if not _first else 0.0
	roll_w = smoothstep(0.0, 1.0, roll_l)
	roll_e = move_toward(roll_e, 1.0 if side_t > 0.0 else 0.0, dt / 0.6) if not _first else 0.0
	var large := lerpf(1.0, lerpf(roll_large, roll_large_e, smoothstep(0.0, 1.0, roll_e)), roll_w)
	# (... and when that has lasted a moment it comes in and down, without turning: board and trucks on the edge are what there is to see)
	bends_t = 0.8 if edge_bends and sim.state == SkaterSim.S.GRIND else maxf(bends_t - dt, 0.0)
	# (how far the edge he is on goes round in the next second and a half: a corner, not a bend)
	var corner := smoothstep(0.35, 0.80, corner_by) if sim.state == SkaterSim.S.GRIND else 0.0
	corner_w = move_toward(corner_w, corner, dt / (0.35 if corner > corner_w else 1.0)) if not _first else 0.0
	var balanced: bool = sim.state == SkaterSim.S.GRIND and not sim.stall or sim.state == SkaterSim.S.RIDE and sim.manual != 0
	balance_t = balance_t + dt if balanced and not _first else 0.0
	close_l = move_toward(close_l, 1.0 if close_on > 0.0 and balance_t > close_after and tube == Vector3.ZERO and not high and not (sim.state == SkaterSim.S.GRIND and bends_t > 0.0) else 0.0, dt / (close_in if balance_t > close_after else close_out))
	close_w = smoothstep(0.0, 1.0, close_l) * close_on
	want_d *= lerpf(1.0, close_d, close_w)
	var pace := smoothstep(speed_v0, speed_v1, sp) if pace_ok else 0.0
	pace = maxf(pace * lerpf(1.0, speed_e, smoothstep(0.0, 1.0, roll_e)), push_l)
	speed_l = move_toward(speed_l, pace, dt / (speed_in if pace > speed_l else (speed_wall if wall_soon else speed_out))) if not _first else 0.0
	speed_w = smoothstep(0.0, 1.0, speed_l) * speed_on
	want_d *= lerpf(1.0, speed_d, speed_w)
	var want_h := (1.95 if high else lerpf(lerpf(look_h0, look_h1, fast), look_h2, faster)) + opt_high
	want_h = lerpf(want_h, minf(want_h, speed_h + opt_high), speed_w)
	if raised > 0.0:
		# (nearer on an edge, and as much lower: he stands where he stood in the picture)
		want_h *= lerpf(1.0, look_balance, smoothstep(0.0, 1.0, balances))
	rest = move_toward(rest, 1.0 if _still() else 0.0, dt / (2.0 if _still() else 0.8)) if not _first else 0.0
	want_d -= rest_near * smoothstep(0.0, 1.0, rest)
	want_h -= rest_low * smoothstep(0.0, 1.0, rest)
	_street(dt, air)
	want_d -= street_near * street_w
	want_h -= street_low * street_w
	want_h = lerpf(want_h, minf(want_h, drop_high), in_drop)
	if loose > 0.0:
		want_h = minf(want_h, _roof_over(dt))
	# a drop ahead: the filmer stands taller to see over its edge, and looks to where it ends
	var edge := _drop_ahead()
	var dsv := _spring(drop, drop_v, edge.x, 0.14, dt)
	drop = maxf(dsv.x, 0.0) if not _first else 0.0
	drop_v = dsv.y if not _first else 0.0
	# dropped behind an edge (or about to be): it stays up there until he has come out from under it
	if air and _lands() and not sim.vert_air and sim.takeoff_pos.y - sim.land_pos.y > 0.6:
		over_t = OVER_T
	else:
		over_t = maxf(0.0, over_t - dt)
	_drops_in(dt, target)
	if in_drop > 0.5:
		over_t = OVER_T
	_foresee(dt, target)
	over_d = INF
	var over := _over_him(want_h, want_d) if over_t > 0.0 and not _first else 0.0
	over_is = over
	var up_to := maxf(clampf(edge.y - want_h, 0.0, LOOKS_OVER), over)
	want_d = lerpf(want_d, minf(want_d, drop_dist), smoothstep(0.7, 1.8, drop))
	dsv = _spring(rise, rise_v, up_to, 0.09 if over > rise else 0.12, dt)
	rise = maxf(dsv.x, 0.0) if not _first else 0.0
	rise_v = dsv.y if not _first else 0.0
	var want_fov := (LENS + 5.0 * fast if high else lerpf(lerpf(look_f0, look_f1, fast), look_f2, faster)) + opt_lens + street_lens * street_w
	want_fov += steep_lens * steep_now
	want_fov -= close_lens * close_w
	want_fov += balance_lens * smoothstep(0.0, 1.0, balances)
	want_fov += speed_fov * speed_w
	if begin_t > 0.0:
		want_fov = maxf(want_fov, begin_lens)
	if not air:
		want_fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(want_fov) * 0.5) / large))
	_on_edge(dt)
	# (up a wall as fast as that he will fly)
	var will: bool = sim.state == SkaterSim.S.RIDE and sim.up.y < 0.95 and sim.vel.y > 0.6 and tube == Vector3.ZERO
	vert_w = clampf(vert_w + (dt / 0.22 if air and sim.vert_air or will and sim.up.y < 0.80 and sim.vel.y > 2.2 else -dt / 0.40), 0.0, 1.0) if not _first else 0.0
	_air_begins(dt, target, will)
	if air_on > 0.0:
		var q := _falls_by(0.0) if air else 0.0
		want_fov = lerpf(want_fov, lerpf(_air_fov(target), want_fov, smoothstep(0.75, 1.0, q)) if air else lerpf(want_fov, air_lens_w, air_big), smoothstep(0.0, 1.0, air_on))
		if crest_in > 0.0:
			want_fov = lerpf(want_fov, _crest_fov(target, deck, air), crest_in * smoothstep(0.0, 1.0, air_on))
		if air and air_hold > 0.0 and _air_crop() > 0.3:
			# (once wide for that it stays so until he is down: not in again and out again)
			want_fov = maxf(want_fov, minf(fov, air_hold))
	# too near to have head and feet in one picture: the lens goes wider, at once
	var need := rad_to_deg((_crown(target) - eye).angle_to(deck - up_s * 0.06 - eye)) / 0.86
	in_time = 0.0
	var close_by := not _first and need > want_fov and sim.state != SkaterSim.S.BAIL
	if close_by:
		want_fov = minf(need, WIDE)
	if roomy > 0.0 and not _first and _p_chest != Vector3.INF:
		# (from hat to hips no more than that of the height: the nearer it must come, the wider)
		var hat_to_hips := 0.48 * clampf(_crown(target).distance_to(target), 1.3, 1.9)
		var room_fov := minf(rad_to_deg(2.0 * atan(hat_to_hips / (2.0 * (roomy * large + 0.05 * vert_w * (1.0 - rides) + close_room * close_w) * maxf(eye.distance_to(_p_chest), 0.5)))), WIDE)
		# (a narrower lens that was chosen is given, not a part of it)
		room_fov += minf(opt_lens, 0.0)
		in_time = rides if room_fov > want_fov and room_fov > fov else 0.0
		want_fov = maxf(want_fov, room_fov)
	fov = lerpf(lens_own if grow_on else fov, want_fov, 1.0 - exp(-dt / (0.07 if close_by and want_fov > fov else (0.09 if air_on > 0.0 else lerpf(lerpf(0.40, room_quick, in_time), 0.12, steep_now))))) if not _first else want_fov
	_grows(dt, air, need)

	# --- which way
	if tube == Vector3.ZERO and tube_of.is_valid() and sp > 1.6:
		for i in range(1, 4):
			tube = tube_of.call(way_p[i] - way_up[i] * 0.5)
			if tube != Vector3.ZERO and not _roofed(way_p[i] - way_up[i] * 0.5, way_up[i]):
				tube = Vector3.ZERO
			if tube != Vector3.ZERO:
				break
	_rides(dt)
	var side := _chest_side()
	var quick := chest_rate
	if look_edge > 0.0:
		side_t = maxf(side_t - dt, 0.0)
		no_side_t = maxf(no_side_t - dt, 0.0)
		_next_edge(dt)
		if side_t > 0.0:
			side = side_for
			quick = edge_rate
			side_was = side_for
		elif side_keeps > 0.0 and side_was != 0.0 and ride_now:
			# (nothing comes: it stays on the side it is on)
			side = side_was
	side_is = maxf(side_is - dt, 0.0)
	var amount := side_by if look_edge > 0.0 and side_t > 0.0 else (minf(side_now, 0.44) if side_keeps > 0.0 and ride_now and side_was != 0.0 else look_side)
	side_now = lerpf(side_now, amount, 1.0 - exp(-dt / 0.22)) if not _first else amount
	# (while it goes right round him anyway, that is done in the same swing)
	chest = side if _first else move_toward(chest, side, dt * lerpf(quick, 2.2, blind_e))
	var ease_c := sin(chest * PI * 0.5)
	var goal := _goal_yaw(dt)
	if not (air and sim.vert_air and air_round < 0.5):
		# (further round than usual only for an edge that is there)
		goal += lerpf((side_now if side_t > 0.0 else minf(side_now, look_side)) * ease_c * (1.0 - rides) * (1.0 - absf(along_w)), lerpf(edge_round, edge_corner, corner_w) * edge_side, edge_w)
	var to_side := ride_step * ease_c * rides * clampf(side_now / maxf(look_side, 0.05), 1.0, side_most) * (0.0 if over_t > 0.0 or begin_t > 0.0 else 1.0)
	if stick == 0.0 or not ride_now:
		# (it begins and ends as a step does)
		var st := _spring(aside, aside_v, to_side, aside_soft, dt)
		var on_by := clampf(st.x - aside, -aside_rate * dt, aside_rate * dt)
		aside_v = clampf(st.y, -aside_rate, aside_rate) if not _first else 0.0
		aside = aside + on_by if not _first else to_side
	else:
		aside_v = 0.0
	if air and sim.vert_air and air_on > 0.5:
		# (nothing turns before the peak; after it, round with him for the way back in)
		var from_lip := air_yaw + air_aside * smoothstep(0.0, 0.35, sim.air_t)
		goal = from_lip + wrapf(goal - from_lip, -PI, PI) * _air_goes()
	# (he stands behind something: it comes round to where he is seen)
	if not _first and sim.state == SkaterSim.S.RIDE and sp < 0.3 and tube == Vector3.ZERO and _p_head != Vector3.INF and _p_chest != Vector3.INF:
		_seek(dt, [_p_chest, _p_head, target + up_s * 0.75, target + up_s * 0.45, target + up_s * 0.15], true)
		if seek_on > 0.0:
			goal = seek_yaw
	else:
		seek_on = 0.0
		lost_t = 0.0
	# (how fast his way turns, a jump of it aside: what the leash goes by)
	var turned := wrapf(goal - goal_raw, -PI, PI) / maxf(dt, 0.001) if not _first else 0.0
	goal_v = clampf(lerpf(goal_v, turned if absf(turned) < 3.4 else 0.0, 1.0 - exp(-dt / 0.05)), -leash_most, leash_most) if not _first else 0.0
	goal_raw = goal
	goal_yaw = _a_moment_ago(goal, dt) if loose > 0.0 and loose_wait > 0.0 and not _first and not (air and sim.vert_air) and air_on <= 0.0 and tube == Vector3.ZERO else goal
	if _first:
		yaw = goal
		yaw_v = 0.0
		way = 0
	var diff := wrapf(goal - yaw, -PI, PI)
	# he has turned back on his way: the picture comes round quicker than it follows a turn, or he skates out of a blind side
	# (how far off his way the picture looks, all in all: he must not ride where nobody can see)
	blind = 0.0
	if tube != Vector3.ZERO:
		blind = smoothstep(0.75, 1.5, absf(diff)) * clampf((sp - 0.7) / 1.1, 0.0, 1.0)
	elif (sim.state == SkaterSim.S.RIDE or sim.state == SkaterSim.S.GRIND or air and not sim.vert_air) and (orbit == 0 or dropping):
		var his := Vector3(soon_v.x, 0, soon_v.z) if soon_v.length() > sp or Vector3(soon_v.x, 0, soon_v.z).dot(sim.vel) < 0.0 else Vector3(sim.vel.x, 0, sim.vel.z)
		if his.length() > 0.4:
			blind = smoothstep(0.75, 1.5, absf(wrapf(atan2(his.x, his.z) - yaw, -PI, PI))) * (1.0 if dropping else clampf((maxf(sp, his.length()) - 0.7) / 1.1, 0.0, 1.0))
	blind_t = clampf(blind_t + (dt if blind > 0.5 and (orbit == 0 or dropping) else -2.0 * dt), 0.0, 1.2)
	var wall: bool = tube == Vector3.ZERO and (sim.state == SkaterSim.S.RIDE and sim.up.y < wall_from and in_drop <= 0.0 or air and sim.vert_air and (sim.takeoff_up.y < 0.64 or wall_from > 0.64) or sim.state == SkaterSim.S.GRIND and sim.stall)
	if orbit != 0:
		went = orbit
		went_t = 0.7
	went_t = maxf(went_t - dt, 0.0)
	on_wall = 1.0 if wall and wall_rate < 8.0 else move_toward(on_wall, 0.0, dt / 0.15)
	air_after = 1.0 if air and sim.vert_air and air_on > 0.5 else move_toward(air_after, 0.0, dt / maxf(air_ease, 0.01))
	most_v = RATE if not air else RATE * 0.9
	if not air:
		most_v = lerpf(most_v, back_rate, blind)
	if _still():
		most_v = maxf(most_v, STAND_RATE)
	elif not sim.vert_air:
		most_v = lerpf(most_v, back_rate * 0.75, blind)
	if back_t > 0.0:
		most_v = minf(most_v, lerpf(back_rate, 2.3, smoothstep(0.0, 0.5, back_t)))
	follow = FOLLOW
	# (down from 0.8 m and more: until he rolls away he is in the middle of it)
	if air:
		air_peak = maxf(air_peak, sim.pos.y) if _was_air else sim.pos.y
		if sim.vel.y < 0.0 and air_peak - (sim.land_pos.y if sim.land_known else sim.pos.y) > 0.8:
			came_t = land_for
	elif _was_air and air_peak - sim.pos.y > 0.8:
		came_t = land_for
	else:
		came_t = maxf(came_t - dt, 0.0)
	_was_air = air
	came = move_toward(came, 1.0 if came_t > 0.0 else 0.0, dt / (0.15 if came_t > 0.0 else 0.5)) if not _first else 0.0
	if air and sim.vert_air:
		ride_land = land_slow
	if rides > 0.0:
		# (a step, a crack, a wall he brushes: no turn)
		view_half = ride_half if stick != 0.0 or stick_t > 0.0 else lerpf(ride_calm, ride_lip, maxf(lip_will, smoothstep(0.25, 0.60, absf(wrapf(goal_yaw - view, -PI, PI)))))
		follow = lerpf(follow, lerpf(ride_lens_on if stick != 0.0 or stick_t > 0.0 else ride_lens, view_half, lip_will), rides)
		# (begun beside a wall it is soon behind him)
		if begin_t > 0.0:
			follow = minf(follow, begin_soft)
		var far_off := absf(wrapf(goal_yaw - view, -PI, PI))
		var quickest := lerpf(ride_most, ride_more, smoothstep(0.9, 1.3, far_off))
		# (he has come round to roll the other way: all of it in seven tenths of a second)
		# (... and the lens, when he has turned on meanwhile: it is behind it that the picture is)
		var lens_off := absf(wrapf(goal_yaw - yaw, -PI, PI))
		if (far_off > 1.9 or lens_off > ride_lag) and sp > 0.2:
			ride_round = true
		elif far_off < 0.35 and lens_off < minf(ride_lag - 0.5, 1.2):
			ride_round = false
		if ride_round:
			far_off = maxf(far_off, lens_off - 0.5)
		if ride_round:
			quickest = lerpf(quickest, back_rate, smoothstep(0.15, 0.8, far_off))
		if back_t > 0.0:
			quickest = minf(quickest, 2.3)
		# (after an air it comes back to riding with him, it does not whip round)
		if not air and ride_land >= land_slow:
			down_t = 0.0
		down_t += dt
		ride_land = maxf(ride_land - dt, 0.0)
		if ride_land > 0.0 and land_ease > 0.0:
			# (it begins as a hand does)
			quickest = minf(quickest, lerpf(0.5, air_rate, smoothstep(0.0, land_ease, down_t)))
		quickest = lerpf(quickest, minf(quickest, air_rate), clampf(ride_land * 12.0, 0.0, 1.0))
		most_v = lerpf(most_v, maxf(quickest, most_v if _still() else 0.0), rides)
		if ride_land > 0.0 and not air:
			most_v = minf(most_v, air_rate)
	if put_t > 0.0:
		most_v = minf(most_v, put_rate)
	# (slow on the level, and not just off a bank or a wall)
	flat_t = 0.0 if sim.state == SkaterSim.S.RIDE and sim.up.y < 0.97 or air and (sim.vert_air or sim.takeoff_up.y < 0.97) or sim.state == SkaterSim.S.WALL else flat_t + dt
	flat_w = smoothstep(0.6, 1.1, flat_t) * (1.0 - smoothstep(3.0, 4.5, sp)) if not _still() and tube == Vector3.ZERO else 0.0
	most_v = lerpf(most_v, minf(most_v, back_flat), flat_w)

	# --- how high the filmer stands: on the ground the skater left and the ground they will meet
	var ref := target.y
	if air and _lands() and not sim.vert_air:
		var p := clampf(sim.air_t / maxf(sim.air_t + sim.land_t, 0.05), 0.0, 1.0)
		var line := lerpf(sim.takeoff_pos.y, minf(sim.land_pos.y, sim.takeoff_pos.y + 1.0), p * p * (3.0 - 2.0 * p))
		ref = line + (1.0 if loose > 0.0 else 0.35) * (target.y - line)
	elif air and sim.vert_air:
		# from just over the lip, looking a little up at the air
		ref = _up_with(target.y)
	elif in_drop > 0.0 and (eye - drop_at).dot(drop_out) < 0.15:
		ref = lerpf(ref, maxf(ref, drop_top + drop_lift * smoothstep(0.95, 0.35, sim.up.y)), in_drop)
	if _first or absf(ref - ref_y) > 9.0:
		ref_y = ref
		ref_v = 0.0
	# (down from the deck after him, not let fall)
	var sv := _spring(ref_y, ref_v, ref, lerpf(0.10, drop_slow, in_drop), dt)
	if loose > 0.0 and in_drop <= 0.0 and not (air and sim.vert_air) and air_on <= 0.0:
		var up_tau := lerpf(loose_up, 0.10, smoothstep(0.35, 1.0, ref_y - ref))
		sv = Vector2(ref + (ref_y - ref) * exp(-dt / up_tau), (ref - ref_y) / up_tau)
	ref_y = sv.x
	ref_v = sv.y

	# --- what to look at: the body, with the landing pulling at it
	var slow_faster := smoothstep(look_v2, look_v3, slow_sp) if look_v3 > look_v2 else 0.0
	var centre := target + up_s * (1.02 if high else lerpf(lerpf(look_a0, look_a1, smoothstep(look_v0, look_v1, slow_sp)), look_a2, slow_faster))
	centre -= up_s * speed_look * speed_w
	if raised > 0.0:
		centre -= up_s * ((1.0 - look_balance) * look_a1 * smoothstep(0.0, 1.0, balances) + rest_low * 0.9 * smoothstep(0.0, 1.0, rest))
	var hd := Vector3(sin(yaw), 0, cos(yaw))
	var lk := centre + hd.cross(Vector3.UP) * (look_past * minf(side_now / maxf(look_side, 0.05), 1.9) * ease_c * (0.0 if keeps_mid else 1.0) * (1.0 - edge_w) * (1.0 - rides) + aside)
	if edge_w > 0.0:
		lk += (Vector3(sim.vel.x, 0, sim.vel.z) * 0.4).limit_length(1.0) * ROOM * edge_w
	if air and _lands() and sim.air_t + sim.land_t > 0.3:
		var k := clampf(sim.air_t / 0.15, 0.0, 1.0) * clampf(sim.land_t / 0.1, 0.0, 1.0)
		if sim.vert_air:
			k *= 1.0 - air_on * (1.0 - smoothstep(0.0, 0.5, _falls_by(0.0)))
		var pull := (sim.land_pos - target) * 0.24 * k
		pull.x = clampf(pull.x, -0.9, 0.9)
		pull.z = clampf(pull.z, -0.9, 0.9)
		pull.y = clampf(pull.y, -1.6, 0.4)
		if sim.vert_air:
			# over a lip: that he is over it is the picture
			pull.y = maxf(pull.y, -0.29 * clampf(target.y - sim.takeoff_pos.y, 0.0, 3.0) * k)
			# (and the lip he left, when he comes down along it somewhere else)
			var to_lip := Vector3(sim.takeoff_pos.x - target.x, 0, sim.takeoff_pos.z - target.z) * lip_pull * k
			pull += to_lip.limit_length(0.5)
		if not sim.vert_air and calm_tilt > 0.0:
			pull.y *= lerpf(1.0, smoothstep(0.5, 1.5, sim.takeoff_pos.y - sim.land_pos.y), calm_tilt)
		lk += pull

	if drop > 0.05 and not (air and _lands()):
		var go := Vector3(sim.vel.x, 0, sim.vel.z).limit_length(1.0)
		lk += go * minf(drop * 0.20, 0.6) - Vector3.UP * minf(drop * drop_down, 0.55)

	# (a hop, a step, a bank: he goes up and down in the picture, the picture does not nod)
	var evenly: bool = calm_tilt > 0.0 and tube == Vector3.ZERO and air_on <= 0.0 and in_drop <= 0.0 and (sim.state == SkaterSim.S.RIDE and sim.up.y > 0.80 or sim.state == SkaterSim.S.GRIND or air and not sim.vert_air)
	calm_w = move_toward(calm_w, 1.0 if evenly else 0.0, dt / 0.25) if not _first else 0.0
	lk.y -= clampf(target.y - ref_y, -calm_down, calm_up) * calm_tilt * smoothstep(0.0, 1.0, calm_w)
	# (what it looks at further ahead of him, along an edge, where he comes down, is no reason to look less down)
	lk.y -= calm_ahead * maxf(Vector2(lk.x - centre.x, lk.z - centre.z).dot(Vector2(sin(yaw), cos(yaw))), 0.0) * calm_tilt * smoothstep(0.0, 1.0, calm_w)

	# --- how far back: until head, feet and landing all fit
	if air and _lands():
		var head := target + up_s * 1.55
		var feet := deck - up_s * 0.05
		var over_lip := clampf(target.y - sim.takeoff_pos.y, 0.0, 3.0) if sim.vert_air else 0.0
		var usual := want_d
		want_d += 0.22 * over_lip
		var most_back := want_d + FURTHER + 0.45 * maxf(over_lip - 1.2, 0.0)
		var dd := want_d
		for i in 10:
			var e := Vector3(target.x, ref_y + want_h + rise, target.z) - Vector3(sin(yaw), 0, cos(yaw)) * dd
			var inv := Basis.looking_at(lk - e, Vector3.UP).inverse()
			if _framed(head, e, inv, 0.86, 0.90) and _framed(feet, e, inv, 0.86, 0.90) and _framed(sim.land_pos, e, inv, 0.88, 0.90) and (not sim.vert_air or _framed(sim.takeoff_pos, e, inv, 0.90, 0.92)):
				break
			dd += 0.35
			if dd > most_back:
				break
		want_d = minf(dd, most_back)
		if sim.vert_air:
			want_d = lerpf(want_d, _air_dist(usual), air_on)
			# (round a pit it comes out over the deck: nearer, at once, or it stands up there as he drops in under it)
			if air_over_deck > 0.0:
				want_d = lerpf(want_d, minf(want_d, usual - air_close), air_over_deck * air_on * (1.0 - crest_in))
	if _first:
		d_now = want_d
		d_v = 0.0
		h_now = want_h
		h_v = 0.0
	if air_on > 0.0 and not air and sim.vel.y > 0.0:
		want_d = lerpf(lerpf(want_d, maxf(want_d, lerpf(3.2, air_back, air_big)), air_on), crest_d + 0.3, crest_in)
	if air_after > 0.0 and not air:
		want_d -= air_close * air_after
	if sim.state == SkaterSim.S.RIDE and tube == Vector3.ZERO and not dropping:
		# (up a bank he leans towards the lens behind him: it stays as far from him)
		var more := bank_back * clampf(1.0 - minf(sim.up.y, way_up[2].y if way_up.size() > 2 else 1.0), 0.0, 0.35) * smoothstep(2.0, 4.0, sim.vel.length()) * (1.0 if sim.vel.y > -0.3 else 0.0) * (1.0 - air_on)
		# (not along a wall, and no further off than that: where it bends the lens would be behind the bend)
		more *= lerpf(1.0, smoothstep(0.05, 0.25, sim.vel.y / maxf(sim.vel.length(), 0.1)), bank_up)
		want_d = maxf(want_d, minf(want_d + more, bank_far))
	if in_drop > 0.0:
		want_d = lerpf(want_d, minf(want_d, drop_near), in_drop)
	# (along a steep wall that bends: no further behind him than where the bend is not between)
	want_d = lerpf(want_d, minf(want_d, along_far), absf(along_w))
	blind_e = lerpf(blind_e, blind if orbit == 0 and not air else 0.0, 1.0 - exp(-dt / 0.15)) if not _first else 0.0
	want_d = minf(lerpf(want_d, minf(want_d, 2.1), swing_in * blind_e), over_d)
	# (as it goes right round him it comes in, and out again: what stands there is passed inside it)
	if loose > 0.0 and orbit == 0 and not air and tube == Vector3.ZERO:
		want_d = lerpf(want_d, minf(want_d, loose_in), smoothstep(0.9, 1.7, absf(wrapf(goal_yaw - yaw, -PI, PI))))
	# (in an air it is not on top of him: round 5's judges, "the camera ends up almost on top of him, he fills the frame")
	# (begun beside a wall: nearer, until it is behind him)
	if begin_t > 0.0 and begin_near > 0.0:
		want_d = lerpf(want_d, minf(want_d, begin_near), smoothstep(0.0, 0.5, begin_t))
	if air and sim.vert_air and air_least > 0.0 and tube == Vector3.ZERO:
		want_d = maxf(want_d, air_least)
	sv = _spring(d_now, d_v, want_d, (0.19 if air else 0.15) if air_on > 0.0 and (air or sim.up.y < 0.92) else (0.22 if want_d <= d_now and over_d == INF or swing_in * blind_e > 0.02 else 0.10), dt)
	d_now = sv.x
	d_v = sv.y
	sv = _spring(h_now, h_v, want_h, 0.18, dt)
	h_now = sv.x
	h_v = sv.y

	# --- keep the line of sight clear: swing out of the way early, come closer late
	# (his middle, as he is drawn: on a bank he stands more upright than the bank does)
	var lean := up_s
	if _p_chest != Vector3.INF and _p_chest.distance_to(target) > 0.3 and _p_chest.distance_to(target) < 1.8 and sim.state != SkaterSim.S.BAIL:
		lean = (_p_chest - target).normalized()
	body_s = lean if _first else _ease_up(body_s, lean, 1.0 - exp(-dt / 0.10))
	var from := target + body_s * 0.85
	var base := deck
	if sim.state == SkaterSim.S.WALL and wall_clear > 0.0:
		# (come to a wall upright and quickly he is drawn up to 5 cm in it, until he has swung round: from in there what is behind the wall is free and what is before it is not)
		base += sim.wall_n * maxf(wall_clear - (base - sim.pos).dot(sim.wall_n), 0.0)
		from += sim.wall_n * maxf(wall_clear - (from - sim.pos).dot(sim.wall_n), 0.0)
	if sim.wq.ray(base + up_s * 0.12, from):
		from = base + (from - base) * clampf(((sim.wq.hit_pos - base).length() - 0.12) / maxf((from - base).length(), 0.01), 0.1, 1.0)
	_crest_sinks(target, dt)
	_foresee_turn()
	_down_to_it(dt, from)
	_settle(dt, from)
	if _first:
		look = lk
		look_v = Vector3.ZERO
	else:
		# (its own spring would leave it behind him, and in a turn he would go ahead of it to the side he goes to)
		var r := RiderAnimator.spring_v(look, look_v, lk + Vector3(carry.x, 0, carry.z) * LOOK_LAG * steady, lerpf(0.055, 0.20, smoothstep(0.8, 1.5, back_t)), dt)
		look = r[0]
		look_v = r[1]
	if _first and begin_t > 0.0:
		fov = maxf(fov, begin_lens)
	if _first and ride_now:
		# (begun near him, or cut to near him: as wide as that needs from the first picture on)
		fov = maxf(fov, minf(rad_to_deg((_crown(target) - eye).angle_to(deck - up_s * 0.06 - eye)) / 0.80, WIDE))
	global_position = eye + global_transform.basis * _hand()
	if look.distance_to(global_position) > 0.2:
		look_at(look, Vector3.UP)
		_pan(dt)
	_keep(deck, target, dt)
	_carve(dt)
	# (whatever it was: no further from one picture to the next than 4.8 degrees; he is out of it for a picture rather than it whips)
	var fw_now := -global_transform.basis.z
	if not _first and cuts == turn_cuts:
		var an := fw_now.angle_to(fw_was)
		var most_turn := turn_most * dt
		if an > most_turn:
			global_rotate(fw_was.cross(fw_now).normalized(), -(an - most_turn))
			fw_now = -global_transform.basis.z
	turn_cuts = cuts
	_weigh(dt)
	_first = false
	edit_from = INF


## At the pop of a trick in the street and at its landing the filmer goes into his knees and comes nearer, through a wider lens: a little, and eased.
func _street(dt: float, air: bool) -> void:
	var to := 0.0
	if tube == Vector3.ZERO and not high:
		if air and not sim.vert_air and sim.takeoff_kind == "pop" and sim.takeoff_vel.y > street_v:
			var all := sim.air_t + sim.land_t if sim.land_known else 2.0 * sim.takeoff_vel.y / 9.81
			if not sim.land_known or sim.takeoff_pos.y - sim.land_pos.y < 0.6:
				to = 1.0 - 0.6 * sin(PI * clampf(sim.air_t / maxf(all, 0.2), 0.0, 1.0))
				street_t = 0.22
		elif street_t > 0.0:
			to = 1.0
			street_t -= dt
		elif sim.state == SkaterSim.S.RIDE and sim.loading and sim.load_t > 0.06 and sim.up.y > 0.9 and (way_up.size() <= 2 or way_up[2].y > 0.9) and sim.vel.length() > 2.0:
			to = 0.5
	var sv := _spring(street_w, street_v_is, to, 0.10 if to > street_w else 0.20, dt)
	street_w = clampf(sv.x, 0.0, 1.0) if not _first else 0.0
	street_v_is = sv.y if not _first else 0.0


## A filmer on a board has weight: his knees give when the two of them land, he pushes a moment after him, he goes down into a carve. That is where the
## lens is, not where it looks; and it is out of the way of what it stands on.
func _weigh(dt: float) -> void:
	var heft := weight * clampf(opt_sway, 0.0, 1.0)
	if heft <= 0.0:
		return
	var S := SkaterSim.S
	if not _first and _state_was == S.AIR and (sim.state == S.RIDE or sim.state == S.GRIND):
		knees += 0.020 * clampf((sim.vel - _vel_was).dot(sim.up), 0.0, 6.0) * heft
	if sim.push_t >= 0.15 and _push_was < 0.15 and _push_was >= 0.0:
		_own_push = 0.0
	if _own_push < 0.42 and _own_push + dt >= 0.42 and sim.state == S.RIDE:
		knees += 0.035 * heft
	_own_push = minf(_own_push + dt, 9.0)
	_push_was = sim.push_t
	_state_was = sim.state
	_vel_was = sim.vel
	# (knees give, they do not jump: in three or four pictures, and up again in ten)
	knees = knees * exp(-dt / 0.15) if not _first else 0.0
	if sim.state == S.RIDE and sim.up.y > 0.85 and tube == Vector3.ZERO:
		crouch = lerpf(crouch, 0.09 * smoothstep(2.0, 8.0, absf(bends) * sim.vel.length()) * heft, 1.0 - exp(-dt / 0.15))
	else:
		crouch *= exp(-dt / 0.15)
	var sv := _spring(dip, dip_v, minf(knees, 0.12) + crouch, 0.06, dt)
	# (what it is heaved by already in this picture is not added to)
	var most := maxf(HEAVE * dt - heaved, 0.5)
	var by := clampf((sv.x - dip) / maxf(dt, 0.001), dip_go - most, dip_go + most)
	dip_v = sv.y if absf(by - (sv.x - dip) / maxf(dt, 0.001)) < 0.01 else by
	dip_go = by
	dip = clampf(dip + by * dt, 0.0, 0.16)
	if _first:
		dip = 0.0
		dip_v = 0.0
		dip_go = 0.0
	if absf(dip) > 0.001:
		var p := global_position
		var room := dip
		if dip > 0.0 and sim.wq.ray(p, p + Vector3.DOWN * (dip + 0.30)):
			room = clampf(p.y - sim.wq.hit_pos.y - 0.30, 0.0, dip)
		global_position = Vector3(p.x, p.y - room, p.z)


## Does he ride, and somebody steers him? Rolling, hopping, on a bank; not on walls, in an air off one, on an edge, in a pipe, as he drops in.
func _rides(dt: float) -> void:
	stick = 0.0
	if sim.state == SkaterSim.S.RIDE:
		var held: float = sim._in.x if sim._in != null else sim.steer
		stick = held if absf(held) > 0.2 else 0.0
	if stick != 0.0:
		stick_was = stick
		stick_t = ride_keep
	else:
		stick_t = maxf(stick_t - dt, 0.0)
	# (behind the title nobody steers)
	ride_now = ride_plain > 0.0 and not keeps_mid and tube == Vector3.ZERO and in_drop <= 0.0 and (sim.state == SkaterSim.S.RIDE and sim.up.y > (ride_fly if air_on > 0.3 else ride_up) or sim.state == SkaterSim.S.AIR and not sim.vert_air)
	# (over an edge he has dropped off, slowly: there it steps round to see him)
	if over_t > 0.0 and stick == 0.0 and stick_t <= 0.0 and Vector2(sim.vel.x, sim.vel.z).length() < 3.0:
		ride_now = false
	begin_t = maxf(begin_t - dt, 0.0) if not _first else 0.0
	rode = 0.8 if rides > 0.0 else maxf(rode - dt, 0.0)
	rides = move_toward(rides, 1.0 if ride_now else 0.0, dt / (0.4 if over_t <= 0.0 else 0.2)) if not _first else (1.0 if ride_now else 0.0)


## Which way the picture is to look as he rides: his way, tight, and never against a stick that is held. (The lens goes round behind him, and aside for what stands there,
## in its own time: he is off the middle for that, the picture is not turned.)
func _view(dt: float) -> void:
	if _first or rides <= 0.0:
		view = pan if not _first else (goal_yaw if ride_now and not is_finite(edit_from) else yaw)
		view_v = 0.0
		bent = 0.0
		return
	# (round the same way as the lens)
	var go := _swing_to(0.0) - wrapf(view - yaw, -PI, PI)
	# (a turn that lasts it is behind in, as the games' cameras are; a short one it follows at once)
	var lasts := bends if sim.state == SkaterSim.S.RIDE and sim.up.y > 0.9 and ride_now and absf(go) < 1.2 else 0.0
	bent = lerpf(bent, lasts, 1.0 - exp(-dt / maxf(ride_late_in if absf(lasts) > absf(bent) and stick != 0.0 else ride_late_out, 0.01)))
	go -= clampf(signf(bent) * maxf(absf(bent) - ride_late_free, 0.0) * ride_late * smoothstep(ride_late_v, ride_late_v + 1.5, sim.vel.length()), -0.35, 0.35)
	if loose > 0.0 and not _still():
		var by := _law(go, view_v, sim.vel.length(), dt)
		view_v = by
		view = wrapf(view + by * dt, -PI, PI)
		return
	var sv := _spring(view, view_v, view + go, view_half, dt)
	var dy := clampf(sv.x - view, -most_v * dt, most_v * dt)
	view_v = clampf(sv.y, -most_v, most_v)
	var may := _may(dy, view, dt)
	if may != dy:
		dy = may
		view_v = may / maxf(dt, 0.001)
	view = wrapf(view + dy, -PI, PI)


## Which way it was to go so long ago: what he does is seen before the lens does it (a filmer's hand, and no picture that moves as the key goes down).
func _a_moment_ago(goal: float, dt: float) -> float:
	_goals.append(goal)
	var back := int(round(loose_wait / maxf(dt, 0.001)))
	while _goals.size() > back + 1:
		_goals.remove_at(0)
	return _goals[0]


## How quickly it goes round, as theirs do: first order, with a cap, softly.
func _law(angle: float, was: float, sp: float, dt: float, hidden := 0.0) -> float:
	var soft := loose_soft
	var tau := lerpf(loose_slow, loose_tau, smoothstep(1.0, 4.0, sp))
	if begin_t > 0.0 or put_t > 1.2:
		# (begun beside a wall, or put on his board: it is soon behind him)
		tau = 0.12
	# (far behind his way: a little quicker)
	var cap := lerpf(loose_cap, loose_far, smoothstep(loose_a, loose_b, absf(angle)))
	var usual := cap
	# (he rolls the other way: behind him again, steered or not; as slow as he is turned it would be before him as long as the key is held)
	cap = lerpf(cap, loose_round, smoothstep(0.75, 1.3, absf(angle)))
	# (... and has no room where it is: quicker than it is squeezed)
	cap = lerpf(cap, maxf(cap, 3.6), maxf(smoothstep(0.75, 1.3, absf(angle)) * smoothstep(2.6, 1.6, reach), smoothstep(0.02, 0.06, _cramped)))
	# (on an edge that goes round a corner, or that he has come on to from beside it: the pier of it would be between)
	if sim.state == SkaterSim.S.GRIND and not sim.stall:
		var soon := maxf(smoothstep(0.0, 0.3, bends_t), smoothstep(0.5, 0.9, absf(angle)))
		tau = lerpf(tau, 0.09, soon)
		cap = lerpf(cap, maxf(cap, 2.0), soon)
	# (along a steep wall he is filmed from its open side, before its corner is between)
	tau = lerpf(tau, 0.12, absf(along_w))
	cap = lerpf(cap, maxf(cap, 2.4), absf(along_w))
	# (something is between: out from behind it)
	tau = lerpf(tau, 0.10, hidden)
	cap = lerpf(cap, maxf(cap, lerpf(loose_out, loose_out2, smoothstep(0.65, 0.95, cover))), hidden)
	if begin_t > 0.0:
		cap = maxf(cap, 2.2)
	# (soft: at 25 degrees behind two thirds of the most, not at the stop)
	var rate := signf(angle) * cap * (1.0 - exp(-absf(angle) / (cap * tau)))
	# (no quicker than 89 degrees a second, but for what is above)
	if cap == usual:
		rate = clampf(rate, -loose_far, loose_far)
	# (the leash: it is never further behind his way than so; there it turns as fast as he does. Ryan, Dec 1, 22:1x: "it's like a little bit more locked behind the skater than ours is. Ours tends
	# to drift off center quite often"; theirs is 25 and 20 degrees behind at most)
	var raw := angle + wrapf(goal_raw - goal_yaw, -PI, PI)
	if leash1 > 0.0 and raw * goal_v > 0.0 and (sim.state == SkaterSim.S.RIDE or sim.state == SkaterSim.S.GRIND):
		var on := smoothstep(leash0, leash1, absf(raw))
		if absf(goal_v) * on > absf(rate) or rate * goal_v < 0.0:
			rate = lerpf(rate, goal_v, on)
		soft = lerpf(soft, 0.03, on)
	return lerpf(was, rate, 1.0 - exp(-dt / soft))


## How much of him something hides: five lines from him to where the lens is.
func _covers(dt: float) -> void:
	var c: Vector3 = way_p[0] if way_p.size() > 0 else sim.pos
	var by := (c - eye).cross(Vector3.UP).normalized() * 0.35
	var n := 0
	for o: Vector3 in [Vector3.ZERO, by, -by, by * 2.2, by * -2.2]:
		n += int(sim.wq.ray(c + o, eye))
	# (on an edge: from where he will be in a moment, too)
	if sim.state == SkaterSim.S.GRIND:
		for i in [1, 2]:
			n += 2 * int(sim.wq.ray(way_p[i], eye))
	cover = lerpf(cover, minf(n / 5.0, 1.0), 1.0 - exp(-dt / 0.07)) if not _first else 0.0
	cover_e = smoothstep(0.15, 0.6, cover)


## A way round that it does not go while he rides.
func _barred(w: float) -> bool:
	# (where there is hardly any room for a lens behind him it does, rather than come into him; and where he is all but at a standstill and nobody steers)
	if begin_t > 0.0 and ride_now and not _first:
		return absf(w) > (maxf(ride_fan, begin_w) if begin_t > begin_half else ride_fan) + 0.01
	# (on an edge it is behind him along it, as theirs is: Ryan, Dec 1, 22:0x, "it seems a little odd that if he jumps on a ledge and is grinding it ... the camera's like off-center")
	if loose > 0.0 and sim.state == SkaterSim.S.GRIND and not sim.stall and not _first:
		return absf(w) > ride_fan + 0.01 and (reach if loose <= 0.0 else behind_room) > ride_least
	return ride_now and not _first and absf(w) > ride_fan + 0.01 and not (over_t > 0.0 and (sim.state == SkaterSim.S.AIR or stick == 0.0 and stick_t <= 0.0 and sim.vel.length() < 3.0)) and (reach if loose <= 0.0 else behind_room) > ride_least and (stick != 0.0 or stick_t > 0.0 or sim.vel.length() > ride_slow)


## No turn against the stick that is held (right is less yaw): none at all where it is behind his way, a slow one where it is far off it.
func _may(turn: float, from: float, dt: float) -> float:
	var held := stick if stick != 0.0 else (stick_was if stick_t > 0.0 else 0.0)
	# (up a wall that he will fly off a key is a spin)
	if ride_plain <= 0.0 or turn * held <= 0.0 or sim.state != SkaterSim.S.RIDE or _first or air_on > 0.3:
		return turn
	var off := wrapf(goal_yaw - from, -PI, PI)
	if off * turn < 0.0 or absf(off) < ride_hold:
		return 0.0
	var most := lerpf(ride_back, ride_far, smoothstep(1.1, 1.5, absf(off)))
	return clampf(turn, -most * dt, most * dt)


## A picture is panned so fast and no faster (quicker only when he would get out of the middle of it): what comes quicker is made up for after it.
func _pan(dt: float) -> void:
	var f := -global_transform.basis.z
	var to := atan2(f.x, f.z)
	if not _first and cuts == pan_cuts:
		# (which way he is from the lens)
		var him := to
		if way_p.size() > 0:
			var m := way_p[0] - global_position
			if Vector2(m.x, m.z).length() > 0.2:
				him = atan2(m.x, m.z)
		if rides > 0.0:
			# (it looks where it is turned to, not where he is in it: what the lens is late by, or aside, is room to the side he turns to)
			var by := wrapf(him - view, -PI, PI)
			begun = move_toward(begun, 0.0, begin_back * dt)
			by = wrapf(view + signf(by) * maxf(absf(by) - lerpf(ride_mid, land_mid, came) - begun, 0.0) - to, -PI, PI) * rides
			global_rotate(Vector3.UP, by)
			to += by
			tie = by
		else:
			tie = 0.0
		var d := wrapf(to - pan, -PI, PI)
		var most_pan := lerpf(PAN if not _still() else STAND_RATE, maxf(most_v, PAN), rides)
		most_pan = lerpf(most_pan, minf(PAN, wall_rate), on_wall)
		if loose > 0.0:
			most_pan = minf(most_pan, 4.4)
		var go := clampf(d, -most_pan * dt, most_pan * dt)
		if rides <= 0.0:
			# (just out of riding it comes back to him, it does not jump to him)
			go += signf(d) * minf(maxf(absf(d - go) - lerpf(calm_off, 0.30, maxf(on_wall, air_after)), 0.0), calm_after)
		if loose <= 0.0:
			go = _may(go, pan, dt)
		if rides > 0.0 or sim.state == SkaterSim.S.RIDE and ride_plain > 0.0:
			# (whatever is steered, he is in it: on a wall, too)
			var half_w := tan(deg_to_rad(fov) * 0.5) * 1.6
			var e := wrapf(him - pan - go, -PI, PI)
			go = clampf(go + signf(e) * maxf(absf(e) - atan(half_w * lerpf(ride_in, land_in, came)), 0.0), -maxf(back_rate * dt, absf(go)), maxf(back_rate * dt, absf(go)))
			e = wrapf(him - pan - go, -PI, PI)
			go = clampf(go + signf(e) * maxf(absf(e) - atan(half_w * lerpf(ride_out, land_out, came)), 0.0), -maxf(pan_most * dt, absf(go)), maxf(pan_most * dt, absf(go)))
		global_rotate(Vector3.UP, go - d)
		to = pan + go
	elif _first and ride_now and way_p.size() > 0 and not is_finite(edit_from):
		# (from the first picture on it looks his way, wherever the lens is)
		var m := way_p[0] - global_position
		var by := wrapf(atan2(m.x, m.z) - view, -PI, PI)
		begun = clampf(absf(by) - ride_mid, 0.0, 0.30 if loose <= 0.0 else 0.71)
		by = wrapf(view + signf(by) * maxf(absf(by) - ride_mid - begun, 0.0) - to, -PI, PI)
		global_rotate(Vector3.UP, by)
		to += by
		tie = by
	pan = wrapf(to, -PI, PI)
	pan_cuts = cuts


## A filmer on a board leans with him: two degrees in the hardest carve, no more than reads as that.
func _carve(dt: float) -> void:
	var to := 0.0
	if sim.state == SkaterSim.S.RIDE and sim.up.y > 0.85 and tube == Vector3.ZERO:
		to = clampf(bends * sim.vel.length() * look_roll, -0.036, 0.036)
	var sv := _spring(roll, roll_v, to, 0.16, dt)
	roll = sv.x if not _first else 0.0
	roll_v = sv.y if not _first else 0.0
	if absf(roll) > 0.0003:
		rotate_object_local(Vector3.FORWARD, -roll)


## Where the head is, as drawn when that is known.
func _crown(target: Vector3) -> Vector3:
	if _p_head != Vector3.INF and _p_head.distance_to(target) < 2.2:
		return _p_head + up_s * 0.14
	return target + up_s * 1.62


func _forget() -> void:
	_short.resize(FAN.size() * UPS.size())
	_short.fill(-1.0)
	_best = AHEAD_I
	_tight = 0.0
	lift = 0.0
	lift_v = 0.0
	stood = 0.0
	stood_v = 0.0


## The place of the lens for a direction w off where it is and a height e over the usual one.
func _spot(from: Vector3, w: float, e: float) -> Vector3:
	var dv := Vector3(sin(yaw + w), 0, cos(yaw + w))
	# a filmer stands on the ground; beside somebody on a wall or overhead, level with them
	return Vector3(from.x, _lens_y(from.y, up_s, ref_y, 0.0) + e + stood, from.z) - dv * d_now + dv.cross(Vector3.UP) * aside


## The height of the lens over nothing: a filmer stands on the ground; beside somebody on a wall, level with him; for an air off a wall, at its lip.
func _lens_y(mid: float, up: Vector3, ref: float, when: float) -> float:
	var y := lerpf(mid + 0.15, ref + h_now + rise - low, _stands_up(up))
	return (y if air_on <= 0.0 else lerpf(y, _air_y(mid, when), air_on)) + crest_late


## It comes down no quicker than so, from over a lip and into the bowl after him.
func _crest_sinks(target: Vector3, dt: float) -> void:
	var was := crest_late
	crest_late = 0.0
	if _first or crest_w <= 0.0 or sim.vel.y >= 0.0 and sim.state == SkaterSim.S.AIR:
		crest_sunk = INF
		if was > 0.0:
			crest_late = maxf(was - crest_sink * dt, 0.0) if not _first else 0.0
		return
	var y := _lens_y(target.y, up_s, ref_y, 0.0)
	if crest_sunk == INF:
		crest_sunk = y + was
	crest_sunk = maxf(y, crest_sunk - crest_sink * dt)
	crest_late = crest_sunk - y


## ... and where it will be at WHEN[i], by then so far round from where it is now.
func _spot_then(i: int, w: float, e: float) -> Vector3:
	var to := Vector3.ZERO
	var p := way_p[i]
	if i == 0:
		to = _spot(p, w, e)
		to.y -= stood
	else:
		var a := yaw + w
		to = Vector3(p.x - sin(a) * d_now - cos(a) * aside, _lens_y(p.y, way_up[i], way_ref[i], WHEN[i]) + e, p.z - cos(a) * d_now + sin(a) * aside)
	# (a bank behind him is stood on)
	_met_at = -1.0
	if sim.wq.ray(p, to):
		_met_at = sim.wq.hit_pos.distance_to(p)
		if sim.wq.hit_n.y > 0.3:
			var up := _stands(p, to.x, to.y, to.z)
			if up > 0.0:
				to.y += up
				_met_at = sim.wq.hit_pos.distance_to(p) if sim.wq.ray(p, to) else -1.0
	return to


## How much higher a lens must be there for what is under it, a bank, a ledge: a filmer stands on that. No higher than STANDS over his middle:
## from further up it would be filmed from above, so there it has to come nearer instead; and not where what it stands on would hide his legs.
func _stands(p: Vector3, x: float, y: float, z: float) -> float:
	var top := Vector3(x, p.y + STANDS, z)
	if top.y <= y:
		return 0.0
	var r := 0.0
	var lens := top
	if sim.wq.ray(p, top):
		if sim.wq.hit_n.y < 0.3:
			return 0.0
		r = top.y - y
		lens = p.lerp(sim.wq.hit_pos, 0.93)
	elif sim.wq.ray(top, Vector3(x, y - 0.5, z)) and sim.wq.hit_n.y > 0.3 and String(sim.kinds.get(sim.wq.hit_group, "")) != "rail":
		r = clampf(sim.wq.hit_pos.y + 0.5 - y, 0.0, top.y - y)
		lens.y = y + r
	if r > 0.25 and sim.wq.ray(p + Vector3.DOWN * low_at, lens) and sim.wq.hit_pos.distance_to(p) > 1.2:
		# (over a block a little, if not so high that he is hidden behind its edge: not a hand over it)
		return minf(r, stands_less)
	return r


## A pipe is told by a box that reaches over its roof (the penstocks' is ridden over, too): in it is who has its other side over his head.
func _roofed(p: Vector3, up: Vector3) -> bool:
	return roof <= 0.0 or sim.wq.ray(p, p + up * roof)


## How much of the way from a to b is free for the lens, 0..1. Rays see thin sheets that a cast from a touching start does not.
func _free(a: Vector3, b: Vector3) -> float:
	var m := b - a
	var L := m.length()
	if L < 0.02:
		return 1.0
	var f := 1.0
	if sim.wq.ray(a, b):
		f = maxf((sim.wq.hit_pos - a).length() - R, 0.0) / L
	return minf(f, _ball(a, m, R))


## How much of the way m is free for a lens with so much room round it, 0..1. Five rays, not a ball that is swept: where a bowl is fourteen thousand triangles (the basin's
## hip) a ball takes a third of a millisecond to two and a half, a ray two thousandths.
func _ball(a: Vector3, m: Vector3, r: float) -> float:
	var L := m.length()
	if L < 0.02:
		return 1.0
	var d := m / L
	var f := 1.0
	if sim.wq.ray(a, a + m + d * r):
		f = clampf(((sim.wq.hit_pos - a).length() - r) / L, 0.0, 1.0)
	return minf(f, _rim(a, m, r))


## ... its rim alone.
func _rim(a: Vector3, m: Vector3, r: float) -> float:
	var L := m.length()
	var d := m / maxf(L, 0.001)
	var x := d.cross(Vector3.UP)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	var y := x.cross(d)
	var f := 1.0
	for o: Vector3 in [x, -x, y, -y]:
		if sim.wq.ray(a, a + m + o * r):
			f = minf(f, clampf((sim.wq.hit_pos - a).dot(d) / L, 0.0, 1.0))
	return f


## Is something within r of p? The nearest of it is in hit_pos and hit_n then.
func _lies(p: Vector3, r: float) -> bool:
	var least := INF
	var at := Vector3.ZERO
	var n := Vector3.UP
	for o: Vector3 in ROUND_IT:
		if sim.wq.ray(p, p + o * r):
			var d := sim.wq.hit_pos.distance_to(p)
			if d < least:
				least = d
				at = sim.wq.hit_pos
				n = sim.wq.hit_n
	if least == INF:
		return false
	sim.wq.hit_pos = at
	sim.wq.hit_n = n
	return true


## Is what stands between a and b only a post, a rail or a branch? Those may pass in front of a lens; a wall may not.
func _thin(a: Vector3, b: Vector3) -> bool:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.UP)
	if x.length() < 0.05:
		return false
	x = x.normalized()
	var y := x.cross(d)
	var n := 0
	for o: Vector3 in [x * 0.32, x * -0.32, y * 0.32, y * -0.28]:
		if sim.wq.ray(a + o * 0.35, b + o):
			n += 1
			if n > 1:
				return false
	return not _lies(b, R)


## How far round it has to go to look w off the way it would: right round, the way it is already going.
func _swing_to(w: float) -> float:
	if ride_now and not _first and absf(w) < ride_fan + 0.01:
		# (as he rides it is the way to behind him that is taken one way or the other, not the way to a little aside of that)
		var back := wrapf(goal_yaw - yaw, -PI, PI)
		if way != 0 and back * way < 0.0 and absf(back) > ride_long:
			back += TAU * way
		return back + w
	var go := wrapf(goal_yaw + w - yaw, -PI, PI)
	if way != 0 and go * way < 0.0 and absf(go) > (ride_long if ride_now else 2.1):
		go += TAU * way
	return go


## Right round him: to which side? The shorter way, the way it already goes, if there is room for a filmer there.
func _way_round(off: float, w: float) -> int:
	var best := 1
	var least := INF
	for d: int in [1, -1]:
		var all := absf(off) if off * d > 0.0 else TAU - absf(off)
		var c := 0.35 * all - 0.15 * clampf(yaw_v * d, -2.0, 2.0) - (0.4 if went_t > 0.0 and d == went else 0.0)
		var at_was := eye
		for k in range(1, WHEN.size()):
			var a := clampf(all, 0.0, most_v * WHEN[k]) * d
			var p := way_p[k]
			var to := _spot_then(k, a, lift)
			var room := (to - p).length()
			c += 1.5 * WORTH[k] * clampf(1.0 - (minf(_met_at, room) if _met_at >= 0.0 else room) / minf(room, 2.1), 0.0, 1.0)
			var lens_at := p + (to - p) * (clampf(_met_at / room, 0.0, 1.0) if _met_at >= 0.0 else 1.0)
			if sim.wq.ray(at_was, p.lerp(lens_at, 0.93)):
				c += 0.5 * WORTH[k]
			at_was = p.lerp(lens_at, 0.93)
		if c < least:
			least = c
			best = d
	return best


## How far it will have come round at WHEN[k] of `go` and what his way turns until then.
func _swung(k: int, go: float) -> float:
	var all := go + way_turn[k]
	return clampf(all * (1.0 - exp(-WHEN[k] / lerpf(SWING_T, 0.08, rides))), -most_v * WHEN[k], most_v * WHEN[k])


## One way to film him: from so far round, so much higher. Tried along the way the lens would take there, where he will be by then: how much of the
## arm is cut off by something, whether head and knees are seen past it, how near the lens comes to what stands beside its way.
func _rate(i: int) -> void:
	var w: float = FAN[i % FAN.size()]
	var e: float = UPS[i / FAN.size()]
	var go := _swing_to(w)
	var worst := 0.0
	var all := 0.0
	var beside := 0.0
	var jump := 0.0
	var near_to := minf(reach, 99.0)
	for k in range(0 if _first or absf(go) < 0.2 and fair < 0.5 else 1, WHEN.size() - (1 if _first else 0)):
		var p := way_p[k]
		var to := _spot_then(k, _swung(k, go), lift + (e - lift) * (1.0 - exp(-WHEN[k] / SWING_T))) if not _first else _spot_then(k, w + way_turn[k], e)
		var arm := to - p
		var L := arm.length()
		var enough := minf(L, ENOUGH)
		var cut := maxf(_met_at - R, 0.0) / maxf(L, 0.01) if _met_at >= 0.0 else 1.0
		if k < (1 if _first else 2) and cut >= 1.0:
			cut = minf(cut, _rim(p, arm, R))
		var a := clampf(1.0 - cut * L / enough, 0.0, 1.0)
		# quicker than it can be drawn in: something has come between it and him, and it would have to go through that
		if k > 0 and not _first:
			var t := WHEN[k] - WHEN[k - 1]
			jump += maxf(near_to - cut * L - DRAW_IN * 1.4 * t, 0.0) * WORTH[k]
			near_to = minf(cut * L, near_to + BACK_OFF * t)
		if a < 0.6:
			# head and knees past what stands between: a post, a ledge over his feet
			var u := way_up[k]
			var lens := p + arm * cut
			if sim.wq.ray(p + u * high_at, lens):
				a = minf(a + 0.40, 1.0)
			if sim.wq.ray(p - u * low_at - Vector3(arm.x, 0, arm.z).normalized() * -low_out, lens):
				a = minf(a + 0.40, 1.0)
			# (what is behind the lens is in nobody's way)
			if k > 0 and beside < 0.35 * WORTH[k] and (k == 1 or not _first):
				var b := Vector3(-arm.x, 0, -arm.z).normalized()
				var c := b.cross(Vector3.UP)
				for q in (7 if k < 3 else 4):
					# (to the sides, towards him, and low walls: aslant down)
					var o: Vector3 = [c, -c, (b + c) * 0.7, (b - c) * 0.7, (c + Vector3.DOWN) * 0.75, (Vector3.DOWN - c) * 0.75, (b + Vector3.DOWN) * 0.75][q]
					if sim.wq.ray(lens, lens + o * 0.5) and sim.wq.hit_n.y < 0.5:
						beside = 0.35 * WORTH[k]
						break
		a *= WORTH[k]
		worst = maxf(worst, a)
		all += a
	var s := 0.65 * worst + 0.35 * all / 2.4
	if s < 0.7:
		# a wall beside the lens fills the side of the picture
		var to := _spot_then(1, go + way_turn[1], e)
		var p := way_p[1]
		var r := (to - p).cross(Vector3.UP)
		if r.length() > 0.2:
			r = r.normalized() * CLEAR
			var at := Vector3(to.x, minf(to.y, p.y), to.z)       # a low one too
			if to.y > p.y + 0.1 and sim.vel.length() > 3.0 and sim.wq.ray(to, at):
				at.y = minf(sim.wq.hit_pos.y + 0.2, to.y)        # (not in the steps it stands on)
			var on := Vector3(p.x - to.x, 0, p.z - to.z).normalized() * CLEAR * 0.9
			for k: float in [1.0, -1.0]:
				# ... or one that it is about to pass
				var side := 0.0
				if sim.wq.ray(at, at + r * k):
					side = 1.0 - (sim.wq.hit_pos - at).length() / CLEAR
				var slant := r * k * 0.8 + on
				if sim.wq.ray(at, at + slant):
					side = maxf(side, 0.8 * (1.0 - (sim.wq.hit_pos - at).length() / slant.length()))
				s += BESIDE * side
	_short[i] = s + beside + minf(jump * JUMP_W, 0.9)


## Does anything hide his board from there (the first picture after a cut: a bench, the edge of a bed is not in the way of head and knees)?
func _hides_board(i: int, high_up := 0.1) -> bool:
	var at := sim.pos + Vector3.UP * high_up
	# (with a hand to spare: he rolls on)
	return sim.wq.ray(_spot_then(0, FAN[i % FAN.size()] + way_turn[0], UPS[i / FAN.size()]) + Vector3.DOWN * 0.15, at) and sim.wq.hit_pos.distance_to(at) > 0.2


func _cost(i: int) -> float:
	var s := _short[i]
	if s < 0.0:
		return 99.0
	var n := FAN.size()
	var k := i % n
	var j := i / n
	var l := _short[j * n + (k + n - 1) % n]
	var r := _short[j * n + (k + 1) % n]
	var w: float = FAN[k]
	var e: float = UPS[j]
	if _barred(w):
		return 99.0
	# (it takes its place behind him, if there is any room there at all)
	var behind := 4.0 * smoothstep(0.3, 0.8, absf(w)) if _first and ride_now else 0.0
	# (the first picture after a cut is taken from another side, 35 to 120 degrees off the one before it, as near behind him as that lets it: since
	# the picture before a fall is plain behind him, plain behind him again was no cut)
	var off_cut := absf(wrapf(goal_yaw + w - edit_from, -PI, PI)) if _first and is_finite(edit_from) else 1.0
	var cut_c := 3.0 * (1.0 - smoothstep(0.60, 0.70, off_cut)) + 2.5 * smoothstep(1.90, 2.15, off_cut)
	if _first and is_finite(edit_from):
		behind = 1.0 * smoothstep(0.3, 1.6, absf(w))
	# (when it takes its place there is all the choice there is: not at his back)
	var c := 2.6 * s * s + (3.0 if _first else 1.0) * s + 0.22 * (maxf(l, 0.0) + maxf(r, 0.0)) + cut_c + behind
	if _first and is_finite(edit_from) and sim.state == SkaterSim.S.RIDE and _hides_board(i):
		# (and where everything hides it, from where it hides least of him)
		c += 1.5 + (legs_cut if legs_cut > 0.0 and _hides_board(i, 0.45) else 0.0)
	var go := _swing_to(w)
	# the faster he rolls, the more it matters to see where to
	var sees := clampf((sim.vel.length() - 1.2) / 1.6, 0.0, 1.0) if sim.state == SkaterSim.S.RIDE and orbit == 0 else 0.0
	c += (lerpf(1.0, 1.90, sees) + BLIND_W * clampf(blind_t - 0.15, 0.0, 0.8)) * absf(w) / PI + 0.42 * minf(absf(go), PI) / PI
	c += (0.16 if e > 0.0 else (0.10 if e < 0.0 else 0.0)) + 0.10 * absf(e - lift) + (0.45 if _first and e > 0.0 else 0.0)
	if e > 0.0 and ride_land > 0.0 and ride_plain > 0.0:
		c += 0.5
	# (who lies is looked down at)
	if _was_down and e < 0.0:
		c += 0.8
	# (beside a ramp it has begun to come round one way: on that way, when he is down again)
	if went_t > 0.0 and go * went < -0.25:
		c += wall_back
	# (nobody who walks round him turns on his heel)
	if absf(go) > 0.25 and go * yaw_v < 0.0:
		c += 0.35 * clampf(absf(yaw_v) - 0.2, 0.0, 1.5)
	return c


## Where a run begins there is often a wall behind him: as near to behind his way as there is room for a lens at all, for in a second he is out of there, and it is behind him.
func _begins(from: Vector3) -> int:
	var n := FAN.size()
	var was := -1.0
	for most: float in [ride_fan, 1.10, 1.57]:
		var best := -1
		var least := INF
		# (at his height and higher)
		for i in n * 2:
			var w: float = FAN[i % n]
			var e: float = UPS[i / n]
			if absf(w) > most + 0.01 or absf(w) <= was + 0.01:
				continue
			var to := _spot(from, w, e)
			var room := (to - from).length() * _free(from, to)
			if room < begin_room:
				continue
			var c := 1.2 * absf(w) + 2.5 * clampf(1.0 - room / 2.2, 0.0, 1.0) + (0.35 if e > 0.0 else 0.0)
			if c < least:
				least = c
				best = i
		if best >= 0:
			return best
		was = most
	return -1


## Finds a direction with room, moves there, and puts the lens where nothing is between it and the skater.
func _settle(dt: float, from: Vector3) -> void:
	var n := FAN.size()
	way_p[0] = from
	if _short.size() != n * UPS.size():
		_forget()
	behind_room = _free(from, _spot(from, _swing_to(0.0), 0.0)) * d_now if loose > 0.0 and ride_now and not _first else 9.0
	# straight behind and a little to either side: usually that is all there is to it
	_odd = not _odd
	_rate(AHEAD_I)
	for k: int in [AHEAD_I - 1, AHEAD_I + 1]:
		if _barred(FAN[k]):
			_short[k] = -1.0
			continue
		if _first or _short[k] < 0.0 or (k == AHEAD_I - 1) == _odd:
			_rate(k)
	var open := _short[AHEAD_I] <= 0.0 and _short[AHEAD_I - 1] <= 0.0 and _short[AHEAD_I + 1] <= 0.0
	if ride_now and not _first and ride_fan < 0.3:
		open = _short[AHEAD_I] <= 0.02
	# (a cut after a fall is another side, but not across the line)
	if _first and is_finite(edit_from) and (absf(wrapf(goal_yaw - edit_from, -PI, PI)) < 0.6 or absf(wrapf(goal_yaw - edit_from, -PI, PI)) > 2.0):
		open = false
	# (... and where his board is not behind a bench or a ledge)
	var edit := _first and is_finite(edit_from) and sim.state == SkaterSim.S.RIDE
	if edit and _hides_board(AHEAD_I):
		open = false
	# (it is on its way to where he is seen)
	if seek_on > 0.0:
		open = true
		most_v = minf(most_v, seek_rate)
	if open:
		_tight = maxf(0.0, _tight - dt / 0.35)
		_best = AHEAD_I
		for i in _short.size():
			if i != AHEAD_I and i != AHEAD_I - 1 and i != AHEAD_I + 1:
				_short[i] = -1.0
	else:
		_tight = minf(1.0, _tight + dt / 0.15)
		if not _first:
			_rate(_best)
		if _first:
			# (when it takes its place it looks at all of them at once, at his height; from before him and from higher only when there is no room there)
			var some := INF
			for q in range(AHEAD_I - 4, AHEAD_I + 5):
				if absi(q - AHEAD_I) > 1:
					_rate(q)
				some = minf(some, _short[q])
			if edit and some <= 0.10 and not range(AHEAD_I - 4, AHEAD_I + 5).any(func(q: int) -> bool: return _short[q] >= 0.0 and _short[q] <= 0.3 and not _hides_board(q)):
				some = 1.0
			if some > 0.10:
				# (... from before him, and every second of them higher)
				for q in n:
					if absi(q - AHEAD_I) > 4:
						_rate(q)
				for q in range(n, n * 2, 2):
					_rate(q)
		else:
			for q in 4:
				if sim.wq.queries - _asked > MOST_ASKED:
					break
				_turn = (_turn + 1) % _short.size()
				for over in n:
					if not _barred(FAN[_turn % n]):
						break
					_turn = (_turn + 1) % _short.size()
				_rate(_turn)
		if _barred(FAN[_best % n]):
			_best = AHEAD_I
		var begins := _begins(from) if _first and ride_now and not is_finite(edit_from) else -1
		var b := _best
		var bc := _cost(_best) - 0.04
		for i in _short.size():
			var c := _cost(i)
			if c < bc:
				bc = c
				b = i
		_best = b if begins < 0 else begins
		if begins >= 0:
			begin_t = 1.0
			begin_w = absf(FAN[begins % n])
	var w: float = FAN[_best % n]
	var e: float = UPS[_best / n]
	# (squeezed: it goes where there is room, it does not jump there)
	if loose > 0.0 and _cramped > 0.05 and is_finite(cram_w):
		w = cram_w
	# right round: the way it is already going, else the way there is room for a filmer
	var off := wrapf(goal_yaw + (0.0 if ride_now and absf(w) < ride_fan + 0.01 else w) - yaw, -PI, PI)
	_way_t = _way_t + dt if absf(off) < 1.2 else 0.0
	if _way_t > 0.12 or _first:
		way = 0
	elif way == 0 and absf(off) > 2.3:
		# (the way he is steered)
		# (to behind him it is that far, whatever it would do about what stands there now: 15 degrees past him for a wall, and it went the long way round, over the wall)
		var off_way := wrapf(goal_yaw - yaw, -PI, PI) if ride_now and way_back > 0.0 else off
		way = -int(signf(stick)) if ride_now and stick != 0.0 else (_way_round(off_way, w) if not ride_now or absf(off_way) > ride_long else int(signf(off_way)))
	# the nearer he is to the lens, the quicker it has to get out of his way; through a narrow place it goes slower: the lens has to come nearer first
	var near_by := clampf((1.35 - (eye - from).length()) / 0.7, 0.0, 1.0) if not _first else 0.0
	var lim := most_v * (1.0 + 0.30 * _tight)
	if not _first:
		lim *= lerpf(clampf(1.0 - (reach - _soon_was) / 1.3, 0.35, 1.0), 1.0, maxf(blind, near_by))
	lim = minf(maxf(lim, back_rate * near_by), MOST)
	# (slow, on the level: round behind him no quicker than 126 degrees a second, however far it is)
	lim = lerpf(lim, minf(lim, maxf(back_flat, back_rate * near_by)), flat_w)
	if rides > 0.0:
		# (behind his way whatever stands there: nearer is what it comes for that)
		lim = lerpf(lim, most_v * lerpf(clampf(1.0 - (reach - _soon_was) / ride_room, ride_ease, 1.0), 1.0, maxf(near_by, smoothstep(0.3, 0.7, blind_t))), rides)
		lim = lerpf(lim, minf(lim, back_flat), flat_w)
	# (on a wall a filmer stands and pans; he goes round when the skater is down)
	if on_wall > 0.0:
		lim = minf(lim, lerpf(MOST, wall_rate, on_wall))
	# (after an air it swings back to riding with him: it does not whip round)
	if air_after > 0.0:
		lim = minf(lim, maxf(lerpf(air_rate, wall_rate, air_after), back_rate * near_by))
	put_t = maxf(put_t - dt, 0.0)
	if put_t > 0.0:
		lim = minf(lim, maxf(put_rate, back_rate * near_by))
	if loose > 0.0 and near_by > 0.0 and absf(_swing_to(w)) > 0.75:
		lim = maxf(lim, 3.4 * near_by)
	var sv := _spring(yaw, yaw_v, yaw + _swing_to(w), lerpf(follow if open or rides > 0.5 else maxf(follow, 0.16), minf(0.09, maxf(follow, 0.05)), near_by), dt)
	# (not in an air off a wall or going up to one: that is filmed as it was)
	if loose > 0.0 and air_on <= 0.0 and orbit == 0 and near_by < 0.5 and not _still():
		_covers(dt)
		var by := _law(_swing_to(w), yaw_v, sim.vel.length(), dt, cover_e)
		sv = Vector2(yaw + by * dt, by)
		lim = minf(maxf(lim, loose_cap), maxf(loose_far, absf(by))) if near_by <= 0.0 else lim
	# (off a drop it goes round something to see him: that way, and not there and back; down again it stays there a moment and comes back as one walks)
	var drops: bool = sim.state == SkaterSim.S.AIR and not sim.vert_air and sim.takeoff_kind == "pop" and _lands() and sim.takeoff_pos.y - sim.land_pos.y > one_drop
	if drops and not one_was:
		one_turn = 0.0
		one_t = 0.0
	one_was = drops
	if drops:
		lim = minf(lim, one_rate)
		one_t = one_hold + one_back
	elif sim.state == SkaterSim.S.BAIL or absf(bias) < 0.06 or absf(one_turn) < 0.15:
		one_t = 0.0
	else:
		one_t = maxf(one_t - dt, 0.0)
		# (not where something would come between if it stayed there)
		if one_t > 0.0:
			for i in range(1, 4):
				if sim.wq.ray(way_p[i], _spot_then(i, 0.0, lift)):
					one_t = 0.0
					break
		# (back; further round is another thing)
		if one_t > 0.0 and blind < 0.5 and (sv.x - yaw) * one_turn < 0.0:
			lim = minf(lim, 0.0 if one_t > one_back else lerpf(one_walk, lim, smoothstep(0.4, 0.0, one_t)))
	var dy := clampf(sv.x - yaw, -lim * dt, lim * dt)
	if drops:
		if absf(one_turn) > 0.15 and signf(dy) != signf(one_turn):
			dy = 0.0
			sv.y = 0.0
		one_turn += dy
	# (and no whip: what it turns by changes as a hand changes it)
	yaw_v = clampf(sv.y, -lim, lim)
	yaw = wrapf(yaw + dy, -PI, PI) if not _first else wrapf(goal_yaw + w, -PI, PI)
	bias = wrapf(yaw - goal_yaw, -PI, PI)
	_view(dt)
	sv = _spring(lift, lift_v, e, 0.16, dt)
	lift = sv.x
	lift_v = sv.y
	if _first:
		lift = e
	var bare := _spot(from, 0.0, lift)
	bare.y -= stood
	var then := _spot_then(1, _swung(1, _swing_to(w)), lift)
	var usual := _lens_y(way_p[1].y, way_up[1], way_ref[1], WHEN[1]) + lift
	var to_stand := maxf(_stands(from, bare.x, bare.y, bare.z), then.y - usual)
	if stands_soon > 0.0 and sim.vel.length() > 3.0 and sim.state == SkaterSim.S.RIDE:
		# (a block it will be over in a moment is not flown over at a hand's height)
		to_stand = maxf(to_stand, minf(_stands(way_p[1], then.x, then.y, then.z), stands_less))
		var soon := _spot_then(2, _swung(2, _swing_to(w)), lift)
		to_stand = maxf(to_stand, minf(_stands(way_p[2], soon.x, _lens_y(way_p[2].y, way_up[2], way_ref[2], WHEN[2]) + lift, soon.z), stands_less))
	# (down with him after an air: it does not stay up there)
	sv = _spring(stood, stood_v, to_stand, 0.09 if to_stand > stood else (lerpf(0.18, 0.08, clampf(ride_land * 6.0, 0.0, 1.0)) if sim.state == SkaterSim.S.RIDE else 0.18), dt)
	stood = maxf(sv.x, 0.0) if not _first else to_stand
	stood_v = sv.y if not _first else 0.0
	var want := bare + Vector3.UP * stood
	var arm := want - from
	var room := arm.length()
	var f := _free(from, want)
	if f < 1.0 and _thin(from, want):
		f = 1.0
	var allowed := room * f
	# no room at all where it is, but somewhere: a cut, as a film would
	_cramped = _cramped + dt if allowed < 0.68 and not _first else 0.0
	if _cramped > 0.05 and not (absf(_swing_to(w)) > 0.3 and _free(from, _spot(from, _swing_to(w), e)) * d_now > 1.2):
		# (not where it would rather go: then wherever there is most of it)
		var most_room := 1.2
		for i in _short.size():
			var wi: float = FAN[i % n]
			var ei: float = UPS[i / n]
			if _barred(wi):
				continue
			var r_i := _free(from, _spot(from, _swing_to(wi), ei)) * d_now * (1.0 - 0.12 * absf(wi))
			if r_i > most_room:
				most_room = r_i
				w = wi
				e = ei
	cram_w = w if loose > 0.0 and _cramped > 0.05 and not _first and air_on <= 0.3 else INF
	if _cramped > (0.05 if loose <= 0.0 or air_on > 0.3 else cut_wait) and absf(_swing_to(w)) > 0.3 and _free(from, _spot(from, _swing_to(w), e)) * d_now > 1.2:
		_cramped = 0.0
		yaw = wrapf(goal_yaw + w, -PI, PI)
		yaw_v = 0.0
		view = goal_yaw
		view_v = 0.0
		way = 0
		lift = e
		lift_v = 0.0
		want = _spot(from, 0.0, lift)
		arm = want - from
		room = arm.length()
		allowed = room * _free(from, want)
		reach = allowed
		eye = from + arm / maxf(room, 0.001) * minf(reach, room)
		eye_v = sim.vel if sim != null else Vector3.ZERO
		cuts += 1
		eye_was = eye
		hid = 0
	# what will be in the way in a moment counts now: it comes nearer in time, as a man would, and not from one picture to the next
	var soon := allowed
	if not _first and not (over_t > 0.0 and over_is > 0.0 and over_d == INF and sim.state != SkaterSim.S.AIR):
		# (an edge above him that it sees over from where it is going is no reason to come closer)
		var turn_to := _swing_to(w)
		for k in range(1, WHEN.size()):
			if sim.state == SkaterSim.S.AIR and sim.land_known and WHEN[k] > sim.land_t + 0.3:
				break
			var fa := way_p[k]
			var wa := _spot_then(k, _swung(k, turn_to), lift + (e - lift) * (1.0 - exp(-WHEN[k] / SWING_T)))
			var ff := maxf(_met_at - R, 0.0) / maxf((wa - fa).length(), 0.01) if _met_at >= 0.0 else (_free(fa, wa) if k < 2 else 1.0)
			if ff < 1.0 and not _thin(fa, wa):
				soon = minf(soon, maxf((wa - fa).length() * ff, 0.9) + DRAW_IN * WHEN[k])
	_soon_was = minf(soon, allowed)
	if _first:
		reach = allowed
		reach_v = 0.0
	elif allowed < reach:
		# a wall is between already: as fast as a lens can be carried on top of his own speed, and gathered up for
		var quick := maxf(STRIDE - sim.vel.length() * 0.9, 4.0)
		reach_v = move_toward(minf(reach_v, 0.0), -clampf((reach - allowed) / 0.045, 0.0, quick), HASTE * dt)
		reach = maxf(reach + reach_v * dt, allowed)
	elif soon < reach:
		# in good time
		reach_v = move_toward(reach_v, -clampf((reach - soon) / 0.09, 0.0, DRAW_IN * 1.7), 0.65 * HASTE * dt)
		reach = maxf(reach + reach_v * dt, soon)
	else:
		# back again, as a man steps back (with nothing between there is nothing to hold it: it is as far as it wants to be)
		var gap := (minf(allowed, soon) if f < 1.0 or soon < room else room + 0.3) - reach
		_free_t = _free_t + dt if f >= 1.0 and soon >= room else 0.0
		var of := smoothstep(0.15, 0.5, _free_t)
		reach_v = move_toward(maxf(reach_v, 0.0), clampf(gap / lerpf(0.22, 0.08, of), 0.0, lerpf(BACK_OFF, 9.0 if sim.vert_air and sim.state == SkaterSim.S.AIR else 4.8, of)), lerpf(BACK_ACC, 40.0 if sim.vert_air and sim.state == SkaterSim.S.AIR else 22.0, of) * dt)
		reach += minf(reach_v * dt, maxf(gap, 0.0))
	var pos := from + arm / maxf(room, 0.001) * minf(reach, room)
	# off the ground behind
	var top := Vector3(pos.x, maxf(pos.y, from.y) + 0.25, pos.z)
	if not sim.wq.ray(from, top) and sim.wq.ray(top, pos - Vector3.UP * 0.45) and sim.wq.hit_n.y > 0.1:
		pos.y = maxf(pos.y, sim.wq.hit_pos.y + 0.40)
	pos = _dry(pos, 0.45)
	if _first:
		eye = pos
		eye_v = Vector3.ZERO
		carry = Vector3(sim.vel.x, 0, sim.vel.z)
	else:
		# (carried along with him: what was looked at for walls is where the lens is, not where it will be)
		carry = carry.lerp(Vector3(sim.vel.x, 0, sim.vel.z) if sim.state != SkaterSim.S.BAIL else Vector3.ZERO, 1.0 - exp(-dt / 0.09))
		var r := RiderAnimator.spring_v(eye, eye_v, pos + carry * LAG, 0.045, dt)
		var most := STRIDE * dt * lerpf(1.0, 0.45, smoothstep(0.1, 0.9, back_t))
		var to_eye: Vector3 = r[0]
		var to_v: Vector3 = r[1]
		if reach < room - 0.02:
			# drawn in because of what comes between, it does not trail behind that
			var out := to_eye - from
			var far := minf(reach, room) + 0.10
			if out.length() > far:
				# (and gathers speed for it, and loses it again: a lens has weight)
				var gap := out.length() - far
				to_eye = from + out * (maxf(far, out.length() - sqrt(1.5 * HEAVE * gap) * dt) / out.length())
				to_v = (to_eye - eye) / dt
		# (whatever it is, not from one picture to the next)
		var more := to_eye - eye - go_was * dt
		if more.length() > HEAVE * dt * dt and sim.state != SkaterSim.S.BAIL:
			to_eye = eye + go_was * dt + more.limit_length(HEAVE * dt * dt)
			to_v = (to_eye - eye) / dt
		var st := to_eye - eye
		if st.length() > most and sim.state != SkaterSim.S.BAIL:
			eye += st * (most / st.length())
			eye_v = to_v.limit_length(STRIDE)
		else:
			eye = to_eye
			eye_v = to_v
	# (what it is about to touch it slows down at, in the pictures before it would be pushed off it: a lens has weight)
	if soft_zone > 0.12 and not _first and sim.state != SkaterSim.S.BAIL:
		var step := eye - eye_was
		var lies := INF
		var lies_at := Vector3.ZERO
		var lies_n := Vector3.UP
		if step.length() > 2.0 * dt:
			var way_to := step.normalized()
			for o: Vector3 in ROUND_IT:
				if o.dot(way_to) > 0.2 and sim.wq.ray(eye, eye + o * soft_zone) and sim.wq.hit_pos.distance_to(eye) < lies:
					lies_at = sim.wq.hit_pos
					lies = lies_at.distance_to(eye)
					lies_n = sim.wq.hit_n
		if lies < INF:
			var in_s := -step.dot(lies_n) / maxf(dt, 0.001)
			var may_s := sqrt(2.0 * soft_slows * maxf(lies - 0.125, 0.0))
			if in_s > may_s:
				var by_s := minf(in_s - may_s, HEAVE * dt)
				if not sim.wq.ray(eye, eye + lies_n * by_s * dt):
					eye += lies_n * by_s * dt
					eye_v += lies_n * by_s
	_never_behind(from)
	var goes := ((eye - eye_was) / maxf(dt, 0.001)).limit_length(STRIDE) if not _first else Vector3.ZERO
	heaved = (goes - go_was).length()
	go_was = goes
	eye_was = eye


## Last word: the lens sees something of him, and nothing is within a hand of it. What comes between (an edge he has dropped off, a corner)
## is passed as fast as a lens may be carried; where he is out of sight for more than five pictures, or the lens cannot get there, it is put
## there at once, as a film would cut.
func _never_behind(from: Vector3) -> void:
	var was := eye_was
	var seen := false
	for k in 2:
		var m := eye - from
		var L := m.length()
		if L > 0.05 and sim.wq.ray(from, eye):
			var hit := (sim.wq.hit_pos - from).length()
			var n := sim.wq.hit_n
			if hit < L - 0.5 and _thin(from, eye):
				break
			if k == 0:
				seen = _some_of_him(from, eye)
			if seen:
				break
			eye = from + m / L * maxf(hit - 0.12, 0.05)
			var into := eye_v.dot(n)
			if into < 0.0:
				eye_v -= n * into
		if _lies(eye, 0.12):
			var n2 := sim.wq.hit_n
			var deep := 0.12 - (eye - sim.wq.hit_pos).length()
			var to := eye + n2 * (deep + 0.005)
			if not sim.wq.ray(from, to):
				eye = to
				var into2 := eye_v.dot(n2)
				if into2 < 0.0:
					eye_v -= n2 * into2
	var dry := _dry(eye, 0.45)
	if dry.y > eye.y:
		eye = dry
		eye_v.y = maxf(eye_v.y, 0.0)
	var st := eye - was
	if not _first and st.length() > HOP and hid < (5 if loose <= 0.0 or air_on > 0.3 else 9) and sim.state != SkaterSim.S.BAIL:
		var across := st.cross(Vector3.UP).normalized()
		for o: Vector3 in [Vector3.ZERO, Vector3.UP, across, -across, Vector3.DOWN]:
			var on := was + (st.normalized() + o).normalized() * HOP
			if not sim.wq.ray(was, on) and not _lies(on, 0.10):
				eye = on
				hid += 1
				return
	hid = 0


## Head, chest, hips and feet: are two of them in sight of the lens?
func _some_of_him(from: Vector3, e: Vector3) -> bool:
	var foot := from - up_s * 0.85
	var known := _p_head != Vector3.INF and _p_chest != Vector3.INF and _p_head.distance_to(foot) < 2.4
	var n := 0
	for p: Vector3 in [_p_head if known else foot + up_s * 1.40, _p_chest if known else foot + up_s * 1.15, foot + up_s * (0.5 * (_p_chest - foot).dot(up_s) if known else 0.6), foot + up_s * 0.18]:
		var q := p + (e - p).normalized() * 0.12
		if not sim.wq.ray(q, e) and not sim.wq.ray(e, q):
			n += 1
	return n >= 2


## In a short air off a transition: what it stands on is so high.
func _up_with(y: float) -> float:
	return minf(y, lerpf(sim.takeoff_pos.y, y, 0.6) + 0.2)


## An air off a wall that lasts, or the way up to one: how much it is filmed as one.
func _air_begins(dt: float, target: Vector3, will: bool) -> void:
	var to := 0.0
	var air: bool = sim.state == SkaterSim.S.AIR and sim.vert_air and tube == Vector3.ZERO
	if air:
		var long := sim.air_t + sim.land_t if sim.land_known else 2.0 * sim.takeoff_vel.y / 9.81
		to = smoothstep(0.55, 0.75, long)
		air_big = move_toward(air_big, smoothstep(0.80, 1.15, long), dt / 0.2)
		if air_top == 0.0:
			air_hall = room_of.is_valid() and String(room_of.call(target)) == "hall"
			air_roof = 1.0 if (air_hall if room_of.is_valid() else sim.wq.ray(target + Vector3.UP * 0.5, target + Vector3.UP * 12.0)) else 0.0
			air_aside = _aside(target)
		var n0 := Vector2(sim.takeoff_up.x, sim.takeoff_up.z)
		var n1 := Vector2(sim.land_n.x, sim.land_n.z)
		var other := sim.land_known and n0.length() > 0.2 and n1.length() < 0.2 or n0.length() > 0.2 and n1.length() > 0.2 and n0.normalized().dot(n1.normalized()) < 0.75
		air_over = move_toward(air_over, 1.0 if other and sim.land_known else 0.0, dt / 0.25)
		if sim.vel.y < 0.0 and _lands() and not _first:
			var at := eye + eye_v * 0.12
			var stands: bool = sim.wq.ray(at + Vector3.UP * 0.4, at + Vector3.DOWN * 1.6) and sim.wq.hit_pos.y > sim.land_pos.y + 0.35
			air_over_deck = move_toward(air_over_deck, 1.0 if stands or air_over_deck > 0.0 else 0.0, dt / 0.20)
		crest_roof = sim.wq.hit_pos.y - 0.7 if crest_on > 0.0 and sim.wq.ray(target + Vector3.UP * 0.6, target + Vector3.UP * 5.0) else INF
		air_top = maxf(air_top, target.y - sim.takeoff_pos.y + maxf(sim.vel.y, 0.0) * maxf(sim.vel.y, 0.0) / 19.62)
	else:
		# (so fast he will leave the lip: what he has up the wall less what the rest of it takes, if it is round as far as he has come)
		if sim.up.y > 0.995:
			air_floor = sim.pos.y
		lip_will = 0.0
		if will:
			var steep := sqrt(maxf(1.0 - sim.up.y * sim.up.y, 0.0))
			var rest := clampf((sim.pos.y - air_floor) / maxf(1.0 - sim.up.y, 0.01), 0.8, 4.5) * maxf(sim.up.y, 0.0)
			var fast := sim.vel.y / maxf(steep, 0.25)
			var lip_v := sqrt(maxf(fast * fast - 19.62 * rest, 0.0))
			# (crouched he will pop: that much more)
			lip_will = smoothstep(0.2, 0.8, lip_v)
			crest_v = lip_v + (0.9 if sim.loading else 0.0)
			to = smoothstep(1.4, 2.4, lip_v + (0.9 if sim.loading else 0.0)) * smoothstep(0.6, 2.0, sim.vel.y)
			air_big = move_toward(air_big, smoothstep(2.4, 3.6, lip_v), dt / 0.15)
		else:
			air_big = 0.0
		if air_on > 0.0 and air_top > 0.0:
			air_roof = 0.0
		air_top = 0.0
		air_over = 0.0
		air_over_deck = 0.0
		air_yaw = pan + 0.5 * wrapf(yaw - pan, -PI, PI)
		if not _first:
			var c := global_transform.affine_inverse() * _crown(target)
			air_y0 = clampf(c.y / maxf(-c.z, 0.3) / tan(deg_to_rad(fov) * 0.5), -0.4, 0.5)
	air_on = move_toward(air_on, to, dt / (0.16 if to > air_on else 0.35)) if not _first else 0.0
	# a big one: over the lip with him
	var crest := 0.0
	if crest_on > 0.0 and not _first:
		# (under a roof, where from below he is dark before the dark of it; outside he has the sky behind him and stands high over the lip: filmed from below, as before. It is asked on the wall and
		# at the lip, not in the air)
		if air and not crest_flew or not air and lip_will > 0.0:
			crest_here = 1.0 if (String(room_of.call(target)) == "hall" if room_of.is_valid() else sim.wq.ray(target + Vector3.UP * 0.5, target + Vector3.UP * 12.0)) else 0.0
		if air:
			crest = crest_here * smoothstep(crest_from, crest_all, air_top)
		elif lip_will > 0.0:
			crest = crest_here * smoothstep(sqrt(19.62 * crest_from), sqrt(19.62 * crest_all), crest_v) * smoothstep(0.80, 0.35, sim.up.y)
	# (so high the lens is as he leaves the lip: it rises from there)
	if air and not crest_flew:
		crest_y0 = eye.y
	crest_flew = air
	crest_l = move_toward(crest_l, crest * crest_on, (crest_rate if crest > crest_l else crest_back) * dt) if not _first else 0.0
	crest_w = smoothstep(0.0, 1.0, crest_l)
	crest_to = move_toward(crest_to, crest * crest_on, dt / crest_quick) if not _first else 0.0
	crest_at = sim.air_t / maxf(_peak(), 0.1) if air else 0.0
	crest_edge = _crest_edge(target) if air and crest > 0.0 else Vector3.INF
	# (how it is framed and how far off: at once; how high it is: as a lens is carried)
	crest_in = maxf(crest_w, smoothstep(0.0, 1.0, crest_to))
	# (it is not let go of before that)
	if not air and to <= 0.0:
		air_on = maxf(air_on, minf(crest_w * 2.2, 1.0))


## Which way to the side there is more behind him at the peak than a post: 0 where it is all the same. In the hall: where a window or the skylight is behind him, and not
## the timber of the roof, a beam or the crane.
func _aside(target: Vector3) -> float:
	if air_aside_most <= 0.0 or _first:
		return 0.0
	var t := maxf(sim.vel.y, 0.0) / 9.81
	var at := target + Vector3(sim.vel.x, 0, sim.vel.z) * t
	var rise := maxf(sim.vel.y, 0.0) * maxf(sim.vel.y, 0.0) / 19.62
	at.y = sim.takeoff_pos.y + rise + 0.5
	var best := 0.0
	var least := INF
	var far := air_far + (air_far_up + air_more_up * clampf(rise - 1.0, 0.0, 2.2) if air_hall else 0.0)
	for k: float in ([0.0, -0.6, 0.6, -1.2, 1.2] if air_hall else [0.0, -1.0, 1.0]):
		var w := air_yaw + k * air_aside_most
		var l := Vector3(at.x - sin(w) * far, sim.takeoff_pos.y + air_low + (air_up if air_hall else 0.0), at.z - cos(w) * far)
		var u := (at - l).normalized()
		var r := u.cross(Vector3.UP).normalized()
		var near := 0.0
		for q: float in [-0.35, 0.0, 0.35]:
			var p := at + r * q
			if sim.wq.ray(p + u * 0.8, p + u * 12.0):
				near += 1.0 - sim.wq.hit_pos.distance_to(p) / 13.0
			if air_hall:
				for h: float in [0.0, 0.7]:
					near -= air_lit / 6.0 * _lit(l, p + Vector3.UP * h)
		near += 0.35 * absf(k)
		if near < least - 0.01:
			least = near
			best = k
	return best * air_aside_most


## What is behind a point in the turbine hall, from there: 1 a window, a door or the skylight, 0.4 the wall, 0 the dark of the roof, less a beam, a runway or a girder of
## the crane (tools/level/zones/hall.py; nothing of that has a body, so no ray finds it).
static func _lit(from: Vector3, at: Vector3) -> float:
	var u := (at - from).normalized()
	var t := INF
	var is_it := 0.0
	for x: float in [-3.4, 43.4]:
		var d := (x - at.x) / u.x if absf(u.x) > 0.001 else -1.0
		if d > 0.0 and d < t:
			t = d
			var p := at + u * d
			is_it = 0.4
			for w: Array in ([[-12.0, 8.2, 11.6], [-6.6, 8.2, 11.6]] if x < 0.0 else [[-12.0, 6.2, 10.6], [-7.4, 8.2, 11.6]]):
				if absf(p.z - w[0]) < 1.5 and p.y > w[1] and p.y < w[2]:
					is_it = 1.0
	for z: float in [3.4, -19.4]:
		var d := (z - at.z) / u.z if absf(u.z) > 0.001 else -1.0
		if d > 0.0 and d < t:
			t = d
			var p := at + u * d
			is_it = -0.2 if p.y > 11.3 and p.y < 12.0 else 0.4
			var bay := roundf((p.x + 1.0) / 6.0)
			var off := absf(p.x + 1.0 - 6.0 * bay)
			var door: bool = z > 0.0 and (bay == 1.0 or bay == 3.0 or bay == 5.0)
			if off < 1.5 and p.y > (7.4 if z < 0.0 else (8.4 if door else 5.2)) and p.y < 10.2 and (z > 0.0 or bay > 0.0):
				is_it = 1.0
			elif door and off < 2.1 and p.y < 6.0:
				is_it = 1.0
	for k: float in [-1.0, 1.0]:
		var d := (17.4 - 0.386 * k * (at.z + 8.0) - at.y) / (u.y + 0.386 * k * u.z) if absf(u.y + 0.386 * k * u.z) > 0.001 else -1.0
		if d > 0.0 and d < t and k * (at.z + u.z * d + 8.0) >= 0.0:
			t = d
			is_it = 1.0 if absf(at.z + u.z * d + 8.0) < 2.6 else 0.0
	# (before it: the lower chords of the trusses, the two girders of the crane)
	var d13 := (13.0 - at.y) / u.y if u.y > 0.001 else -1.0
	if d13 > 0.0 and d13 < t:
		var x := at.x + u.x * d13 + 3.6
		if absf(x - 5.9 * roundf(x / 5.9)) < 0.25:
			is_it = minf(is_it, -0.1)
	for x: float in [26.0, 28.0]:
		var d := (x - at.x) / u.x if absf(u.x) > 0.001 else -1.0
		if d > 0.0 and d < t:
			var y := at.y + u.y * d
			if y > 11.7 and y < 12.9:
				is_it = -0.4
	return is_it


## When he is at the peak, in seconds since he left (before it: where gravity says; after it: where it was).
func _peak() -> float:
	return sim.air_t + sim.vel.y / 9.81


## ... and how far down from it: 0 there, 1 when he comes down.
func _falls_by(when: float) -> float:
	if not sim.land_known:
		return 0.0
	var tp := _peak()
	return clampf((sim.air_t + when - tp) / maxf(sim.air_t + sim.land_t - tp, 0.15), 0.0, 1.0)


## ... and how much of the way round with him it has gone: slowly from a quarter of a second before the peak, evenly, nearly all of it when he comes down.
func _air_goes() -> float:
	var tp := _peak()
	var t0 := lerpf(tp - air_turns, minf(crest_round * tp, tp - air_turns), crest_w)
	var t1 := tp + air_done * maxf(sim.air_t + sim.land_t - tp, 0.15)
	t0 = lerpf(t0, tp - air_turns, crest_w * air_over)
	var x := clampf((sim.air_t - t0) / maxf(t1 - t0, 0.1), 0.0, 1.0)
	return lerpf(x, x * x * (3.0 - 2.0 * x), 0.5) * lerpf(1.0, crest_over_goes, crest_w * air_over)


## An air of more than a metre (0 to 1).
func _air_large() -> float:
	return smoothstep(1.08, 1.28, air_top)


## How high the lens is for an air: at the lip on the way up (in a large one a hand higher at the peak), and down with him to where he comes down, no higher than his
## hips there. On the way up the wall and down it: under his middle.
func _air_y(mid: float, when: float) -> float:
	if sim.state != SkaterSim.S.AIR or crest_w > 0.0 and not sim.vert_air:
		return lerpf(mid - (0.10 if sim.vel.y > 0.0 and sim.state != SkaterSim.S.AIR else 0.15), mid + (crest_wall if sim.vel.y > 0.0 and sim.state != SkaterSim.S.AIR else crest_down), crest_w)
	var big := _air_large()
	var at := (sim.air_t + when) / maxf(_peak(), 0.1)
	var q := _falls_by(when)
	var lip := sim.takeoff_pos.y + air_low + air_in_up * air_roof * smoothstep(0.0, 0.3, sim.air_t) * (1.0 - big)
	lip += big * (air_up * smoothstep(0.3, 1.0, at) + air_up_more * maxf(smoothstep(0.0, 0.3, q), air_over * smoothstep(0.5, 1.0, at)))
	var low_y := lerpf(lip, minf(sim.land_pos.y + air_hips, lip), q * q * (3.0 - 2.0 * q)) if q > 0.0 else lip
	if crest_w <= 0.0 and crest_to <= 0.0:
		return low_y
	# (it rises with him from the lip on)
	low_y = lerpf(low_y, mid - 0.15, crest_to)
	var top := lerpf(crest_up, crest_over_up, air_over)
	var over := mid + (lerpf(top, lerpf(crest_down, crest_over_up, air_over), q * q * (3.0 - 2.0 * q)) if q > 0.0 else lerpf(crest_wall, top, smoothstep(0.0, crest_by, at)))
	if q <= 0.0 and crest_lag > 0.0:
		var peak := sim.takeoff_pos.y + air_top + top
		over = lerpf(over, lerpf(minf(crest_y0, peak), peak, smoothstep(0.0, crest_rise, at)), crest_lag)
	return lerpf(low_y, minf(over, crest_roof), crest_w)


## How far off: the higher he goes the further, so that he and the lip go into one picture and he is not the smaller for it; nearer again as he comes down.
func _air_dist(usual: float) -> float:
	var big := _air_large()
	var low_d := lerpf(air_far + air_in * air_roof * (1.0 - big) + air_far_up * big + lerpf(air_more, air_more_up, big) * clampf(air_top - 1.0, 0.0, 2.2), usual - air_close + air_off, smoothstep(0.25 - 0.10 * big + air_late, 1.0 - 0.06 * big + air_late, _falls_by(0.0)))
	# (it does not go further off first)
	var off := lerpf(crest_d, crest_over_d, air_over)
	return lerpf(lerpf(low_d, minf(low_d, maxf(d_now, off)), crest_to), off, crest_w)


## How high an air is, as far as that counts for the picture of it (0 a metre and a half, 1 near three).
func _air_tall() -> float:
	return clampf((air_top - 1.5) / 1.3, 0.0, 1.0)


## Where his cap is to be at the peak (in a small one as low as the crop of the pairs wants it).
func _air_head() -> float:
	return lerpf(lerpf(0.46, air_head, air_big), lerpf(air_cap_0, air_cap_1, _air_tall()), _air_large())


## ... and the lip, all the way.
func _air_base() -> float:
	return lerpf(air_base, lerpf(air_lip_0, air_lip_1, _air_tall()), _air_large())


## Where his cap is to be in the picture: it rises to the peak, stays there a moment, and falls through the picture.
func _air_cap() -> float:
	if sim.state != SkaterSim.S.AIR:
		return air_from
	var q := _falls_by(0.0)
	if q > 0.0:
		return lerpf(_air_head(), air_to, smoothstep(0.12, 1.0, q))
	return lerpf(minf(air_y0, _air_head() - 0.40), _air_head(), smoothstep(0.0, 0.85, sim.air_t / maxf(_peak(), 0.1)))


## ... and how wide the lens: so that the lip is just in when his cap is as high as at the peak.
func _air_fov(target: Vector3) -> float:
	var cap := _crown(target) - eye
	var lip := _lip(target) - eye
	var up := sim.vel.y > 0.0
	if up:
		# (as wide as the peak will want it, all the way: he is not the larger at the lip for it and does not shrink as he leaves it)
		var more := maxf(sim.takeoff_pos.y + air_low + air_up - eye.y, 0.0) * _air_large()
		cap.y = maxf(cap.y, sim.takeoff_pos.y + air_top + 0.45 - eye.y - more)
		lip.y -= more
	lip.y += maxf((air_top if up else target.y - sim.takeoff_pos.y) - air_most, 0.0)
	var off := Vector2(cap.x, cap.z).length()
	var top := atan2(cap.y, lerpf(maxf(off, d_now), off, smoothstep(0.3, 0.9, sim.air_t / maxf(_peak(), 0.1))))
	var foot := atan2(lip.y, Vector2(lip.x, lip.z).length())
	var lo_y := _air_base()
	var foot2 := foot
	var lo_y2 := lo_y
	if (not up or air_over > 0.0) and _lands():
		# (and on the way down so that where he comes down is in it, too)
		var down := sim.land_pos - eye
		foot2 = lerpf(foot, minf(foot, atan2(down.y, Vector2(down.x, down.z).length())), _air_tips())
		lo_y2 = lerpf(lerpf(lo_y, maxf(air_foot, lo_y), _air_tips()), air_crop_y, _air_crop())
	var lo := tan(deg_to_rad(air_lens_0) * 0.5)
	var hi := tan(deg_to_rad(air_lens_1) * 0.5)
	for i in 8:
		var m := (lo + hi) * 0.5
		var h := atan(_air_head() * m)
		if atan(lo_y * m) + h < top - foot or atan(lo_y2 * m) + h < top - foot2:
			lo = m
		else:
			hi = m
	var peak := rad_to_deg(2.0 * atan(hi))
	if not up:
		# (nearer and nearer as he comes down: not so narrow that he is too large for it)
		return maxf(peak, rad_to_deg(2.0 * atan(1.35 / (2.0 * air_fall * maxf(eye.distance_to(target), 0.5)))))
	# (and until then as much wider as he is nearer: he stays as large as he will be there)
	var there := Vector2(d_now, sim.takeoff_pos.y + air_top - eye.y).length()
	return clampf(rad_to_deg(2.0 * atan(hi * there / maxf(minf(eye.distance_to(target), eye.distance_to(_crown(target))), 0.5))), peak, air_lens_w)


## ... over the lip: he is a third of the picture, and his cap, the lip and where he comes down are in it.
func _crest_fov(target: Vector3, deck: Vector3, air: bool) -> float:
	var crown := _crown(target) - eye
	var cap := atan2(crown.y, Vector2(crown.x, crown.z).length())
	if not air:
		return crest_lens
	var foot := 0.0
	var lip := _crest_lip(target)
	var q := lip - eye
	foot = atan2(q.y, Vector2(q.x, q.z).length())
	if _lands():
		# (and where he comes down, from just before the peak on)
		q = sim.land_pos - eye
		foot = lerpf(foot, minf(foot, atan2(q.y, Vector2(q.x, q.z).length())), _crest_lands())
	var lo := tan(deg_to_rad(crest_lo) * 0.5)
	var hi := tan(deg_to_rad(crest_hi) * 0.5)
	for i in 8:
		var m := (lo + hi) * 0.5
		if atan(crest_cap * m) + atan(crest_lip * m) < cap - foot:
			lo = m
		else:
			hi = m
	# (while the tilt is not there yet: the lip stays in by a wider lens)
	var now := global_transform.affine_inverse() * lip
	if crest_keep > 0.0 and now.z < -0.3:
		hi = maxf(hi, clampf(now.y / now.z / crest_keep, 0.0, tan(deg_to_rad(crest_keep_lens) * 0.5)))
	# (and no larger than that, cap to board as they are seen over each other)
	var at := deck - up_s * 0.06 - eye
	var tall := absf(cap - atan2(at.y, Vector2(at.x, at.z).length()))
	return clampf(maxf(rad_to_deg(2.0 * atan(hi)), rad_to_deg(2.0 * atan(tan(tall * 0.5) / lerpf(crest_size, crest_size_down, _falls_by(0.0))))), crest_lo, crest_hi)


## The lip under him as far as there is one: along the wall he left from where he left it, to where it ends (a pier, a hip: he flies out past it).
func _crest_lip(target: Vector3) -> Vector3:
	if crest_edge != Vector3.INF:
		return crest_edge
	return _lip(target)


## So much is made of where he comes down: from just before the peak on.
func _crest_lands() -> float:
	return smoothstep(1.8, -0.8, sim.vel.y)


func _crest_edge(target: Vector3) -> Vector3:
	var n := Vector3(sim.takeoff_up.x, 0, sim.takeoff_up.z)
	var o := sim.takeoff_pos
	var d := _lip(target) - o
	if n.length() < 0.2 or d.length() < 0.4:
		return o
	n = n.normalized()
	var at := o
	var k := clampi(ceili(d.length() / 0.4), 1, 8)
	for i in range(1, k + 1):
		var q := o + d * (float(i) / k) - Vector3.UP * 0.15
		if not sim.wq.ray(q + n * 0.6, q - n * 0.6):
			break
		at = sim.wq.hit_pos + Vector3.UP * 0.15
	return at


## ... and where his cap is to be in it: higher and higher as he rises, lower again as he comes down.
func _crest_cap() -> float:
	if sim.state != SkaterSim.S.AIR or not sim.vert_air:
		return crest_cap_wall if sim.vel.y > 0.0 and sim.state != SkaterSim.S.AIR else crest_cap_down
	var q := _falls_by(0.0)
	if q > 0.0:
		return lerpf(crest_cap, crest_cap_down, smoothstep(0.1, 1.0, q))
	return lerpf(crest_cap_wall, crest_cap, smoothstep(0.0, crest_by, crest_at))


## How far it may be tilted up at him, with the lens so wide: the lip stays a base line; from the peak on where he comes down comes in over the lower edge.
func _air_low(c: Transform3D, tn: float) -> float:
	var l := c * (_lip(sim.pos) + Vector3.UP * maxf(sim.pos.y - sim.takeoff_pos.y - air_most, 0.0))
	var a := atan2(l.y, -l.z)
	var up := a + atan(_air_base() * tn)
	if (sim.vel.y <= 0.0 or air_over > 0.0) and _lands():
		var g := c * sim.land_pos
		if g.z < -0.2:
			up = minf(up, lerpf(a, minf(a, atan2(g.y, -g.z)), _air_tips()) + atan(lerpf(lerpf(_air_base(), lerpf(air_foot, air_wall, _air_large()), _air_tips()), air_crop_wall, _air_crop()) * tn))
	return up


## Coming down in an air off a wall he grows evenly to how large he is at the touch, and after it he is no smaller for that (rounds/02/camera_judges_2: "he surges: small in 12, large in 14,
## smaller again by 16"; "the close camera's size, reached earlier and more gently"): what it comes nearer or goes further in that time is made up for by the lens.
func _grows(dt: float, air: bool, need: float) -> void:
	lens_own = fov
	if grow <= 0.0 or _first or _p_chest == Vector3.INF or sim.state == SkaterSim.S.BAIL or crest_in > 0.5:
		grow_on = false
		grow_down = 0.0
		return
	var d := maxf(eye.distance_to(_p_chest), 0.5)
	var own := log(1.0 / (2.0 * d * tan(deg_to_rad(fov) * 0.5)))
	if air:
		grow_down = 0.0
		if air_on <= 0.0 or not sim.vert_air or not _lands() or sim.vel.y > 0.0 or sim.land_t > grow_from:
			grow_on = false
			return
		if not grow_on:
			grow_on = true
			grow_at = own
		# (no smaller than it can still grow from, no larger than it can still come down from)
		var left := maxf(sim.land_t - grow_end, 0.0)
		var at := log(_rides_as_large(sqrt(sim.vel.length_squared() + 19.62 * maxf(sim.pos.y - sim.land_pos.y, 0.0))) * (grow_to - grow_tall * _air_tall()))
		var lo := at - grow_most * left
		var to := minf(lo + grow_soft * log(1.0 + exp(minf((own - lo) / grow_soft, 60.0))), at + grow_less * left)
		grow_at = clampf(to, grow_at - grow_less * dt, grow_at + grow_most * dt)
	elif grow_on:
		grow_down += dt
		grow_at = clampf(own, grow_at - lerpf(grow_back, 0.6, smoothstep(0.2, 0.7, grow_down)) * dt, grow_at + grow_most * dt)
		if absf(own - grow_at) < 0.004 and grow_down > 0.3 or grow_down > 1.6:
			grow_on = false
			return
	else:
		return
	fov = clampf(maxf(rad_to_deg(2.0 * atan(1.0 / (2.0 * d * exp(grow_at)))), minf(need, WIDE)), air_lens_0, WIDE)
	grow_at = log(1.0 / (2.0 * d * tan(deg_to_rad(fov) * 0.5)))


## How large a metre of him is at that speed as he rides, of the height of the picture.
func _rides_as_large(sp: float) -> float:
	var fast := smoothstep(look_v0, look_v1, sp)
	var faster := smoothstep(look_v2, look_v3, sp) if look_v3 > look_v2 else 0.0
	var f := lerpf(lerpf(look_f0, look_f1, fast), look_f2, faster) + opt_lens
	return 1.0 / (2.0 * maxf(lerpf(lerpf(look_d0, look_d1, fast), look_d2, faster) * opt_far, 0.8) * tan(deg_to_rad(f) * 0.5))


## The foot of the wall he comes down on: along the slope from there, downhill, until it is level.
func _foot_at() -> Vector3:
	if foot_of.distance_to(sim.land_pos) < 0.3:
		return foot_at
	foot_of = sim.land_pos
	foot_at = sim.land_pos
	var out := Vector3(sim.land_n.x, 0, sim.land_n.z)
	if out.length() > 0.05:
		out = out.normalized()
		for i in range(1, 12):
			var p := sim.land_pos + out * 0.4 * i
			if not sim.wq.ray(p + Vector3.UP * 1.5, p + Vector3.DOWN * 6.0):
				break
			foot_at = sim.wq.hit_pos
			if sim.wq.hit_n.y > 0.985:
				break
	return foot_at


## ... and in the last half second so far up in it that a picture cut to its middle (the pairs': 17 to 80 % of the height) has both, him and where he comes down.
func _air_crop() -> float:
	if air_crop <= 0.0 or not sim.land_known:
		return 0.0
	return air_crop * smoothstep(air_crop_t0, air_crop_t1, sim.land_t) * (1.0 if sim.vel.y < 0.0 else 0.0) * air_on


## ... how far it has tipped down to that.
func _air_tips() -> float:
	if sim.land_known and air_over > 0.0:
		# (on the other side of a spine, round a hip: at the peak already)
		var tp := _peak()
		var by := 0.25 * air_over
		return smoothstep(0.02 - by, 0.42 - by, (sim.air_t - tp) / maxf(sim.air_t + sim.land_t - tp, 0.15))
	return smoothstep(0.02 * (1.0 - _air_large()), 0.42, _falls_by(0.0))


## The lip under him: where he left it, as far along as he has come since.
func _lip(p: Vector3) -> Vector3:
	var n := Vector3(sim.takeoff_up.x, 0, sim.takeoff_up.z)
	if n.length() < 0.2:
		return sim.takeoff_pos
	var along := n.normalized().cross(Vector3.UP)
	return sim.takeoff_pos + along * (p - sim.takeoff_pos).dot(along)


## Is it known where he comes down, and is that a place to come down on?
func _lands() -> bool:
	return sim.land_known and not _wet(sim.land_pos)


func _wet(p: Vector3) -> bool:
	for w: Dictionary in sim.water:
		if p.x > w.min[0] and p.x < w.max[0] and p.z > w.min[1] and p.z < w.max[1] and p.y < float(w.level) + 0.05:
			return true
	return false


## No filmer goes under water: the point, raised to so much over the surface where there is any.
func _dry(p: Vector3, over: float) -> Vector3:
	for w: Dictionary in sim.water:
		if p.x > w.min[0] and p.x < w.max[0] and p.z > w.min[1] and p.z < w.max[1]:
			p.y = maxf(p.y, float(w.level) + over)
	return p


## Whatever else the picture does, the feet and the head are in it: tilted just as far as that needs. In an air it is tilted down besides, to where he
## comes down and to the lip he left, as far as his head stays under what is cut off above it.
func _keep(deck: Vector3, target: Vector3, dt: float) -> void:
	var half := deg_to_rad(fov) * 0.5
	var c := global_transform.affine_inverse()
	var fq := c * (deck - up_s * 0.06)
	var hq := c * _crown(target)
	var tilt := 0.0
	var soft := 0.0
	var led := 0.0
	if fq.z < -0.2 and hq.z < -0.2:
		var low := atan2(fq.y, -fq.z) + half * 0.95      # below this the feet are cut off
		var top := atan2(hq.y, -hq.z) - half * 0.95
		if low < 0.0 and top > 0.0:
			tilt = (low + top) * 0.5
		elif low < 0.0:
			tilt = low
		elif top > 0.0:
			tilt = top
		if sim.state == SkaterSim.S.AIR:
			var head_a := atan2(hq.y, -hq.z)
			var head_top := atan((HEAD_TOP if raised < 1.0 else head_hop) * tan(half))
			# (his head goes up quicker than the picture is tilted: where it will be then)
			var rising := clampf((head_a - _head_a) / maxf(dt, 0.001), 0.0, 3.0) if _head_a < 5.0 else 0.0
			_head_a = head_a
			head_a += rising * lead
			if head_a > head_top:
				# (his head before everything: up with it, as long as the board stays in)
				soft = minf(head_a - head_top, maxf(atan2(fq.y, -fq.z) + half * 0.90, 0.0))
			elif _lands():
				var down := 0.0
				for p: Vector3 in [sim.land_pos, _lip(target) if sim.vert_air else sim.land_pos]:
					var q := c * p
					if q.z < -0.2:
						down = minf(down, atan2(q.y, -q.z) + half * 0.90)
				soft = minf(maxf(down, head_a - head_top), 0.0)
	if air_on > 0.0 and hq.z < -0.2:
		# an air off a wall: his cap where it is to be, the lip in, and he not out over the top
		var tn := tan(half)
		var cap_a := atan2(hq.y, -hq.z)
		var up := cap_a - atan(_air_cap() * tn)
		# (the picture's own pitch is led there, whatever he does to what it looks at)
		var is_at := asin(clampf(-global_transform.basis.z.y, -1.0, 1.0))
		if sim.state == SkaterSim.S.AIR and sim.vert_air:
			if (c * _lip(target)).z < -0.2:
				up = minf(up, _air_low(c, tn))
			up = maxf(up, cap_a - atan(lerpf(air_room0, air_room, _air_large()) * tn))
			if crest_in > 0.0:
				var over := cap_a - atan(_crest_cap() * tn)
				var l := c * _crest_lip(target)
				if l.z < -0.2:
					over = minf(over, lerpf(over, atan2(l.y, -l.z) + atan(crest_lip * tn), smoothstep(0.1, 0.5, crest_at)))
				var at := c * sim.land_pos
				if _lands() and at.z < -0.2:
					over = minf(over, lerpf(over, atan2(at.y, -at.z) + atan(crest_land * tn), _crest_lands()))
				over = maxf(over, cap_a - atan(0.66 * tn))
				up = lerpf(up, over, crest_in)
		elif crest_in > 0.0:
			# (on the wall, and when he is down: back to how he is filmed as he rides, with it)
			up = lerpf(up, cap_a - atan(lerpf(air_from, _crest_cap(), crest_in) * tn), crest_in)
		# (from seven tenths of a second before he comes down it turns down, so that the foot of the wall comes in, as far as he stays in it)
		var tip := 0.0
		if tip_most > 0.0 and sim.state == SkaterSim.S.AIR and sim.vert_air and sim.land_known and sim.vel.y < 0.0 and sim.land_t < tip_from:
			var g := c * _foot_at()
			if g.z < -0.2:
				tip = clampf(up - (atan2(g.y, -g.z) + atan(tip_foot * tn)), 0.0, tip_most) * (1.0 - crest_in)
			tip = minf(tip, maxf(up - (cap_a - atan(lerpf(tip_cap0, tip_cap, smoothstep(0.73, 0.60, sim.land_t)) * tn)), 0.0))
		air_tip = move_toward(air_tip, tip, (tip_rate if tip > air_tip else tip_back) * dt)
		up -= air_tip
		if not _air_led:
			air_pitch = is_at + tilt_soft
			air_pitch_v = 0.0
		var pv := _spring(air_pitch, air_pitch_v, is_at + up, lerpf(0.055, crest_soft, crest_in), dt)
		air_pitch = pv.x
		air_pitch_v = pv.y
		if crest_in > 0.0 and _air_led:
			# (no whip)
			var most := deg_to_rad(lerpf(220.0, crest_tilt, smoothstep(0.0, 0.3, crest_in))) * dt
			air_pitch = clampf(air_pitch, crest_pitch - most, crest_pitch + most)
			air_pitch_v = clampf(air_pitch_v, -most / maxf(dt, 0.001), most / maxf(dt, 0.001))
		crest_pitch = air_pitch
		led = air_pitch - is_at
		tilt *= 1.0 - air_on
	_air_led = air_on > 0.0
	if sim.state != SkaterSim.S.AIR:
		_head_a = 9.0
	# (looking steeply down at him, from the deck he dropped in from, from the edge he rolled off: he is low in the picture and where he goes is in it, not his hat and what is under him)
	if steep_from > 0.0 and fq.z < -0.2 and hq.z < -0.2 and (sim.state == SkaterSim.S.RIDE or sim.state == SkaterSim.S.AIR and not sim.vert_air and over_t > 0.0) and air_on <= 0.0 and tube == Vector3.ZERO:
		var looks_at := asin(clampf(-global_transform.basis.z.y, -1.0, 1.0))
		# (a little too steep: inside what the pairs leave of the picture; far too steep: in the picture)
		var feet_to := lerpf(steep_feet0, steep_feet, smoothstep(steep_from, steep_from + 0.30, -looks_at))
		var by := clampf(-steep_from - looks_at, 0.0, maxf(atan2(fq.y, -fq.z) + atan(feet_to * tan(half)), 0.0))
		soft = maxf(soft, by)
		steep_now = maxf(steep_now - dt / 0.5, smoothstep(0.0, 0.20, by))
	else:
		steep_now = maxf(steep_now - dt / 0.5, 0.0)
	# (as he rolls and grinds his feet stay over the fifth of it under him: a little down with it where he would be lower, not where his cap would go out over the top)
	if raised >= 1.0 and raised < 2.5 and put_t <= 0.0 and back_t <= 0.0 and air_on <= 0.0 and tube == Vector3.ZERO and fq.z < -0.2 and hq.z < -0.2 and soft == 0.0 and (sim.state == SkaterSim.S.RIDE or sim.state == SkaterSim.S.GRIND):
		var tn2 := tan(half)
		var under := atan2(fq.y, -fq.z) + atan(feet_low * tn2)
		var cap_room := maxf(atan(0.64 * tn2) - atan2(hq.y, -hq.z), 0.0)
		soft = -minf(maxf(-under, 0.0), cap_room)
	# (a lens squeezed against him holds neither: it comes back to level, not at once)
	var sv := _spring(tilt_soft, tilt_soft_v, soft, 0.06 if air_on > 0.0 else lerpf(0.08, steep_ease, steep_now), dt)
	tilt_soft = sv.x if not _first else 0.0
	tilt_soft_v = sv.y if not _first else 0.0
	var was := tilt_now
	tilt_now = tilt if absf(tilt) > absf(tilt_now) else lerpf(tilt_now, tilt, 0.25)
	# (put on his board near the lens: not so quickly, 4 degrees a picture)
	var most_tilt := TILT if put_t <= 0.0 else put_tilt
	tilt_now = clampf(tilt_now, was - most_tilt * dt, was + most_tilt * dt)
	var all := tilt_now + (tilt_soft if absf(tilt_now) < 0.02 or tilt_now * tilt_soft > 0.0 else 0.0)
	if air_on > 0.0:
		all = lerpf(all, led, air_on)
		tilt_soft = lerpf(tilt_soft, led, air_on)
	if absf(all) > 0.0005:
		rotate_object_local(Vector3.RIGHT, all)
