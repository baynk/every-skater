class_name RiderAnimator
extends Node3D
## Turns the simulation into a body on a board, once per drawn frame.
## Target pose -> per-channel springs (so nothing can jump) -> legs solved onto the board.

const BigAir := preload("res://src/anim/big_air.gd")
const LIE := preload("res://src/anim/board_lie.gd")
const DECK := Board.DECK_TOP
const AXLE := Board.AXLE_Z
const SW := preload("res://src/anim/sway.gd")

signal touched(e: Dictionary)    # a foot or a hand of his has come down on something (what the sound hears: {e: foot_down or hand_down, v: how fast, pos})

var over := Callable()           # (seconds): goes over the pose as it is solved, before it is dressed (Fall.go_over: from his feet on to the board)
var sim: SkaterSim
var rig: RiderRig
var board: Board
var skel: Skeleton3D
var poses := {}

# interpolation between ticks
var _p0 := Vector3.ZERO
var _p1 := Vector3.ZERO
var _f0 := Vector3.FORWARD
var _f1 := Vector3.FORWARD
var _u0 := Vector3.UP
var _u1 := Vector3.UP
var _sw_prev := false
var _deck_turns := 0
var fold := 0.0
var fold_v := 0.0
var _state_prev := -1
var _first := true

# board frame as drawn (F) and the body's own frame (B), which has inertia of its own
var frame_basis := Basis.IDENTITY
var frame_pos := Vector3.ZERO
var snap_q := Quaternion.IDENTITY      # leftover board orientation jump (world), decays
var Bq := Quaternion.IDENTITY
var Bw := Vector3.ZERO
var w_ff := Vector3.ZERO
var look := Vector3.ZERO               # how far the body is already turned to meet the ground ahead
var look_w := Vector3.ZERO
var _Fq_prev := Quaternion.IDENTITY
var _jumped := false
var C := Transform3D.IDENTITY          # F space -> B space
var carry := Vector3.ZERO              # sideways part of the body's momentum, world
var carry_v := Vector3.ZERO
var _tick_vel := Vector3.ZERO
var _tick_first := true
var kdir := [Vector3.RIGHT, Vector3.RIGHT]
var kdir_v := [Vector3.ZERO, Vector3.ZERO]

# springs, actual (unmirrored) rider space, index 0 = left side
var h := Vector3(0, 0.8, 0)
var h_v := Vector3.ZERO
var qh := Quaternion.IDENTITY
var qh_v := Vector3.ZERO
var qc := Quaternion.IDENTITY
var qc_v := Vector3.ZERO
var qd := Quaternion.IDENTITY
var qd_v := Vector3.ZERO
var ua := [Vector3.DOWN, Vector3.DOWN]
var ua_v := [Vector3.ZERO, Vector3.ZERO]
var la := [Vector3.DOWN, Vector3.DOWN]
var la_v := [Vector3.ZERO, Vector3.ZERO]
var kn := [0.0, 0.0]

# feet on the deck, actual space
var ft := [Vector3(0, 0, -0.185), Vector3(0, 0, 0.2)]    # x, lift, z in deck space
var ft_toe := [90.0, 90.0]
var ft_roll := [0.0, 0.0]
var ft_att := [1.0, 1.0]               # 1 = on the board
var ft_over := [0.0, 0.0]              # how far it is held up over a board that turns
var ft_att_v := [0.0, 0.0]
var ft_free := [Vector3.ZERO, Vector3.ZERO]
var ft_free_q := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var foot_now := [Vector3.ZERO, Vector3.ZERO]             # where each foot was drawn, board space, and how fast it moved
var foot_vel := [Vector3.ZERO, Vector3.ZERO]
var foot_q_now := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var off_job := ["", ""]                # what the foot is off the board for: push, dab, back
var job_t := 0.0
var back_t := [0.0, 0.0]
var back_T := [0.15, 0.15]
var back_from := [Vector3.ZERO, Vector3.ZERO]
var back_v := [Vector3.ZERO, Vector3.ZERO]
var back_home := [Vector3.ZERO, Vector3.ZERO]
var back_q := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var job_from := Vector3.ZERO
var job_v := Vector3.ZERO
var job_q := Quaternion.IDENTITY
var step_t := [-1.0, -1.0]
var step_from := [Vector3.ZERO, Vector3.ZERO]
var step_goal := [Vector3.ZERO, Vector3.ZERO]
var step_toe := [0.0, 0.0]
var step_tw := [0.0, 0.0]                # ... and to which turn, as far as he knows by now
var contact := [true, true]            # for the slip meter
var sliding := [false, false]          # intended slide along the grip (ollie)
var plant_world := Vector3.ZERO
var planted := false
var plant_done := false
var push_k := 0.0
var push_v := Vector3.ZERO

# body dynamics
var kick_l0 := 0.0                     # the drop into a crouch, still to be felt by the legs (m/s)
var kick_c := Vector3.ZERO             # knocks still to be felt by chest, hips and arms (they take a few frames)
var kick_h := Vector3.ZERO
var jolt := 0.0                        # what the lock on an edge still has to do to his legs (m/s)
var kick_u := [Vector3.ZERO, Vector3.ZERO]
var kick_l := [Vector3.ZERO, Vector3.ZERO]
var comp := 0.0                        # leg compression after a landing (m, +down)
var comp_v := 0.0
var comp_a := 0.0                      # how hard the legs pushed in this frame's ticks
var comp_lim := 0.43                   # how much leg there is to give
var land_hard := 0.0                   # how much of a drop the last landing ended
var _comp0 := 0.0
var _carry0 := Vector3.ZERO
var comp_now := 0.0
var carry_now := Vector3.ZERO
var lean_up := Vector3.UP              # rider's own up, world
var climb_w := 0.0                     # he grinds up a slope
const NOSE_FIRST := 7.0                # degrees
var bend_w := 0.0                      # ... and how much of the lean of an edge that bends
var angle_w := 0.0                     # how much of a lean the trunk does not share (rolling)
var walls: Array = []                  # what stands beside him: [a point of it, its normal, how much nearer he will be in a moment]
var walls_by: Array = []               # ... and what is further off, but within reach of a lean or an arm
var roofs: Array = []                  # ceilings above him
var duck := Vector3.ZERO               # how far he ducks under them, in rider space
var duck_v := Vector3.ZERO
var duck_was := Vector3.ZERO           # ... and how far he had to, a picture ago
var shell: Array = []                  # what curves round him (a pipe's wall over his head): [point, normal], at his head, his chest, his hips ...
var shell_arms: Array = []             # ... and at his hands
var shell_h := [Vector3.ZERO, Vector3.ZERO]
var shell_p: Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]      # where those would be without it (world), and how fast they go
var shell_v: Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var shell_known := 0
var shell_near := false
var tucked := Vector3.ZERO             # how far he keeps in from it (world)
var tucked_v := Vector3.ZERO
var tucked_was := Vector3.ZERO
var bowed := Vector3.ZERO              # how far the trunk is turned in from it (rotation, world)
var bowed_v := Vector3.ZERO
var aside := Vector3.ZERO              # how far the hips keep off it, in hip space
var aside_v := Vector3.ZERO
var lean_off := Vector3.ZERO           # ... and how far the trunk is turned away from it
var lean_off_v := Vector3.ZERO
var chest_off := Vector3.ZERO          # how far the trunk is turned off the knees (hips space)
var chest_off_v := Vector3.ZERO
var chest_near := -1.0                 # how far chest and thighs would be in each other without that, a frame ago
var carve := 0.0                       # degrees of lean across, + to the toe side
var lean_v := Vector3.ZERO
var acc := Vector3.ZERO
var _vel_prev := Vector3.ZERO
var sway := 0.0
var w_load := 0.0
var ahead_w := 0.0                     # how far a grab that is pressed on the wall is in him, and which hand it will be (0 the front one)
var ahead_side := 1
var tall_t := 0.0                      # how long he has been stretched with POP held
var open_w := 1.0                      # how far the trunk is kept off the thighs in a crouch (not beside a wall)
var load_depth := 0.0
var bp := Vector3.ZERO                 # board local pitch, yaw, roll (deg)
var bp_v := Vector3.ZERO
var b_off := Vector3.ZERO
var b_off_v := Vector3.ZERO
var lie := LIE.new()                   # how the board lies on an edge
var lie_to := Transform3D.IDENTITY     # ... for the grind at hand
var come := 0.0                        # how much of that it is already brought to on the way down
var come_as := ""                      # ... for which grind,
var _so0 := Vector3.ZERO
var _so1 := Vector3.ZERO
var came_in := INF                  # how far beside the edge the frame is still
const END_HANGS := 0.05            # s after the end of an edge
var come_x := 0.0                # m to the right of the edge
var come_b := Vector3.ZERO             # to which turn and place;
var come_o := Vector3.ZERO
var come_db := Vector3.ZERO            # and what there still is of the one he meant before he thought better of it
var come_dbv := Vector3.ZERO
var come_do := Vector3.ZERO
var come_dov := Vector3.ZERO
var b_turn := Vector3.ZERO             # how far it is turned still against how it will lie
var b_turn_v := Vector3.ZERO
var b_first := false                   # (from below it is brought there first, and laid down then)
var b_ran := false                     # an edge has run out into the road under it
var pop_off := 0.0
var jump_t := -1.0
var grind_pop := false
var flip_start := false
var sy := 0.0                          # slide yaw as drawn, degrees
var sy_v := 0.0
var _slide_prev := 0.0
var sl_h := 0.0                        # how much of it hips and chest have taken (radians)
var sl_c := 0.0
var sl_hv := 0.0
var sl_cv := 0.0
var ff_p := [Vector3.ZERO, Vector3.ZERO]
var ff_v := [Vector3.ZERO, Vector3.ZERO]
var ff_s := [Vector3.ZERO, Vector3.ZERO]
var ff_c := [Vector3.ZERO, Vector3.ZERO]                 # how fast it was going when the flick began
var ff_q := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var grab_v := 0.0
var grab_goal := 0.0
var hy := 0.0                          # head turned against the chest, degrees
var hy_v := 0.0
var hy_goal := 0.0
var hy_ff := 0.0
var hs := Quaternion.IDENTITY          # head tilt
var hs_v := Vector3.ZERO
var arm_hi := 0.0                # how high arms may go: 0 as over flat ground, 1 as on an edge about to be lost
var arm_d := Vector3(0, 1, 0)    # which way the front arm is of where the back one would have it (chest space, x outward), see _air_arms
var arm_ph := [0.0, 0.0]         # where each is on its way round (rad), and where it was without that (under the sky)
var arm_was := [Vector3.ZERO, Vector3.ZERO]
var arm_v := [Vector3.ZERO, Vector3.ZERO]
var arm_pp := [Vector3.ZERO, Vector3.ZERO]      # which way each elbow bends, and how far
var arm_el := [0.0, 0.0]
var arm_own := [Vector3.ZERO, Vector3.ZERO]
var lid := [0.0, 0.0]            # ... each of them, at the moment (0 front, 1 back): on its way round, and down with him at a landing
var lid_to := [0.0, 0.0]
var lid_by := [0.0, 0.0]
var air_fu := [Vector3.INF, Vector3.INF]
var air_fl := [Vector3.ZERO, Vector3.ZERO]
var air_gu := [Vector3.ZERO, Vector3.ZERO]
var air_gl := [Vector3.ZERO, Vector3.ZERO]
var gd_w := [0.0, 0.0]                  # a hand goes out to a wall (left, right), how far,
var gd_n := Vector3.ZERO               # ... the wall, the way it faces,
var gd_t := 9.0                        # ... and how long ago he met it
var gd_by := false                     # (beside him, not before him)
var gd_u := [Vector3.ZERO, Vector3.ZERO]
var gd_l := [Vector3.ZERO, Vector3.ZERO]
var arm_lo := 0.0                      # ... and how little, when he just rolls
var board_yaw_extra := 0.0
var flick := ""
var flip_w := 0.0
var grab_w := 0.0
var grab_side := 1
var grab_point := Vector3.ZERO
var grab_hand := 0
var grab_at := Vector3.ZERO
var grab_pull := Vector3.ZERO          # how far the board is brought up to it (the board's space)
var grab_pull_v := Vector3.ZERO
var big := BigAir.new()                # airs off a transition that last: a path of their own
var hd_end := Vector3.ZERO             # where the hips were drawn
var grab_need := 9.0                   # how far the hand was short of it
var leg_spare := 1.0                   # how much further the leg that is folded most may fold
var fold_w := 0.0                      # how far the trunk is on its way to what the hand wants
var grab_was := ""
var grab_pose := "grab_indy"
var last_flip := ""
var flew := 0.0                        # he has flipped it in this air (and how far that is in his legs)
var flew_s := 0.0
var popped := 0.0                      # he comes down from a jump of his own on the street, and by how much shorter (m)
var low_by := 0.0
var facing := 1.0                      # +1 chest to the right of travel
var t := 0.0
var board_xf := Transform3D.IDENTITY   # world
var board_local := Transform3D.IDENTITY
var hidden_by_ragdoll := false
var rest := 0.0                        # standing easy: he has all but stopped
var st_now := "roll_a"                 # the stance he rolls in, the one before it, and what is left of that
var st_prev := "roll_a"
var st_x := 0.0
var st_t := 1.4
var st_n := 0
var gl := ""                           # what he looks at, when it is not where he goes: board, side, back, far
var gl_t := 0.0                        # for how long already, and for how long in all (s)
var gl_T := 0.0
var gl_wait := 1.2                     # how long until the next
var gl_n := 0
var gl_next := ""                      # (what it will be)
var gl_to := Vector2.ZERO              # where that is: to the side his chest faces, down (degrees)
var gl_out := 1.0                      # what is left of it when something else is wanted of him
var gl_now := Vector2.ZERO
var fo := [Vector3.ZERO, Vector3.ZERO]           # how he stands, off the way poses stand: to the toes, along the board (m), turned (degrees)
var fo_t := 1.0
var fo_n := 0
var bal_s := 0.0                       # how hard the balance has to be worked for, eased
var pushes := 0
var wob := 0.0                         # still catching balance from a rough landing
var wob_t := 0.0
var wob_dir := 1.0
var stum := 0.0                        # thrown forward by a knock
var dab_t := -1.0                      # back foot off and down for a moment to stay up
var land_lite := 0.0                   # ... and how much of a small one it is
var land_hand := 0                     # the hand that goes down when he comes down from high up (0 front, 1 back)
var dab_side := 1.0                    # ... to the side of his toes (1) or of his heels (-1)
var br_n := Vector3.ZERO               # what touched him: which way it pushed him (world), how hard (0 to 1.3), how long ago, and was it low
var br_k := 0.0
var br_t := 9.0
var br_low := false
var br_free := [true, true]            # the arms (left, right) that nothing is beside
var closed_w := 0.0                    # there is something over him (a pipe, a roof), or he is on his way over a lip
var shell_in := Vector3.UP             # (what an arm would be in faces that way)
var shell_w := 0.0
var goes_l := 1.0                      # (nothing else wants the trunk)
var surf_k := 1.0                      # what he rolls over gives him so much to do
var bounce := 0.0                      # his legs give and come back as he rolls
var st_dip := 0.0                      # ... how far he goes down as the weight goes over,
var st_z := 0.0                        # ... and where it is, from his front foot to his back one (m)
var turn_w := 0.0                      # how much of him rides a turn
var arm_dn := 0.0                      # ... and how much they hang, whatever he stands on
var arm_push := 0.0                    # ... and how much a push swings them
var sway_x := [Vector3.ZERO, Vector3.ZERO]   # arms that hang swing like what hangs: how far off the plumb line (of one, sideways),
var sway_v := [Vector3.ZERO, Vector3.ZERO]   # ... how fast,
var sway_l := [Vector3.ZERO, Vector3.ZERO]   # ... and the forearm a little later
var sway_p := [Vector3.ZERO, Vector3.ZERO]   # where the shoulder was, how fast it goes,
var sway_u := [Vector3.ZERO, Vector3.ZERO]
var sway_y := [0.0, 0.0]                     # ... and how it is pressed up or falls (m/s2)

# tracked motion: where the target pose comes from a piece of real skating, and how fast that piece moves
var clips := {}
var clip_w := 0.0                      # how much of this frame's target is tracked
var ff_h := Vector3.ZERO
var ffh_s := Vector3.ZERO
var ff_qh := Vector3.ZERO
var ff_qc := Vector3.ZERO
var ff_u := [Vector3.ZERO, Vector3.ZERO]                 # 0 front, 1 back
var ff_l := [Vector3.ZERO, Vector3.ZERO]
var _ca := Pose.new()
var _cb := Pose.new()
var air_clip := ""
var air_ct := 0.0
var air_prev := ""
var air_prev_ct := 0.0
var air_x := 0.0                       # what is left of the clip before
var air_n := 0
var arm_s: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   # what is this jump's own: -1 to 1
var land_clip := ""
var land_ct := 0.0
var land_w := 0.0
var land_y := 0.0
var land_s := 9.0                      # since he came down (s)
var land_s2 := 9.0
var land_deep := 0.0                   # how much of a drop that was
var land_soft := 0.0                   # ... and how much of it the slope under him has taken
var man_w := 0.0
var gb := ""                           # the tracked body a grind has, and where in its footage it is
var gb_t := 0.0
var gb_prev := ""
var gb_prev_t := 0.0
var gb_x := 0.0                        # what is left of the body before
var gb_n := 0
var _dt := 0.0166
var push_ct := -1.0
var push_rate := 1.0
var lead_s := 0.0
var lead_k := 34.0
var lead_h := 0.0                      # (the head before the shoulders, the hips after them)
var lead_b := 0.0
var tall_s := 0.0
var dragging := false
var drag_y := 0.0
var drg := 0.0
var brk_t := 0.0
var auto_all := 0.0
var tw_h := 0.0
var tw_hv := 0.0
var tw_c := 0.0
var tw_cv := 0.0
var land_in := 0.0
var leg_air := 0.0
var w_ride := Vector3.ZERO
var _was_ride := false
var foot_in := [Vector3.ZERO, Vector3.ZERO]      # how far a foot off the board is drawn in towards its hip
var leg_hold := Vector3.ZERO
var air_want := -1.0
var air_rate := 1.0
var flip_res := Vector2.ZERO
var cl_n := 0                          # how he catches this one: how far off level and off straight the board is (degrees: pitch, yaw, roll), and how long ago
var cl_lean := Vector3.ZERO
var cl_t := 9.0
var cl_caught := false
var cl_felt := false
var catch_jolt := 1.0                  # (0: a test sees what it does)
const CATCH_LATE := 0.084              # s: the front foot comes down on the board so much later than the back one ...
const CATCH_HOVER := Vector3(0.028, 0.050, -0.018)   # ... and is here over its place until then
var cl_now := Vector3.ZERO
var plant_y := 0.0
var plant_k := 0.0                     # how far the pushing foot has rolled through its stride
var off_t := 0.0                       # time since it left the ground
var push_dn := 0.17                    # this long after it has left the board the pushing foot comes down (s),
var push_up := 0.45                    # when the toes leave the ground again at the latest, and when it is over its bolts
var push_end := 0.90
var push_q0 := 0.0                     # when the foot left the board
var push_v0 := 3.0                     # how fast it went when that push began (m/s)
var push_at := 0.0                     # when it was down
var push_T := 0.44                     # how long it has to come back to the board (s) ...
var push_u := 0.0                      # ... and how much of that is over
var push_from := Vector3.ZERO          # its ankle where it left the ground (as the frame stood then:
var push_b := Basis.IDENTITY           # ... so)
var push_turn := [0.0, 0.0]            # ... and how far it was turned and tipped (degrees)
var push_tt := 10.0                    # how far its toes hang as it comes down (degrees): the further out the leg, the further
var push_far := 0.98                   # how far out the leg was when the toes left the ground (of all of it)
var push_ank := Vector3.ZERO
var push_fast := 0.5
var push_out := 0.0                    # the pushing leg is on the ground and goes out straight
var push_hp := Vector3.INF             # where the hips were wanted last
var push_w := 0.0                      # how much of his body is at it (it sinks into the stance he rolls in when the foot is back) ...
var push_air := 0.0                    # ... and how far the foot is on its way back
var push_ff := 0.0                     # how far the front foot has turned to point where he goes
var push_big := 0.0                    # how much of a push this one is: -1 a kick at the ground, 1 a long one, deep
var push_kind := 0
var again_w := 0.0
var again_let := false                 # (it does not come: he takes the foot up, and nothing hurries him)
var again_r := -1.0                    # (how long it was until the next one when that was looked at last)
var push_again := false                # another one comes at once: the foot does not go back to the board between them
var push_new := false                  # ... and has begun
var push_sink := 0.0
var shell_sky := true                  # nothing over him
var wind_w := 0.0                      # he is about to push
var ready_w := 0.0                     # ... and how ready he stays for the next one
var push_ph2 := 0.0                    # (the other arm, later)
var push_on_t := 0.0                   # the foot has been back on the board for so long
var push_ph := 0.0                     # where the swing of shoulders and arms is in a push: -0.5 wound up, 1 as the toes leave the ground
var push_low := 0.0                    # how much lower he pushes, under a ceiling (m)
var push_q := -1.0                     # how long he has been at a push, as far as it is seen: called off where the ground stands up
var push_off := false
var th_was := 0.0
var th_v := 0.0
var toe_bend := [0.0, 0.0]             # how far the toes are bent up (rad)
var knee_off := [Vector3.ZERO, Vector3.ZERO]     # how far a knee is turned away from a wall (x: rad, about the line from the hip to the ankle)
var knee_off_v := [Vector3.ZERO, Vector3.ZERO]
var toe_j := Vector3(0, 0.0525, 0.078)     # where the shoe bends, from the middle of its sole
# what the ground does ahead of him, and what legs do about it
var way_foot := 9.0                    # seconds until it curves up under him
var way_fall := 0.0                    # ... how far it goes down under him, and how soon
var way_edge := 9.0
var over_w := 0.0                      # over the edge of a bank
var way_rise := 0.0                    # ... how far it does, as far as he sees (rad)
var way_lip := 9.0                     # seconds until it ends
var lip_w := 0.0                       # he is about to fly off it
var lip_side := 0.0                    # ... and which way round he is going to come, as much as he knows (1 as SkaterSim.auto_turn_dir, 0 back as he went up)
var lip_told := 9                      # (tests and films that turn him by hand tell him)
var pump_b := 0.0                      # bent for it
var pump_w := 0.0                      # on a wall
var pump_s := 0.0                      # stretched against it
var pump_top := 0.0                    # how steep it was where he comes down from
var pump_c := 0.0                      # how much of a curve presses him just now
var tilt := 0.0                        # how much nearer level than the wall he left he has the board above it (rad)
var tilt_v := 0.0
var spin_most := 0.0                   # the fastest he has turned in this air (degrees a second)
var gqc_was := Quaternion.IDENTITY
var gqc_v := Vector3.ZERO
var steep := 0.0                       # how far the wall under him, or the one he left, is from ground to stand on: 0 to 1
var long_w := 0.0                      # how much of an air that is long enough to do something in
var spin_w := 0.0                      # how far the arms are drawn in to turn
var down_w := 0.0                      # how much of the way down is footage, in an air that did not begin as footage
var seat_by := 0.0                     # how far what keeps him off his seat takes its time, how far it is, how fast it goes
var seat_up := 0.0
var seat_upv := 0.0
var wall_off := 0.0                    # how far out of it that hand is told to be meanwhile
var flat_r := Vector3.ZERO             # how it is turned against the forearm, to lie on the wall
var flat_v := Vector3.ZERO
var flat_k := 0.0                      # how far the rig's hand is the drawn one
var flat_f := Vector3.ZERO             # which way its fingers lie
var wall_left := 1.0                   # seconds he has on the wall, as far as he can see, and how far he is pushing off it
var wall_leave := 0.0
var wall_out := 0.0                    # he comes off a wall: until the board is level again his legs stay under him, whatever the frame turns by
var wall_w := 0.0                      # how far a hand is on the wall he rides
const WALL_OVER := Vector2(0.62, 0.80)  # ... and how far out from straight over his feet they are while he rides it, his back to it and facing it (radians)
const WALL_HIP := 0.30                 # how near his hips come to it
var wall_v := 0.0
var wall_hand := 0
var wall_to := Vector2.ZERO            # where on it: up, along
var wall_at := Vector3.ZERO
var wall_up := Vector3.UP
var rode_at := Vector3.ZERO            # the wall he rode last
var rode_n := Vector3.ZERO
var rode_t := 9.0
var guess := {}                        # the edge he is about to lock on to, and how
var grab_off := false                  # the hand has let go in time for the landing, whatever the thumb does
var grab_len := 0.0                    # seconds the board has been held
var grab_kept := false                 # ... and longer than the thumb asks for
var hold_q := 0.0                      # how far through the hold he is, 0 to 1
var by_wall := [false, false]          # an arm that goes along a wall: where it is to go, and how fast that moves as he turns
var by_gu := [Vector3.ZERO, Vector3.ZERO]
var by_gl := [Vector3.ZERO, Vector3.ZERO]
var by_u := [Vector3.ZERO, Vector3.ZERO]
var by_l := [Vector3.ZERO, Vector3.ZERO]
var chin := 0.0                        # how much the face is kept from looking straight down (in the air)
var arc_on := false                    # an air off the legs: the hips go by the body's arc, not by the board's
var arc_t := -1.0                      # how long they have been on their way on to it
var arc_T := 0.12
var arc_e := Vector3.ZERO              # how far from it they were when he left, how fast they came, how hard they were pushed
var arc_leg := 0.0                     # when these legs left (a second jump in the air is a new one)
var wall_new := false                  # wheels on a wall: has the trunk been told
var wall_q0 := Quaternion.IDENTITY     # ... and where it was going till then
var B_was := Quaternion.IDENTITY       # the body's frame a picture ago
var arc_ax := Vector3.UP               # what is up for the hips in the air (rider space)
var arc_wall := 0.0                    # ... as far as it is the ground he comes down on
var arc_lv := 0.0                      # how fast legs moved the board in the last picture of it
var arc_bv := Vector3.ZERO                      # ... and the body went
var arc_room := 0.975                  # how high over the wheels the hips are to be by it now
var arc_h := 0.975                     # how high the hips will be over the wheels when they touch
var arc_hv := 0.0
var arc_keep := 0.0                    # ... and how much of the crouch he left with he goes on in
var roll_air := 0.0                    # how long ago the wheels rolled off what he stood on
var _l0 := 0.0                         # how far the legs have the board up under him, last tick and this one
var _l1 := 0.0
var _frac := 1.0
var _tick_bv := Vector3.ZERO
var hip_w := Vector3.ZERO              # the hips as drawn, in the world, and how fast they went
var hip_wv := Vector3.ZERO
var hip_low := 0.0                     # how much of their height is not the pose's: what legs, folds and ceilings gave
var leg_soft := 0.93                   # from where on a leg is slow to become straighter (of its length)
var lip_s := Vector3.ZERO              # how far behind it they are, and how fast that changes
var lip_sv := Vector3.ZERO
var lip_h1 := Vector3.INF
var lip_h2 := Vector3.INF
var va_on := false                     # an air above a wall: the hips fall freely from the lip to the wall, upright or lying over
var va_t := -1.0                       # how long they have
var va_y := 0.0                        # how high they are by that, and how fast that changes
var va_v := 0.0
var va_w := 0.0                        # ... and how much that counts (the body lies along the fall at first)
var lift := 0.0                        # how far over its place the board is drawn in the air, where the legs have it up for longer
var lift_v := 0.0
static var TRACE := OS.has_environment("TRACE_H")      # print what the body does, frame by frame (tests only)
const OLLIES := ["ollie_a", "ollie_hi", "ollie_b"]
const ROLL_Z := [-0.040, 0.045, 0.040, -0.045]      # where the weight is in each of the stances he rolls in, over the pose's own (m, + back)
const SURF_WORK := {"brick": 1.30, "asphalt": 1.12, "rough": 1.35, "gravel": 1.4, "grass": 1.4, "leaves": 1.25, "wood": 1.05, "bark": 1.05}      # over what is rough legs, hips and shoulders have more to do
const ARMS_WAIST := 0.30               # his waist: so far up from his hip joints to his neck (the navel is at 0.25, the elbow of an arm that hangs at 0.34)
const ARMS_KEEP := 0.13                # how much of an arm is the pose's while he just rides (the rest of it hangs) ...
const ARMS_PUSH := 0.85                # ... and while he pushes
const ARM_LEN := 0.60                  # what hangs from a shoulder, as a pendulum (m), and how much of its swing is lost (of critical)
const ARM_LOSS := 0.45
const CROUCH_LOW := 0.58               # no lower does he crouch for a pop (hips over the deck, m; people's lowest of forty) ...
const CROUCH_ROOM := 0.06              # ... and over the last of it he slows down
const OPEN_LEAST := 70.0               # trunk to thighs as it is aimed at, no less (deg; people's crouches 44 to 99, the middle 71) ...
const OPEN_FROM := 84.0                # ... and from there on it gives
const SINK := 0.14                     # how far he sinks after a long drop, besides what his legs have given (m)
const DOWN := "ollie_hi"               # whose way down he has out of an air that was not an ollie
# whose body goes with which flip, taken in turn; a long way down has its own
const FLIP_BODY := {
	"kickflip": ["kickflip", "kick_b"], "heelflip": ["heel"], "shove": ["shove"], "fs_shove": ["shove"],
	"treflip": ["tre"], "laser": ["heel", "tre"], "hardflip": ["kick_b", "varial"], "inward": ["heel", "varial"],
}
# bodies on an edge, taken in turn; across an edge a body faces the way it slides or has its back to it
const GRIND_BODY := {
	"5050": ["g_dt50", "grind50", "g_rus50", "g_oda50"], "50": ["g_five"], "nose": ["g_nose"], "crook": ["g_crook"],
	"smith": ["g_feeble"], "feeble": ["g_feeble"],
}
const ARC_H := 0.975                   # how high the hips are over the wheels when the legs are let down to land (pose units)
const ROLL_BODY := ["roll_a", "roll_b", "roll_c", "roll_d"]          # stances he rolls in, one after the other
const PUSH_BODY := ["push", "push_b", "push_c"]
# A push, from eleven tracked ones by eight skaters (tools/anim/push_parts.py). Off the board to the ground 0.17 s (0.09 to 0.27). On the
# ground 0.23 s (0.17 to 0.36): 0.65 m (0.30 to 1.03) back against the board, until the ankle is 0.71 m behind the one that stands. Then
# 0.44 s (0.36 to 0.57) to the board: the heel comes up to 0.45 m, the toes hang, the foot swings in behind the tail and comes forward over it.
# It points where he goes until it is over the board, and turns across in the last tenth of a second.
const DAB := [0.18, 0.58, 0.86]         # a foot put down for a moment to stay up: down, up, back (at 1.66 times the pace)
const PUSH_AIR := 0.46                 # from the ground to the board, if there is time (s) ...
const PUSH_ROLL := 0.13                # the last part of the stride, in which the heel comes up (s)
const PUSH_SIDE := 0.185                 # how far beside the middle of the board the foot goes down (people .12 to .33 m, the ones who go straight the nearer)
const PUSH_REACH := 0.985              # how far out the leg goes before the toes leave the ground
const TOUCH_TIP := 10.0                # the toes come down first (degrees): at least so far,
const TOUCH_MOST := 40.0               # ... and at most
const PUSH_LOW := 0.75                # how low the hips go for it at most (0.66 of standing: people, at 5.4 m/s)
# the way back, by tenths of it: what is left of the way along the board, what is left of the way to its middle, how far up
const BACK_Z := [1.0, 1.07, 1.04, 0.94, 0.79, 0.61, 0.42, 0.25, 0.11, 0.03, 0.0]
const BACK_X := [1.0, 1.0, 0.90, 0.72, 0.52, 0.33, 0.18, 0.08, 0.02, 0.0, 0.0]
const BACK_UP := [0.0, 0.102, 0.204, 0.278, 0.320, 0.330, 0.314, 0.270, 0.196, 0.100, 0.0]
const DAB_Z := [1.0, 1.03, 0.955, 0.84, 0.70, 0.55, 0.41, 0.28, 0.16, 0.07, 0.0]
const DAB_X := [1.0, 0.91, 0.70, 0.47, 0.28, 0.13, 0.04, 0.0, 0.0, 0.0, 0.0]
const DAB_UP := [0.0, 0.092, 0.175, 0.224, 0.242, 0.232, 0.198, 0.152, 0.105, 0.055, 0.0]
const BACK_YAW := [10.0, 10.0, 12.0, 16.0, 22.0, 31.0, 42.0, 55.0, 69.0, 82.0, 90.0]         # degrees off where he goes
const BACK_TIP := [66.0, 76.0, 79.0, 79.0, 75.0, 66.0, 54.0, 42.0, 30.0, 14.0, 2.0]          # toes hanging (degrees)
# the shoe bends at the ball, and what is in front of that: points of its sole, so far ahead of the hinge and so far below it (m)
const TOE_EDGE := [Vector2(0.023, 0.0507), Vector2(0.063, 0.0474), Vector2(0.083, 0.0435), Vector2(0.103, 0.0389), Vector2(0.112, 0.0325)]
const TOE_TIP := Vector2(0.103, 0.0389)   # the one he pushes off from last
const TOE_MOST := 46.0                 # how far it bends (degrees)
const POP_PITCH := 31.0                # where the tail of this board meets the ground
const BODY_TWIST := 70.0               # rad/s^2
# (a hand that goes out to a wall is kept off where the wall is by gd_sees, and off where it will be by the rest: the faster he comes, the sooner it has to be slowed)
var gd_sees := 1.0
const WALL_BY := 1.30                  # ... and this far off it is in the way of a lean or an arm
const WALL_NEAR := 0.55                # what is nearer than this beside him counts
# what must keep out of it, as it stands at rest: bone, point, radius
const WALL_LOW := [
	[RiderRig.HIPS, Vector3(-0.08, 0.975, 0.015), 0.125], [RiderRig.HIPS, Vector3(0.08, 0.975, 0.015), 0.125],
]
const WALL_HIGH := [
	[RiderRig.SPINE, Vector3(-0.06, 1.12, 0.02), 0.120], [RiderRig.SPINE, Vector3(0.06, 1.12, 0.02), 0.120],
	[RiderRig.UCHEST, Vector3(-0.175, 1.41, 0.0), 0.085], [RiderRig.UCHEST, Vector3(0.175, 1.41, 0.0), 0.085],
	[RiderRig.UCHEST, Vector3(-0.075, 1.36, 0.04), 0.128], [RiderRig.UCHEST, Vector3(0.075, 1.36, 0.04), 0.128],
	[RiderRig.HEAD, Vector3(0, 1.71, 0.07), 0.148],
]


func setup(s: SkaterSim, skeleton: Skeleton3D) -> void:
	sim = s
	skel = skeleton
	if skel.get_parent() == null:
		add_child(skel)
	rig = RiderRig.new()
	add_child(rig)
	rig.bind(skel)
	toe_j = rig.rest_g[RiderRig.LT].origin - rig.rest_g[RiderRig.LF].origin + Vector3(0, rig.ankle_h, -rig.sole_shift)
	toe_j.x = 0.0
	board = Board.new()
	add_child(board)
	board.build()
	load_poses()
	big.load_keys()
	_keep(self)
	_keep(big)
	_keep(lie)
	_keep(rig, RIG_HIS)


# What the rig knows of the pictures before this one
const RIG_HIS := ["rolled", "arm_e", "arm_ev", "arm_w", "arm_wv", "sit_up", "sit_upv", "walls", "reach_t", "reach_round", "reach_x", "reach_v", "let_over", "hand_was",
	"letting", "knee_turn", "knee_turnv", "arms_known", "across_at", "leg_gap", "arm_gap", "hand_ik", "hinge_c", "hinge_v", "neck_k", "hand_out"]
var _made: Array = []                  # what he was when he was made: [whose, {name: value}]


func _keep(o: Object, only: Array = []) -> void:
	var was := {}
	for p: Dictionary in o.get_property_list():
		var v: Variant = o.get(p.name)
		# (tables, and what is somebody else's, are no state)
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) or p.name == "_made" or v is Object or v is Callable or v is Dictionary or not only.is_empty() and not (p.name in only):
			continue
		was[p.name] = own(v)
	_made.append([o, was])


## A value of one's own: lists are not shared.
static func own(v: Variant) -> Variant:
	return v.duplicate(true) if v is Array or v is Dictionary else (v.duplicate() if typeof(v) >= TYPE_PACKED_BYTE_ARRAY else v)


## As he was when he was made, with nothing in it of what he did before: a run begins always the same, and so does what comes of it (a fall begins with
## how he is drawn: where his arms were on their way, what he looked at). `by`: which of his ways to do things he begins with (the same from the same place).
func fresh(by := 0) -> void:
	for m: Array in _made:
		var was: Dictionary = m[1]
		for k: String in was:
			(m[0] as Object).set(k, own(was[k]))
	guess = {}
	vary(by)
	teleport()


## How often he has done each thing by now, as far as it decides how he does it the next time.
func vary(by: int) -> void:
	st_n = by
	gl_n = by
	fo_n = by
	air_n = by
	gb_n = by
	cl_n = by
	pushes = by


func load_poses() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://anim/poses.json"))
	for k in d:
		poses[k] = Pose.from_dict(d[k], poses.get("ride"))
	# written for a leg of 0.84 m and an ankle 0.09 m up
	var sc := (float(rig.len_ul[0]) + float(rig.len_ll[0]) + rig.ankle_h) / 0.93
	for k in poses:
		var ps: Pose = poses[k]
		ps.hips = Vector3(ps.hips.x * sc, DECK + (ps.hips.y - DECK) * sc, ps.hips.z * sc)
	clips = MotionClip.load_all()


func P(n: String) -> Pose:
	return poses[n]


## Call after every physics tick.
func record_tick() -> void:
	_p0 = _p1
	_f0 = _f1
	_u0 = _u1
	_p1 = sim.pos + sim.snap_off
	_so0 = _so1
	_so1 = sim.snap_off
	_f1 = sim.fwd
	_u1 = sim.up
	_l0 = _l1
	_l1 = sim.legs_seen()
	if sim.switched != _sw_prev:
		_sw_prev = sim.switched
		if sim.deck_turns != _deck_turns:
			# the board was turned under the feet (revert): only the deck's names change
			_relabel_deck()
		else:
			# the frame turned round under an unturned body: carry every spring with it
			_relabel()
			_f0 = -_f0
	_deck_turns = sim.deck_turns
	var ang := maxf(_f0.angle_to(_f1), _u0.angle_to(_u1))
	if ang > 0.16 and not _first and sim.state == SkaterSim.S.AIR and absf(_slide_prev) > 5.0 and sim.slide_yaw == 0.0:
		# left the ground mid-slide: the frame took the board's yaw over, nothing really moved
		sy -= _slide_prev
		_bake_slide(0.0, 0.0)
		_refoot()
		_f0 = _f1
		_u0 = _u1
		_jumped = true
	elif ang > 0.16 and not _first and sim.state == SkaterSim.S.RIDE and _slide_prev == 0.0 and absf(sim.slide_yaw) > 20.0:
		# came down across the line of travel and slides: the frame turned to the travel, the board did not turn at all
		sy += sim.slide_yaw
		var ks := _slide_share(sim.slide_yaw * facing)
		_bake_slide(deg_to_rad(-sy * ks.x), deg_to_rad(-sy * ks.y))
		_refoot()
		_f0 = _f1
		_u0 = _u1
		_jumped = true
	elif ang > 0.16 and not _first:
		var b0 := _basis(_f0, _u0)
		var b1 := _basis(_f1, _u1)
		snap_q = (b0 * b1.inverse()).get_rotation_quaternion() * snap_q
		_f0 = _f1
		_u0 = _u1
		_jumped = true
	_slide_prev = sim.slide_yaw
	if (_p1 - _p0).length() > 0.6 and not _first:
		_p0 = _p1        # respawn
	# --- the board can stop dead or leave in an instant, the body above it cannot.
	# landing spring in the legs: a sixth of a second down, half a second back up (tracked: 0.15-0.25 and 0.3-0.6)
	var td := 1.0 / 120.0
	if jump_t >= 0.0:
		# legs drive the body up before and while the tail hits the ground
		jump_t += td
		if jump_t <= 0.050 and not arc_on:
			comp_v -= lerpf(27.0, 34.0, sim.pop_pow) * (1.0 - 0.8 * smoothstep(0.4, 3.5, sim.vel.y - (0.0 if sim.state == SkaterSim.S.RIDE else 3.6))) * td
		else:
			jump_t = -1.0
	_comp0 = comp
	_carry0 = carry
	var push := 0.0
	# on an edge the legs are set for it: less give, sooner still
	# (but the first of it shows: it locks in)
	var firm := lerpf(1.05, 1.75, smoothstep(0.18, 0.44, sim.grind_t)) if sim.state == SkaterSim.S.GRIND else (1.6 if sim.manual != 0 else 1.0)
	if comp_v > 0.0:
		if sim.state == SkaterSim.S.RIDE and sim.since_land < 0.5:
			# (off a kerb nobody squats: the less there is to take the sooner it is taken)
			firm *= lerpf(1.5, 1.0, smoothstep(2.0, 3.6, sim.land_impact))
		push = -36.0 * firm * comp - 10.8 * sqrt(firm) * comp_v
		# the deeper, the harder it gets
		if comp > 0.22:
			push -= (160.0 + 40.0 * comp_v) * (comp - 0.22) * (1.0 - 0.85 * land_hard)
		# legs stop before they are folded flat, and they do it over the whole of what is left
		var stop := smoothstep(0.35, 0.70, comp / comp_lim) * comp_v * comp_v / (2.0 * maxf(comp_lim - comp, 0.02))
		if land_hard > 0.0:
			# out of a big drop hard at first, and the last of it sinks (tracked: lowest 0.27 s after the touchdown)
			var sink := smoothstep(0.0, 0.25, comp / comp_lim) * comp_v * comp_v / maxf(comp_lim - comp, 0.02)
			stop = lerpf(stop, minf(sink, 92.0), land_hard)
		push = minf(push, -stop)
		if land_hard > 0.0:
			push = maxf(push, -92.0)
	else:
		# back up in half a second and a little past it, the way legs do (tracked: 0.47 s; a spring that only creeps
		# home took 0.86 s); out of a deep one the first of it takes its time
		push = -44.0 * firm * comp * (1.0 - 0.42 * land_hard * smoothstep(0.16, 0.34, comp)) - 10.2 * sqrt(firm) * comp_v
	comp_a = maxf(comp_a, absf(push))
	comp_v += push * td
	comp += comp_v * td
	var heavy := clampf((comp - 0.20) / 0.16, 0.0, 1.0)
	# what stops a body over a stopped board is its legs: they have so much and no more
	carry_v += (-170.0 * carry - lerpf(21.0, 16.0, heavy) * carry_v).limit_length(48.0) * td
	carry += carry_v * td
	if _tick_first:
		_tick_first = false
	elif sim.state != SkaterSim.S.BAIL:
		# (the body's speed: a board that legs bring up does not push him)
		var dv := sim.body_vel() - _tick_bv
		if sim.state == SkaterSim.S.AIR:
			dv.y += SkaterSim.G * td
		if dv.length() > 0.45 and dv.length() < 14.0:
			# a foot that is off the board does not jump with it
			for i in 2:
				if ft_att[i] < 0.5:
					foot_vel[i] = (foot_vel[i] as Vector3) - frame_basis.inverse() * dv
			var bu := Bq * Vector3.UP
			var au := dv.dot(bu)
			# where the board would have been with no contact this tick (one that came down on something: where the body would have been)
			var miss := _p1 - (_p0 + (_tick_vel if sim.state == SkaterSim.S.AIR else _tick_bv) * td)
			if miss.length() > 0.12:
				miss = Vector3.ZERO
			if au > 0.0:
				# board coming up into the body: landing, foot of a bank, pop
				var gain := 1.0
				if sim.state == SkaterSim.S.AIR:
					gain = 1.0 - minf(0.15, 0.35 / au)
				comp_v += au * gain
				comp += miss.dot(bu) * gain
			else:
				comp_v += au * 0.35
				comp += miss.dot(bu) * 0.35
			carry_v -= (dv - bu * au) * 0.8
			carry -= (miss - bu * miss.dot(bu)) * 0.8
	# the feet put the board to the side in the air; the body comes after it
	carry_v -= sim.feet_kick
	_tick_vel = sim.vel
	_tick_bv = sim.body_vel()
	if comp > 0.45:
		comp = 0.45
		comp_v = minf(comp_v, 0.0)
	if comp < -0.16:
		comp = -0.16
		comp_v = maxf(comp_v, 0.0)
	if carry.length() > 0.22:
		carry = carry.normalized() * 0.22


static func _basis(f: Vector3, u: Vector3) -> Basis:
	var z := -f
	var x := u.cross(z).normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z.normalized())


## The frame turned under feet that are off the board: they stay where they are.
func _refoot() -> void:
	var r := (_basis(_f1, _u1).inverse() * _basis(_f0, _u0)).get_rotation_quaternion()
	for i in 2:
		for a: Array in [ft_free, foot_now, foot_vel, ff_p, ff_v, ff_s, back_from, back_v]:
			a[i] = r * (a[i] as Vector3)
		for a: Array in [ft_free_q, foot_q_now, ff_q, back_q]:
			a[i] = (r * (a[i] as Quaternion)).normalized()
	job_from = r * job_from
	job_v = r * job_v
	job_q = (r * job_q).normalized()
	push_v = r * push_v


func _relabel() -> void:
	var r := Quaternion(Vector3.UP, PI)
	Bq = (Bq * r).normalized()
	B_was = (B_was * r).normalized()
	_Fq_prev = (_Fq_prev * r).normalized()
	kdir[0] = r * (kdir[0] as Vector3)
	kdir[1] = r * (kdir[1] as Vector3)
	kdir_v[0] = r * (kdir_v[0] as Vector3)
	kdir_v[1] = r * (kdir_v[1] as Vector3)
	h = Vector3(-h.x, h.y, -h.z)
	h_v = Vector3(-h_v.x, h_v.y, -h_v.z)
	leg_hold = r * leg_hold
	duck = r * duck
	duck_v = r * duck_v
	duck_was = r * duck_was
	qh = (r * qh).normalized()
	qc = (r * qc).normalized()
	qh_v = r * qh_v
	qc_v = r * qc_v
	for i in 2:
		ft[i] = Vector3(-ft[i].x, ft[i].y, -ft[i].z)
		ft_toe[i] = wrapf(ft_toe[i] + 180.0, -180.0, 180.0)
		step_from[i] = Vector3(-step_from[i].x, step_from[i].y, -step_from[i].z)
		step_goal[i] = Vector3(-step_goal[i].x, step_goal[i].y, -step_goal[i].z)
		step_toe[i] = wrapf(step_toe[i] + 180.0, -180.0, 180.0)
		step_tw[i] = wrapf(step_tw[i] + 180.0, -180.0, 180.0)
		ft_free[i] = Vector3(-ft_free[i].x, ft_free[i].y, -ft_free[i].z)
		ft_free_q[i] = (r * ft_free_q[i]).normalized()
		foot_now[i] = r * (foot_now[i] as Vector3)
		foot_in[i] = r * (foot_in[i] as Vector3)
		foot_vel[i] = r * (foot_vel[i] as Vector3)
		foot_q_now[i] = (r * (foot_q_now[i] as Quaternion)).normalized()
		ff_p[i] = r * (ff_p[i] as Vector3)
		ff_v[i] = r * (ff_v[i] as Vector3)
		ff_s[i] = r * (ff_s[i] as Vector3)
		ff_q[i] = (r * (ff_q[i] as Quaternion)).normalized()
		back_from[i] = r * (back_from[i] as Vector3)
		back_v[i] = r * (back_v[i] as Vector3)
		back_home[i] = r * (back_home[i] as Vector3)
		back_q[i] = (r * (back_q[i] as Quaternion)).normalized()
	job_from = r * job_from
	job_v = r * job_v
	job_q = (r * job_q).normalized()
	push_v = r * push_v
	kick_h = r * kick_h
	kick_c = r * kick_c
	grab_point = Vector3(-grab_point.x, grab_point.y, -grab_point.z)
	grab_at = r * grab_at
	grab_pull = Vector3(-grab_pull.x, grab_pull.y, -grab_pull.z)
	grab_pull_v = Vector3(-grab_pull_v.x, grab_pull_v.y, -grab_pull_v.z)
	hd_end = r * hd_end
	bp = Vector3(-bp.x, bp.y, -bp.z)
	bp_v = Vector3(-bp_v.x, bp_v.y, -bp_v.z)
	flip_res.x = -flip_res.x
	b_off = Vector3(-b_off.x, b_off.y, -b_off.z)
	b_off_v = Vector3(-b_off_v.x, b_off_v.y, -b_off_v.z)
	come_b = Vector3(-come_b.x, come_b.y, -come_b.z)
	come_db = Vector3(-come_db.x, come_db.y, -come_db.z)
	come_dbv = Vector3(-come_dbv.x, come_dbv.y, -come_dbv.z)
	come_o = Vector3(-come_o.x, come_o.y, -come_o.z)
	come_do = Vector3(-come_do.x, come_do.y, -come_do.z)
	come_dov = Vector3(-come_dov.x, come_dov.y, -come_dov.z)
	lie.turn_about()


func _relabel_deck() -> void:
	for i in 2:
		ft[i] = Vector3(-ft[i].x, ft[i].y, -ft[i].z)
		step_from[i] = Vector3(-step_from[i].x, step_from[i].y, -step_from[i].z)
		step_goal[i] = Vector3(-step_goal[i].x, step_goal[i].y, -step_goal[i].z)
		ft_toe[i] = wrapf(ft_toe[i] + 180.0, -180.0, 180.0)
		step_toe[i] = wrapf(step_toe[i] + 180.0, -180.0, 180.0)
		step_tw[i] = wrapf(step_tw[i] + 180.0, -180.0, 180.0)
		ft_roll[i] = ft_roll[i]
	sy -= 180.0 * signf(sy)
	# `facing` is still the old one here; the share each part takes is worked out for the new names
	var k := _slide_share(sy * -facing)
	_bake_slide(deg_to_rad(-sy * k.x), deg_to_rad(-sy * k.y))
	bp.x = -bp.x
	bp.z = -bp.z
	bp_v = Vector3(-bp_v.x, bp_v.y, -bp_v.z)


## Hips and chest keep where they are while the slide's share of their turn changes.
func _bake_slide(new_h: float, new_c: float) -> void:
	var dh := Quaternion(Vector3.UP, sl_h - new_h)
	var dc := Quaternion(Vector3.UP, sl_c - new_c)
	qh = (dh * qh).normalized()
	qh_v = dh * qh_v
	qc = (dc * qc).normalized()
	qc_v = dc * qc_v
	h = dh * h
	h_v = dh * h_v
	# and they keep turning as fast as they were
	qh_v += Vector3.UP * sl_hv
	h_v += Vector3.UP.cross(h) * sl_hv
	qc_v += Vector3.UP * sl_cv
	sl_hv = 0.0
	sl_cv = 0.0
	sl_h = new_h
	sl_c = new_c


## How much of the board's turn the hips and the shoulders take in a slide (s = degrees, + = blind way).
static func _slide_share(s: float) -> Vector2:
	if s > 60.0:
		var b := smoothstep(60.0, 180.0, s)
		return Vector2(lerpf(0.80, 0.94, b), lerpf(0.42, 0.88, b))
	return Vector2(0.80, 0.42)


func teleport() -> void:
	_first = true
	big.forget()
	_tick_first = true
	snap_q = Quaternion.IDENTITY
	snap_t = -1.0
	snap_w = 0.0
	snap_a = [0.0, 0.0]
	carry = Vector3.ZERO
	carry_v = Vector3.ZERO
	leg_hold = Vector3.ZERO
	foot_in = [Vector3.ZERO, Vector3.ZERO]
	leg_air = 0.0
	fold = 0.0
	fold_v = 0.0
	sl_hv = 0.0
	sl_cv = 0.0
	tall_s = 0.0
	dragging = false
	drg = 0.0
	stand_on = false
	stand_w = 0.0
	push_stood = false
	kt_on = 0.0
	kt_psi = 0.0
	kt_s = -1.0
	kt_up = 0.0
	kt_wait = 0.0
	kt_rock = 0.0
	act_w = [0.0, 0.0]
	stand_go = 0.0
	kt_shift = Vector3.ZERO
	kt_f = Vector3.ZERO
	brk_t = 0.0
	tw_h = 0.0
	tw_hv = 0.0
	tw_c = 0.0
	tw_cv = 0.0
	look = Vector3.ZERO
	look_w = Vector3.ZERO
	comp = 0.0
	comp_v = 0.0
	_comp0 = 0.0
	_carry0 = Vector3.ZERO
	b_off = Vector3.ZERO
	bp = Vector3.ZERO
	lie.reset()
	shy = Vector3.ZERO
	shy_v = Vector3.ZERO
	tucked = Vector3.ZERO
	tucked_v = Vector3.ZERO
	bowed = Vector3.ZERO
	bowed_v = Vector3.ZERO
	shell_known = 0
	come = 0.0
	come_as = ""
	b_turn = Vector3.ZERO
	b_turn_v = Vector3.ZERO
	_p1 = sim.pos
	_p0 = sim.pos
	_f1 = sim.fwd
	_f0 = sim.fwd
	_u0 = sim.up
	_u1 = sim.up
	_sw_prev = sim.switched
	lean_up = sim.up
	_vel_prev = sim.body_vel()
	_l1 = sim.legs_seen()
	_l0 = _l1
	arc_on = false
	arc_t = -1.0
	va_on = false
	va_t = -1.0
	va_w = 0.0
	lift = 0.0
	lift_v = 0.0
	planted = false
	plant_done = false
	off_job = ["", ""]
	kick_c = Vector3.ZERO
	kick_h = Vector3.ZERO
	kick_u = [Vector3.ZERO, Vector3.ZERO]
	kick_l = [Vector3.ZERO, Vector3.ZERO]
	push_w = 0.0
	push_air = 0.0
	dab_t = -1.0
	wob = 0.0
	stum = 0.0
	br_t = 9.0
	land_w = 0.0
	air_clip = ""
	air_x = 0.0
	kick_l0 = 0.0
	land_hard = 0.0
	pump_b = 0.0
	pump_s = 0.0
	pump_w = 0.0
	pump_top = 0.0
	pump_c = 0.0
	tilt = 0.0
	tilt_v = 0.0
	steep = 0.0
	gqc_v = Vector3.ZERO
	long_w = 0.0
	spin_w = 0.0
	down_w = 0.0
	grab_off = false
	grab_len = 0.0
	hold_q = 0.0
	chin = 0.0
	by_wall = [false, false]
	spin_most = 0.0
	wall_w = 0.0
	wall_v = 0.0
	rode_t = 9.0
	guess = {}
	if rig != null:
		rig.forget()


# ---- springs ----------------------------------------------------------------------------

static func spring_v(x: Vector3, v: Vector3, goal: Vector3, half: float, dt: float) -> Array:
	var y := 2.0 * 0.69314718 / maxf(half, 1e-4)
	var j0 := x - goal
	var j1 := v + j0 * y
	var e := exp(-y * dt)
	return [(j0 + j1 * dt) * e + goal, (v - j1 * (y * dt)) * e]


static func spring_f(x: float, v: float, goal: float, half: float, dt: float) -> Array:
	var y := 2.0 * 0.69314718 / maxf(half, 1e-4)
	var j0 := x - goal
	var j1 := v + j0 * y
	var e := exp(-y * dt)
	return [(j0 + j1 * dt) * e + goal, (v - j1 * (y * dt)) * e]


## A spring toward a goal that moves by itself: no lag behind it, and no more pull than a body has when it is far off.
static func follow_v(x: Vector3, v: Vector3, goal: Vector3, gv: Vector3, half: float, dt: float, amax: float) -> Array:
	var e := x - (goal - gv * dt)
	var hl := maxf(half, 1.386294 / sqrt(amax / maxf(e.length(), 1e-4)))
	var r := spring_v(e, v - gv, Vector3.ZERO, hl, dt)
	return [goal + (r[0] as Vector3), (r[1] as Vector3) + gv]


static func follow_q(x: Quaternion, v: Vector3, goal: Quaternion, gv: Vector3, half: float, dt: float, amax: float) -> Array:
	var was := (_exp(-gv * dt) * goal).normalized()
	var e := _log(x * was.inverse())
	var hl := maxf(half, 1.386294 / sqrt(amax / maxf(e.length(), 1e-4)))
	var r := spring_v(e, v - gv, Vector3.ZERO, hl, dt)
	return [(_exp(r[0]) * goal).normalized(), (r[1] as Vector3) + gv]


static func _mirror_w(w: Vector3, m: float) -> Vector3:
	return w if m > 0.0 else Vector3(w.x, -w.y, -w.z)


static func _log(q: Quaternion) -> Vector3:
	var p := q
	if p.w < 0.0:
		p = -p
	var v := Vector3(p.x, p.y, p.z)
	var l := v.length()
	if l < 1e-6:
		return v * 2.0
	return v * (2.0 * atan2(l, p.w) / l)


static func _exp(v: Vector3) -> Quaternion:
	var a := v.length()
	if a < 1e-6:
		return Quaternion.IDENTITY
	return Quaternion(v / a, a)


static func spring_q(x: Quaternion, v: Vector3, goal: Quaternion, half: float, dt: float) -> Array:
	var y := 2.0 * 0.69314718 / maxf(half, 1e-4)
	var j0 := _log(x * goal.inverse())
	var j1 := v + j0 * y
	var e := exp(-y * dt)
	return [(_exp((j0 + j1 * dt) * e) * goal).normalized(), (v - j1 * (y * dt)) * e]


# ---- per frame -----------------------------------------------------------------------------

func on_event(e: Dictionary) -> void:
	match e.e:
		"load":
			air_n += 1
			kick_l0 = 0.95 * (1.0 - clampf(comp / 0.15, 0.0, 1.0))
		"pop_start":
			jump_t = 0.0
			snap_t = 0.0
			snap_k = lerpf(0.75, 1.0, clampf(float(e.get("pow", 1.0)), 0.0, 1.0))
			_snap_choose(clampf(float(e.get("pow", 1.0)), 0.0, 1.0))
		"pop":
			grind_pop = e.has("grind") or e.has("wall")
			pop_off = 0.0 if grind_pop else AXLE * sin(deg_to_rad(POP_PITCH))
			air_clip = OLLIES[air_n % OLLIES.size()]
			air_ct = (clips[air_clip] as MotionClip).ev("pop") - 0.05
			air_want = -1.0
			air_rate = 1.0
			air_x = 0.0
		"air":
			_arm_seed()
			flew = 0.0
			flew_s = 0.0
			cl_caught = false
			popped = 0.0
			stomp_t = -1.0
			if not (e.get("kind", "") in ["pop", "hop"]):
				air_clip = ""
				air_x = 0.0
		"catch":
			cl_t = 0.0
			cl_caught = true
			cl_felt = false
		"flip":
			flip_start = true
			cl_caught = false
			flew = 1.0
			# (nobody catches it level and straight: the board's pitch -6 to 8 degrees, its yaw off the way he lands -20 to 15, the middle 8 off; tools/anim/catch_people.py)
			cl_n += 1
			cl_lean = Vector3(lerpf(-3.0, 12.0, SW.h(cl_n, 71)), lerpf(-15.0, 12.0, SW.h(cl_n, 72)), lerpf(-7.0, 7.0, SW.h(cl_n, 73)))
			var bodies: Array = FLIP_BODY.get(e.get("id", ""), ["kickflip"])
			var fc: String = bodies[air_n % bodies.size()]
			if air_clip != fc:
				air_prev = air_clip
				air_prev_ct = air_ct
				air_x = 1.0
				air_clip = fc
				air_ct = _air_time(clips[fc])
				air_want = air_ct
		"land":
			_feel_landing(e)
			_start_landing(e)
			# (a jump of his own on the street: sunk into at once, the chest after it)
			stomp_k = popped * smoothstep(1.8, 2.8, float(e.get("impact", 3.0))) * (1.0 - smoothstep(3.6, 5.2, float(e.get("impact", 3.0)))) if popped > 0.1 and sim.state == SkaterSim.S.RIDE else 0.0
			stomp_t = 0.0 if stomp_k > 0.02 else -1.0
			stomp_l = low_by * stomp_k
			# (he stands where he came down; then he looks, and sets his feet)
			fo = [Vector3.ZERO, Vector3.ZERO]
			fo_t = lerpf(0.42, 0.85, SW.h(fo_n, 66))
			gl = ""
			gl_wait = lerpf(0.9, 2.0, SW.h(gl_n, 57))
			# (he comes up and rides away before he does anything else)
			st_t = maxf(st_t, 1.7)
		"push":
			pushes += 1
			# (no two that follow one another are alike: short, as they come, long)
			push_kind = (push_kind + 1 + int(SW.h(pushes, 301) * 1.99)) % 3
			push_big = float([-0.9, 0.1, 0.95][push_kind]) + 0.16 * (SW.h(pushes, 302) - 0.5)
			# (a mere kick at the ground is one in six: "token pushes", "feeble", three judges)
			if push_kind == 0 and SW.h(pushes, 305) < 0.55:
				push_big = 0.50 + 0.3 * SW.h(pushes, 306)
			push_new = true
		"slide":
			# the weight comes off the wheels first: down, and up as they let go
			comp_v = maxf(comp_v, 1.1)
		"lock":
			gb_n += 1
			gb = ""
			gb_x = 0.0
			# (metal on stone is felt: the legs give, the trunk goes on a little and the shoulders round, the arms down)
			jolt = maxf((4.4 if e.get("type", "") in ["board", "lip", "noseslide", "tailslide"] else 3.3) - comp_v, 0.0) * (0.4 if sim.stall else 1.0)
			var round_ := 1.0 if SW.h(gb_n, 214) < 0.5 else -1.0
			kick_c += (qc * Vector3.RIGHT) * 2.1 + Vector3(0.0, 2.2 * round_, 0.0)
			kick_h += Vector3(0.0, -1.6 * round_, 0.0)
			for i in 2:
				kick_u[i] += Vector3(0.0, -2.2, 0.5)
				kick_l[i] += Vector3(0.0, -2.8, 0.7)
		"grind_end":
			lie.let_go()
		"brush":
			_touched(e, 1.0)
		"knock":
			_touched(e, 2.0)
		"stumble":
			stum = maxf(stum, 0.02)
			dab_t = 0.0
			dab_side = 1.0
			var from: Vector3 = e.get("n", Vector3.ZERO)
			if from.length() > 0.5:
				# (over something low he goes on above it)
				var chest := sim.pos + sim.up * 1.05
				var met := e.duplicate()
				met["low"] = not sim.wq.ray(chest, chest - from.normalized() * 0.9)
				_touched(met, 1.2)
				# (the foot that catches him comes down on the side he is pushed to)
				dab_side = -1.0 if from.dot(sim.fwd.cross(sim.up)) * facing < -0.35 else 1.0
			planted = false
			plant_done = false
			wob = maxf(wob, 0.5)
			wob_t = 0.0
			# (bent over for a push already, he is thrown forward less)
			kick_c += Vector3(-3.2, 0, 0) * (1.0 - 0.4 * push_w)
			kick_h += Vector3(-1.6, 0, 0) * (1.0 - 0.4 * push_w)
		"bail", "fakie", "revert_end":
			# the foot on the ground is now the other one's: it comes back up
			planted = false
			dab_t = -1.0
		"respawn":
			teleport()


## What a landing does to a body: the harder, the deeper it folds; the more crooked, the more it has to catch.
func _feel_landing(e: Dictionary) -> void:
	var imp := float(e.get("impact", 3.0))
	var q := int(e.get("quality", 2))
	var k := clampf((imp - 2.0) / 8.0, 0.0, 1.0)
	land_hard = smoothstep(4.8, 7.2, imp)
	# (down on to a slope he has come as far: less of it is in the board, and no less in him)
	var fall := maxf(0.0, float(e.get("height", 0.0)) + float(e.get("drop", 0.0)))
	var up_: Vector3 = e.get("up", Vector3.UP)
	var felt := maxf(imp, 0.74 * sqrt(19.62 * fall) * smoothstep(0.55, 0.9, up_.y))
	land_deep = smoothstep(3.3, 5.8, felt)
	land_soft = clampf(1.0 - imp / maxf(felt, 0.1), 0.0, 0.6)
	land_s2 = 0.0
	land_lite = smoothstep(1.0, 2.6, felt) * (1.0 - land_deep)
	land_hand = int(SW.h(air_n, 211) * 1.99)
	# (whatever he stood like before, he comes up out of it standing)
	if sim.state == SkaterSim.S.RIDE and not st_now in ["roll_a", "roll_b"]:
		st_prev = st_now
		st_now = "roll_a" if SW.h(air_n, 213) < 0.5 else "roll_b"
		st_x = 0.0
		st_t = 1.0
	if land_deep > 0.75 and sim.state == SkaterSim.S.RIDE:
		# (from that high nobody stands it as if it were a kerb)
		wob = maxf(wob, 0.55 * smoothstep(0.75, 1.0, land_deep))
		wob_t = 0.0
		wob_dir = 1.0 if SW.h(air_n, 212) < 0.5 else -1.0
	kick_c += (qc * Vector3.RIGHT) * (3.4 * k)
	for i in 2:
		kick_u[i] += Vector3(0.0, -4.2 * k, 1.2 * k)
		kick_l[i] += Vector3(0.0, -5.0 * k, 1.6 * k)
		# (an arm that is behind him comes back to the front round his hip, not through it)
		kick_l[i].x += 5.0 * smoothstep(0.2, 0.7, -(la[i] as Vector3).z)
	if q < 2:
		wob = maxf(wob, 1.0 if q == 0 else 0.34)
		wob_t = 0.0
		wob_dir = 1.0 if sim.fwd.cross(sim.up).dot(sim.takeoff_vel) >= 0.0 else -1.0
		if q == 0:
			kick_c += Vector3(0, 0, 3.0 * wob_dir)
			kick_h += Vector3(0, 0, 1.5 * wob_dir)
			kick_u[0] += Vector3(2.0, 7.0 * wob_dir, 0.0)
			kick_u[1] += Vector3(2.0, -7.0 * wob_dir, 0.0)


## Something has touched him. What he does about it is drawn from here on: _touch_pose.
func _touched(e: Dictionary, much: float) -> void:
	var n: Vector3 = e.get("n", Vector3.ZERO)
	if n.length() < 0.5 or _first or sim.state == SkaterSim.S.BAIL:
		return
	br_n = n.normalized()
	br_k = clampf(lerpf(0.45, 1.0, (float(e.get("dv", 0.7)) - 0.7) / 0.8), 0.40, 1.0) * much
	br_t = 0.0
	br_low = e.get("low", false)
	if not br_low and (br_n.dot(sim.fwd) > -0.75 or float(e.get("dv", 9.0)) > 1.7 or maxf(gd_w[0], gd_w[1]) > 0.2):
		gd_t = 0.0
		gd_n = br_n
	var ln := global_transform.basis.inverse() * br_n
	# (an event comes between two pictures: what is drawn stays in the rig's table)
	var sh := [rig.shoulder_at(h, qh, qc, 0) - h, rig.shoulder_at(h, qh, qc, 1) - h]
	var i := 0 if (sh[0] as Vector3).dot(ln) < (sh[1] as Vector3).dot(ln) else 1
	var front := br_n.dot(sim.fwd) < -0.75 and not br_low
	# (the arm on the far side flies out to balance; the near one has the wall beside it)
	for k in 2:
		br_free[k] = br_low or not front and k != i
		if br_free[k]:
			kick_u[k] += Vector3(1.2, 2.6, 0.5) * br_k
			kick_l[k] += Vector3(0.8, 2.0, 0.6) * br_k
	if br_low:
		comp_v += 0.8 * br_k


## The trunk gives away from it, the shoulder that met it goes back; low down the knees and hips take it, and the arms come out.
func _touch_pose(tp: Pose) -> void:
	br_t += _dt
	if sim.state == SkaterSim.S.WALL or sim.state == SkaterSim.S.BAIL:
		# (that is another thing)
		br_t = 9.0
	if br_t > 0.8:
		return
	var w := smoothstep(0.0, 0.06, br_t) * smoothstep(0.62, 0.13, br_t) * br_k
	var lv := global_transform.basis.inverse() * br_n
	var ln := Vector3(lv.x * facing, 0.0, lv.z)
	if ln.length() < 0.1:
		return
	ln = ln.normalized()
	var ax := Vector3.UP.cross(ln)
	if br_low:
		tp.hips.y -= 0.050 * w
		tp.hips += ln * (0.03 * w)
		tp.q_chest = Quaternion(ax, deg_to_rad(-6.0 * w)) * tp.q_chest
		tp.q_hips = Quaternion(ax, deg_to_rad(3.0 * w)) * tp.q_hips
	else:
		tp.hips += ln * (0.035 * w)
		tp.hips.y -= 0.020 * w
		# (round his own axis as well: it was the shoulder that goes first that met it, and it goes back)
		var tw := -ln.x
		tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(9.0 * tw * w)) * Quaternion(ax, deg_to_rad(12.0 * w)) * tp.q_chest
		tp.q_hips = Quaternion(ax, deg_to_rad(6.0 * w)) * tp.q_hips
	for k in 2:
		# (tp's arms are front and back, the kicks' left and right)
		if not br_free[k if facing > 0.0 else 1 - k]:
			continue
		var lift := 1.5 if br_low else 1.0
		tp.ua[k] = ((tp.ua[k] as Vector3) + Vector3(0.30, 0.22, 0.0) * (w * lift)).normalized()
		tp.la[k] = ((tp.la[k] as Vector3) + Vector3(0.20, 0.16, 0.0) * (w * lift)).normalized()


## Knocks arrive over a few frames: flesh, not steel.
func _feel_kicks(dt: float) -> void:
	var k := 1.0 - exp(-dt / 0.040)
	var drop := kick_l0 * (1.0 - exp(-dt / 0.030))
	comp_v += drop
	kick_l0 = kick_l0 - drop if sim.loading else 0.0
	# (legs give over a few pictures, not in one)
	var gives := jolt * (1.0 - exp(-dt / 0.035)) if sim.state == SkaterSim.S.GRIND else 0.0
	comp_v += gives
	jolt = jolt - gives if sim.state == SkaterSim.S.GRIND else 0.0
	var d := kick_c * k
	qc_v += d
	kick_c -= d
	d = kick_h * k
	qh_v += d
	kick_h -= d
	for i in 2:
		d = (kick_u[i] as Vector3) * k
		ua_v[i] += d
		kick_u[i] -= d
		d = (kick_l[i] as Vector3) * k
		la_v[i] += d
		kick_l[i] -= d


## Mix a moment of a tracked clip into the target, and note how fast the clip itself is moving there.
func _clip(tp: Pose, nm: String, ct: float, rate: float, w: float, dt: float, fk := 1.0, zl := 0.13, high := 0.0) -> void:
	if w <= 0.001 or nm == "":
		return
	var c: MotionClip = clips[nm]
	_ca.take(tp)
	c.sample(ct, _ca, rig, DECK)
	_tidy(_ca, zl, high)
	_within_reach(_ca)
	_cb.take(tp)
	c.sample(ct + rate * dt, _cb, rig, DECK)
	_tidy(_cb, zl, high)
	_within_reach(_cb)
	var inv := fk / maxf(dt, 1e-4)
	ff_h = ff_h.lerp(((_cb.hips - _ca.hips) * inv).limit_length(4.0), w)
	ff_qh = ff_qh.lerp((_log(_cb.q_hips * _ca.q_hips.inverse()) * inv).limit_length(12.0), w)
	ff_qc = ff_qc.lerp((_log(_cb.q_chest * _ca.q_chest.inverse()) * inv).limit_length(12.0), w)
	for i in 2:
		ff_u[i] = (ff_u[i] as Vector3).lerp((((_cb.ua[i] as Vector3) - (_ca.ua[i] as Vector3)) * inv).limit_length(14.0), w)
		ff_l[i] = (ff_l[i] as Vector3).lerp((((_cb.la[i] as Vector3) - (_ca.la[i] as Vector3)) * inv).limit_length(16.0), w)
	clip_w = lerpf(clip_w, 1.0, w)
	tp.mix(_ca, w, false)


## One camera sees a body lean along its line of sight less well than across it: the hips stay nearer the middle of the
## board than the tracker puts them, and an arm is raised no higher than people hold them.
func _tidy(p: Pose, zl: float, high := 0.0) -> void:
	p.hips.z = zl * tanh(p.hips.z / zl)
	var inv := p.q_chest.inverse()
	for i in 2:
		var out := Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)       # arm directions are kept with x outward
		var u := p.q_chest * ((p.ua[i] as Vector3) * out)
		var l := p.q_chest * ((p.la[i] as Vector3) * out)
		p.ua[i] = (inv * _no_higher(u, 0.06 + 0.30 * high, 0.32 + 0.20 * high)) * out
		p.la[i] = (inv * _no_higher(l, 0.14 + 0.30 * high, 0.40 + 0.15 * high)) * out


static func _no_higher(v: Vector3, from: float, room: float) -> Vector3:
	if v.y <= from:
		return v
	return _to_height(v, from + room * (1.0 - exp(-(v.y - from) / room)))


static func _to_height(v: Vector3, y: float) -> Vector3:
	y = clampf(y, -0.98, 0.98)
	var flat := Vector2(v.x, v.z)
	var l := flat.length()
	var f := sqrt(maxf(1.0 - y * y, 0.01))
	if l < 0.02:
		return Vector3(f, y, 0.0)
	return Vector3(v.x / l * f, y, v.z / l * f)


## Legs of another length: nothing is asked of them that they could only do dead straight.
func _within_reach(p: Pose) -> void:
	for i in 2:
		var f: Vector3 = p.foot[i]
		var ank := Vector3(f.x - rig.sole_shift, DECK + f.y + rig.ankle_h, f.z)
		var d := ank - (p.hips + p.q_hips * (rig.hip_local[i] as Vector3))
		var full: float = rig.len_ul[i] + rig.len_ll[i]
		var L := d.length()
		var soft := full * 0.84
		var room := full * 0.93 - soft
		if L > soft:
			p.hips += d / L * (L - soft - room * (1.0 - exp(-(L - soft) / room)))


## Where in a clip of an ollie or a flip this air is: the pop and the reach for the ground at their own pace,
## what is between them stretched to fit.
func _air_time(c: MotionClip) -> float:
	var T := maxf(sim.air_t + maxf(sim.land_t, 0.0), 0.12)
	var a := minf(0.12, T * 0.3)
	var b := minf(0.20, T * 0.34)
	var pop := c.ev("pop")
	var apex := c.ev("apex")
	var touch := c.ev("touch")
	var y1 := minf(pop + 0.10, lerpf(pop, apex, 0.6))
	var y3 := maxf(touch - 0.085, lerpf(apex, touch, 0.4))
	# the top of the footage at the top of the jump, as far as that can be had without rushing either side of it
	var lo := a + (apex - y1) / 1.45
	var hi := (T - b) - (y3 - apex) / 1.45
	var xm := a + (T - a - b) * (apex - y1) / maxf(y3 - y1, 0.01)
	if lo < hi:
		xm = clampf(T * 0.52, lo, hi)
	var xs := [0.0, a, xm, T - b, T]
	var ys := [pop - 0.03, y1, apex, y3, touch]
	return _pchip(xs, ys, sim.air_t)


## Monotone cubic through a few points.
static func _pchip(xs: Array, ys: Array, x: float) -> float:
	var n := xs.size()
	if x <= float(xs[0]):
		return float(ys[0])
	if x >= float(xs[n - 1]):
		return float(ys[n - 1])
	var i := 0
	while i < n - 2 and x > float(xs[i + 1]):
		i += 1
	var slope := func(j: int) -> float:
		return (float(ys[j + 1]) - float(ys[j])) / maxf(float(xs[j + 1]) - float(xs[j]), 1e-5)
	var tang := func(j: int) -> float:
		if j == 0:
			return slope.call(0)
		if j == n - 1:
			return slope.call(n - 2)
		var d0: float = slope.call(j - 1)
		var d1: float = slope.call(j)
		if d0 * d1 <= 0.0:
			return 0.0
		return 2.0 * d0 * d1 / (d0 + d1)
	var h := float(xs[i + 1]) - float(xs[i])
	var k := (x - float(xs[i])) / h
	var m0: float = tang.call(i) * h
	var m1: float = tang.call(i + 1) * h
	var k2 := k * k
	var k3 := k2 * k
	return (2.0 * k3 - 3.0 * k2 + 1.0) * float(ys[i]) + (k3 - 2.0 * k2 + k) * m0 + (-2.0 * k3 + 3.0 * k2) * float(ys[i + 1]) + (k3 - k2) * m1


## Down: carry on in the piece of footage the air came from, or in one that fits the drop.
func _start_landing(e: Dictionary) -> void:
	var imp := float(e.get("impact", 3.0))
	land_w = smoothstep(0.6, 2.6, imp)
	land_in = 0.0 if air_clip != "" else 0.14
	if air_clip != "" and (clips[air_clip] as MotionClip).events.has("land_low"):
		land_clip = air_clip
	elif down_w > 0.4:
		land_clip = DOWN
		land_in = 0.0
	else:
		land_clip = "drop_land" if imp < 3.2 else "ollie_hi"
	var c: MotionClip = clips[land_clip]
	land_ct = c.ev("touch")
	land_s = 0.0
	_ca.take(P("ride"))
	c.sample(land_ct, _ca, rig, DECK)
	_tidy(_ca, 0.06)
	_within_reach(_ca)
	land_y = _ca.hips.y


func update(dt: float, frac: float) -> void:
	t += dt
	_dt = dt
	_frac = frac
	_feel_kicks(dt)
	clip_w = 0.0
	ff_h = Vector3.ZERO
	ff_qh = Vector3.ZERO
	ff_qc = Vector3.ZERO
	ff_u = [Vector3.ZERO, Vector3.ZERO]
	ff_l = [Vector3.ZERO, Vector3.ZERO]
	facing = 1.0 if sim.left_foot_front() else -1.0
	var pos := _p0.lerp(_p1, frac)
	var f := SkaterSim._turn(_f0, _f1, frac) if _f0.angle_to(_f1) < 3.0 else _f1
	var u := SkaterSim._turn(_u0, _u1, frac)
	snap_q = Quaternion.IDENTITY.slerp(snap_q, exp(-dt / 0.06))
	var F := _over_the_top(dt, _basis(f, u))
	u = F.y
	F = _kickturn(dt, pos, F)
	frame_basis = Basis(snap_q) * F
	frame_pos = pos + kt_shift - F.z * kt_rock
	_body_frame(dt, _shy_of(dt, pos, _ahead(dt, pos, F, u)).get_rotation_quaternion())
	if TRACE:
		var bu_ := Bq * Vector3.UP
		print("   U st %d t %.3f u %.2f look %.2f %.2f %.2f body %.2f wff %.2f lookw %.2f pos %.4f %.4f %.4f frac %.3f" % [sim.state, sim.air_t, rad_to_deg(atan2(Vector2(u.x, u.z).length(), u.y)), look.x * 57.3, look.y * 57.3, look.z * 57.3, rad_to_deg(atan2(Vector2(bu_.x, bu_.z).length(), bu_.y)), w_ff.length(), look_w.length(), pos.x, pos.z, pos.y, frac])
	global_transform = Transform3D(Basis(Bq), frame_pos)
	C = Transform3D(Basis(Bq).inverse() * frame_basis, Vector3.ZERO)
	if _first:
		# (put somewhere: his hips were nowhere before. They went on from the place he had been at, and where that was 8 m below they hung there)
		hip_w = frame_pos + (Bq * Vector3.UP) * 0.92
		hip_wv = sim.body_vel()
		hip_low = 0.0
	_board_base(dt)

	var rs := spring_f(sy, sy_v, sim.slide_yaw, 0.026, dt)
	sy = rs[0]
	sy_v = rs[1]
	if sim.state != SkaterSim.S.RIDE and (sl_h != 0.0 or sl_c != 0.0 or sl_hv != 0.0 or sl_cv != 0.0):
		_bake_slide(0.0, 0.0)

	# --- what the body feels
	var a := (sim.body_vel() - _vel_prev) / maxf(dt, 1e-4)
	_vel_prev = sim.body_vel()
	if a.length() > 60.0:
		a = a.normalized() * 60.0
	acc = acc.lerp(a, 1.0 - exp(-dt / 0.09))
	_find_walls()
	_find_roofs()
	_find_shell(dt)
	_update_lean(dt, u)

	var cmp := lerpf(_comp0, comp, frac)
	var cry := _carry0.lerp(carry, frac)
	comp_now = cmp
	carry_now = cry

	# --- load
	var want_load := 1.0 if sim.loading and (sim.state == SkaterSim.S.RIDE or sim.state == SkaterSim.S.GRIND or sim.state == SkaterSim.S.WALL) else 0.0
	w_load = lerpf(w_load, want_load, 1.0 - exp(-dt / (0.018 if want_load > w_load else 0.028)))

	_call_push(dt)
	_look_about(dt)
	_grab_step(dt)
	_wall_step(dt)
	_drag_step(dt)
	_stand_step(dt)
	_arc_step()
	big.step(self, dt)
	var tp := Pose.new()
	tp.take(P("ride"))
	var bl := Vector3.ZERO       # target board pitch, yaw, roll in rider space
	var bo := Vector3.ZERO       # target board offset
	var half_b := 0.028
	var hl := [0.070, 0.080, 0.085, 0.095]     # hips, chest, head, arms half-lives
	var quick := 0.0
	var push_off := 0.0
	var free := [false, false]
	var slide_ok := [false, false]
	match sim.state:
		SkaterSim.S.RIDE:
			_pose_ride(tp, dt)
			bl.z = -sim.steer * lerpf(11.5, 8.5, smoothstep(1.5, 3.5, 3.5 - sim.vel.length()))
			if sim.manual != 0:
				# (held for longer it is tipped further and rocked on its wheels: from behind that is all there is to be seen of it. 10.5 cm under the wheels that are up, the tail's edge is 4 cm over the ground)
				var long_ := smoothstep(0.30, 0.80, sim.manual_t)
				bl.x = (13.0 + 3.0 * long_) * sim.manual + sim.bal * 5.0 + 2.2 * SW.at_work(t, 0.62, 83) * long_
				bo.y = AXLE * absf(sin(deg_to_rad(bl.x)))
				hl = [0.060, 0.064, 0.078, 0.070]
			if sim.slide_dir != 0:
				bl.z = -8.0 * sim.slide_dir * sin(deg_to_rad(absf(sim.slide_yaw)))
			if sim.pop_wait >= 0.0:
				# (the push is in the legs before the tail is on the ground)
				push_off = clampf(5.0 * (ARC_H - h.y) / 0.0169, 0.0, 88.0)
				tp.hips.y = 1.10
				hl[0] = 0.030
				var q := clampf(1.0 - sim.pop_wait / SkaterSim.POP_DELAY, 0.0, 1.0)
				bl.x = (POP_PITCH * q) * (1.0 if not sim.pop_nose else -1.0)
				bo.y = AXLE * absf(sin(deg_to_rad(bl.x)))
				half_b = 0.0140
			if kt_up > 0.001:
				# (on its rear wheels: the nose comes up as the weight goes on to the tail)
				bl.x = 11.0 * kt_up
				bo.y = AXLE * absf(sin(deg_to_rad(bl.x)))
			if push_q >= 0.0 or dragging or stand_on:
				free[1 if facing > 0.0 else 0] = true
		SkaterSim.S.AIR:
			_pose_air(tp, dt, free, slide_ok)
			bl = _board_air()
			bo.y = _board_air_off(dt)
			if grab_w > 0.02 and TWEAK.has(grab_pose.trim_prefix("grab_")):
				var by: Vector3 = TWEAK[grab_pose.trim_prefix("grab_")][4]
				bo += Vector3(by.x * facing, by.y, by.z) * (_tweak_w() * (1.0 - big.w))
			var co := _board_coming(bl, bo, dt)
			bl = co[0]
			bo = co[1]
			half_b = 0.010
			var early := 1.0 - smoothstep(0.10, 0.30, sim.air_t)
			# legs still pressed from a ramp: stand up out of it more slowly
			var pr := 1.0 + 1.0 * clampf((comp + maxf(comp_v, 0.0) * 0.05 - 0.04) / 0.14, 0.0, 1.5)
			hl = [lerpf(0.066, 0.112, early) * pr, lerpf(0.074, 0.100, early), lerpf(0.080, 0.100, early), 0.090]
			# (shoulders that were wound up let go at once)
			hl[1] = lerpf(hl[1], 0.046, sim.spin_wound)
			hl[0] = lerpf(hl[0], 0.066, sim.spin_wound)
		SkaterSim.S.GRIND:
			_pose_grind(tp, dt)
			bl = _board_grind()
			bo = _board_grind_off()
			half_b = 0.034
			# (he is on it at once: the way to what he holds is a shade quicker than the rest)
			var on_ := smoothstep(0.50, 0.30, sim.grind_t)
			hl = [0.058, 0.062, 0.075, lerpf(0.066, 0.049, on_)]
		SkaterSim.S.WALL:
			_pose_wall(tp)
			hl = [0.056, 0.062, 0.075, 0.070]
		SkaterSim.S.BAIL:
			tp.take(P("float"))
	_pump_step(dt)
	if pump_b > 0.002 or pump_s > 0.002 or pump_w > 0.002:
		_pose_pump(tp)
		var pw := maxf(maxf(pump_b, pump_s), pump_w)
		hl[0] = lerpf(hl[0], 0.046, pw)
		hl[1] = lerpf(hl[1], 0.060, pw)
		hl[3] = lerpf(hl[3], 0.075, pw)
	if w_load > 0.001 and sim.state != SkaterSim.S.BAIL:
		var depth := 0.86 + 0.14 * clampf(sim.load_t / SkaterSim.LOAD_FULL, 0.0, 1.0)
		var lp := P("load").copy()
		var oc: MotionClip = clips[OLLIES[air_n % OLLIES.size()]]
		if not oc.events.has("low"):
			oc = clips[OLLIES[0]]
		oc.sample(oc.ev("low"), lp, rig, DECK)
		lp.hips.y -= 0.02 * clampf(sim.load_t / SkaterSim.LOAD_FULL, 0.0, 1.0)
		if sim.pop_nose:
			lp = _nollie(lp)
		if sim.state == SkaterSim.S.RIDE:
			# (asked to pump: the same legs push in the curve's second half, and are gathered again where it ends)
			# (legs stretch against a curve for as long as a push of them takes, and before a lip; and are gathered again: it is held)
			tall_t = tall_t + dt if pump_s * pump_c > 0.35 else maxf(tall_t - 1.5 * dt, 0.0)
			var gathered := smoothstep(0.16, 0.42, tall_t) * (1.0 - smoothstep(0.42, 0.26, way_lip))
			depth *= 1.0 - 0.97 * smoothstep(0.0, 0.85, pump_s) * pump_c * (1.0 - gathered)
			var y0 := tp.hips.y
			tp.mix(lp, w_load * depth, true)
			_load_arms(tp)
			# (legs that are folded by a landing already fold no further for it: nobody sits down on his heels to jump; and on the heels
			# the trunk stays up over legs that lean, which folds it by so much more)
			var least := CROUCH_LOW + 1.12 * cmp + 0.0055 * maxf(-carve, 0.0)
			if tp.hips.y < least + CROUCH_ROOM:
				tp.hips.y = minf(maxf(y0, tp.hips.y), least + CROUCH_ROOM * exp((tp.hips.y - least - CROUCH_ROOM) / CROUCH_ROOM))
			# a crouch that is meant to be seen is there a tenth of a second after the thumb
			quick = w_load * smoothstep(0.005, 0.040, sim.load_t)
			hl[0] = lerpf(hl[0], 0.042, quick)
			hl[1] = lerpf(hl[1], 0.060, quick)
			hl[3] = lerpf(hl[3], 0.070, quick)
		else:
			tp.mix(lp, w_load * 0.5, false)
		clip_w *= 1.0 - w_load
	if climbs > 0.01:
		# (his trunk too, until the last of it, where it comes over the nose)
		var bk_ := climbs * (1.0 - smoothstep(0.32, 0.16, way_lip))
		tp.q_chest = (Quaternion(Vector3.RIGHT, deg_to_rad(CLIMB_BACK) * bk_) * tp.q_chest).normalized()
		tp.q_chest = (Quaternion(Vector3.UP, deg_to_rad(-9.0 * lip_side * facing) * climbs * lip_w) * tp.q_chest).normalized()
		tp.q_hips = (Quaternion(Vector3.RIGHT, deg_to_rad(0.6 * CLIMB_BACK) * bk_) * tp.q_hips).normalized()
		tp.q_head = (Quaternion(Vector3.RIGHT, deg_to_rad(0.5 * CLIMB_BACK) * bk_) * tp.q_head).normalized()
	if sunk > 0.01:
		tp.hips.y = maxf(tp.hips.y - FOOT_SINK * sunk, minf(tp.hips.y, 0.50))
	if edge_w > 0.01:
		# (off an edge he does not step: he goes down to it with his knees, over his front foot, and the board comes away under him; "drops in as a step off the edge with legs straight", a judge of round 5's pairs)
		tp.hips.y = maxf(tp.hips.y - EDGE_SINK * edge_w, minf(tp.hips.y, 0.50))
		tp.hips.z += 0.05 * edge_w
		tp.q_chest = (tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(9.0 * edge_w))).normalized()
	_answer(tp, dt, hl)
	# pressed into the ground by the shape of it, not by a landing: fold the same way
	if cmp > 0.0 and sim.state != SkaterSim.S.AIR:
		var hy := tp.hips.y
		# on an edge or on two wheels the arms are busy balancing: only the legs give
		var whole := 0.40 if sim.state == SkaterSim.S.GRIND or sim.manual != 0 else 0.96
		tp.mix(P("land_low"), smoothstep(0.0, 0.24, cmp) * whole * (1.0 - land_w), false)
		tp.hips.y = hy

	_drop_in(tp, dt, hl)
	_breathe(tp)
	_grab_ahead(tp, dt)
	_wobble(tp, bl, dt)
	_touch_pose(tp)
	if dab_t >= 0.0:
		dab_t += dt
		if sim.state != SkaterSim.S.RIDE or dab_t > 0.515:
			dab_t = -1.0
			planted = false
		else:
			free[1 if facing > 0.0 else 0] = true
			bl.z += 5.0 * sin(minf(dab_t / 0.5, 1.0) * PI) * wob_dir
			# a foot thrown down to catch himself: he goes down with it, and not at the end of the leg
			tp.hips.y -= 0.075 * smoothstep(0.0, 0.04, dab_t) * smoothstep(0.44, 0.22, dab_t)
	if wob > 0.0:
		bl.z += 5.5 * wob * sin(wob_t * 15.0) * wob_dir
	# --- board
	var half_y := half_b
	if sim.state == SkaterSim.S.GRIND:
		half_y = 0.050
	elif sim.state == SkaterSim.S.AIR:
		# (asked for in time he brings it round in step; asked for at the last moment it takes as long as it takes)
		half_y = lerpf(0.040, 0.075, smoothstep(14.0, 45.0, absf(bl.y - bp.y))) if not guess.is_empty() else 0.075
		half_b = lerpf(half_b, 0.034 if lie.leaving() else 0.030, 1.0 - smoothstep(0.05, 0.20, sim.air_t)) if grind_pop or lie.leaving() else half_b
	var r := spring_v(bp, bp_v, bl, half_b, dt)
	var ry := spring_f(bp.y, bp_v.y, bl.y, half_y, dt)
	bp = Vector3(r[0].x, ry[0], r[0].z)
	bp_v = Vector3(r[1].x, ry[1], r[1].z)
	var half_o := half_b if sim.state == SkaterSim.S.RIDE or lie.on else lerpf(half_y, 0.030, come)
	if lie.on and not sim.grind_type in LIE.ACROSS:
		half_o = 0.031
	if b_first and lie.on:
		half_o = 0.039
	elif lie.on:
		# (what is left of it goes sooner)
		half_o = lerpf(0.025, half_o, smoothstep(0.008, 0.08, b_off.distance_to(bo)))
	b_ran = b_ran and sim.state == SkaterSim.S.RIDE and lie.leaving()
	if b_ran:
		half_o = 0.070
	if sim.state == SkaterSim.S.AIR and sim.takeoff_kind == "end" and sim.grind_type in ["noseslide", "tailslide"] and absf(sim.takeoff_vel.y) < 0.6 and sim.vel.length() > 4.0 and lie.leaving() and lie._left < END_HANGS and lie._end_need.length() < 0.010:
		# (what hung beside an edge to its very end is brought in under him once it is past it; where the ground comes up there it has to be up already)
		bo = b_off
		b_off_v = Vector3.ZERO
	r = spring_v(b_off, b_off_v, bo, half_o, dt)
	b_off = r[0]
	b_off_v = r[1]
	if b_turn != Vector3.ZERO:
		r = spring_v(b_turn, b_turn_v, Vector3.ZERO, 0.038 if lie.on else (0.062 if sim.state == SkaterSim.S.RIDE and lie.leaving() else 0.050), dt)
		if b_first:
			# out of a wall it is brought up first, then over the corner and down: what will lie along the edge is along it before it tips over
			var far := smoothstep(0.34, 0.02, b_off.distance_to(bo))
			r = spring_v(b_turn, b_turn_v, Vector3.ZERO, 0.046, dt * far)
			if not sim.grind_type in LIE.SLIDES:
				var rz := spring_v(b_turn, b_turn_v, Vector3.ZERO, 0.042, dt * smoothstep(0.08, 0.015, bo.y - b_off.y))
				r = spring_v(b_turn, b_turn_v, Vector3.ZERO, 0.040, dt)
				r[0].z = rz[0].z
				r[1].z = rz[1].z
		b_turn = r[0] if (r[0] as Vector3).length() > 1e-4 else Vector3.ZERO
		b_turn_v = r[1]
	if lie.setting >= 0.0:
		r = lie.set_down(bo, dt)
		b_off = r[0]
		b_off_v = r[1]
		b_turn = r[2]
		b_turn_v = r[3]
	var by_him := grab_pull + big.tilt * big.off + big.pull
	var b_was := b_turn
	b_off += by_him
	if big.turn != Vector3.ZERO:
		b_turn = big.turn if b_turn == Vector3.ZERO else _log((_exp(big.turn) * _exp(b_turn)).normalized())
	_place_board(dt)
	b_turn = b_was
	b_off -= by_him

	# --- to actual space, then springs
	var m := facing
	var gh := Vector3(tp.hips.x * m + lie.over, tp.hips.y, tp.hips.z)
	var gqh := _mirror(tp.q_hips, m)
	var gqc := _mirror(tp.q_chest, m)
	var gqd := _mirror(tp.q_head, m)
	var fi := 0 if m > 0.0 else 1          # actual side of the front limb
	var lq := _lean_q()
	# (and as he leaves he is as he always was: what he does in the air begins from there)
	var leaves := 1.0 - LEAVES * smoothstep(0.26, 0.09, way_lip)
	if pump_s > 0.01:
		# on a wall both legs are stretched: he stands over the board, not over the nose of it
		var lu := lq * Vector3.UP
		lq = RiderRig._arc(Vector3.UP, Vector3(lu.x, lu.y, lu.z * (1.0 - 0.50 * pump_s) * (1.0 - 0.55 * climbs * leaves) + 0.06 * climbs * (1.0 - smoothstep(0.25, 0.10, way_lip))).normalized())
	# steering: shoulders and head lead the turn
	var lead := 0.0
	if sim.state == SkaterSim.S.RIDE:
		lead = -sim.steer
	elif sim.state == SkaterSim.S.AIR:
		lead = -clampf(sim.spin_v / 420.0, -1.0, 1.0) * 1.5
		if sim.auto_turn > 1.0:
			lead = -sim.auto_turn_dir * 0.9
	lead_h = lerpf(lead_h, lead, 1.0 - exp(-dt / 0.035))
	lead_k = lerpf(lead_k, 40.0 if lead_h * m < 0.0 else 27.0, 1.0 - exp(-dt / 0.16))      # (to the toes he looks further round than his chest; to the heels that is open anyway)
	lead_s = lerpf(lead_s, lead, 1.0 - exp(-dt / (0.055 if sim.state == SkaterSim.S.AIR else lerpf(0.055, 0.10, smoothstep(0.75, 0.95, sim.up.y)))))
	lead_b = lerpf(lead_b, lead, 1.0 - exp(-dt / 0.27))
	var tg := _spin_twist()
	if grab_w > 0.02 and tg.y != 0.0 and sim.state == SkaterSim.S.AIR:
		# (a shoulder whose hand is on the board does not turn away from it)
		var sp := rig.shoulder(gh, gqh, gqc, grab_hand) - gh
		var gp := C * (board_local * grab_point) - gh
		var go := Vector3.UP.cross(sp) * signf(tg.y)
		tg *= 1.0 - 0.85 * grab_w * smoothstep(0.0, 0.5, -Vector2(go.x, go.z).normalized().dot(Vector2(gp.x, gp.z).normalized()))
	var slow := (lerpf(0.045, 0.030, sim.spin_wound) if tg != Vector2.ZERO else 0.11) if sim.state == SkaterSim.S.AIR else ((0.030 if sim.turn_held() != 0 else 0.055) if sim.loading else (0.030 if sim.pop_wait >= 0.0 else 0.15))
	var rt := spring_f(tw_h, tw_hv, tg.x, slow, dt)
	tw_h = rt[0]
	tw_hv = rt[1]
	rt = spring_f(tw_c, tw_cv, tg.y, slow, dt)
	tw_c = rt[0]
	tw_cv = rt[1]
	var own := 0.0 if sim.state == SkaterSim.S.AIR else lead_s
	gqh = Quaternion(Vector3.UP, deg_to_rad((0.0 if sim.state == SkaterSim.S.AIR else lerpf(lead_s * 0.8, lead_b, smoothstep(0.75, 0.95, sim.up.y))) * 10.0 + tw_h)) * gqh
	gqc = Quaternion(Vector3.UP, deg_to_rad(own * lerpf(20.0, 26.0, smoothstep(6.0, 20.0, absf(carve))) + tw_c)) * gqc
	gqd = Quaternion(Vector3.UP, deg_to_rad((lead_s * 24.0 if sim.state == SkaterSim.S.AIR else lead_h * lead_k) + 0.35 * tw_c)) * gqd
	if gl_now != Vector2.ZERO:
		gqc = Quaternion(Vector3.UP, deg_to_rad(-m * (0.13 * gl_now.x + 0.10 * maxf(gl_now.x - 70.0, 0.0)))) * gqc
		gqd = Quaternion(Vector3.UP, deg_to_rad(-m * gl_now.x)) * gqd * Quaternion(Vector3.RIGHT, deg_to_rad(gl_now.y))
	# whoever turns fast turns tall: the head comes in over the board, the axis runs through the body
	var tall := 0.0
	if sim.state == SkaterSim.S.AIR:
		tall = smoothstep(150.0, 480.0, absf(sim.spin_v)) * (1.0 - grab_w)
	elif sim.reverting:
		tall = 0.9
	tall_s = lerpf(tall_s, tall, 1.0 - exp(-dt / 0.09))
	var arms_dq := Quaternion.IDENTITY          # the arms stay where they are in the world when the chest comes up
	if tall_s > 0.002:
		arms_dq = gqc
		gqc = RiderRig._arc(gqc * Vector3.UP, SkaterSim._turn(gqc * Vector3.UP, Vector3.UP, 0.55 * tall_s)) * gqc
		arms_dq = (gqc.inverse() * arms_dq).normalized()
		gqh = RiderRig._arc(gqh * Vector3.UP, SkaterSim._turn(gqh * Vector3.UP, Vector3.UP, 0.40 * tall_s)) * gqh
		gh.x *= 1.0 - 0.35 * tall_s
		gh.z *= 1.0 - 0.35 * tall_s
	# lean the whole rider about the deck
	var dk := Vector3(0, DECK, 0)
	gh = lq * gh
	gh = _over_the_wall(gh)
	# the trunk stays nearer upright than the legs, the eyes nearer still
	gqh = Quaternion.IDENTITY.slerp(lq, 1.0 - 0.30 * bend_w - lerpf(lerpf(0.40, 0.10, smoothstep(0.75, 0.95, sim.up.y)), 0.40, w_load) * angle_w) * gqh
	# (people lean in a turn as one line: the trunk is three degrees nearer upright than the legs in the middle of it; it is the head that stays up)
	gqc = lq.slerp(lq * lq, 0.15).slerp(Quaternion.IDENTITY.slerp(lq, 0.15), bend_w).slerp(Quaternion.IDENTITY.slerp(lq, lerpf(lerpf(0.35, lerpf(0.84, lerpf(0.80, 0.36, smoothstep(0.0, 8.0, carve)), smoothstep(4.8, 5.6, sim.vel.length())), smoothstep(0.75, 0.95, sim.up.y)), 0.22, w_load)), angle_w) * gqc
	gqd = Quaternion.IDENTITY.slerp(lq, 0.55 - 0.15 * angle_w) * gqd
	var un := _unfold(gqc, u)
	if un != Quaternion.IDENTITY:
		un = Quaternion.IDENTITY.slerp(un, 1.0 - grab_w * (1.0 - bank_w * smoothstep(0.97, 0.80, u.y)))
		# the arms stay where they were
		arms_dq = ((gqc.inverse() * un.inverse() * gqc) * arms_dq).normalized()
		gqc = (un * gqc).normalized()
		gqh = (Quaternion.IDENTITY.slerp(un, 0.45) * gqh).normalized()
		gqd = (Quaternion.IDENTITY.slerp(un, 0.45) * gqd).normalized()
	open_w = lerpf(open_w, 1.0 if walls.is_empty() else 0.0, 1.0 - exp(-dt / 0.07)) if not _first else 1.0
	if w_load > 0.01 and sim.state == SkaterSim.S.RIDE:
		var op := _open(gh - Vector3(0, cmp, 0), gqh, gqc)
		if op != Quaternion.IDENTITY:
			# (nobody folds double to jump: low as he is, the chest stays off the thighs; the arms go along with half of it. Pressed to a
			# wall he makes himself small)
			op = Quaternion.IDENTITY.slerp(op, smoothstep(0.0, 0.5, w_load) * open_w)
			var half := Quaternion.IDENTITY.slerp(op, 0.5)
			arms_dq = ((gqc.inverse() * half.inverse() * gqc) * arms_dq).normalized()
			gqc = (op * gqc).normalized()
			gqh = (Quaternion.IDENTITY.slerp(op, 0.6) * gqh).normalized()
			gqd = (Quaternion.IDENTITY.slerp(op, 0.4) * gqd).normalized()
	var th := sim.up.angle_to(Vector3.UP)
	var want_steep := 0.0
	var soon := 0.09
	if sim.state == SkaterSim.S.RIDE:
		want_steep = smoothstep(0.45, 1.05, th)
		# (in a pipe, with more of it over him, as he was: he is not to come up into it)
		var mid_ := sim.pos + sim.up * 0.9
		# (nor who shoots up it to the lip: it is the one who stands on it that lies back)
		closed_w = lerpf(closed_w, maxf(1.0 if th > 0.35 and sim.wq.ray(mid_, mid_ + Vector3.UP * 2.4) else 0.0, smoothstep(0.9, 2.2, sim.vel.y)), 1.0 - exp(-dt / 0.06))
	elif sim.state == SkaterSim.S.AIR and sim.vert_air:
		want_steep = 1.0 - 0.22 * smoothstep(140.0, 360.0, spin_most) * (1.0 - grab_w)
	elif sim.state == SkaterSim.S.WALL or sim.state == SkaterSim.S.AIR and sim.land_known and sim.land_n.y < 0.35:
		# wheels against a wall: the legs go there, he stays up
		want_steep = smoothstep(0.08, 0.45, th)
		soon = 0.025
	steep = lerpf(steep, want_steep, 1.0 - exp(-dt / soon))
	var uq := _upright(gqc)
	if uq != Quaternion.IDENTITY:
		# the arms go along with a third of it
		var rest_q := Quaternion.IDENTITY.slerp(uq, 0.67)
		arms_dq = ((gqc.inverse() * rest_q.inverse() * gqc) * arms_dq).normalized()
		gqc = (uq * gqc).normalized()
		gqh = (Quaternion.IDENTITY.slerp(uq, 0.50) * gqh).normalized()
		gqd = (Quaternion.IDENTITY.slerp(uq, 0.60) * gqd).normalized()
	if sim.state == SkaterSim.S.RIDE and steep > 0.02:
		gqd = gqd.slerp(_not_above(gqd, lerpf(0.20, 0.46, maxf(closed_w, smoothstep(0.2, -0.8, sim.vel.y)))), steep)
	if sim.state == SkaterSim.S.AIR:
		gqd = _eyes_up(_spot(gqd, gqc))
	elif drop_w > 0.02:
		# (down from a deck he looks to the bottom of it, and not into the wall; the neck comes up to it out of a trunk that lies down)
		gqd = gqd.slerp(_not_below(gqd, -0.50, 0.16), drop_w)
	var free_dq := Quaternion.IDENTITY          # ... and the one that does not hold the board, when the chest goes after the one that does
	if fold_w > 0.02 and (sim.grab_id != "" or grab_kept):
		# (from where his hips are: how high over the board is the flight's to say, not the pose's; and the trunk is on its way before the hand)
		var from := hd_end if not _first else gh
		var rb := _reach_for(from, gqh, gqc, C * (board_local * grab_point), minf(fold_w * 1.15, 1.0), grab_hand, lerpf(0.86, 0.94, steep), 0.0 if arc_on else 1.0 - (va_w if va_on else 0.0))
		gh += (rb[0] as Vector3) - from
		gqh = rb[1]
		free_dq = ((rb[2] as Quaternion).inverse() * gqc).normalized()
		gqc = rb[2]
	if sim.state == SkaterSim.S.WALL:
		# (come to it upright and late, he would roll along it with his hip against it)
		var ax := _wall_axes()
		var off := (gh - Vector3(0, comp_now, 0) - (ax[3] as Vector3)).dot(ax[0])
		gh += (ax[0] as Vector3) * maxf(WALL_HIP - off, 0.0)
		_wall_aim(gh, gqh, gqc, dt)
	if sim.state == SkaterSim.S.WALL:
		gqd = _wall_look(gqd, gqc)
	else:
		wall_left = 1.0
		wall_leave *= exp(-dt / 0.08)
	if wall_w > 0.02 and sim.state == SkaterSim.S.WALL:
		var rb := _reach_for(gh, gqh, gqc, _wall_point(), wall_w, wall_hand, 0.80)
		gh = rb[0]
		gqh = rb[1]
		gqc = rb[2]
	if not walls.is_empty():
		var cg := _clear_goal(gh, gqh, gqc, gqd)
		gh = cg[0]
		gqh = cg[1]
		gqc = cg[2]
		gqd = cg[3]
	var trk := smoothstep(0.0, 0.8, clip_w)
	var soft := 1.0 + (1.0 - smoothstep(0.0, 0.25, land_s)) if sim.state == SkaterSim.S.RIDE else 1.0
	for i in 4:
		hl[i] = lerpf(hl[i], [0.045 * soft, 0.050 * soft, hl[2], 0.050 * soft][i], trk)
	if sim.state == SkaterSim.S.AIR and sim.spin_wound > 0.02:
		hl[3] = lerpf(hl[3], 0.100, sim.spin_wound)
	# footage played fast to fit a short flight still moves a body that weighs something
	ffh_s += (ff_h - ffh_s).limit_length(40.0 * dt)
	ff_h = ffh_s
	var mv := Vector3(ff_h.x * m, ff_h.y, ff_h.z)
	if _first:
		# he stands as he would: nothing is left of wherever he was before
		h = gh
		h_v = Vector3.ZERO
		qh = gqh
		qh_v = Vector3.ZERO
		qc = gqc
		qc_v = Vector3.ZERO
	# a board that goes over to a wall goes over under a body that stays as it is under the sky: what the frame has turned is not his
	var over_w := 0.0
	if sim.state == SkaterSim.S.AIR and arc_on:
		over_w = arc_wall
	elif sim.state == SkaterSim.S.WALL:
		over_w = 1.0 - smoothstep(0.14, 0.40, sim.wall_t)
	elif wall_out > 0.0 and sim.state != SkaterSim.S.BAIL:
		over_w = wall_out
	var undo := _log((Bq.inverse() * B_was).normalized()) * over_w
	B_was = Bq
	if undo.length() > 1e-5 and undo.length() < 0.5 and not _first:
		var uq_ := _exp(undo)
		h = uq_ * h
		h_v = uq_ * h_v
		qh = (uq_ * qh).normalized()
		qh_v = uq_ * qh_v
		qc = (uq_ * qc).normalized()
		qc_v = uq_ * qc_v
		gqc_was = (uq_ * gqc_was).normalized()
		wall_q0 = (uq_ * wall_q0).normalized()
	var h_was := h.y
	var v_was := h_v.y
	var spun := sim.spin_wound if sim.state == SkaterSim.S.AIR and not sim.vert_air else 0.0
	if sim.state == SkaterSim.S.GRIND and sim.grind_type in ["noseslide", "tailslide"] and sim.grind_t < 0.6 and not sim.stall and not _first:
		# (the frame comes in over the edge by a quarter of a metre, the board goes out beside it as far: he stands over the board all the while and is not thrown to and fro)
		var rem := frame_basis.x.dot(_so0.lerp(_so1, frac))
		var ax := C.basis.x
		if came_in == INF:
			came_in = rem
		gh -= ax * rem
		h += ax * (came_in - rem)
		came_in = rem
	else:
		came_in = INF
	r = follow_v(h, h_v, gh, lq * mv, hl[0], dt, push_off if push_off > 0.0 else clampf(72.0 - comp_a, 18.0, lerpf(48.0, 86.0, quick)))
	comp_a = 0.0
	h = r[0]
	h_v = r[1]
	if arc_on:
		var on := _arc_at(arc_room, dt)
		# (how high he flies is under the sky, wherever the board has been turned to)
		arc_ax = (Bq.inverse() * SkaterSim._turn(Bq * Vector3.UP, Vector3.UP, arc_wall)).normalized()
		h += arc_ax * (on.x - h.dot(arc_ax))
		h_v += arc_ax * (on.y - h_v.dot(arc_ax))
	elif va_on and va_w > 0.0:
		# (as fast as hips change how fast they go)
		var to := lerpf(h.y, clampf(_lip_h(h), 0.44, 1.0) + comp_now, va_w)
		var v := (to - h_was) / maxf(dt, 1e-4)
		v = v_was + clampf(v - v_was, -LIP_PUSH * dt, LIP_PUSH * dt)
		h_v.y = lerpf(h_v.y, v, va_w)
		h.y = lerpf(h.y, h_was + v * dt, va_w)
	# (on to an edge he turns in a good third of a second: as fast as a trunk can, not as fast as in the middle of it)
	var gets_on := SETTLE_TURN * smoothstep(0.55, 0.30, sim.grind_t) if sim.state == SkaterSim.S.GRIND and not sim.stall else 0.0
	var rq := follow_q(qh, qh_v, gqh, lq * _mirror_w(ff_qh, m), hl[0] * 1.1, dt, 100.0 * (1.0 + gets_on))
	qh = rq[0]
	qh_v = rq[1]
	# the wheels on a wall: the trunk turns to it in its own time
	if sim.state == SkaterSim.S.WALL and sim.wall_t < 0.15 and not _first:
		if not wall_new:
			wall_new = true
			wall_q0 = gqc_was
		gqc = wall_q0.slerp(gqc, smoothstep(0.0, 0.15, sim.wall_t)).normalized()
	elif sim.state != SkaterSim.S.WALL:
		wall_new = false
	# above a wall the board turns away under a trunk that stays as it is: that goal moves, and the trunk goes with it
	var gw := _log(gqc * gqc_was.inverse()) / maxf(dt, 1e-4)
	gqc_was = gqc
	gqc_v = gqc_v.lerp(gw if gw.length() < (lerpf(7.0, 14.0, fold_w) if soon > 0.05 else 14.0) and not _first else Vector3.ZERO, 1.0 - exp(-dt / (0.030 if soon > 0.05 else 0.020)))
	var own_w := 0.75 * steep if sim.state == SkaterSim.S.AIR or sim.state == SkaterSim.S.WALL else 0.0
	var give := 1.0
	if soon < 0.05 and own_w > 0.0:
		# (it is the board that is thrown over, and the trunk that stays: it may turn against the board as fast as the board turns)
		own_w = steep
		give = lerpf(1.0, 1.45, steep)
	gqc = _round_with_the_hips(gqc)
	rq = follow_q(qc, qc_v, gqc, (lq * _mirror_w(ff_qc, m)).lerp(gqc_v, own_w), hl[1], dt, (95.0 * give + 30.0 * spun + 45.0 * fold_w) * (1.0 + 0.62 * gets_on) * 0.372 / rig.head_arm)
	qc = rq[0]
	qc_v = rq[1]
	if spun > 0.01:
		# the faster he turns the sooner he is over his board: coming upright does not wait for the turn to be done
		var c := qc * Vector3.UP
		var by := spun * smoothstep(0.02, 0.24, sim.air_t) * smoothstep(0.0, 300.0, absf(sim.spin_v)) * (1.0 - exp(-dt / 0.085))
		qc = (RiderRig._arc(c, SkaterSim._turn(c, gqc * Vector3.UP, by)) * qc).normalized()
	gqd = big.body(self, gqd, dt)
	_head(gqd, lerpf(hl[2], 0.050, own_w), dt)
	# arms go up to balance on an edge, over a big drop, when the board wobbles; over a flat kickflip they stay below the shoulders
	var want_hi := 0.0
	match sim.state:
		SkaterSim.S.WALL:
			want_hi = 0.45
		SkaterSim.S.GRIND:
			want_hi = 0.18
		SkaterSim.S.AIR:
			want_hi = maxf(0.55 * smoothstep(0.60, 1.05, sim.air_t + maxf(sim.land_t, 0.0)), 0.55 * long_w * smoothstep(0.0, 0.3, sim.land_t))
		SkaterSim.S.RIDE:
			want_hi = 0.12 if sim.manual != 0 else 0.0
	want_hi = maxf(want_hi, maxf(stum, wob) * 0.9)
	if sim.state == SkaterSim.S.AIR and grab_w > 0.0:
		# (the arm that is free when he holds the board goes up)
		want_hi = lerpf(want_hi, maxf(want_hi, 0.90), grab_w * _hold_w())
	# (and what footage has of it comes down with it, by its lid)
	want_hi = maxf(want_hi, 0.9 * snap_w * smoothstep(0.34, 0.13, snap_t) if snap_t >= 0.0 else 0.0)
	arm_hi = lerpf(arm_hi, want_hi, 1.0 - exp(-dt / (0.12 if snap_w < 0.1 else 0.03)))
	for k in 2:
		var lt: float = lid_to[k] if sim.state == SkaterSim.S.AIR else 0.0
		if sim.state == SkaterSim.S.RIDE and land_s < 0.8:
			# (tracked: 34 to 44 degrees under the level from a tenth of a second after the touchdown on, for half a second)
			lt = (-0.36 if k == 0 else -0.42) * smoothstep(0.75, 0.30 + 0.06 * k, land_s) * (1.0 - maxf(stum, wob))
		lid[k] = lerpf(lid[k], lt, 1.0 - exp(-dt / 0.045))
	# and whoever just rolls does not hold them up at all
	var eases: bool = sim.state == SkaterSim.S.RIDE and sim.manual == 0 and sim.slide_dir == 0 and absf(sy) < 5.0
	# (nor on a wall, where down is not along him)
	var lo_to := (1.0 - maxf(stum, wob)) * smoothstep(0.55, 0.86, sim.up.y) if eases else 0.0
	arm_lo = lerpf(arm_lo, lo_to, 1.0 - exp(-dt / 0.15))
	# they hang on a wall too, along him; a hand is out for the balance only when there is something: he catches himself, a hard turn at speed, down from high up
	var need_ := maxf(0.30 * smoothstep(14.0, 24.0, absf(carve)) * smoothstep(4.5, 7.5, sim.vel.length()), 0.75 * smoothstep(0.35, 0.80, land_deep) * smoothstep(0.60, 0.28, land_s2))
	# (he swings a board round with his arms out where there is room for them)
	need_ = maxf(need_, 0.55 * maxf(kt_on * (1.0 if walls.is_empty() and walls_by.is_empty() else 0.0), over_w))
	var dn_to := (1.0 - maxf(stum, wob)) * lerpf(0.81, 1.0, smoothstep(0.55, 0.86, sim.up.y)) * (1.0 - need_) if eases else 0.0
	# (in the air they are free at once)
	# (a bump is something: they come out for it)
	dn_to *= 1.0 - 0.85 * smoothstep(0.0, 0.06, br_t) * smoothstep(0.62, 0.20, br_t) * minf(br_k * (1.4 if br_low else 0.7), 1.0)
	arm_dn = lerpf(arm_dn, dn_to, 1.0 - exp(-dt / 0.12)) if sim.state == SkaterSim.S.RIDE else 0.0
	# (a push swings them, and as the foot comes back they come down)
	arm_push = push_w * (1.0 - 0.75 * smoothstep(0.42, 0.74, sim.push_t) if sim.push_t >= 0.0 else 0.25)
	# (gathered for a jump both hands hang by his knees, as people's do)
	_rise_arms(tp, dt)
	_lip_arms(tp)
	_snap_arms(tp, dt)
	var one_up := arm_dn * (1.0 - smoothstep(0.0, 0.8, w_load)) * (1.0 - 0.75 * rise_w)
	# arms: springs in chest space plus what their own weight does
	var felt := Basis(Bq).inverse() * acc
	var felt_c := qc.inverse() * felt
	if absf(sy) > 1.0:
		hl[3] = 0.125
	var cb := (Bq * qc).normalized()
	var cb_inv := cb.inverse()
	if sim.state == SkaterSim.S.AIR and not shell_arms.is_empty():
		shell_in = shell_arms[0][1]
	shell_w = lerpf(shell_w, 1.0 if sim.state == SkaterSim.S.AIR and not shell_arms.is_empty() else 0.0, 1.0 - exp(-dt / (0.035 if not shell_arms.is_empty() else 0.14)))
	var planes := _planes()
	if not planes.is_empty():
		hl[3] = minf(hl[3], 0.060)
	_guard(dt)
	_stand_acts(dt)
	var want_u := [Vector3.ZERO, Vector3.ZERO]
	var want_l := [Vector3.ZERO, Vector3.ZERO]
	for i in 2:
		var src := 0 if i == fi else 1
		var sg := 1.0 if i == 0 else -1.0
		var drag := Vector3(felt_c.x * sg, felt_c.y, felt_c.z) * -0.011 * (1.0 - 0.7 * trk)
		drag = drag.limit_length(0.30)
		var out := Vector3(sg, 1.0, 1.0)
		var adq := arms_dq if i == grab_hand else (free_dq * arms_dq).normalized()
		want_u[i] = (adq * ((tp.ua[src] as Vector3) * out) * out + drag).normalized()
		want_l[i] = (adq * ((tp.la[src] as Vector3) * out) * out + drag * 1.6).normalized()
		if shell_w > 0.01 and i != grab_hand:
			var nl := cb_inv * shell_in
			for q: Array in [want_u, want_l]:
				var d_ := ((q[i] as Vector3) * out).dot(nl)
				if d_ < 0.30:
					q[i] = (((q[i] as Vector3) * out + nl * ((0.30 - d_) * 0.9 * shell_w)) * out).normalized()
	# on an edge the arms stay where they balance, however much further than he is told to the trunk goes over
	edge_arms = lerpf(edge_arms, 1.0 if sim.state == SkaterSim.S.GRIND else 0.0, 1.0 - exp(-dt / 0.07))
	if edge_arms > 0.01:
		var told := _mirror(tp.q_chest, m).inverse() * Vector3.UP
		var lev := Quaternion.IDENTITY.slerp(RiderRig._arc(told, cb_inv * Vector3.UP), 0.85 * edge_arms)
		for i in 2:
			var out := Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)
			want_u[i] = (lev * ((want_u[i] as Vector3) * out)) * out
			want_l[i] = (lev * ((want_l[i] as Vector3) * out)) * out
			# (and nobody balances on an arm that is straight: the less it is bent, the more the forearm comes up and in)
			var bend := (want_u[i] as Vector3).angle_to(want_l[i])
			want_l[i] = ((want_l[i] as Vector3) + Vector3(-0.30, 0.55, 0.45) * (0.80 * edge_arms * smoothstep(1.05, 0.40, bend))).normalized()
	_sway(dt)
	if one_up > 0.01:
		_hands_at(want_u, want_l, cb, cb_inv, one_up)
	for i in 2:
		var src := 0 if i == fi else 1
		var out := Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)
		var gu: Vector3 = want_u[i]
		var gl: Vector3 = want_l[i]
		# arms that balance do not reach for the sky, however the chest is folded under them
		var keep_ := 1.0 - one_up * (1.0 - lerpf(ARMS_KEEP, ARMS_PUSH, arm_push))
		var fu: Vector3 = ff_u[src] * keep_
		var fl: Vector3 = ff_l[src] * keep_
		if sim.state == SkaterSim.S.RIDE or sim.state == SkaterSim.S.GRIND:
			# (nor do they swing on as if they did)
			var nx := _arm_goal(i, (gu + fu * dt).normalized(), (gl + fl * dt).normalized(), out, cb, cb_inv, true)
			var at := _arm_goal(i, gu, gl, out, cb, cb_inv, true)
			gu = at[0]
			gl = at[1]
			if float(gd_w[i]) > 0.003:
				var gd := _guard_arm(i, gu, gl, out, cb, cb_inv)
				gu = gd[0]
				gl = gd[1]
				# (it goes with the wall that comes up to him: as fast as it did last)
				nx = [gu + (gu - (gd_u[i] as Vector3)).limit_length(12.0 * dt), gl + (gl - (gd_l[i] as Vector3)).limit_length(14.0 * dt)] if gd_u[i] != Vector3.ZERO else [gu, gl]
				gd_u[i] = gu
				gd_l[i] = gl
			else:
				gd_u[i] = Vector3.ZERO
			if float(act_w[i]) > 0.003:
				var ac := _act_arm(i, gu, gl, out, cb, cb_inv)
				gu = ac[0]
				gl = ac[1]
				nx = [gu, gl]
			fu = (((nx[0] as Vector3) - gu) / maxf(dt, 1e-4)).limit_length(14.0)
			fl = (((nx[1] as Vector3) - gl) / maxf(dt, 1e-4)).limit_length(16.0)
			air_fu[i] = Vector3.INF
		else:
			var at := _arm_goal(i, gu, gl, out, cb, cb_inv, false)
			gu = at[0]
			gl = at[1]
			# (in the air they go as fast as what they are to do goes, whatever of it is footage, course, lid or circle)
			var by: float = lid_by[src] if sim.state == SkaterSim.S.AIR else 0.0
			if by > 0.0 and air_fu[i] != Vector3.INF and not _first:
				var kf := 1.0 - exp(-dt / 0.025)
				air_fu[i] = (air_fu[i] as Vector3).lerp(((gu - (air_gu[i] as Vector3)) / maxf(dt, 1e-4)).limit_length(12.0), kf)
				air_fl[i] = (air_fl[i] as Vector3).lerp(((gl - (air_gl[i] as Vector3)) / maxf(dt, 1e-4)).limit_length(14.0), kf)
				fu = fu.lerp(air_fu[i], by)
				fl = fl.lerp(air_fl[i], by)
			else:
				air_fu[i] = fu
				air_fl[i] = fl
			air_gu[i] = gu
			air_gl[i] = gl
			if sim.state == SkaterSim.S.AIR:
				# (how fast it goes under the sky for all else that he does: with that it is to go round, not against it)
				var sky := cb * (gu * out)
				if arm_was[src] != Vector3.ZERO:
					arm_v[src] = (arm_v[src] as Vector3).lerp((sky - (arm_was[src] as Vector3)) / maxf(dt, 1e-4) - (arm_own[src] as Vector3), 0.5)
				arm_was[src] = sky
		if not planes.is_empty():
			# (the hand that is going to lie on it comes nearer than the others)
			var ac := _arm_clear(planes, i, gu, gl, out, 0.03 if i == wall_hand and wall_w > 0.3 and sim.state == SkaterSim.S.WALL else 0.0)
			if ac[0] != gu or ac[1] != gl:
				# (it does not go where the footage goes, nor as fast; but a goal that stands still by a wall while the chest turns is one
				# that moves, and the arm goes with it)
				if by_wall[i] and not _first:
					by_u[i] = (by_u[i] as Vector3).lerp(((ac[0] - by_gu[i]) / maxf(dt, 1e-4)).limit_length(7.0), 1.0 - exp(-dt / 0.020))
					by_l[i] = (by_l[i] as Vector3).lerp(((ac[1] - by_gl[i]) / maxf(dt, 1e-4)).limit_length(9.0), 1.0 - exp(-dt / 0.020))
				fu = by_u[i]
				fl = by_l[i]
				by_wall[i] = true
				by_gu[i] = ac[0]
				by_gl[i] = ac[1]
			else:
				by_wall[i] = false
			gu = ac[0]
			gl = ac[1]
		else:
			by_wall[i] = false
		if not by_wall[i]:
			by_u[i] = Vector3.ZERO
			by_l[i] = Vector3.ZERO
		if _first:
			ua[i] = gu
			ua_v[i] = Vector3.ZERO
			la[i] = gl
			la_v[i] = Vector3.ZERO
			kn[i] = tp.knee[src]
		# (a forearm that comes back from right across him after a landing is slow about it: it flicked over, 15 degrees in a picture)
		var fold_ := smoothstep(-0.10, -0.45, gl.x) * (1.0 if sim.state == SkaterSim.S.RIDE and land_s2 < 0.85 else 0.0)
		var slow_ := 1.0 + 0.9 * fold_
		r = follow_v(ua[i], ua_v[i], gu, fu, hl[3] * slow_, dt, 320.0)
		ua[i] = (r[0] as Vector3).normalized()
		ua_v[i] = r[1]
		r = follow_v(la[i], la_v[i], gl, fl, hl[3] * 1.15 * slow_, dt, 420.0)
		la[i] = (r[0] as Vector3).normalized()
		la_v[i] = r[1]
		if not planes.is_empty() and (sim.state == SkaterSim.S.WALL or sim.state == SkaterSim.S.AIR and not (i == wall_hand and wall_w > 0.3)):
			# (one that is thrown up with the pop is stopped by it, and does not come to a stop behind it)
			var ac := _arm_clear(planes, i, ua[i], la[i], out, 0.030)
			var du := (ac[0] as Vector3) - (ua[i] as Vector3)
			var dl := (ac[1] as Vector3) - (la[i] as Vector3)
			var off := maxf(du.length(), dl.length())
			if off > 1e-4:
				var k := minf(1.0 - exp(-dt / 0.016), 0.045 / off)
				ua_v[i] = (ua_v[i] as Vector3).lerp(du / 0.06, 0.5 * k)
				la_v[i] = (la_v[i] as Vector3).lerp(dl / 0.06, 0.5 * k)
				ua[i] = ((ua[i] as Vector3) + du * k).normalized()
				la[i] = ((la[i] as Vector3) + dl * k).normalized()
		kn[i] = lerpf(kn[i], tp.knee[src], 1.0 - exp(-dt / 0.08))

	big.arms(self, dt)
	big.way_down(self, dt)
	if sim.state != SkaterSim.S.RIDE or (push_q < 0.0 and dab_t < 0.0 and not stand_on):
		planted = false
		plant_done = false
	_feet(tp, dt, free, slide_ok, fi, m)
	_solve(dt, fi, m)
	if TRACE:
		print("   st %d hy %.4f hv %.3f gy %.4f ff %.3f hl %.3f comp %.4f cv %.3f py %.4f vy %.3f ct %.3f lw %.2f cw %.2f" % [sim.state, h.y, h_v.y, gh.y, ff_h.y, hl[0], comp_now, comp_v, frame_pos.y, sim.vel.y, air_ct if sim.state == 1 else land_ct, land_w, clip_w])
	lie.after(sim)
	_tell_touches(dt)
	_first = false


## A hand that comes down on the ground, or on a wall he sees coming, is told once, as fast as it came (the sound's `hand_down`). Asked only of a hand that is low, or on its way to a wall.
var hand_on := [false, false]
var hand_tip := [Vector3.INF, Vector3.INF]

func _tell_touches(dt: float) -> void:
	for i in 2:
		if sim.state != SkaterSim.S.RIDE or _first:
			hand_on[i] = false
			hand_tip[i] = Vector3.INF
			continue
		var wr: Vector3 = global_transform * (rig.g[RiderRig.LH if i == 0 else RiderRig.RH] as Transform3D).origin
		var el: Vector3 = global_transform * (rig.g[RiderRig.LLA if i == 0 else RiderRig.RLA] as Transform3D).origin
		var tip := wr + (wr - el).normalized() * 0.10
		var n := sim.up
		var gap := 9.0
		if (tip - sim.pos).dot(n) < 0.30 and sim.wq.ray(tip + n * 0.25, tip - n * 0.12):
			# (the ground: touched is touched, and not passed by a hand's breadth)
			n = sim.wq.hit_n
			gap = minf((tip - sim.wq.hit_pos).dot(n), (wr - sim.wq.hit_pos).dot(n) - 0.07) + 0.023
		elif float(gd_w[i]) > 0.4 and sim.wq.ray(tip + gd_n * 0.25, tip - gd_n * 0.16):
			# (a palm that lies flat on it has its wrist a hand's thickness and more off it)
			n = gd_n
			gap = minf((tip - sim.wq.hit_pos).dot(n), (wr - sim.wq.hit_pos).dot(n) - 0.07)
		var on := gap < (0.075 if hand_on[i] else 0.035)
		if on and not hand_on[i] and hand_tip[i] != Vector3.INF:
			touched.emit({"e": "hand_down", "v": clampf(-((tip - (hand_tip[i] as Vector3)) / maxf(dt, 1e-4)).dot(n), 0.3, 4.0), "pos": tip})
		hand_on[i] = on
		hand_tip[i] = tip


## Arms that hang lag behind the shoulders they hang from, and swing: what hangs feels what its shoulder does.
func _sway(dt: float) -> void:
	for i in 2:
		var p_ := global_transform * rig.shoulder(h - Vector3(0, comp_now, 0), qh, qc, i)
		var v := (p_ - (sway_p[i] as Vector3)) / maxf(dt, 1e-4)
		sway_p[i] = p_
		if _first or dt < 1e-4 or v.length() > 40.0:
			sway_u[i] = sim.vel
			sway_x[i] = Vector3.ZERO
			sway_v[i] = Vector3.ZERO
			sway_l[i] = Vector3.ZERO
			sway_y[i] = 0.0
			continue
		var was: Vector3 = sway_u[i]
		sway_u[i] = was.lerp(v, 1.0 - exp(-dt / 0.06))
		var a := (((sway_u[i] as Vector3) - was) / dt).limit_length(16.0)
		sway_y[i] = lerpf(sway_y[i], a.y, 1.0 - exp(-dt / 0.07))
		var pull := clampf(SkaterSim.G + float(sway_y[i]), 5.0, 26.0) / ARM_LEN
		a.y = 0.0
		sway_v[i] = (sway_v[i] as Vector3) + (-a / ARM_LEN - (sway_x[i] as Vector3) * pull - (sway_v[i] as Vector3) * (2.0 * ARM_LOSS * sqrt(pull))) * dt
		sway_x[i] = ((sway_x[i] as Vector3) + (sway_v[i] as Vector3) * dt).limit_length(0.65)
		sway_l[i] = (sway_l[i] as Vector3).lerp(sway_x[i], 1.0 - exp(-dt / 0.10))


## Whoever just rides has his arms down. (Ryan, who it is for: "the guy looks a little bit weird as he rides with his arms up in the air ... I just don't think
## that people really skate like that". Tracked people who ride at their ease: tools/anim/arms_people.py.) The upper arms hang beside the trunk and a little
## off it, the elbows give, the hands are beside the hips, the one that goes first a little ahead. And they live (three judges: "in the right place, but they verge on
## dead: a soft elbow, a lag behind the body, a small sway, not a higher carry"): they swing as what hangs does (_sway), the elbow gives as the body sinks, and they
## go to and fro by themselves; of what the pose and the clip do an eighth, most of it in a push. How much: `k_`.
func _hands_at(gu: Array, gl: Array, cb: Quaternion, cb_inv: Quaternion, k_: float) -> void:
	var hip := ((rig.g[RiderRig.LUL] as Transform3D).origin + (rig.g[RiderRig.RUL] as Transform3D).origin) * 0.5
	var root := (rig.g[RiderRig.HIPS] as Transform3D).origin
	var trunk := (rig.g[RiderRig.NECK] as Transform3D).origin - hip
	var tr := (Bq * trunk).normalized() if not _first and trunk.length() > 0.1 else cb * Vector3.UP
	# (they hang beside the trunk as much as straight down; on a wall along him, where he is pressed onto it)
	var flat_ := smoothstep(0.45, 0.90, sim.up.y)
	var own := lerpf(0.90, lerpf(0.66, 0.48, smoothstep(32.0, 62.0, rad_to_deg(tr.angle_to(Vector3.UP)))), flat_)
	# (who brakes leans: they stay by his sides)
	own = lerpf(own, 0.86, 0.8 * sim.braking * smoothstep(0.4, 1.8, sim.vel.length()))
	# (nor do they go far while he is still coming up out of a landing)
	own = lerpf(own, 0.96, 0.9 * smoothstep(3.6, 2.3, sim.since_land) * flat_)
	var keep := lerpf(ARMS_KEEP, ARMS_PUSH, arm_push)
	# in a turn the arm on its inside floats out; who sits back on his heels has the hand that goes first before him
	var turns := smoothstep(7.0, 20.0, absf(carve)) * (1.0 - rest)
	var to_in := Bq * Vector3(signf(carve) * facing, 0.0, 0.0)
	var sits := smoothstep(8.0, 20.0, -carve) * (1.0 - rest)
	# (he is still coming up out of a landing)
	var calm := lerpf(0.55, 1.0, smoothstep(1.4, 3.0, sim.since_land))
	for i in 2:
		var out := Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)
		var u := cb * ((gu[i] as Vector3) * out)
		var l := cb * ((gl[i] as Vector3) * out)
		var Du := ((Vector3.DOWN + (sway_x[i] as Vector3) * (0.68 * flat_ * lerpf(0.5, 1.0, calm))).normalized() * (1.0 - own) - tr * own).normalized()
		var Dl := ((Vector3.DOWN + (sway_l[i] as Vector3) * (1.05 * flat_)).normalized() * (1.0 - 0.6 * own) - tr * (0.6 * own)).normalized()
		var F := cb * Vector3.BACK
		F = (F - Du * F.dot(Du)).normalized()
		var S := cb * Vector3(out.x, 0.0, 0.0)
		S = (S - Du * S.dot(Du)).normalized()
		var sw := 0.8 * SW.to_and_fro(t, 0.86, 91 + i) + 0.5 * SW.wander(t, 0.50, 93 + i)
		var s2 := SW.wander(t, 0.95, 97 + i)
		# (and for a while more bent, or further off, than before)
		var s3 := SW.to_and_fro(t, 1.35, 101 + i) * lerpf(1.0, 1.75, smoothstep(6.0, 9.0, sim.vel.length()))
		# (the one that goes first hangs, a little ahead of him; the other has its elbow behind him and the hand by the hip, higher: they are no mirror images)
		var b := 0.0 if (i == 0) == (facing > 0.0) else 1.0
		# (a body that sinks leaves its hands behind for a moment, and one that is pressed down takes them along)
		var up_ := clampf(-float(sway_y[i]) * 0.030, -0.16, 0.26)
		var off := turns * maxf(0.0, S.dot(to_in))
		# (the elbow opens and closes by itself)
		var el := SW.to_and_fro(t, 0.79, 127 + i)
		var ud := (Du + S * (0.06 + 0.05 * calm + 0.03 * b + (0.05 * s2 + 0.06 * s3) * calm + 0.05 * off) + F * (0.08 - 0.22 * b + (0.15 * sw + 0.155 * s3) * calm + (0.16 - 0.06 * b) * sits)).normalized()
		var ld := (Dl * 0.88 + S * (-0.20 + 0.08 * b + 0.17 * s2 + 0.06 * off) + F * (0.24 + 0.36 * rest + 0.92 * b * (1.0 - 0.45 * rest) + 0.03 * smoothstep(6.5, 9.5, sim.vel.length()) + 0.38 * sw + 0.95 * el + 0.93 * s3 + 0.60 * SW.wander(t, 2.2, 115 + i) + 0.45 * SW.to_and_fro(t, 1.75, 171 + i) + up_ + 0.18 * (1.0 - b) * sits)).normalized()
		# (as he catches himself one arm goes out for it, the front one or the back one)
		var ct_ := _catch(t)
		var goes_out := absf(ct_.x) * calm * (1.0 - turns) * (1.0 - rest) * flat_ * lerpf(1.0, 0.35, smoothstep(5.5, 9.0, sim.vel.length())) * smoothstep(-0.35, 0.15, ct_.w * (1.0 if b > 0.5 else -1.0))
		if goes_out > 0.01:
			ud = (ud + S * (0.30 * goes_out) + F * (0.10 * goes_out)).normalized()
			ld = (ld + S * (0.34 * goes_out) + F * (0.30 * goes_out)).normalized()
		if rest > 0.02:
			var id_ := SW.to_and_fro(t, 1.30, 161 + i) * rest
			var ih := SW.wander(t, 0.95, 165 + i) * rest
			ud = (ud + F * (0.34 * id_) + S * (0.10 * ih)).normalized()
			ld = (ld + F * (1.10 * id_) + S * (0.22 * ih)).normalized()
		# (on a wall they hang nearer to him: what goes over the lip with an arm out is thrown)
		if flat_ < 0.99:
			ud = ud.lerp((Du + S * 0.05 + F * 0.02).normalized(), 1.0 * (1.0 - flat_)).normalized()
			ld = ld.lerp((Dl * 0.95 + F * 0.40 - S * 0.26).normalized(), 0.95 * (1.0 - flat_)).normalized()
		# (whatever swings it, an arm does not end up behind his back)
		var back := ud.dot(F) + 0.20
		if back < 0.0:
			ud = (ud - F * (back * 0.85)).normalized()
		back = ld.dot(F) - 0.02
		if back < 0.0:
			ld = (ld - F * (back * 0.85)).normalized()
		var un := ud.slerp(u, keep).normalized()
		var ln := ld.slerp(l, keep).normalized()
		# no hand over his waist: the forearm comes down, and the arm with it when that is not enough (a push may swing one to it)
		var Dk := (Du * (1.0 - flat_) + Vector3.DOWN * (flat_ + 0.001)).normalized()
		var waist := -Dk.dot(Bq * (hip + trunk * ARMS_WAIST - root)) if not _first else 0.10
		var sh := -Dk.dot(Bq * (rig.shoulder(h, qh, qc, i) - h))
		var over: float = sh - float(rig.len_ua[i]) * un.dot(Dk) - float(rig.len_la[i]) * ln.dot(Dk) - (waist - lerpf(lerpf(0.060, 0.118, turns), -0.10, arm_push))
		if over > 0.0:
			var c := minf(ln.dot(Dk) + over / float(rig.len_la[i]), 0.96)
			over -= maxf(c - ln.dot(Dk), 0.0) * float(rig.len_la[i])
			ln = _to_along(ln, Dk, c)
			if over > 0.0:
				un = _to_along(un, Dk, minf(un.dot(Dk) + over / float(rig.len_ua[i]), 0.96))
		# out of a landing they are off him, elbows bent, and come down as he comes up (people have an upper arm more than 35 degrees off the trunk for six tenths of the first 0.8 s)
		var lands := smoothstep(0.0, 0.10, sim.since_land) * smoothstep(0.76, 0.34, sim.since_land) * flat_ * land_w * (1.0 - 0.7 * land_deep) * (1.0 - smoothstep(0.0, 0.3, push_w))
		if lands > 0.01:
			un = un.slerp((Du * 0.80 + S * lerpf(0.60, 0.74, b) + F * lerpf(0.30, -0.08, b)).normalized(), 0.85 * lands).normalized()
			ln = ln.slerp((Du * 0.44 + S * lerpf(0.24, 0.40, b) + F * lerpf(0.90, 0.66, b)).normalized(), 0.85 * lands).normalized()
		if wind_w > 0.02:
			# wound up for it: the arm on the side of the leg that is going to push back and out of its way, the other one forward
			var gw_ := sim.fwd
			gw_.y = 0.0
			gw_ = gw_.normalized()
			var back_ := b > 0.5
			un = un.slerp((Du + gw_ * (-0.34 if back_ else 0.36) + S * (0.70 if back_ else 0.34)).normalized(), 0.75 * wind_w).normalized()
			ln = ln.slerp((Du * (0.86 if back_ else 0.42) + gw_ * (0.05 if back_ else 0.92) + S * (0.40 if back_ else 0.08)).normalized(), 0.75 * wind_w).normalized()
		if push_w > 0.02:
			# a push swings them fore and aft against the leg, with a bent elbow: the one on that side forward as the leg goes back, the other one back; then they come the other way and settle
			var go := sim.fwd
			go.y = 0.0
			go = go.normalized()
			var by := 0.92 * smoothstep(0.0, 0.5, push_w) if push_q >= 0.0 else 0.75 * smoothstep(0.45, 1.0, push_w)
			var c := push_ph
			var p_ := b > 0.5
			# (one forward and high, the other back and low, a tenth of a second after it; and out to the sides: from behind it is only that and the height that is seen)
			var kk := clampf((c + 0.5) / 1.5, 0.0, 1.0)
			var k2 := clampf((push_ph2 + 0.5) / 1.5, 0.0, 1.0)
			# (people's upper arms are more than 35 degrees off the trunk in two thirds of a push: they open with it)
			var us := (Du + go * (lerpf(-0.52, 0.38, kk) if p_ else lerpf(0.34, -0.20, k2)) + S * (lerpf(0.25, 0.19, kk) if p_ else lerpf(0.19, 0.24, k2))).normalized()
			var ls := (Du * (lerpf(0.80, -0.18, kk) if p_ else lerpf(0.00, 0.74, k2)) + go * (lerpf(0.10, 1.0, kk) if p_ else lerpf(1.0, 0.36, k2)) + go * (0.14 * el) + S * (lerpf(0.17, 0.10, kk) if p_ else lerpf(0.08, 0.22, k2))).normalized()
			un = un.slerp(us, by).normalized()
			ln = ln.slerp(ls, by).normalized()
		u = u.slerp(un, k_).normalized()
		l = l.slerp(ln, k_).normalized()
		gu[i] = (cb_inv * u) * out
		gl[i] = (cb_inv * l) * out


## A direction turned until it goes so far along `d` (its cosine), and no other way than before.
static func _to_along(v: Vector3, d: Vector3, c: float) -> Vector3:
	var flat := v - d * v.dot(d)
	if flat.length() < 0.01:
		return v
	return (d * c + flat.normalized() * sqrt(maxf(1.0 - c * c, 0.0))).normalized()


## Who sees that he is going to run into a wall has a hand out before he does, a third of a second ahead; who comes along it has the hand of
## that side between himself and it. It comes off again as soon as he is off it.
func _guard(dt: float) -> void:
	gd_t += dt
	var want := [0.0, 0.0]
	if sim.state == SkaterSim.S.RIDE and sim.manual == 0 and sim.up.y > 0.95:
		var v := sim.vel
		v.y = 0.0
		var sp := v.length()
		var due := 9.0
		if sp > 1.6 and gd_t > 0.5:
			var at := sim.pos + sim.up * 1.10
			var to := v / sp
			if sim.wq.ray(at, at + to * (sp * 0.46 + 0.75)):
				var n := sim.wq.hit_n
				var close := -v.dot(n)
				var off := (at - sim.wq.hit_pos).dot(n)
				# (a wall, not a post: a hand's breadth to either side of it as well)
				var sd := to.cross(sim.up) * 0.14
				var wide := sim.wq.ray(at + sd, at + sd + to * (sp * 0.46 + 1.1)) and sim.wq.hit_n.dot(n) > 0.9
				# (a wall down to the ground: what curves up under him he rides)
				var low := sim.pos + sim.up * 0.40
				wide = wide and sim.wq.ray(low, low + to * (sp * 0.46 + 1.1)) and sim.wq.hit_n.dot(n) > 0.9
				if absf(n.y) < 0.3 and close > 1.6 and wide:
					due = maxf(0.0, off - 0.40) / close
					if due < 0.42:
						gd_n = n
						gd_by = n.dot(sim.fwd) > -0.45
		var on := smoothstep(0.42, 0.30, due) if due < 9.0 and gd_t > 0.5 else smoothstep(0.66, 0.38, gd_t)
		# (who comes at it faster than he could run has no hand out in time: what he does then is the fall's)
		on *= smoothstep(5.5, 4.7, -sim.vel.dot(gd_n)) if gd_t > 0.5 else 1.0
		if on > 0.0:
			if gd_t < 0.4:
				gd_by = gd_n.dot(sim.fwd) > -0.45
			# the arm that is nearer to it, and the other a little where he goes straight at it
			var ln := global_transform.basis.inverse() * gd_n
			var a := (rig.shoulder(h, qh, qc, 0) - h).dot(ln)
			var b := (rig.shoulder(h, qh, qc, 1) - h).dot(ln)
			var i := 0 if a < b else 1
			want[i] = on
			if not gd_by:
				want[1 - i] = on * 0.55 * smoothstep(0.30, 0.10, absf(a - b))
	# (what stops his board and not him, a block, a ledge, a step: he is going over it. Both hands go out before him when it is certain and too late to pop, a quarter of a second before:
	# "he stays upright with one arm out until he hits, no try to save it", the judges of round 4)
	var over := _thrown_over(dt)
	if over > 0.0:
		want[0] = maxf(want[0], over)
		want[1] = maxf(want[1], over * 0.92)
	if want[0] > 0.0 or want[1] > 0.0:
		gd_sees = lerpf(gd_sees, lerpf(1.0, 0.55, smoothstep(3.8, 9.0, -sim.vel.dot(gd_n))), 1.0 - exp(-dt / 0.05))
	for i in 2:
		gd_w[i] = lerpf(gd_w[i], want[i], 1.0 - exp(-dt / (0.15 if want[i] > float(gd_w[i]) else 0.135))) if not _first else 0.0
		# (a hand cannot stop on the wall from one picture to the next: the faster the wall comes the sooner it is there, 0.86 of what is ahead)
		rig.hand_out[i] = gd_sees * float(gd_w[i])


var _over_way := Vector3.ZERO
var _over_w := 0.0


## How sure it is that what is ahead of his board stops it and throws him over: 0 to 1, in the last quarter of a second before it. Only when nothing helps any more: his board's way over
## that time, with the turn he is in, ends in it; he does not hold POP, and he does not turn away from it (who only carves past a block rides with his arms down, t67).
func _thrown_over(dt: float) -> float:
	var v := sim.vel
	v.y = 0.0
	var sp := v.length()
	if sp < 1.0:
		_over_way = Vector3.ZERO
		return 0.0
	var to := v / sp
	var w := 0.0
	if _over_way != Vector3.ZERO and dt > 0.0:
		w = clampf(atan2(_over_way.cross(to).dot(sim.up), _over_way.dot(to)) / dt, -6.0, 6.0)
	_over_way = to
	_over_w = lerpf(_over_w, w, 1.0 - exp(-dt / 0.06))
	if _first or sim.state != SkaterSim.S.RIDE or sim.loading or sim.pop_wait >= 0.0 or sim.manual != 0 or sim.slide_dir != 0 or sim.up.y < 0.97 or sp < 5.9:
		return 0.0
	if absf(_over_w) > 0.5:
		return 0.0
	var at := sim.pos + sim.up * 0.24
	if not sim.wq.ray(at, at + to * (sp * 0.24 + 0.40)) or absf(sim.wq.hit_n.y) > 0.35:
		return 0.0
	var n := sim.wq.hit_n
	var hit := sim.wq.hit_pos
	var close := -v.dot(n)
	# (a wall stops him himself: that is the other one, above)
	if close < 0.70 * sp or sim.wq.ray(at + sim.up * 0.70, at + sim.up * 0.70 + to * (sp * 0.24 + 0.60)):
		return 0.0
	var due := maxf(0.0, (at - hit).dot(n) - 0.38) / close
	if due > 0.24:
		return 0.0
	# (as he turns it ends in it all the same, half a board to either side: no post, and no corner that he clears)
	var end := to.rotated(sim.up, clampf(_over_w * due, -0.3, 0.3))
	var across := sim.up.cross(to)
	for k: float in [-0.22, 0.22]:
		if not sim.wq.ray(at + across * k, at + across * k + end * (sp * 0.24 + 0.50)):
			return 0.0
	# (nor is there anything where his hands go: a rail over the block)
	for far: float in [0.35, 0.65]:
		for high: float in [0.85, 1.20]:
			if sim.wq.touch(sim.pos + sim.up * high + to * far, 0.20):
				return 0.0
	gd_n = n
	gd_by = false
	return smoothstep(0.24, 0.06, due)


## The arm that goes out to it (chest space, x outward): the elbow bent and down, the hand up before him, flat to the wall; no further than it.
func _guard_arm(i: int, gu: Vector3, gl: Vector3, out: Vector3, cb: Quaternion, cb_inv: Quaternion) -> Array:
	var w: float = gd_w[i]
	var sh := global_transform * (rig.g[RiderRig.LUA if i == 0 else RiderRig.RUA] as Transform3D).origin
	var f := sim.fwd
	f.y = 0.0
	f = f.normalized()
	var to := -gd_n
	var u := (to * 0.85 + Vector3.DOWN * 0.62 + f * 0.10).normalized()
	var l := (to * 0.80 + Vector3.UP * 0.42 + f * 0.10).normalized()
	if gd_t < 0.6:
		# (on it, and off it as he goes back: the arm is longer)
		var off := smoothstep(0.03, 0.16, gd_t)
		u = u.slerp((to * 0.95 + Vector3.DOWN * 0.34 + f * 0.05).normalized(), off)
		l = l.slerp((to * 1.0 + Vector3.UP * 0.10 + f * 0.05).normalized(), off)
	if gd_by:
		u = (to * 0.42 + Vector3.DOWN * 0.58 + f * 0.46).normalized()
		l = (to * 0.45 + Vector3.UP * 0.52 + f * 0.72).normalized()
	var wu := (cb * (gu * out)).slerp(u, w).normalized()
	var wl := (cb * (gl * out)).slerp(l, w).normalized()
	# no further than it, as it is
	var l1: float = rig.len_ua[i]
	for w_: Array in walls + walls_by:
		if w_.size() > 4:
			continue
		var n: Vector3 = w_[1]
		var d := (sh - (w_[0] as Vector3)).dot(n) - float(w_[2]) * (1.0 - gd_sees * w)
		wu = _along(wu, n, (0.075 - d) / l1)
		wl = _along(wl, n, (0.07 - d - l1 * wu.dot(n)) / (float(rig.len_la[i]) + 0.10))
	return [(cb_inv * wu) * out, (cb_inv * wl) * out]


## Where an arm may go (chest space, x outward): no higher than arms that balance are held, and not into a wall: one that would
## is laid along it.
func _arm_goal(i: int, gu: Vector3, gl: Vector3, out: Vector3, cb: Quaternion, cb_inv: Quaternion, beside: bool) -> Array:
	var dk := 0 if (i == 0) == (facing > 0.0) else 1
	var dn: float = lid[dk]
	if sim.state == SkaterSim.S.AIR:
		dn += 0.30 * float(lid_by[dk])         # (done there already)
	# (rolling they hang, and where they come down for a landing they hang no higher than that; at a pop they are free at once, where there is room)
	var lo := arm_lo if sim.state == SkaterSim.S.RIDE or not walls.is_empty() else 0.0
	var u := _no_higher(cb * (gu * out), minf(lerpf(-0.14, 0.10, arm_hi) + dn, lerpf(lerpf(-0.14, 0.10, arm_hi) + dn, lerpf(lerpf(-0.75, -0.62, push_w), -0.80, turn_w * (1.0 - push_w)), lo)), lerpf(0.20, 0.34, arm_hi))
	# (with the elbow down the hand may be up)
	var l := _no_higher(cb * (gl * out), lerpf(lerpf(-0.06, 0.16, arm_hi) + 0.40 * edge_arms + dn, lerpf(-0.14, lerpf(0.22, -0.40, turn_w * (1.0 - push_w)), smoothstep(0.45, 0.80, -u.y)), lo), lerpf(0.28, 0.42, arm_hi))
	if beside and not _first:
		var sh := global_transform * (rig.g[RiderRig.LUA if i == 0 else RiderRig.RUA] as Transform3D).origin
		var l1: float = rig.len_ua[i]
		# however he leans, a hand stays below the chin
		var most := (global_transform * (rig.g[RiderRig.HEAD] as Transform3D).origin).y - sh.y - 0.02
		var up := l1 * u.y + float(rig.len_la[i]) * l.y
		if up > most - 0.10:
			var down := up - most + 0.10 * exp(-(up - most + 0.10) / 0.10)
			u = _to_height(u, u.y - 0.4 * down / l1)
			l = _to_height(l, l.y - 0.6 * down / float(rig.len_la[i]))
		for w: Array in walls + walls_by:
			var n: Vector3 = w[1]
			var d := (sh - (w[0] as Vector3)).dot(n) - float(w[2])
			u = _along(u, n, (0.10 - d) / l1)
			# (what it presses in goes by in front of him)
			u = _before(u, cb, cb_inv, out, n, (0.10 - d) / l1)
			l = _along(l, n, (0.12 - d - l1 * u.dot(n)) / (float(rig.len_la[i]) + 0.10))
	if sim.state == SkaterSim.S.AIR:
		# (an elbow over the shoulder is an arm thrown up: from one that is, the forearm does not hang, "it looks like a dab")
		var free := 1.0 - (grab_goal if i == grab_hand else 0.0)
		if sim.vert_air:
			# (over a lip, where he has all the time there is, it is the forearm that goes on from it)
			var up_ := smoothstep(-0.40, -0.04, u.y) * free
			l = _to_height(l, maxf(l.y, lerpf(-1.0, 0.06, up_)))
			# (and bent: it comes to the front of him, or it would stand straight out)
			var bends := smoothstep(0.90, 0.35, u.angle_to(l)) * up_
			if bends > 0.0:
				l = _to_height((l + cb * Vector3.BACK * (0.8 * bends)).normalized(), l.y)
		else:
			# (an arm that has come up against the lid is still an arm: the elbow beats a little)
			var ax_ := u.cross(l)
			if free > 0.2 and ax_.length() > 0.10:
				l = l.rotated(ax_.normalized(), 0.13 * SW.wander(t, 0.40, 47 + i) * free)
			u = _no_higher(u, lerpf(0.60, -0.17 - 0.09 * dk, smoothstep(-0.10, 0.20, -l.y) * free), 0.24 + 0.12 * dk)
	u = (cb_inv * u) * out
	if sim.state == SkaterSim.S.AIR:
		# (one that is level while he lies over to its side would be over his head: it goes out to the side instead)
		var lo_ := _no_higher(u, lerpf(0.30, 0.15, smoothstep(0.85, 0.30, (cb * Vector3.UP).y)), 0.26)
		u = (lo_ + Vector3(1.6 * (u.y - lo_.y), 0, 0)).normalized()
		# (and one that stays where it is under the sky while the chest comes upright does not go into his side)
		var in_ := 0.16 - u.x
		if in_ > 0.0:
			u.x += in_ - 0.14 * (1.0 - exp(-in_ / 0.14))
			u = u.normalized()
	l = (cb_inv * l) * out
	if sim.state == SkaterSim.S.AIR:
		# (nor does a forearm fold right across him, before or behind, but for the one that goes to the board)
		var over := -0.25 - l.x
		if over > 0.0:
			l.x += (over - 0.22 * (1.0 - exp(-over / 0.22))) * (1.0 - (grab_goal if i == grab_hand else 0.0))
			l = l.normalized()
	if sim.state == SkaterSim.S.RIDE:
		# (nor does one that swings while he rolls fold right across him: out of a landing it was before his chest with the elbow at 45 degrees)
		var over_ := -0.30 - l.x
		if over_ > 0.0:
			l.x += over_ - 0.25 * (1.0 - exp(-over_ / 0.25))
			l = l.normalized()
	return [u, _round_him(i, u, l, out)]


## A forearm that swings goes round his trunk to its own side, not through it. Chest space, x outward.
func _round_him(i: int, u: Vector3, l: Vector3, out: Vector3) -> Vector3:
	var l1: float = rig.len_ua[i]
	var l2: float = rig.len_la[i]
	# (most arms are out beside him, and that is that)
	var aside_ := u.x * l1 + l.x * l2
	if _first or aside_ > 0.30:
		return l
	var e: Vector3 = (rig.g[RiderRig.LUA if i == 0 else RiderRig.RUA] as Transform3D).origin + qc * (u * out) * l1
	var w := e + qc * (l * out) * l2
	var own := qc * (Vector3.RIGHT * out.x)
	var moved := false
	for k in range(4 if aside_ > 0.14 else 0, 6):
		var b: Array = rig.body_l[mini(k, 3)]
		var a0: Vector3 = rig.g[b[0]] * (b[1] as Vector3)
		var a1: Vector3 = rig.g[b[0]] * (b[2] as Vector3)
		var r: float = b[3]
		if k > 3:
			# (nor through his thighs)
			a0 = rig.g[RiderRig.LUL if k == 4 else RiderRig.RUL].origin
			a1 = rig.g[RiderRig.LLL if k == 4 else RiderRig.RLL].origin
			r = 0.09
		for j: float in [0.6, 1.15]:
			var d := e + (w - e) * j
			d -= RiderRig._near(d, a0, a1)
			var deep := r + 0.040 - d.length()
			if deep > 0.0:
				w += (d + own * (0.8 * deep)).normalized() * (deep / j)
				w = e + (w - e).normalized() * l2
				moved = true
	return (qc.inverse() * ((w - e) / l2)) * out if moved else l


## His arms as they are drawn in a flip and just after it: they beat a little, upper arm and elbow by turns (nothing of an arm stands for a tenth of a second), and no hand hangs in a shin or over an ankle (critic of
## round 2: "the rear hand hangs inside the shin" at the top of a 360 flip): from where the springs have it a forearm keeps clear of both shins, where those are in this picture.
var beat_w := 0.0
const SHIN_HAND := 0.150               # between the line of the forearm and that of the shin (m): both as thick as they are, and 7 cm

func _arms_drawn(hd: Vector3, qh_: Quaternion, qc_: Quaternion, fpos: Array, fq: Array, kd: Array) -> Array:
	var on := sim.state == SkaterSim.S.AIR and not _first and (sim.flip_id != "" or cl_t < 0.6 or big.w > 0.2)
	beat_w = lerpf(beat_w, 1.0 if on else 0.0, 1.0 - exp(-_dt / 0.06)) if not _first else 0.0
	var us := [ua[0], ua[1]]
	var ls := [la[0], la[1]]
	if sim.state != SkaterSim.S.AIR or beat_w < 0.01:
		return [ua, la]
	var k := beat_w * smoothstep(0.06, 0.16, sim.air_t) * smoothstep(0.0, 0.10, sim.land_t) * (1.45 + 0.8 * smoothstep(0.14, 0.28, sim.air_t) * smoothstep(0.66, 0.46, sim.air_t) if big.w > 0.2 else (1.35 if last_flip == "shove" else 1.0))
	if big.w > 0.2:
		# (on the way in they come down, and do not beat)
		k *= 1.0 - 0.55 * big.free_k * smoothstep(4.7, 5.2, big.ck)
	for i in 2:
		var out := Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)
		var q := t * 11.5 + 2.2 * i
		us[i] = ((us[i] as Vector3) + Vector3(0.0, 0.115 * sin(q), 0.0) * k).normalized()
		var ax := (us[i] as Vector3).cross(ls[i])
		if ax.length() > 0.15:
			ls[i] = (ls[i] as Vector3).rotated(ax.normalized(), 0.135 * cos(q) * k)
		if big.w > 0.0 or not (last_flip in ["treflip", "laser"]):
			continue
		var l2: float = rig.len_la[i]
		var sh: Vector3 = rig.shoulder(hd, qh_, qc_, i)
		for pass_ in 4:
			var e: Vector3 = sh + qc_ * ((us[i] as Vector3) * out) * float(rig.len_ua[i])
			var w := e + qc_ * ((ls[i] as Vector3) * out) * l2
			var most := 0.0
			for s in 2:
				var a0: Vector3 = rig.knee(s, hd, qh_, fpos[s], fq[s], kd[s])
				var a1: Vector3 = (fpos[s] as Vector3) + (fq[s] as Quaternion) * Vector3(0, rig.ankle_h, -rig.sole_shift)
				for m: float in [0.75, 1.0, 1.3, 1.6]:
					var d := e + (w - e) * m
					d -= RiderRig._near(d, a0, a1)
					var deep := SHIN_HAND - d.length()
					if deep > 0.0:
						# (out to its own side, where there is a choice)
						w += (d.normalized() + qc_ * (Vector3.RIGHT * out.x) * 0.35).normalized() * (deep / m)
						w = e + (w - e).normalized() * l2
						most = maxf(most, deep)
			if most <= 0.0:
				break
			ls[i] = ((qc_.inverse() * ((w - e) / l2)) * out).normalized()
			# (and the elbow goes with it, for what the forearm alone does not do)
			us[i] = ((us[i] as Vector3) + Vector3(1.6, 0.5, 0.0) * most).normalized()
	return [us, ls]


## An upper arm that points in, towards the trunk, does so in front of it (and no further against `n` than `least`).
static func _before(u: Vector3, cb: Quaternion, cb_inv: Quaternion, out: Vector3, n: Vector3, least: float) -> Vector3:
	var c := (cb_inv * u) * out
	var s := smoothstep(-0.02, -0.40, c.x)
	if s <= 0.0 or c.z >= 0.55:
		return u
	c.z = lerpf(c.z, 0.55, s)
	return _along(cb * (c.normalized() * out), n, least)


## A direction that goes no further against `n` (out of a wall) than `least`.
static func _along(v: Vector3, n: Vector3, least: float) -> Vector3:
	var c := v.dot(n)
	least = clampf(least, -1.0, 0.45)
	if c >= least:
		return v
	# what cannot go out hangs down
	var flat := v - n * c + (Vector3.DOWN - n * Vector3.DOWN.dot(n)) * (1.4 * (least - c))
	if flat.length() < 0.15:
		flat += (Vector3.DOWN - n * Vector3.DOWN.dot(n)) * 0.15
	return (n * least + flat.normalized() * sqrt(1.0 - least * least)).normalized()


## What the ground does in the next half second of riding: how soon it curves up under him, how far, and how soon it ends.
func _see_way() -> void:
	way_foot = 9.0
	way_rise = 0.0
	way_lip = 9.0
	way_fall = 0.0
	way_edge = 9.0
	var v := sim.vel.length()
	if sim.state != SkaterSim.S.RIDE or v < 1.2:
		return
	var p := sim.pos
	var u := sim.up
	var d := sim.vel / v
	var e := v * v
	var ta := 0.0
	var turned := 0.0
	var step := clampf(v * 0.055, 0.14, 0.50)
	for k in 8:
		var q := p + d * step
		var vk := sqrt(maxf(e, 0.6))
		if not sim.wq.ray(q + u * 0.45, q - u * 0.45):
			way_lip = ta + 0.5 * step / vk
			return
		var n := sim.wq.hit_n
		var at := sim.wq.hit_pos
		if n.dot(u) < 0.62:
			# turned away sharply: what he is on ends here
			if n.dot(d) > 0.0:
				way_lip = ta + 0.5 * step / vk
			return
		ta += p.distance_to(at) / vk
		e -= 2.0 * SkaterSim.G * (at.y - p.y)
		turned += asin(clampf(-n.dot(d), -1.0, 1.0))
		if turned > 0.09 and way_foot > 8.0:
			way_foot = ta
		way_rise = maxf(way_rise, turned)
		if turned < -0.06 and way_edge > 8.0:
			way_edge = ta
		way_fall = maxf(way_fall, -turned)
		if e < 0.3:
			return
		p = at
		u = n
		d = d.slide(n).normalized()


## Legs and a curve: bent before it begins and low in it, stretched against it through its upper half and over the lip; coming
## down, taken in where it is steep and stretched through the foot of it. (Tracked: 0.65 to 0.76 of the standing height at the
## foot of a wall, 0.78 to 0.98 on it; a pump on a half pipe 33 cm.)
## A button is answered at once, also where what it asks for comes later: Space let go that the grind help holds back (session.gd says so), L held crouched, W or Shift (between two pushes or in one).
## Crouched he gets lower over his board, trunk over the toes; for a push the trunk goes forward for a moment. Nothing else of him knows.
const ANSWER_DOWN := 0.045             # m: so far, held back (half of it crouched with L) ...
const ANSWER_BOW := 11.0               # ... and the trunk so many degrees over his toes
const ANSWER_PUSH := 0.020             # m: and for a push that is asked for, for a moment ...
const ANSWER_LEAN := 7.0               # ... the trunk so many degrees forward
var held_back := false
var answers := true                    # (off: as it was, for looking at both)
var answer := 0.0
var answer_push := 0.0
var _push_to := 0.0
var _asked_push := false


func _answer(tp: Pose, dt: float, hl: Array) -> void:
	var asks: bool = sim._in != null and (sim._in.y > 0.5 or sim._in.push)
	var rides: bool = sim.state == SkaterSim.S.RIDE
	if asks and not _asked_push and rides and sim.grounded and not sim.loading and sim.manual == 0:
		_push_to = 1.0
	_asked_push = asks
	_push_to = maxf(_push_to - dt / 0.20, 0.0) if rides and not sim.loading else 0.0
	var to := 0.0
	if rides and held_back:
		to = 1.0
	elif rides and sim.loading and (sim._bits & SkaterSim.B_LOCK) != 0:
		to = 0.5
	answer = lerpf(answer, to, 1.0 - pow(2.0, -dt / (0.009 if to > answer else 0.070)))
	answer_push = lerpf(answer_push, smoothstep(0.0, 0.5, _push_to), 1.0 - pow(2.0, -dt / (0.009 if _push_to > answer_push else 0.050)))
	if not rides or not answers:
		return
	if answer > 0.002:
		tp.hips.y -= ANSWER_DOWN * answer
		tp.q_chest = Quaternion(Vector3.BACK, deg_to_rad(-ANSWER_BOW * answer)) * tp.q_chest
		# (and the arms come out to the sides, as they do before a jump)
		for i in 2:
			tp.ua[i] = (tp.ua[i] as Vector3).lerp(Vector3(0.88, -0.30, 0.20 - 0.35 * i), 0.5 * answer).normalized()
		hl[0] = lerpf(hl[0], 0.022, answer)
		hl[1] = lerpf(hl[1], 0.030, answer)
		hl[3] = lerpf(hl[3], 0.036, answer)
	if answer_push > 0.002:
		if sim.push_t < 0.0:
			tp.hips.y -= ANSWER_PUSH * answer_push
			hl[0] = lerpf(hl[0], 0.026, answer_push)
		tp.q_chest = Quaternion(Vector3.RIGHT, deg_to_rad(-ANSWER_LEAN * answer_push)) * tp.q_chest
		hl[1] = lerpf(hl[1], 0.034, answer_push)


const LEAVES := 1.0
const FOOT_SINK := 0.10                # m
var drops_w := 0.0                     # how far it is a way down that he rolled off into
const LEGS_LAST := Vector2(0.045, 0.15)   # s before the touch: from here the legs go down to the ground in a jump of his own, and here they are (0.15 and 0.045 until round 6)
const DROP_LOW := 0.08                 # m: from so much lower at the most he comes up to the length he lands with (t46: 3 cm off what anything falls by), the rest is the board that comes up to him
const OWN_FROM := Vector2(1.00, 1.16)   # (a jump that lasts so much longer than his own legs give it: the legs stay up until the ground is there; 1.08 to 1.40 until round 6: hops of 0.6 s off a kerb came down on straight legs)
const EDGE_SINK := 0.13                # m: so much lower he is as the wheels leave an edge he rolls off
var arc_from := 0.0
var arc_low := 0.0
var edge_w := 0.0                      # how near he is to it
var sunk := 0.0
var climbs := 0.0                     # how far he rides up a wall he is going to fly out over

func _pump_step(dt: float) -> void:
	_see_way()
	var b := 0.0
	var s := 0.0
	var th := rad_to_deg(acos(clampf(sim.up.y, -1.0, 1.0)))
	var v := sim.vel.length()
	var on := sim.state == SkaterSim.S.RIDE
	pump_top = maxf(pump_top * exp(-dt / 0.36), clampf(th / 60.0, 0.0, 1.0) if on and sim.vel.y < 0.0 else 0.0)
	# (on two wheels he only sinks for it: the wheels that are up come down as the ground does)
	if on and v > 1.0 and (sim.manual == 0 or th < 9.0) and sim.slide_dir == 0 and sim.stumble_t <= 0.0:
		var vy := sim.vel.y
		if vy > 0.2 or th < 5.0 and way_rise > 0.12 and vy > -0.2:
			var meet := smoothstep(0.16, 0.85, way_rise + deg_to_rad(th)) * smoothstep(0.44, 0.16, way_foot)
			b = meet * (1.0 - smoothstep(13.0, 33.0, th))
			# (through the curve's second half the legs push; on the wall he is bent again; and there is the lip, and who is asked to pump)
			# (on a wall he flies out over he stays down longer and comes up to the lip with it: "almost no pump: he is already standing tall on the wall", three judges of the final pairs)
			var fl := smoothstep(4.4, 6.0, vy)
			s = smoothstep(19.0 + 5.0 * fl, 56.0, th) * smoothstep(0.6, 2.2, v) * lerpf(0.15, 1.0, w_load)
			s = maxf(s, smoothstep(11.0, 23.0, th) * smoothstep(49.0, 38.0, th) * smoothstep(0.6, 2.2, v) * (1.0 - w_load) if roofs.is_empty() else 0.0)
			s = maxf(s, smoothstep(0.34, 0.10, way_lip) * smoothstep(12.0, 26.0, th) * smoothstep(0.9, 2.4, vy))
		elif vy < -0.2:
			b = smoothstep(22.0, 48.0, th) * 0.85
			s = smoothstep(0.45, 0.85, pump_top) * (1.0 - smoothstep(10.0, 34.0, th))
		else:
			s = 0.55 * smoothstep(0.55, 0.90, pump_top)
		if push_q >= 0.0:
			b *= 0.4
			s *= 0.4
	var c := smoothstep(1.0, 5.0, sim.curve_acc) if on else 0.0
	var pw := smoothstep(24.0, 44.0, th) * (1.0 - w_load) if on and sim.manual == 0 and sim.slide_dir == 0 and push_q < 0.0 and sim.stumble_t <= 0.0 and roofs.is_empty() else 0.0
	pump_w = lerpf(pump_w, pw, 1.0 - exp(-dt / 0.06))
	pump_c = lerpf(pump_c, c, 1.0 - exp(-dt / (0.035 if c > pump_c else 0.14)))
	pump_b = lerpf(pump_b, b, 1.0 - exp(-dt / (0.040 if b > pump_b else 0.055)))
	pump_s = lerpf(pump_s, s, 1.0 - exp(-dt / (0.045 if s > pump_s else 0.070)))
	# up a wall he is on his way out over, all of him is turned to it ("going up the body stays upright as on flat ground", "posture not turned to the wall", three judges of the final pairs)
	# (a wall, and not a bank)
	var steep_ := smoothstep(0.75, 1.05, way_rise + deg_to_rad(th))
	var wu := steep_ * smoothstep(6.0, 22.0, th) * smoothstep(1.6, 3.2, sim.vel.y) * smoothstep(5.8, 7.0, v) if on and shell.is_empty() and sim.manual == 0 and sim.slide_dir == 0 and push_q < 0.0 and sim.stumble_t <= 0.0 else 0.0
	# (and the foot of it presses him down, before he pushes: people's hips 0.46 to 0.63 m over the board there, t25)
	var sk := steep_ * smoothstep(7.0, 20.0, th) * smoothstep(44.0, 28.0, th) * smoothstep(5.6, 7.2, v) * smoothstep(1.0, 2.6, sim.vel.y) if on and shell.is_empty() and sim.manual == 0 and sim.slide_dir == 0 and push_q < 0.0 and sim.stumble_t <= 0.0 else 0.0
	sunk = lerpf(sunk, sk, 1.0 - exp(-dt / 0.030)) if not _first else 0.0
	# (an edge with nothing under it before him, that he is going to roll off)
	var eg := 0.0
	if on and shell.is_empty() and sim.manual == 0 and sim.slide_dir == 0 and not sim.loading and sim.drop_t < 0.0 and sim.stumble_t <= 0.0 and v > 1.4 and sim.up.y > 0.93 and absf(sim.vel.y) < 0.8:
		eg = smoothstep(0.32, 0.12, _edge_ahead(v)) * smoothstep(0.93, 0.975, sim.up.y) * smoothstep(1.4, 2.6, v)
	edge_w = lerpf(edge_w, eg * (0.6 if push_q >= 0.0 else 1.0), 1.0 - exp(-dt / 0.055)) if not _first else 0.0
	climbs = lerpf(climbs, wu, 1.0 - exp(-dt / 0.045)) if not _first else wu


## How soon the ground before him is 30 cm or more under where it would be (seconds; 9 if not before EDGE_SEES).
const EDGE_SEES := 0.34

func _edge_ahead(v: float) -> float:
	var p := sim.pos
	var u := sim.up
	var d := (sim.vel - u * sim.vel.dot(u)).normalized()
	var prev := 0.0
	for k in 7:
		var tt := (k + 1) * EDGE_SEES / 7.0
		var q := p + d * (v * tt)
		if not sim.wq.ray(q + u * 0.30, q - u * 1.5) or (sim.wq.hit_pos - q).dot(u) < -0.30:
			return lerpf(prev, tt, 0.5)
		prev = tt
	return 9.0



func _pose_pump(tp: Pose) -> void:
	# on a wall he is bent, the trunk over the front knee (tracked, steeper than 42 degrees: knees 81, 104, 147 (10, 50, 90 of 100), hips 0.58, 0.76, 0.95
	# of standing, trunk to thighs 75, 107, 142, the head 0.1, 0.3, 0.6 m ahead of the front foot along the board)
	tp.mix(P("pump_wall"), pump_w * 0.94, false)
	tp.mix(P("pump_low"), pump_b * 0.96, false)
	var tall := P("pump_tall").copy()
	# a lip that he sees coming: the last of the stretch is kept for it
	tall.hips.y = lerpf(tall.hips.y, 0.915, smoothstep(0.46, 0.36, way_lip) * smoothstep(0.02, 0.22, way_lip))
	# (and where he is about to fly the trunk comes up over the nose while the legs still stretch: people leave a lip with it at 122 to 140 degrees to the legs, work/tricks2/lip_people.py;
	# "a plank leaning back, long legs, head thrown back", three judges. The stretch of the legs is as it was)
	# (off a wall: off a bank he flies on as he is)
	lip_w = smoothstep(0.42, 0.20, way_lip) * smoothstep(2.4, 3.8, sim.vel.y) * smoothstep(0.66, 0.40, sim.up.y)
	# (and not before the last of it: until there he is turned to the wall he rides up)
	var lip_b := lip_w * smoothstep(0.28, 0.12, way_lip)
	if lip_w <= 0.0:
		lip_side = 0.0
	else:
		# (SkaterSim._come_round: what the stick says, else to his own side; with S held to fakie)
		var to_ := float(lip_told) if lip_told < 2 else (0.0 if sim._in == null or sim._in.y < -0.5 else (signf(sim._in.x) if absf(sim._in.x) > 0.3 else (1.0 if sim.left_foot_front() else -1.0)))
		lip_side = lerpf(lip_side, to_, 1.0 - exp(-_dt / 0.03)) if lip_side != 0.0 or to_ != 0.0 else 0.0
		var round_ := lip_side * facing
		tall.hips += Vector3(-0.08, 0.0, 0.02) * lip_b
		tall.q_hips = tall.q_hips.slerp(Pose.rot(64 + 6.0 * round_, lerpf(14.0, 30.0, lip_b), -4), lip_w).normalized()
		tall.q_chest = tall.q_chest.slerp(Pose.rot(40 + 26.0 * maxf(round_, 0.0) + 28.0 * minf(round_, 0.0), lerpf(24.0, 54.0, lip_b), -7 + 9.0 * maxf(round_, 0.0) + 2.0 * minf(round_, 0.0)), lip_w).normalized()
		tall.q_head = tall.q_head.slerp(Pose.rot(20 + 22.0 * round_, 24, 0), lip_w).normalized()
	tp.mix(tall, pump_s * 0.96, false)


## Up a wall the arms come up as the legs stretch against it (three judges: "up walls he is straight-legged with hanging arms and no pump"): from low beside him to before the chest.
var rise_w := 0.0
var draw_w := 0.0

## Off the lip they are thrown: the front one up before him, the other one out (people: the higher hand 0.22 m over the shoulders, the lower one 0.26 under them, as the wheels leave).
func _lip_arms(tp: Pose) -> void:
	if sim.state != SkaterSim.S.RIDE or lip_w <= 0.0:
		return
	var k := 0.9 * lip_w * smoothstep(0.26, 0.11, way_lip)
	var at := BigAir.beginning(lip_side * facing)
	for i in 2:
		# (the hand that will hold goes down already)
		var ki := k * (1.0 - ahead_w) if i == ahead_side else k
		tp.ua[i] = (tp.ua[i] as Vector3).lerp(at[i], ki).normalized()
		tp.la[i] = (tp.la[i] as Vector3).lerp(at[2 + i], ki).normalized()


func _rise_arms(tp: Pose, dt: float) -> void:
	var to := 0.0
	if sim.state == SkaterSim.S.RIDE and sim.manual == 0 and sim.slide_dir == 0 and roofs.is_empty() and walls.is_empty() and walls_by.is_empty():
		to = smoothstep(0.25, 0.80, pump_s) * smoothstep(0.8, 2.4, sim.vel.y) * smoothstep(0.96, 0.82, sim.up.y)
	rise_w = lerpf(rise_w, to, 1.0 - exp(-dt / (0.085 if to > rise_w else 0.05))) if not _first else to
	# (at the foot of a wall he is going to fly out over they are drawn back first, past his hips: from there they are thrown)
	var back_to := pump_b * (1.0 - smoothstep(0.15, 0.60, pump_s)) * smoothstep(5.2, 7.0, sim.vel.length()) * smoothstep(0.5, 1.4, sim.vel.y) * (1.0 - ahead_w) if sim.state == SkaterSim.S.RIDE and sim.manual == 0 and sim.slide_dir == 0 and roofs.is_empty() and walls.is_empty() and walls_by.is_empty() else 0.0
	draw_w = lerpf(draw_w, back_to, 1.0 - exp(-dt / 0.055)) if not _first else 0.0
	if draw_w > 0.01 and sim.state == SkaterSim.S.RIDE:
		for i in 2:
			tp.ua[i] = (tp.ua[i] as Vector3).lerp(_level(tp.q_chest, LOAD_UA[i], i), 0.80 * draw_w).normalized()
			tp.la[i] = (tp.la[i] as Vector3).lerp(_level(tp.q_chest, LOAD_LA[i], i), 0.80 * draw_w).normalized()
	if rise_w < 0.01 or sim.state != SkaterSim.S.RIDE:
		return
	for i in 2:
		tp.ua[i] = (tp.ua[i] as Vector3).lerp(_level(tp.q_chest, [Vector3(0.40, -0.50, 0.58), Vector3(0.60, -0.62, 0.22)][i], i), 0.75 * rise_w).normalized()
		tp.la[i] = (tp.la[i] as Vector3).lerp(_level(tp.q_chest, [Vector3(0.12, 0.06, 0.95), Vector3(0.34, -0.10, 0.90)][i], i), 0.75 * rise_w).normalized()


## The arms are thrown up with a pop and come down again before its top (tools/anim/arms_thrown.py; "flips rise without a snap", three judges of the blind pairs): one over the shoulder, the other at it.
var snap_t := -1.0
var snap_k := 0.0
var snap_hi := 0
var snap_w := 0.0
var snap_a := [0.0, 0.0]
static var SNAP_U := [Vector3(0.72, 0.42, 0.50).normalized(), Vector3(0.84, -0.34, -0.30).normalized(), Vector3(0.80, -0.36, 0.32).normalized(), Vector3(0.84, -0.50, -0.12).normalized()]      # the higher one, the other one, and both half way
static var SNAP_L := [Vector3(0.34, 0.82, 0.46).normalized(), Vector3(0.40, 0.12, 0.80).normalized(), Vector3(0.46, 0.0, 0.86).normalized(), Vector3(0.70, -0.30, 0.45).normalized()]

# ... and not one way of it: thrown up one before the other, both out, both up before him, the one behind, low and wide (the higher arm and the other one, upper arm and forearm, as they are thrown). "The same raised right arm in
# every pop", three judges of the final pairs. (out, up, forward under the sky)
const SNAP_WAYS := [
	[],
	[Vector3(0.90, 0.32, 0.26), Vector3(0.82, 0.50, 0.26), Vector3(0.82, -0.34, -0.46), Vector3(0.52, 0.10, 0.84)],
	[Vector3(0.50, 0.34, 0.80), Vector3(0.30, 0.64, 0.72), Vector3(0.84, -0.50, 0.10), Vector3(0.30, -0.04, 0.95)],
	[Vector3(0.78, 0.42, -0.44), Vector3(0.60, 0.76, 0.10), Vector3(0.58, -0.52, 0.62), Vector3(0.12, -0.02, 0.98)],
	[Vector3(0.84, 0.22, 0.46), Vector3(0.44, 0.66, 0.60), Vector3(0.58, -0.76, -0.30), Vector3(0.62, -0.50, 0.60)],
]
var snap_way := 0
var snap_way_was := -1
var snap_hi_n := 0

## Which of them: never the one of the jump before, and the other arm the higher one. A small hop is low and wide or out to both sides; off an edge it is not the one thrown up before him.
func _snap_choose(pow_: float) -> void:
	# (off a wall they are thrown as they were: what they do there is the air's own, big_air.gd)
	if sim.up.y < 0.90:
		snap_way = 0
		snap_hi = 0 if SW.h(air_n, 233) < 0.5 else 1
		snap_hi_n = 1
		return
	var list: Array = [1, 4, 3] if pow_ < 0.35 else ([1, 3, 4, 0] if sim.state == SkaterSim.S.GRIND else [0, 1, 2, 3, 4])
	list = list.filter(func(w: int) -> bool: return w != snap_way and w != snap_way_was)
	snap_way_was = snap_way
	snap_way = list[int(SW.h(air_n, 235) * list.size()) % list.size()]
	# (the other arm than last time, but for one time in five)
	var hi := 1 - snap_hi
	if SW.h(air_n, 233) < 0.2 and snap_hi_n < 2:
		hi = snap_hi
	snap_hi_n = snap_hi_n + 1 if hi == snap_hi else 1
	snap_hi = hi


func _snap_arms(tp: Pose, dt: float) -> void:
	if snap_t < 0.0:
		snap_w = 0.0
		return
	snap_t += dt
	# (who turns has his arms where the turn wants them, and the hand that goes to the board is on its way there)
	var on := snap_k * smoothstep(0.0, 0.03, snap_t) * smoothstep(0.50, 0.20, snap_t) * (1.0 - smoothstep(0.02, 0.20, wall_w))
	on *= (1.0 - smoothstep(30.0, 140.0, absf(sim.spin_v))) * (1.0 - clampf(sim.spin_wound, 0.0, 1.0))
	# (and they are done before the ground is there)
	if sim.state == SkaterSim.S.AIR and sim.land_known:
		on *= smoothstep(0.06, 0.26, sim.land_t) * smoothstep(0.34, 0.60, sim.air_t + sim.land_t)
	if not walls.is_empty() or not roofs.is_empty() or sim.state == SkaterSim.S.GRIND or sim.state == SkaterSim.S.BAIL:
		on = 0.0
	# (half way they are under the shoulders again, people's by 0.2 m)
	var half := smoothstep(0.13, 0.40, snap_t)
	for i in 2:
		var to := on * (1.0 - grab_w)
		# (the other one a little later)
		snap_a[i] = lerpf(snap_a[i], to, 1.0 - exp(-dt / ((0.015 if i == snap_hi else 0.045) if to > float(snap_a[i]) else 0.040)))
		var k: float = float(snap_a[i]) * lerpf(1.0, 0.55, half)
		var h := 0 if i == snap_hi else 1
		# (no two are thrown alike, and no arm stands still on its way)
		var own := Vector3(0.20 * float(arm_s[2 + i]), (0.22 if h == 0 else 0.12) * float(arm_s[4 + i]), 0.40 * float(arm_s[6 + i])) * smoothstep(0.03, 0.10, snap_t)
		var q := snap_t * 11.0 + 2.2 * float(arm_s[8 + i])
		var u0: Vector3 = SNAP_U[h] if snap_way == 0 else (SNAP_WAYS[snap_way][2 * h] as Vector3).normalized()
		var l0: Vector3 = SNAP_L[h] if snap_way == 0 else (SNAP_WAYS[snap_way][2 * h + 1] as Vector3).normalized()
		var gu := u0.slerp(SNAP_U[h + 2] if snap_way == 0 else [Vector3(0.80, -0.10, 0.59), Vector3(0.74, -0.60, -0.31)][h].normalized(), half) + own + Vector3(0.0, 0.16 * sin(q), 0.26 * cos(q)) * smoothstep(0.05, 0.16, snap_t)
		var gl := l0.slerp(SNAP_L[h + 2] if snap_way == 0 else [Vector3(0.70, 0.10, 0.70), Vector3(0.28, -0.10, 0.95)][h].normalized(), half) + 0.6 * own + Vector3(0.0, 0.22 * sin(q - 0.8), 0.30 * cos(q - 0.8)) * smoothstep(0.05, 0.16, snap_t)
		# (round, not through: the two may be nearly opposite)
		tp.ua[i] = (tp.ua[i] as Vector3).normalized().slerp(_level(tp.q_chest, gu, i), 0.9 * k).normalized()
		tp.la[i] = (tp.la[i] as Vector3).normalized().slerp(_level(tp.q_chest, gl, i), 0.9 * k).normalized()
		ff_u[i] = (ff_u[i] as Vector3) * (1.0 - k)
		ff_l[i] = (ff_l[i] as Vector3) * (1.0 - k)
	snap_w = maxf(snap_a[0], snap_a[1])
	if snap_t > 0.60:
		snap_t = -1.0
		snap_a = [0.0, 0.0]


## How far hips and chest are turned ahead of the board (degrees, + to the left). In tracked half turns the shoulders are
## 40 to 65 degrees round at the pop already, hardly turn in the air while the legs and the board come round under
## them, hang 35 to 60 degrees behind at the touchdown and follow in the half second after it.
var bank_w := 0.0                      # he is in the air off something that is no wall
const FOLD_FROM := 0.80           # rad from upright: up to here the trunk folds as far as the pose says
const FOLD_ROOM := 0.28           # ... and never this much further

## Nobody folds over past where the head can still come up: the turn (in rider space) that brings a chest folded too far back.
## Upright is the sky, and on a wall or above it what the wall says.
func _unfold(q: Quaternion, u: Vector3) -> Quaternion:
	# (in a jump that is not one over a wall it is the sky, however the board has been tipped by what he came off: "torso flat, head below the hips, a swimmer")
	bank_w = lerpf(bank_w, 1.0 if sim.state == SkaterSim.S.AIR and not sim.vert_air and arc_wall < 0.02 and wall_out <= 0.0 and walls.is_empty() else 0.0, 1.0 - exp(-_dt / 0.07)) if not _first else 0.0
	var ref := SkaterSim._turn(Vector3.UP, u, smoothstep(0.75, 0.40, u.y) * (1.0 - bank_w)) if u.y > -0.95 else u
	var r := (Bq.inverse() * ref).normalized()
	var c := (q * Vector3.UP).normalized()
	var a := c.angle_to(r)
	if a <= FOLD_FROM or a > 3.0:
		return Quaternion.IDENTITY
	var to := FOLD_FROM + FOLD_ROOM * (1.0 - exp(-(a - FOLD_FROM) / FOLD_ROOM))
	return RiderRig._arc(c, SkaterSim._turn(c, r, (a - to) / a))


## How the trunk has to turn so that it does not lie on the thighs, with the hips there and the knees over the toes.
func _open(hp: Vector3, q_hips: Quaternion, q_chest: Quaternion) -> Quaternion:
	var leg := C * Vector3(0, DECK + rig.ankle_h, 0) - hp
	var d := leg.length()
	var l1: float = rig.len_ul[0]
	var l2: float = rig.len_ll[0]
	var a := leg / maxf(d, 1e-3)
	var toe := C.basis * Vector3(facing, 0, 0)
	toe = (toe - a * toe.dot(a)).normalized()
	var k := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * maxf(d, 0.2)), -1.0, 1.0))
	var thigh := a * cos(k) + toe * sin(k)
	var tr := (q_hips.slerp(q_chest, 0.6) * Vector3.UP).normalized()
	var f := rad_to_deg(tr.angle_to(thigh))
	if f >= OPEN_FROM:
		return Quaternion.IDENTITY
	var to := OPEN_LEAST + (OPEN_FROM - OPEN_LEAST) * exp((f - OPEN_FROM) / (OPEN_FROM - OPEN_LEAST))
	var ax := thigh.cross(tr)
	if ax.length() < 0.05:
		return Quaternion.IDENTITY
	return Quaternion(ax.normalized(), deg_to_rad(to - f))


func _spin_twist() -> Vector2:
	if sim.state == SkaterSim.S.RIDE and (sim.loading or sim.pop_wait >= 0.0):
		# wound up the other way first: the shoulders most, the hips a little; and with the thumb off the button they are on their way back
		# (for a turn over his heels he stands half wound up already: ready, his chest is open to where he goes)
		# (it is seen as soon as he knows; the simulation counts it when there has been time for it)
		var w := sim.wound
		var way := float(sim.turn_held())
		if way != 0.0 and w * way >= 0.0 and sim.manual == 0 and (sim.slide_dir == 0 or sim.slide_over):
			w = way * maxf(absf(w), 0.80)
		var heels: bool = (w > 0.0) == sim.left_foot_front()
		return Vector2(7.0, 36.0 if heels else 42.0) * w if sim.pop_wait < 0.0 else Vector2(-16.0, -40.0) * w
	if sim.state != SkaterSim.S.AIR:
		return Vector2.ZERO
	var v := sim.spin_v
	if sim.spin_wound > 0.0 and sim.turn_held() != 0 and sim.air_t < 0.20:
		# (wound up for it: how fast he will go round is in him before he does)
		v = sim.turn_held() * maxf(absf(v), SkaterSim.SPIN_RATE * (1.0 + SkaterSim.WOUND_MORE * sim.wound_now()))
	var left := maxf(sim.land_t, 0.0)
	var total := sim.spin_total + (v * left if sim.turn_held() != 0 else v * absf(v) / 5200.0)
	var done := sim.spin_total
	if sim.auto_turn > 1.0 and absf(total) < 30.0:
		# carried round above a lip: the turn is known
		auto_all = maxf(auto_all, sim.auto_turn)
		total = auto_all * sim.auto_turn_dir
		done = total - sim.auto_turn * sim.auto_turn_dir
	else:
		auto_all = 0.0
	var w := smoothstep(40.0, 130.0, absf(total)) * (1.0 - 0.75 * grab_w) * (0.6 if sim.vert_air or auto_all > 0.0 else 1.0) * (0.35 + 0.65 * smoothstep(0.65, 0.92, sim.takeoff_up.y))
	# (a turn that is asked for above a wall is led by the shoulders as one off the ground is)
	var asked := smoothstep(120.0, 360.0, absf(v)) if sim.vert_air else 0.0
	w = lerpf(w, 0.85 - 0.45 * grab_w, asked)
	if w < 0.01:
		return Vector2.ZERO
	var q := clampf(done / total, 0.0, 1.0)
	var fs: bool = (total < 0.0) == sim.left_foot_front()
	# nobody stays twisted once the board is round: what is left of the flight he comes after it
	var lag := exp(-sim.turn_rel / 0.40) if sim.turn_held() == 0 and q > 0.9 else 1.0
	# (more than half a turn: they lead for longer, and the board comes under them in the last third)
	q = lerpf(q, smoothstep(0.30, 1.0, q) * 0.85, asked * smoothstep(200.0, 420.0, absf(total)))
	# (a whole turn he meant to make he lands squarely)
	lag *= 1.0 - 0.55 * sim.spin_wound
	var c := lerpf(58.0 if fs else 44.0, (-58.0 if fs else -38.0) * lag, q)
	var h_ := lerpf(40.0 if fs else 16.0, (-30.0 if fs else -18.0) * lag, q)
	return Vector2(h_, c) * -signf(total) * w


## On a wall: in low as the wheels meet it, up again off it, and gathered to leave it; the trunk hangs on towards the sky, the hand on
## that side runs along the stone, the other arm is thrown out and comes round with him. (Tracked: 30 degrees from the vertical,
## knees 85 to 125.)
func _pose_wall(tp: Pose) -> void:
	var sky := Bq.inverse() * Vector3.UP
	var toes := smoothstep(-0.35, 0.35, sky.x * facing)
	var a := sim.wall_t
	tp.take(P("wall_heel"))
	tp.mix(P("wall_toe"), toes, true)
	if sim.wall_plant > 0.0:
		tp.mix(P("wall_plant"), 1.0, true)
	# legs: they come to it drawn up and stay bent as long as he rides it, and push him off it at its end (tracked: hips 0.66 m from the board at the touch, 0.95 when the wheels come off;
	# the critic and the director's pairs: "more lean, a clear exit")
	wall_left = _wall_left()
	wall_leave = smoothstep(0.26, 0.06, wall_left)
	tp.hips.y += 0.025 * smoothstep(0.02, 0.20, a) + 0.26 * wall_leave
	var fa := 1 if wall_hand == (0 if facing > 0.0 else 1) else 0
	var u := _path([Vector3(0.82, -0.45, 0.30), Vector3(0.80, -0.10, 0.50), Vector3(0.92, 0.12, -0.10), Vector3(0.86, -0.36, -0.36), Vector3(0.80, -0.52, 0.10)], [0.0, 0.26, 0.52, 0.78, 1.0], a / 0.85)
	var l := _path([Vector3(0.45, -0.10, 0.85), Vector3(0.10, 0.70, 0.66), Vector3(0.45, 0.66, 0.52), Vector3(0.70, 0.18, 0.45), Vector3(0.45, -0.42, 0.72)], [0.0, 0.26, 0.52, 0.78, 1.0], a / 0.85)
	tp.ua[fa] = u.normalized()
	tp.la[fa] = l.normalized()
	# (the shoulder of the hand that is left behind goes back with it, whichever way his back is: it came away from the stone on the heels)
	tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(9.0 * (2.0 * toes - 1.0) * (1.0 - 2.0 * smoothstep(0.1, 0.7, a)))) * tp.q_chest
	_alive(tp, 1.2 * smoothstep(0.08, 0.30, a))


## Where his hips are while he rides a wall and while he comes off it: over the board under the sky and not out from the wall on his legs (the tracked person on a wall: the line from his
## ankles to his pelvis 22 to 34 degrees from the vertical; a judge of the third blind pairs of ours: "kneeling, then dragged with the legs flat on the ground"). Facing it he cannot
## have his knees in it, and stands further out.
func _over_the_wall(g: Vector3) -> Vector3:
	if sim.state == SkaterSim.S.WALL and sim.wall_plant <= 0.0:
		wall_out = 1.0
		var ax := _wall_axes()
		var sky: Vector3 = ax[1]
		var rel := g - (ax[3] as Vector3)
		var along := rel.dot(ax[2]) * 0.7
		var toes := smoothstep(-0.35, 0.35, sky.x * facing)
		# (he stands up over it as he pushes off)
		var th := lerpf(WALL_OVER.x, WALL_OVER.y, toes) - 0.18 * wall_leave
		return (ax[3] as Vector3) + (sky * cos(th) + (ax[0] as Vector3) * sin(th)) * sqrt(maxf(rel.length_squared() - along * along, 0.04)) + (ax[2] as Vector3) * along
	var up_ := (Bq.inverse() * Vector3.UP).normalized()
	var off := up_.angle_to(Vector3.UP)
	if sim.state == SkaterSim.S.BAIL or sim.state == SkaterSim.S.GRIND:
		wall_out = 0.0
	elif wall_out > 0.0:
		wall_out = maxf(wall_out - _dt / 0.60, 0.0) * smoothstep(0.0, 0.12, off)
		if wall_out < 0.01:
			wall_out = 0.0
		elif off > 0.01:
			var a := g.angle_to(up_)
			if a > 0.02 and a < 3.0:
				g = SkaterSim._turn(g.normalized(), up_, wall_out * clampf(a - 0.22, 0.0, a) / a) * g.length()
	return g


## How long he has on it, as far as he can see: until the ground comes, or the wall lets him go.
func _wall_left() -> float:
	var g := 9.81 * lerpf(SkaterSim.WALL_HEAVY, SkaterSim.WALL_LIGHT, clampf((Vector2(sim.vel.x, sim.vel.z).length() - 2.5) / 2.5, 0.0, 1.0))
	var t_ := minf(1.1 - sim.wall_t, (sim.vel.y + 3.4) / g)
	if sim.wq.ray(sim.pos + sim.wall_n * 0.15, sim.pos + sim.wall_n * 0.15 + Vector3.DOWN * 4.0):
		var h_ := maxf(sim.pos.y - sim.wq.hit_pos.y - 0.18, 0.0)
		t_ = minf(t_, (sim.vel.y + sqrt(sim.vel.y * sim.vel.y + 2.0 * g * h_)) / g)
	return maxf(t_, 0.0)


## From a fifth of a second on he looks for where he comes down.
func _wall_look(q: Quaternion, chest: Quaternion) -> Quaternion:
	var k := smoothstep(0.16, 0.38, sim.wall_t)
	if k < 0.01 or sim.wall_plant > 0.0:
		return q
	var eyes := global_transform * (rig.g[RiderRig.HEAD] as Transform3D).origin
	var at := sim.pos + sim.vel * minf(wall_left + 0.12, 0.8) + sim.wall_n * 0.25
	if sim.wq.ray(at, at + Vector3.DOWN * 4.0):
		at = sim.wq.hit_pos
	else:
		at.y -= 1.0
	var to := (Bq.inverse() * (at - eyes)).normalized()
	var f := q * Vector3.BACK
	var a := f.angle_to(to)
	if a < 0.02 or a > 3.0:
		return q
	var most := 1.25 * (1.0 - exp(-a / 1.25))
	return (Quaternion.IDENTITY.slerp(RiderRig._arc(f, SkaterSim._turn(f, to, most / a)), k) * q).normalized()


## How far the hand is on the wall. It comes off it before he does.
func _wall_step(dt: float) -> void:
	var on := sim.state == SkaterSim.S.WALL and sim.wall_plant <= 0.0 and sim.wall_t > 0.03 and not sim.loading and sim.wall_t < 1.02 and sim.vel.y > -3.2 and wall_left > 0.07
	if on and wall_w < 0.02:
		# he looks where he goes: the hand on the wall's side of him
		wall_hand = 0 if sim.fwd.cross(Vector3.UP).dot(sim.wall_n) > 0.0 else 1
	var r := spring_f(wall_w, wall_v, 1.0 if on else 0.0, 0.072 if on else 0.060, dt)
	wall_w = clampf(r[0], 0.0, 1.0)
	wall_v = r[1]


## Where on the wall: as far below the shoulder as the arm goes, ahead of it at first, left behind as he rolls on.
func _wall_aim(hd: Vector3, qh_: Quaternion, qc_: Quaternion, dt: float) -> void:
	var ax := _wall_axes()
	var sp := rig.shoulder(hd, qh_, qc_, wall_hand) - (ax[3] as Vector3)
	var full := (float(rig.len_ua[wall_hand]) + float(rig.len_la[wall_hand]) + 0.06) * 0.85
	var off := sp.dot(ax[0])
	var room := minf(sqrt(maxf(full * full - off * off, 0.0004)), 0.30)
	var by := Vector2(-0.85, lerpf(0.55, -0.55, smoothstep(0.05, 0.75, sim.wall_t))).normalized()
	var want := Vector2(sp.dot(ax[1]), sp.dot(ax[2])) + by * room
	wall_to = want if wall_w < 0.05 else wall_to.lerp(want, 1.0 - exp(-dt / 0.07))


## The wall he rides, in rider space: out of it, up it, along it, and a point of it.
func _wall_axes() -> Array:
	var inv := Bq.inverse()
	var n := (inv * sim.wall_n).normalized()
	var sky := inv * Vector3.UP
	sky = (sky - n * sky.dot(n)).normalized()
	var go := inv * sim.fwd
	go = (go - n * go.dot(n) - sky * go.dot(sky)).normalized()
	return [n, sky, go, inv * (sim.pos - frame_pos)]


func _wall_point() -> Vector3:
	var ax := _wall_axes()
	return (ax[3] as Vector3) + (ax[1] as Vector3) * wall_to.x + (ax[2] as Vector3) * wall_to.y + (ax[0] as Vector3) * 0.034


## How far it has come down on it, from the fingertips to the heel of the hand.
func _lies_flat() -> float:
	return smoothstep(0.40, 0.85, wall_w)


## A hand that lies against a wall: the palm to it, the fingers along it.
func _flat_hand(i: int, w: float) -> void:
	var b: int = rig.idx[RiderRig.LH if i == 0 else RiderRig.RH]
	var up := skel.get_bone_parent(b)
	var rest := skel.get_bone_global_rest(b).basis.orthonormalized()
	var g := skel.get_bone_global_pose(b)
	var q := (g.basis.orthonormalized() * rest.inverse()).get_rotation_quaternion()
	var inv := Bq.inverse()
	var n := (inv * wall_up).normalized()
	var sg := 1.0 if i == 0 else -1.0
	var f := q * Vector3(sg, 0, 0)
	var sky := inv * Vector3.UP
	f = f - n * f.dot(n) + (sky - n * sky.dot(n)) * 0.5
	# (which way they lie is turned to as well: an arm that comes at it straight on points nowhere along it)
	var was := inv * flat_f
	was -= n * was.dot(n)
	if was.length() > 0.5 and flat_r != Vector3.ZERO:
		f = SkaterSim._turn(was.normalized(), f.normalized() if f.length() > 0.02 else was.normalized(), 1.0 - exp(-_dt / lerpf(0.30, 0.06, smoothstep(0.1, 0.5, f.length()))))
	if f.length() < 0.05:
		f = sky - n * sky.dot(n)
	f = f.normalized()
	flat_f = Bq * f
	# (the fingertips come to the wall from wherever the wrist is)
	# (and the wrist after them, until it lies flat)
	var th := asin(clampf(((g.origin - global_transform.affine_inverse() * wall_at).dot(n) + wall_off + 0.034 - 0.016) / 0.165, -0.1, 0.9)) * (1.0 - _lies_flat())
	var x := f * cos(th) - n * sin(th)
	var y := n * cos(th) + f * sin(th)
	var to := Basis(x * sg, y, (x * sg).cross(y)).orthonormalized().get_rotation_quaternion()
	# (a wrist turns as fast as wrists do, and no further)
	var want := _log((q.inverse() * to).normalized()).limit_length(1.45) * w
	if _first:
		flat_r = want
		flat_v = Vector3.ZERO
	var e := RiderRig._ease_to(flat_r, flat_v, want, 0.014 if w > 0.99 else 0.024, _dt, 700.0)
	flat_r = e[0]
	flat_v = e[1]
	to = (q * _exp(flat_r)).normalized()
	skel.set_bone_pose_rotation(b, (skel.get_bone_global_pose(up).basis.orthonormalized().inverse() * Basis(to) * rest).get_rotation_quaternion())
	# (and so does the rig's own, which others look at: as it is drawn, once it lies there)
	flat_k += (smoothstep(0.0, 0.5, w) - flat_k) * (1.0 - exp(-_dt / 0.13))
	var k := RiderRig.LH if i == 0 else RiderRig.RH
	var own := (rig.g[k] as Transform3D).basis.orthonormalized().get_rotation_quaternion()
	var drawn := (Basis(to) * rest).orthonormalized().get_rotation_quaternion()
	rig.g[k] = Transform3D(Basis(own.slerp(drawn, flat_k)), (rig.g[k] as Transform3D).origin)


## Riders see a kink coming: at the top of a bank the body is already on its way upright when the board
## gets there. Only what the ground does beyond the curve already being ridden counts.
func _ahead(dt: float, pos: Vector3, F: Basis, u: Vector3) -> Basis:
	var riding := sim.state == SkaterSim.S.RIDE
	var dev := Vector3.ZERO
	if not _first and sim.vel.length() > 1.5 and (riding or sim.state == SkaterSim.S.AIR and sim.land_known and sim.land_t < 0.16 and sim.land_n.y > 0.5 and sim.land_n.dot(u) > 0.5):
		var tv := sim.vel
		if not riding:
			tv -= sim.land_n * tv.dot(sim.land_n)
		for k in 4:
			var ta := 0.04 * (k + 1)
			var at := pos + tv * ta
			if not riding:
				if ta <= sim.land_t:
					continue
				at = sim.land_pos + tv * (ta - sim.land_t)
			if sim.wq.ray(at + u * 0.7, at - u * 0.9):
				var n := sim.wq.hit_n
				# ground turned far from what is ridden now is the far side of a lip, not the way ahead
				var counts := smoothstep(0.55, 0.80, n.dot(u)) * smoothstep(0.22, 0.42, n.y)
				if counts > 0.0:
					var pred := (_exp(look_w * ta) * u).normalized() if riding else sim.land_n
					dev += pred.cross(n) * 0.25 * counts
	look_w = look_w.lerp(w_ride if riding else Vector3.ZERO, 1.0 - exp(-dt / 0.12))
	dev -= u * dev.dot(u)
	var bend := _edge_bends(F)
	if bend != Vector3.ZERO or bend_was:
		# (round a corner of an edge the board goes in a tenth of a second; he saw it coming, and takes as long as a body takes)
		bend_was = bend != Vector3.ZERO
		dev = bend / 0.75
	look = look.lerp(dev.limit_length(0.6 if sim.state != SkaterSim.S.GRIND else 1.4) * 0.75, 1.0 - exp(-dt / (0.016 if riding or sim.state == SkaterSim.S.GRIND else 0.060)))
	if look.length() < 1e-4:
		return F
	return Basis(_exp(look)) * F


## The simulation's board comes upright in the air in no time, off a pipe's wall too, and a body that went with it would put its head through the pipe: he
## stays turned in towards its middle until there is room over him, here and a tenth of a second on.
var shy := Vector3.ZERO                # rotation, world
var shy_v := Vector3.ZERO

func _shy_of(dt: float, pos: Vector3, F: Basis) -> Basis:
	var want := Vector3.ZERO
	# (a ball of 1.45 m asked what touches it took six to ten milliseconds by the hip of the basin, a body of 14,000 triangles; a ray takes none to speak of, and there are two
	# dozen of them at the most, here and in _find_shell)
	# (most airs have nothing round them at all: what is within 1.45 m of his head now or a sixth of a second on, as ten rays from there see it, and that is asked first)
	shell_near = false
	if _in_a_shell():
		var top := pos - sim.legs_low() + sim.up * maxf(sim.head, 1.0)
		shell_near = _anything_near(top, 1.45) or _anything_near(top + sim.vel * 0.16, 1.45)
	if shell_near:
		var head: Vector3 = global_transform * ((rig.g[RiderRig.HEAD] as Transform3D) * (rig.rest_g[RiderRig.HEAD].affine_inverse() * Vector3(0, 1.71, 0.06)))
		var at := pos - sim.legs_low()
		var l := clampf((head - at).length() + 0.06, 1.0, 1.75)
		var up := F.y
		for k in 3:
			var foot := at + sim.vel * (0.06 * k)
			# (not from under the ground he comes down on, or rides up round)
			if k > 0 and sim.wq.ray(at + sim.up * 0.45, foot + sim.up * 0.45):
				break
			for again in 2:
				var d := (_exp(want) * up).normalized()
				var from := foot + sim.up * 0.45
				var to := foot + d * l
				if (to - from).length() < 0.1 or not sim.wq.ray(from, to + (to - from).normalized() * 0.16):
					break
				var n := sim.wq.hit_n
				if n.dot(to - from) > 0.0:
					n = -n
				var deep := 0.17 - (to - sim.wq.hit_pos).dot(n)
				var ax := d.cross(n)
				if deep <= 0.0 or ax.length() < 0.1:
					break
				want += ax / ax.length_squared() * (deep / l)
	want = want.limit_length(1.3)
	var e := RiderRig._ease_to(shy, shy_v, want, 0.030 if want.length() > shy.length() else 0.14, dt, 70.0)
	shy = e[0]
	shy_v = e[1]
	if shy.length() < 0.001:
		return F
	return Basis(_exp(shy)) * F


const ROUND := [Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(0.62, 0.48, 0.62), Vector3(-0.62, 0.48, 0.62), Vector3(0.62, 0.48, -0.62), Vector3(-0.62, 0.48, -0.62), Vector3(0, -1, 0)]

func _anything_near(at: Vector3, r: float) -> bool:
	for d: Vector3 in ROUND:
		if sim.wq.ray(at, at + d * r):
			return true
	return false


## How far an edge has turned away, on the average of the stretch he is thinking of (from a moment behind him to a third of a second ahead): rotation, world.
const BEND_FROM := -0.10
const BEND_TO := 0.30
var bend_was := false
var edge_arms := 0.0

func _edge_bends(F: Basis) -> Vector3:
	if sim.state != SkaterSim.S.GRIND or sim.grind_poly < 0 or absf(sim.grind_v) < 0.6:
		return Vector3.ZERO
	var P := sim.edges.polys[sim.grind_poly]
	if P.pts.size() < 3:
		return Vector3.ZERO
	var now: Vector3 = -F.z
	var sum := Vector3.ZERO
	for k in 9:
		var x := sim.grind_s + sim.grind_dir * absf(sim.grind_v) * lerpf(BEND_FROM, BEND_TO, k / 8.0)
		x = fposmod(x, P.length) if P.closed else clampf(x, 0.001, P.length - 0.001)
		sum += (sim.edges.at(sim.grind_poly, x)[1] as Vector3) * sim.grind_dir
	if sum.length() < 2.0:
		return Vector3.ZERO
	return _log(RiderRig._arc(now, sum.normalized()))


## Above a wall the board is turned over towards level by legs and hips, and brought back to the wall to meet it (tracked bowl
## airs: 80 degrees from level at the lip, 25 at the top, 40 and more on the way in). Whoever spins fast lies over further.
func _over_the_top(dt: float, F: Basis) -> Basis:
	var ax := F.y.cross(Vector3.UP)
	if sim.state != SkaterSim.S.AIR or _first:
		if tilt > 0.001 and ax.length() > 0.02:
			# down earlier than he thought: what is left is eased out like any other jump of the frame
			snap_q = (Quaternion(ax.normalized(), tilt) * snap_q).normalized()
		tilt = 0.0
		tilt_v = 0.0
		spin_most = 0.0
		return F
	var goal := 0.0
	spin_most = maxf(spin_most, absf(sim.spin_v))
	if sim.vert_air:
		var T := sim.air_t + maxf(sim.land_t, 0.0)
		var lo := deg_to_rad(lerpf(54.0, 27.0, smoothstep(0.6, 1.3, T)) - 12.0 * grab_w)
		# (an air that lasts is not sat through on a level board: he lies over with the wall, and the whole line of him wheels round; blind judges, Nov 27)
		lo = lerpf(lo, deg_to_rad(lerpf(BigAir.LAID, 38.0, smoothstep(140.0, 360.0, spin_most))), big.len_w * (1.0 - flip_w))
		var w := smoothstep(0.02, clampf(0.40 * T, 0.18, 0.48), sim.air_t) * smoothstep(0.03, clampf(0.42 * T, 0.18, 0.52), sim.land_t)
		goal = maxf(F.y.angle_to(Vector3.UP) - lo, 0.0) * w * smoothstep(0.35, 0.70, T) * (1.0 - 0.25 * smoothstep(140.0, 360.0, spin_most) * (1.0 - grab_w))
	var r := spring_f(tilt, tilt_v, goal, 0.040, dt)
	tilt = maxf(r[0], 0.0)
	tilt_v = r[1]
	if tilt < 0.0005 or ax.length() < 0.05:
		return F
	return Basis(Quaternion(ax.normalized(), tilt)) * F


## On a steep wall and above it the trunk stays nearer upright than the legs (tracked: 27 to 37 degrees from the vertical on a
## vertical wall, 4 to 46 in bowl airs): the turn, in rider space, that brings the chest back to it.
const CLIMB_BACK := 24.0                # degrees: and so much further back than on the flat his trunk is told to be
const UP_WALL := 1.05                  # rad from the sky, so far his trunk goes back with a wall he rides up to fly out over

func _upright(q: Quaternion) -> Quaternion:
	if steep < 0.01:
		return Quaternion.IDENTITY
	var r := (Bq.inverse() * Vector3.UP).normalized()
	if sim.state == SkaterSim.S.WALL:
		# off the wall he leans
		# (further out from it once he rides it, and over where he comes down again as he goes)
		# (his back to it he is further out by himself)
		var most_ := lerpf(0.30, 0.44, smoothstep(-0.35, 0.35, r.x * facing))
		r = (Bq.inverse() * SkaterSim._turn(Vector3.UP, sim.wall_n, lerpf(minf(0.30, most_ - 0.04), most_, smoothstep(0.06, 0.26, sim.wall_t)) * (1.0 - 0.45 * wall_leave))).normalized()
	var c := (q * Vector3.UP).normalized()
	var a := c.angle_to(r)
	var from := lerpf(lerpf(lerpf(0.26, 0.50, closed_w), UP_WALL, climbs * (1.0 - smoothstep(0.27, 0.12, way_lip))), 1.40, smoothstep(lerpf(0.35, -0.3, closed_w), lerpf(-0.65, -1.4, closed_w), sim.vel.y)) if sim.state == SkaterSim.S.RIDE else (lerpf(0.55, 0.28, arc_wall if arc_on else 0.0) if sim.state == SkaterSim.S.AIR else 0.16)
	var room := lerpf(0.22, 0.28, closed_w) if sim.state == SkaterSim.S.RIDE else 0.28
	if a <= from or a > 3.0:
		return Quaternion.IDENTITY
	var to := from + room * (1.0 - exp(-(a - from) / room))
	return RiderRig._arc(c, SkaterSim._turn(c, r, (a - to) / a * steep))


## A head that looks no further up than that (the height of the look: 1 is the sky).
func _not_above(q: Quaternion, top: float) -> Quaternion:
	var f := (Bq * (q * Vector3.BACK)).normalized()
	if f.y <= top:
		return q
	var flat := Vector3(f.x, 0.0, f.z)
	if flat.length() < 0.20:
		var u := Bq * (q * Vector3.UP)
		flat = Vector3(-u.x, 0.0, -u.z)
	if flat.length() < 0.05:
		return q
	var to := flat.normalized() * sqrt(1.0 - top * top) + Vector3.UP * top
	return (RiderRig._arc((q * Vector3.BACK).normalized(), (Bq.inverse() * to).normalized()) * q).normalized()


## Out of an air that lasts he looks for the place he comes down on, and keeps his eyes on it.
func _spot(q: Quaternion, chest: Quaternion) -> Quaternion:
	if not sim.land_known or _first:
		return q
	var T := sim.air_t + sim.land_t
	var w := smoothstep(0.80, 1.20, T) * smoothstep(0.62 * T, 0.40 * T, sim.land_t) * smoothstep(0.04, 0.16, sim.land_t)
	if w < 0.01:
		return q
	var eyes := global_transform * (rig.g[RiderRig.HEAD] as Transform3D).origin
	var way := sim.vel.slide(sim.land_n)
	var to := (Bq.inverse() * (sim.land_pos + way * 0.12 - eyes)).normalized()
	var f := q * Vector3.BACK
	var a := f.angle_to(to)
	if a < 0.02 or a > 3.0:
		return q
	# (the eyes do the last of it)
	var most := 1.25 * (1.0 - exp(-maxf(a - 0.25, 0.0) / 1.25))
	# what lies behind his shoulder he looks for when it comes round
	var near := chest.inverse() * to
	w *= smoothstep(2.6, 1.6, absf(atan2(near.x, near.z))) if Vector2(near.x, near.z).length() > 0.2 else 1.0
	return (Quaternion.IDENTITY.slerp(RiderRig._arc(f, SkaterSim._turn(f, to, most / a)), w) * q).normalized()


## He looks where he is going to land, under his brows: the face itself is never turned flat down.
func _eyes_up(q: Quaternion) -> Quaternion:
	return _not_below(q, lerpf(-0.36, -0.48, smoothstep(0.08, 0.30, sim.land_t)) if sim.land_known else -0.48, 0.17)


func _not_below(q: Quaternion, low: float, room: float) -> Quaternion:
	var f := (Bq * q) * Vector3.BACK
	if f.y >= low:
		return q
	var flat := Vector3(f.x, 0.0, f.z)
	var y := low - room * (1.0 - exp((f.y - low) / room))
	var over := q
	if flat.length() > 0.08:
		var to := flat.normalized() * sqrt(1.0 - y * y) + Vector3(0, y, 0)
		over = (Bq.inverse() * RiderRig._arc(f, to) * Bq * q).normalized()
	# (who looks straight down looks no way round at all, and the next moment another one: then the chin comes up, about his own ears)
	var down := smoothstep(0.55, 0.25, flat.length())
	if down > 0.0:
		var u := (Bq * q) * Vector3.UP
		var r := Vector2(f.y, u.y).length()
		var own := q
		if r > -y:
			own = (q * Quaternion(Vector3.RIGHT, acos(clampf(y / r, -1.0, 1.0)) - fposmod(atan2(u.y, f.y), TAU))).normalized()
		over = over.slerp(own, down).normalized()
	return over


## The body follows the board's frame with its own inertia (critically damped, no steady lag).
func _body_frame(dt: float, Fq: Quaternion) -> void:
	if _first:
		Bq = Fq
		Bw = Vector3.ZERO
		w_ff = Vector3.ZERO
		_Fq_prev = Fq
		_jumped = false
		return
	var w := _log(Fq * _Fq_prev.inverse()) / maxf(dt, 1e-4)
	var e := Vector3.ZERO
	if _jumped or w.length() > 22.0:
		w = w_ff
		e = _log(Bq * Fq.inverse())
	else:
		e = _log(Bq * _Fq_prev.inverse())
	_jumped = false
	w_ff = w_ff.lerp(w, 1.0 - exp(-dt / 0.045))
	# how fast the ground itself is turning under the wheels: a turn left over from the air is not that
	var on_ground := sim.state == SkaterSim.S.RIDE
	w_ride = w_ride.lerp(w, 1.0 - exp(-dt / 0.045)) if on_ground and _was_ride else Vector3.ZERO
	_was_ride = on_ground
	# a body cannot be spun up in a frame: the stiffness gives way for big errors
	var y := minf(2.0 * 0.69314718 / 0.118, sqrt(30.0 / maxf(e.length(), 0.05)))
	var ev := Bw - w
	var j1 := ev + e * y
	var ex := exp(-y * dt)
	var e1 := (e + j1 * dt) * ex
	ev = (ev - j1 * (y * dt)) * ex
	# nor may it be, however fast the frame turns: no more than legs and hips can twist a body
	var nw := ev + w
	var dw := nw - Bw
	var step := e1 - e + w * dt
	var most := BODY_TWIST * (1.0 + 0.6 * (sim.spin_wound if sim.state == SkaterSim.S.AIR else 0.0))
	if dw.length() > most * dt:
		dw = dw.normalized() * most * dt
		step = (Bw + dw * 0.5) * dt
	# always a small step on from where it was: errors about different axes do not add up like numbers
	Bq = (_exp(step) * Bq).normalized()
	Bw += dw
	_Fq_prev = Fq
	var err := _log(Bq * Fq.inverse())
	if err.length() > 2.5:
		Bq = (_exp(err.normalized() * 2.5) * Fq).normalized()


## The head: how far it is turned against the chest is a plain number with its own spring, so it can
## look over either shoulder but never swings through the spine; tilt is sprung apart from that.
func _head(goal: Quaternion, half: float, dt: float) -> void:
	var chest := (Quaternion(Vector3.UP, sl_c) * qc).normalized()
	var rel := (chest.inverse() * goal).normalized()
	var f := rel * Vector3.BACK
	var yaw := rad_to_deg(atan2(f.x, f.z))
	var swing := (Quaternion(Vector3.UP, deg_to_rad(-yaw)) * rel).normalized()
	var g := clampf(yaw, -80.0, 80.0)
	if _first:
		hy = g
		hy_v = 0.0
		hy_goal = g
		hs = swing
		hs_v = Vector3.ZERO
	# following a moving goal without lag, but a goal that jumps is only a goal
	var w := (g - hy_goal) / maxf(dt, 1e-4)
	if absf(w) > 700.0:
		w = 0.0
	hy_goal = g
	hy_ff = lerpf(hy_ff, w, 1.0 - exp(-dt / 0.05))
	var e := hy - g
	# (eyes that look for what a hand is about to take have the head round sooner than eyes that look where he goes)
	var hl := maxf(half, 1.386 / sqrt(lerpf(5200.0, 13000.0, big.to_hand) / maxf(absf(e), 1.0)))
	var rr := spring_f(e, hy_v - hy_ff, 0.0, hl, dt)
	hy = clampf(g + rr[0], -92.0, 92.0)
	hy_v = rr[1] + hy_ff
	var rq := spring_q(hs, hs_v, swing, half, dt)
	hs = rq[0]
	hs_v = rq[1]
	qd = (chest * Quaternion(Vector3.UP, deg_to_rad(hy)) * hs).normalized()
	# in the air, however the trunk lies under it and wherever the neck has got to: never flat down
	chin = lerpf(chin, 1.0 if sim.state == SkaterSim.S.AIR else 0.0, 1.0 - exp(-dt / 0.07))
	if chin > 0.01:
		qd = qd.slerp(_not_below(qd, -0.50, 0.22), chin).normalized()


static func _mirror(q: Quaternion, m: float) -> Quaternion:
	if m > 0.0:
		return q
	return Quaternion(q.x, -q.y, -q.z, q.w)


## What stands beside him higher than his knees, and what he is about to meet. World space.
func _find_walls() -> void:
	# (a fall begins from the pose he was in, hand at the wall and all: what stood there stands there still)
	if sim.state == SkaterSim.S.BAIL and sim.bail_t < 0.07:
		return
	walls.clear()
	rode_t += _dt
	if sim.state == SkaterSim.S.WALL:
		rode_at = sim.pos
		rode_n = sim.wall_n
		rode_t = 0.0
		return
	if sim.state == SkaterSim.S.BAIL:
		return
	if rode_t < 0.7 and (sim.pos - rode_at).dot(rode_n) < 1.0:
		# the wall he has just come off is still beside him (and he is turning towards it, arms first)
		walls.append([rode_at, rode_n, 0.13 * (1.0 - smoothstep(0.32, 0.65, rode_t)), 0.3])
	var ref := sim.up
	# (his body is not where the board is: what the legs have brought it up by lies between)
	var at := sim.pos - sim.legs_low()
	var lo := at + sim.up * 0.80
	var hi := at + sim.up * clampf(sim.head - 0.05, 0.90, 1.45)
	if sim.state == SkaterSim.S.AIR and not sim.vert_air and (sim.up.y < 0.85 or arc_on and arc_wall > 0.0) and not _first:
		# (off a wall he has just ridden, or on his way to one, the board is on edge and he is not)
		ref = Vector3.UP
		lo = global_transform * rig.g[RiderRig.HIPS].origin
		hi = global_transform * rig.g[RiderRig.HEAD].origin
	if sim.wq.touch_capsule(lo, hi, WALL_NEAR):
		_wall(lo, hi, ref)
		if not walls.is_empty():
			# the other side of a corner
			var by: Vector3 = (walls[0][1] as Vector3) * (WALL_NEAR + 0.02 - float(walls[0][3]))
			if sim.wq.touch_capsule(lo + by, hi + by, WALL_NEAR):
				_wall(lo, hi, ref)
	if sim.vel.length() > 0.8 and sim.wq.sweep_capsule(lo, hi, sim.vel * 0.30, 0.18) < 1.0:
		_wall(lo, hi, ref)
	# what he will pass close by: he keeps off it before he is there
	var go := sim.vel - ref * sim.vel.dot(ref)
	if go.length() > 1.2 and walls.size() < 3:
		for ahead: float in [0.09, 0.18]:
			var by := sim.vel * ahead
			# (what stands in his way he does not pass: from behind it, it would be on his other side)
			if sim.wq.ray(lo, lo + by):
				break
			if sim.wq.touch_capsule(lo + by, hi + by, WALL_NEAR - 0.08):
				_beside(lo, hi, ref, go.normalized())


## What is just above his head, here and where he will be in a moment: [point, normal], the normal down.
func _find_roofs() -> void:
	roofs.clear()
	if sim.state == SkaterSim.S.WALL or sim.state == SkaterSim.S.BAIL:
		return
	var along := sim.vel.slide(sim.up)
	for k in 3:
		var p := sim.pos - sim.legs_low() + sim.up * 0.95 + along * (0.13 * k)
		if sim.wq.ray(p, p + sim.up * 1.20) and sim.wq.hit_n.dot(sim.up) < -0.45:
			var here := true
			for r: Array in roofs:
				if sim.wq.hit_n.dot(r[1]) > 0.96 and absf((sim.wq.hit_pos - (r[0] as Vector3)).dot(r[1])) < 0.02:
					here = false
			if here:
				roofs.append([sim.wq.hit_pos, sim.wq.hit_n])


## Off the wall of a pipe, or under a soffit that comes down to a bank, what is over him is neither beside him nor straight above: it curves round to
## where his head is going to be. Asked as it is measured: is there a surface between a part of him and the middle of the skater, which the simulation
## keeps on the free side of everything.
const SHELL := [[RiderRig.HEAD, Vector3(0, 1.71, 0.06), 0.14], [RiderRig.UCHEST, Vector3(0, 1.38, 0.0), 0.16], [RiderRig.HIPS, Vector3(0, 0.98, 0.0), 0.15]]
const SHELL_SOON := [0.0, 0.06, 0.12, 0.18, 0.25]      # s: where they will be then

func _in_a_shell() -> bool:
	return not _first and (sim.state == SkaterSim.S.AIR or sim.state == SkaterSim.S.RIDE and (sim.up.y < 0.95 or tucked.length() + bowed.length() + shy.length() > 0.004))


## Where his head, his chest and his hips would be if nothing kept them in (the trunk as the rig has it).
func _shell_base(dt: float) -> void:
	for k in 3:
		var q: Array = SHELL[k]
		var p: Vector3 = global_transform * ((rig.g[q[0]] as Transform3D) * (rig.rest_g[q[0]].affine_inverse() * (q[1] as Vector3)))
		if shell_known > 0:
			shell_v[k] = (shell_v[k] as Vector3).lerp(((p - (shell_p[k] as Vector3)) / maxf(dt, 1e-4)).limit_length(9.0), 1.0 if shell_known == 1 else 0.6)
		shell_p[k] = p
	shell_known = mini(shell_known + 1, 2)


func _find_shell(dt: float) -> void:
	shell.clear()
	shell_arms.clear()
	if not shell_near or not _in_a_shell() or shell_known < 2:
		return
	var at := sim.pos - sim.legs_low()
	var lo := at + sim.up * 0.45
	var hi := at + sim.up * maxf(sim.head, 0.6)
	# (as far on as he goes free: from under the ground he comes down on, or rides up round, there is nothing to be told)
	var free: Array = []
	for soon: float in SHELL_SOON:
		# (nor from behind a wall that only his head would meet: it pushed him into it, Hall East Gable)
		if soon > 0.0 and (sim.wq.ray(lo, lo + sim.vel * soon) or sim.wq.ray(hi, hi + sim.vel * soon)):
			break
		free.append(soon)
	for k in 3:
		var q: Array = SHELL[k]
		var v: Vector3 = shell_v[k]
		var p: Vector3 = (shell_p[k] as Vector3) + v * dt
		for soon: float in free:
			var to := p + v * soon
			var by := sim.vel * soon
			var from := RiderRig._near(to, lo + by, hi + by)
			var d := to - from
			if d.length() < 0.04 or not sim.wq.ray(from, to + d.normalized() * (float(q[2]) + 0.04)):
				continue
			# (what it will be in then it has to be out of by then: told as if it were so much nearer now)
			_shell_take(shell, d, to - p)
	shell_sky = not sim.wq.ray(at + sim.up * 0.9, at + sim.up * 0.9 + Vector3.UP * 2.6)
	for i in 2:
		var e: Vector3 = global_transform * (rig.g[RiderRig.LLA if i == 0 else RiderRig.RLA] as Transform3D).origin
		var w: Vector3 = global_transform * (rig.g[RiderRig.LH if i == 0 else RiderRig.RH] as Transform3D).origin
		var tip := w + (w - e).normalized() * 0.18
		var hv := ((tip - (shell_h[i] as Vector3)) / maxf(dt, 1e-4)).limit_length(12.0)
		var was: Vector3 = shell_h[i]
		shell_h[i] = tip
		if was != Vector3.ZERO and was.distance_to(tip) < 0.6:
			tip += hv * 0.09
		var by := sim.vel * (0.07 if free.size() > 1 else 0.0)
		var from := RiderRig._near(tip, lo + by, hi + by)
		if from.distance_to(tip) > 0.1 and sim.wq.ray(from, tip):
			_shell_take(shell_arms, tip - from, hv * 0.05, true)


func _shell_take(list: Array, d: Vector3, soon: Vector3, arms := false) -> void:
	var n := sim.wq.hit_n
	if n.dot(d) > 0.0:
		n = -n
	# (what he rides or comes down on is none)
	if not arms and (n.y > 0.35 or sim.state == SkaterSim.S.RIDE and n.dot(sim.up) > 0.6 or sim.state == SkaterSim.S.AIR and sim.land_known and sim.land_t < 0.3 and n.dot(sim.land_n) > 0.85):
		return
	# (nor is the ground under an open sky something an arm has to come in from: an ollie had its arms folded)
	if arms and n.y > 0.35 and shell_sky:
		return
	# (a plain wall beside him is looked after by what keeps him off walls)
	for w: Array in (walls + list if absf(n.y) < 0.2 else list):
		if n.dot(w[1]) > 0.97 and absf((sim.wq.hit_pos - (w[0] as Vector3)).dot(n)) < 0.03:
			return
	list.append([sim.wq.hit_pos + n * maxf(-soon.dot(n), 0.0), n])


func _wall(lo: Vector3, hi: Vector3, ref: Vector3) -> void:
	var n := sim.wq.hit_n
	if absf(n.dot(ref)) > 0.45:
		return
	var at := sim.wq.hit_pos
	var off := minf((lo - at).dot(n), (hi - at).dot(n))
	for w: Array in walls:
		if n.dot(w[1]) > 0.96 and absf((at - (w[0] as Vector3)).dot(n)) < 0.06:
			return
	walls.append([at, n, clampf(-sim.vel.dot(n) * 0.16, 0.0, maxf(0.0, off - 0.21)), off])


## The side of something he is going past: only what it takes off the room beside him counts.
func _beside(lo: Vector3, hi: Vector3, ref: Vector3, go: Vector3) -> void:
	var n := sim.wq.hit_n
	if absf(n.dot(ref)) > 0.45:
		return
	var along := n.dot(go)
	n -= go * along
	if n.length() < 0.30:
		return
	n = n.normalized()
	var at := sim.wq.hit_pos
	var off := minf((lo - at).dot(n), (hi - at).dot(n))
	if off < 0.12:
		return
	for w: Array in walls:
		if n.dot(w[1]) > 0.90 and absf((at - (w[0] as Vector3)).dot(n)) < 0.12:
			return
	walls.append([at, n, 0.0, off])
	if absf(along) > 0.25:
		# (his way past it, not the wall: what goes out to the wall may go there)
		walls[-1].append(true)


## Out of a revert the hips are round and the chest has half the way to go: to what it is to face it is as far one way as the other, and one of them is against the hips (they went
## through each other: chest, head and hands 100 to 170 mm in a picture a quarter of a second later). It goes after the hips, the way they went.
func _round_with_the_hips(goal: Quaternion) -> Quaternion:
	if sim.state != SkaterSim.S.RIDE or _first:
		return goal
	var fh := qh * Vector3.BACK
	var fc := qc * Vector3.BACK
	var fg := goal * Vector3.BACK
	fh.y = 0.0
	fc.y = 0.0
	fg.y = 0.0
	if fh.length() < 0.2 or fc.length() < 0.2 or fg.length() < 0.2:
		return goal
	var a := fh.signed_angle_to(fc, Vector3.UP)
	var g := fh.signed_angle_to(fg, Vector3.UP)
	if absf(a) < 0.5 or absf(angle_difference(a, g) - (g - a)) < 0.01 and absf(g - a) < 2.2:
		return goal
	# (the short way from where it is to there leads through his back, or nearly)
	return (Quaternion(Vector3.UP, -g) * goal).normalized()


## How far hips and knees have to go over to be clear of these planes (the trunk as the rig has it).
func _hips_clear(planes: Array, knees: Array) -> Vector3:
	var shift := Vector3.ZERO
	var low: Array = []
	for p: Array in WALL_LOW:
		low.append([rig.g[p[0]] * (rig.rest_g[p[0]].affine_inverse() * (p[1] as Vector3)), p[2], 1.0])
	for k: Vector3 in knees:
		low.append([k, 0.100, 0.5])
	for pass_ in 4:
		var deep := 0.002
		var by := Vector3.ZERO
		for c: Array in low:
			for w: Array in planes:
				var d: float = float(c[1]) - ((c[0] as Vector3) + shift * float(c[2]) - (w[0] as Vector3)).dot(w[1])
				if d > deep:
					deep = d
					by = (w[1] as Vector3) * (d / float(c[2]))
		if by == Vector3.ZERO:
			break
		shift += by
	return shift.limit_length(0.30)


const SPLIT_FROM := 56.0               # degrees between the thighs: from here on legs that are off the board close, each about its own hip, as long as they are ...
const SPLIT_MOST := 62.6               # ... and so far apart the knees never are


## No flip is a split: "legs flying into a wide split" (three judges of the blind pairs; a treflip and a kickflip off a 3 m drop had 96 to 108 degrees between the thighs, a laser flip 75 on the flat).
var split_by := 0.0
var split_x := 0.0
const SPLIT_LIFT := 1.8                # m/s
var split_up := [0.0, 0.0]

func _no_split(hd: Vector3, qh_: Quaternion, fpos: Array, fq: Array, kd: Array, dt: float) -> void:
	var was := split_by
	split_by *= exp(-dt / 0.04)
	split_x *= exp(-dt / 0.04)
	split_up[0] = float(split_up[0]) * exp(-dt / 0.04)
	split_up[1] = float(split_up[1]) * exp(-dt / 0.04)
	if sim.state != SkaterSim.S.AIR or minf(ft_att[0], ft_att[1]) > 0.98:
		return
	var hips := [hd + qh_ * (rig.hip_local[0] as Vector3), hd + qh_ * (rig.hip_local[1] as Vector3)]
	var sole := [(fq[0] as Quaternion) * Vector3(0, rig.ankle_h, -rig.sole_shift), (fq[1] as Quaternion) * Vector3(0, rig.ankle_h, -rig.sole_shift)]
	var leg := [(fpos[0] as Vector3) + (sole[0] as Vector3) - (hips[0] as Vector3), (fpos[1] as Vector3) + (sole[1] as Vector3) - (hips[1] as Vector3)]
	var ax: Vector3 = (leg[0] as Vector3).cross(leg[1])
	if ax.length() < 0.02:
		return
	ax = ax.normalized()
	# (the leg that flicks keeps its way out, the other one is drawn up nearer to it)
	# (a treflip's back foot has scooped, and that is seen)
	var lead := 0 if facing > 0.0 else 1
	var share := 1.12 if last_flip == "treflip" else 0.34
	# (what is brought nearer comes in over the board, and that turns: the back one goes over it, as high as the board stands under it just now; the one that flicks is out to the side)
	var put := func(i: int, by: float) -> Vector3: return (hips[i] as Vector3) + (leg[i] as Vector3).rotated(ax, (by if i == 0 else -by) * (share if i == lead else 2.0 - share) * (1.0 - float(ft_att[i]))) - (sole[i] as Vector3)
	var Ci := C.affine_inverse()
	var ctr: Vector3 = board_local * Vector3(0, DECK - 0.01, 0)
	var u: Vector3 = board_local.basis.inverse() * Vector3.UP
	var high := absf(u.x) * 0.098 + maxf(u.y * 0.012, -u.y * 0.085) + 0.018
	# (as fast as a knee comes up)
	var up_was := split_up
	var over := func(i: int, by: float) -> Vector3:
		var at: Vector3 = put.call(i, by)
		if sim.flip_id == "" or i == lead and by < 0.001:
			return at
		var l: Vector3 = Ci * at
		var along: Vector3 = (foot_q_now[i] as Quaternion) * Vector3(0, 0, 0.10)
		var near := smoothstep(0.62, 0.40, Vector2(l.x - ctr.x, l.z - ctr.z).length())
		var want_up := maxf(high - (lerpf(0.008, 0.03, smoothstep(-0.2, 0.2, u.y)) if i == lead else 0.0) - (l.y - absf(along.y) - ctr.y), 0.0) * near * (smoothstep(0.0, 0.22, by) if i == lead else 1.0) * (1.0 - float(ft_att[i]))
		return at + C.basis * Vector3(0, minf(want_up, float(up_was[i]) + SPLIT_LIFT * dt), 0)
	var apart := func(by: float) -> float:
		var d: Array = []
		for i in 2:
			d.append(rig.knee(i, hd, qh_, put.call(i, by), fq[i], kd[i]) - (hips[i] as Vector3))
		return rad_to_deg((d[0] as Vector3).angle_to(d[1]))
	var a: float = apart.call(0.0)
	if a <= SPLIT_FROM and was < 0.002:
		# (nothing closes: the back one is over the board all the same, in every flip)
		fpos[1 - lead] = over.call(1 - lead, 0.0)
		split_up[1 - lead] = maxf((Ci.basis * (fpos[1 - lead] as Vector3) - Ci.basis * (put.call(1 - lead, 0.0) as Vector3)).y, 0.0)
		return
	var room := SPLIT_MOST - SPLIT_FROM
	var want := SPLIT_MOST - room * exp(-maxf(a - SPLIT_FROM, 0.0) / room)
	var lo := 0.0
	var hi := 0.7
	for q in 9:
		var by := 0.5 * (lo + hi)
		if float(apart.call(by)) > want:
			lo = by
		else:
			hi = by
	# (as a knee moves, and not from one picture to the next)
	if a <= SPLIT_FROM:
		hi = 0.0
	split_by = was + (hi - was) * (1.0 - exp(-dt / (0.010 if hi > was else 0.05)))
	var back := 1 - lead
	fpos[lead] = over.call(lead, split_by)
	# (lifted over it the back one is wider again: it comes nearer by that)
	var more := 0.0
	var d_lead := rig.knee(lead, hd, qh_, fpos[lead], fq[lead], kd[lead]) - (hips[lead] as Vector3)
	var wide := func(by: float) -> float: return rad_to_deg(d_lead.angle_to(rig.knee(back, hd, qh_, over.call(back, split_by + by), fq[back], kd[back]) - (hips[back] as Vector3)))
	if float(wide.call(0.0)) > SPLIT_MOST:
		lo = 0.0
		hi = 0.6
		for q in 8:
			var by := 0.5 * (lo + hi)
			if float(wide.call(by)) > SPLIT_MOST:
				lo = by
			else:
				hi = by
		more = hi
	split_x = split_x + (more - split_x) * (1.0 - exp(-dt / (0.024 if more > split_x else 0.05)))
	fpos[back] = over.call(back, split_by + split_x)
	for i in 2:
		split_up[i] = maxf(((Ci.basis * (fpos[i] as Vector3)) - (Ci.basis * (put.call(i, split_by + (split_x if i == back else 0.0)) as Vector3))).y, 0.0)


## The knee of a leg that pushes turns away from what stands beside him, towards where he goes, as far as that keeps it clear.
func _knees_clear(hd: Vector3, qh_: Quaternion, fpos: Array, fq: Array, kd: Array, dt: float) -> void:
	for i in 2:
		var hip := hd + qh_ * (rig.hip_local[i] as Vector3)
		var dn: Vector3 = ((fpos[i] as Vector3) + (fq[i] as Quaternion) * Vector3(0, rig.ankle_h, -rig.sole_shift) - hip).normalized()
		var turn := 0.0
		if off_job[i] in ["push", "dab"] and ft_att[i] < 0.9:
			var k: Vector3 = rig.knee(i, hd, qh_, fpos[i], fq[i], kd[i])
			# (it goes round the line from the hip to the ankle: the straighter the leg, the less there is to turn)
			var arm := (k - hip) - dn * (k - hip).dot(dn)
			var r := arm.length()
			for w: Array in _planes():
				var n: Vector3 = w[1]
				var flat := n - dn * n.dot(dn)
				var d := 0.085 - (k - (w[0] as Vector3)).dot(n)
				if d <= 0.0 or flat.length() < 0.10 or r < 0.02:
					continue
				var away := flat.normalized()
				var fore := dn.cross(away)
				var s := 1.0 if fore.z < 0.0 else -1.0
				var is_ := atan2(arm.dot(fore) * s, arm.dot(away))
				var to := acos(clampf(cos(is_) + d / (r * flat.length()), -1.0, 1.0))
				if is_ > to:
					turn = maxf(turn, (is_ - to) * smoothstep(0.03, 0.10, r)) if s > 0.0 else minf(turn, -(is_ - to) * smoothstep(0.03, 0.10, r))
		turn = clampf(turn, -1.4, 1.4)
		if _first:
			knee_off[i] = Vector3.ZERO
			knee_off_v[i] = Vector3.ZERO
		# (as fast as a knee turns)
		var was: Vector3 = knee_off[i]
		var e := RiderRig._ease_to(was, knee_off_v[i], Vector3(turn, 0, 0), 0.024 if absf(turn) > absf(was.x) else 0.07, dt, 300.0)
		knee_off[i] = e[0]
		knee_off_v[i] = e[1]
		if absf((knee_off[i] as Vector3).x) > 0.002:
			kd[i] = (kd[i] as Vector3).rotated(dn, -(knee_off[i] as Vector3).x)


## ... and how far shoulders and head have to be turned away from them about the hips, which have gone over as far as `over`.
func _trunk_clear(planes: Array, hd: Vector3, over: Vector3) -> Vector3:
	var rot := Vector3.ZERO
	var high: Array = []
	for p: Array in WALL_HIGH:
		high.append([rig.g[p[0]] * (rig.rest_g[p[0]].affine_inverse() * (p[1] as Vector3)) - hd, p[2]])
	for pass_ in 5:
		var q := Quaternion(rot.normalized(), rot.length()) if rot.length() > 1e-5 else Quaternion.IDENTITY
		var deep := 0.002
		var by := Vector3.ZERO
		for c: Array in high:
			var arm := q * (c[0] as Vector3)
			for w: Array in planes:
				var d: float = float(c[1]) - (hd + over + arm - (w[0] as Vector3)).dot(w[1])
				if d > deep:
					var ax := arm.cross(w[1])
					if ax.length() > 0.08:
						deep = d
						by = ax * (d / ax.length_squared())
		if by == Vector3.ZERO:
			break
		rot += by
	return rot.limit_length(0.85)


## What stands beside him, in rider space: [point, normal]. On a wall that is what he rides on, for his arms.
func _planes() -> Array:
	var out: Array = []
	if walls.is_empty() and shell.is_empty() and shell_arms.is_empty() and sim.state != SkaterSim.S.WALL:
		return out
	var inv := global_transform.affine_inverse()
	for w: Array in shell + shell_arms:
		out.append([inv * (w[0] as Vector3), (inv.basis * (w[1] as Vector3)).normalized()])
	for w: Array in walls:
		var n := (inv.basis * (w[1] as Vector3)).normalized()
		out.append([inv * (w[0] as Vector3) + n * float(w[2]), n, float(w[2]) if w.size() < 5 else 1.0])
	if sim.state == SkaterSim.S.WALL:
		# (not all of it at once)
		var n := (inv.basis * sim.wall_n).normalized()
		out.append([inv * sim.pos - n * (0.05 * (1.0 - smoothstep(0.0, 0.06, sim.wall_t))), n])
	return out


## Arms that are thrown out go along a wall, not at it. Chest space, x outward.
func _arm_clear(planes: Array, i: int, u: Vector3, l: Vector3, out: Vector3, less := 0.0) -> Array:
	var sh := rig.shoulder(h - Vector3(0, comp_now, 0), qh, qc, i)
	var du := qc * (u * out)
	var dl := qc * (l * out)
	var l1: float = rig.len_ua[i]
	var l2: float = float(rig.len_la[i]) + 0.10
	var moved := false
	for pass_ in 2:
		for w: Array in planes:
			var n: Vector3 = w[1]
			var ahead := float(w[2]) * gd_sees * float(gd_w[i]) if w.size() > 2 else 0.0
			var e := (sh + du * l1 - (w[0] as Vector3)).dot(n) - 0.075 + less + ahead
			if e < 0.0:
				du = _along_wall(du, n, e / l1, 0.10)
				moved = true
			e = (sh + du * l1 + dl * l2 - (w[0] as Vector3)).dot(n) - 0.065 + less + ahead
			if e < 0.0:
				# the forearm first, the rest the whole arm
				dl = _along_wall(dl, n, e * 0.75 / l2, 0.30)
				du = _along_wall(du, n, e * 0.25 / l1, 0.10)
				moved = true
	if not moved:
		return [u, l]
	var inv := qc.inverse()
	return [(inv * du) * out, (inv * dl) * out]


## A limb turned away from a wall, as far as along it and a little more: it is not pushed into the body.
static func _along_wall(d: Vector3, n: Vector3, short: float, most: float) -> Vector3:
	var c := d.dot(n)
	var to := clampf(minf(c - short, maxf(c, most)), -0.98, 0.98)
	var flat := d - n * c
	if flat.length() < 0.05:
		return (d - n * short).normalized()
	return flat.normalized() * sqrt(1.0 - to * to) + n * to


## Where he means to be is clear of what stands beside him in the first place: he does not go there and have to be pushed back.
func _clear_goal(gh: Vector3, gqh: Quaternion, gqc: Quaternion, gqd: Quaternion) -> Array:
	var planes := _planes()
	var hd := gh - Vector3(0, comp_now, 0)
	rig.trunk(hd, gqh, gqc, gqd)
	var knees: Array = []
	if not _first:
		var cq := C.basis.get_rotation_quaternion()
		for i in 2:
			knees.append(rig.knee(i, hd, gqh, C * (foot_now[i] as Vector3), (cq * (foot_q_now[i] as Quaternion)).normalized(), kdir[i]))
	var shift := _hips_clear(planes, knees)
	var rot := _trunk_clear(planes, hd, shift)
	var a := rot.length()
	if a < 0.0005:
		return [gh + shift, gqh, gqc, gqd]
	var ax := rot / a
	return [gh + shift, (Quaternion(ax, a * 0.75) * gqh).normalized(), (Quaternion(ax, a * 1.08) * gqc).normalized(), (Quaternion(ax, a * 0.75) * gqd).normalized()]


## Hips, knees, shoulders and head keep out of what stands beside him: the hips move over, the trunk turns away from it.
func _off_the_walls(hd: Vector3, qh_: Quaternion, qc_: Quaternion, qd_: Quaternion, fpos: Array, fq: Array, kd: Array, dt: float) -> Array:
	var shift := Vector3.ZERO
	var rot := Vector3.ZERO
	rig.walls.clear()
	var curved := _in_a_shell()
	if curved or not walls.is_empty() or not roofs.is_empty() or not shell.is_empty():
		rig.trunk(hd, qh_, qc_, qd_)
	if curved:
		_shell_base(dt)
	else:
		shell_known = 0
	var inv := global_transform.affine_inverse()
	for w: Array in walls:
		var n := (inv.basis * (w[1] as Vector3)).normalized()
		rig.walls.append([inv * (w[0] as Vector3) + n * float(w[2]), n, float(w[2]) if w.size() < 5 else 1.0])
	if sim.state == SkaterSim.S.WALL:
		# the wall he rides is the ground he stands on, but not for his arms
		rig.walls.append([inv * sim.pos, (inv.basis * sim.wall_n).normalized()])
	if not walls.is_empty():
		var knees: Array = []
		for i in 2:
			knees.append(rig.knee(i, hd, qh_, fpos[i], fq[i], kd[i]))
		shift = _hips_clear(rig.walls, knees)
	if _first:
		aside = qh_.inverse() * shift
		aside_v = Vector3.ZERO
	var e := RiderRig._ease_to(aside, aside_v, qh_.inverse() * shift, 0.036 if shift != Vector3.ZERO else 0.10, dt, 26.0)
	aside = e[0]
	aside_v = e[1]
	if not walls.is_empty():
		# the trunk makes up for what the hips have not got round to yet
		rot = _trunk_clear(rig.walls, hd, qh_ * aside)
	if _first:
		lean_off = qh_.inverse() * rot
		lean_off_v = Vector3.ZERO
	e = RiderRig._ease_to(lean_off, lean_off_v, qh_.inverse() * rot, 0.032 if rot != Vector3.ZERO else 0.10, dt, 64.0)
	lean_off = e[0]
	lean_off_v = e[1]
	# under a ceiling the knees bend
	var low_by := Vector3.ZERO
	for w: Array in roofs:
		var n := (inv.basis * (w[1] as Vector3)).normalized()
		var at := inv * (w[0] as Vector3)
		rig.walls.append([at, n])
		for p: Array in WALL_HIGH:
			var c: Vector3 = rig.g[p[0]] * (rig.rest_g[p[0]].affine_inverse() * (p[1] as Vector3))
			var d: float = float(p[2]) + 0.015 - (c + low_by - at).dot(n)
			if d > 0.0:
				low_by += n * d
	low_by = low_by.limit_length(0.50)
	if _first:
		duck = low_by
		duck_v = Vector3.ZERO
	# (a head that comes up to it with a pop is met on its way, not when it is there)
	var coming := ((low_by - duck_was) / maxf(dt, 1e-4)).limit_length(4.0) if not _first else Vector3.ZERO
	duck_was = low_by
	if low_by.length() > duck.length():
		e = RiderRig._ease_to(duck, duck_v, low_by + coming * 0.04, 0.035, dt, 34.0)
	else:
		e = RiderRig._ease_to(duck, duck_v, low_by, 0.11, dt, 34.0)
	duck = e[0]
	duck_v = e[1]
	hd += duck
	# in from what curves round him: the trunk first, then all of him
	var sp: Array = []
	for w: Array in shell:
		sp.append([inv * (w[0] as Vector3), (inv.basis * (w[1] as Vector3)).normalized()])
	# (told under the sky: the rider's own space turns about where he changes direction)
	var bow := global_transform.basis * _trunk_clear(sp, hd - duck, duck) if not sp.is_empty() else Vector3.ZERO
	if _first:
		bowed = bow
		bowed_v = Vector3.ZERO
	if bow.length() > 0.0005 or bowed.length() > 0.0005:
		e = RiderRig._ease_to(bowed, bowed_v, bow, 0.026 if bow.length() > bowed.length() else 0.11, dt, 150.0 if bow.length() > bowed.length() else 60.0)
		bowed = e[0]
		bowed_v = e[1]
	var bq := Quaternion((inv.basis * bowed).normalized(), bowed.length()) if bowed.length() > 0.0005 else Quaternion.IDENTITY
	var in_by := Vector3.ZERO
	for again in 2:
		for w: Array in sp:
			for p: Array in WALL_HIGH + WALL_LOW:
				var c: Vector3 = rig.g[p[0]] * (rig.rest_g[p[0]].affine_inverse() * (p[1] as Vector3))
				c = hd - duck + bq * (c - (hd - duck))
				var d: float = float(p[2]) + 0.02 - (c + duck + in_by - (w[0] as Vector3)).dot(w[1])
				if d > 0.0:
					in_by += (w[1] as Vector3) * d
	in_by = global_transform.basis * in_by.limit_length(0.60)
	var soon_in := ((in_by - tucked_was) / maxf(dt, 1e-4)).limit_length(6.0) if not _first else Vector3.ZERO
	tucked_was = in_by
	if _first:
		tucked = in_by
		tucked_v = Vector3.ZERO
	if in_by.length() > 0.0005 or tucked.length() > 0.0005:
		var more := in_by.length() > tucked.length()
		e = RiderRig._ease_to(tucked, tucked_v, in_by + soon_in * (0.04 if more else 0.0), 0.022 if more else 0.10, dt, 90.0 if more else 34.0)
		tucked = e[0]
		tucked_v = e[1]
		hd += inv.basis * tucked
	for w: Array in shell + shell_arms:
		rig.walls.append([inv * (w[0] as Vector3), (inv.basis * (w[1] as Vector3)).normalized()])
	if bq != Quaternion.IDENTITY:
		qh_ = (Quaternion.IDENTITY.slerp(bq, 0.75) * qh_).normalized()
		qc_ = (bq * qc_).normalized()
		qd_ = (Quaternion.IDENTITY.slerp(bq, 0.85) * qd_).normalized()
	if aside.length() < 0.0005 and lean_off.length() < 0.0005:
		return [hd, qh_, qc_, qd_]
	var r := qh_ * lean_off
	var a := r.length()
	if a < 0.0005:
		return [hd + qh_ * aside, qh_, qc_, qd_]
	var ax := r / a
	return [hd + qh_ * aside, (Quaternion(ax, a * 0.75) * qh_).normalized(), (Quaternion(ax, a * 1.08) * qc_).normalized(), (Quaternion(ax, a * 0.75) * qd_).normalized()]


## A body folds until chest and thighs touch and no further: from there on it comes up from the hips, as far as the knees push it.
const CHEST_CAP := [[RiderRig.CHEST, Vector3(-0.07, 1.25, 0.03), Vector3(0.07, 1.25, 0.03)], [RiderRig.UCHEST, Vector3(-0.075, 1.37, 0.04), Vector3(0.075, 1.37, 0.04)]]
const CHEST_R := 0.162                 # chest and thigh together
const CHEST_GIVE := 0.014              # what flesh and cloth give

func _off_the_knees(hd: Vector3, qh_: Quaternion, qc_: Quaternion, qd_: Quaternion, fpos: Array, fq: Array, kd: Array, dt: float) -> Array:
	rig.trunk(hd, qh_, qc_, qd_)
	var th: Array = []
	for i in 2:
		var kn: Vector3 = rig.knee(i, hd, qh_, fpos[i], fq[i], kd[i])
		th.append([(hd + qh_ * (rig.hip_local[i] as Vector3)).lerp(kn, 0.40), kn])
	var tr: Array = []
	for c: Array in CHEST_CAP:
		var inv: Transform3D = rig.g[c[0]] * rig.rest_g[c[0]].affine_inverse()
		tr.append([inv * (c[1] as Vector3) - hd, inv * (c[2] as Vector3) - hd])
	var rot := Vector3.ZERO
	# what comes at it fast is met before it is there
	var near := -1.0
	for c: Array in tr:
		for t_: Array in th:
			var r := Geometry3D.get_closest_points_between_segments(hd + (c[0] as Vector3), hd + (c[1] as Vector3), t_[0], t_[1])
			near = maxf(near, CHEST_R - (r[0] - r[1]).length())
	var lead := 0.0 if _first else clampf((near - chest_near) / maxf(dt, 0.004) * 0.05, 0.0, 0.06)
	chest_near = near
	for pass_ in 4:
		var q := Quaternion(rot.normalized(), rot.length()) if rot.length() > 1e-5 else Quaternion.IDENTITY
		var deep := CHEST_GIVE + 0.002
		var by := Vector3.ZERO
		for c: Array in tr:
			for t_: Array in th:
				var r := Geometry3D.get_closest_points_between_segments(hd + q * (c[0] as Vector3), hd + q * (c[1] as Vector3), t_[0], t_[1])
				var d := CHEST_R + lead - (r[0] - r[1]).length()
				if d > deep:
					var ax := (r[0] - hd).cross((r[0] - r[1]).normalized())
					if ax.length() > 0.10:
						deep = d
						by = ax * ((d - CHEST_GIVE) / ax.length_squared())
		if by == Vector3.ZERO:
			break
		rot += by
	rot = rot.limit_length(0.55)
	if _first:
		chest_off = qh_.inverse() * rot
		chest_off_v = Vector3.ZERO
	var e := RiderRig._ease_to(chest_off, chest_off_v, qh_.inverse() * rot, 0.030 if rot != Vector3.ZERO else 0.10, dt, 120.0)
	chest_off = e[0]
	chest_off_v = e[1]
	var w := qh_ * chest_off
	var a := w.length()
	if a < 0.0005:
		return [qh_, qc_, qd_]
	var ax_ := w / a
	return [(Quaternion(ax_, a * 0.75) * qh_).normalized(), (Quaternion(ax_, a * 1.08) * qc_).normalized(), (Quaternion(ax_, a * 0.75) * qd_).normalized()]


## Walls further off than what the body keeps out of, but within reach of a lean or of an arm. (A post is not a wall.)
func _find_by(u: Vector3) -> void:
	walls_by.clear()
	if sim.state != SkaterSim.S.RIDE or u.y < 0.9:
		return
	var at := sim.pos + u * 1.10
	var r := sim.fwd.cross(u).normalized()
	for d: Vector3 in [r, -r, (r + sim.fwd).normalized(), (sim.fwd - r).normalized()]:
		if not sim.wq.ray(at, at + d * WALL_BY):
			continue
		var n := sim.wq.hit_n
		var p := sim.wq.hit_pos
		if absf(n.dot(u)) > 0.3 or not sim.wq.ray(at + sim.fwd * 0.25, at + sim.fwd * 0.25 + d * (WALL_BY + 0.2)) or sim.wq.hit_n.dot(n) < 0.9:
			continue
		var off := (at - p).dot(n)
		var known := false
		for w: Array in walls + walls_by:
			known = known or (n.dot(w[1]) > 0.96 and absf((p - (w[0] as Vector3)).dot(n)) < 0.06)
		if not known:
			walls_by.append([p, n, clampf(-sim.vel.dot(n) * 0.16, 0.0, maxf(0.0, off - 0.21)), off])


func _update_lean(dt: float, u: Vector3) -> void:
	var goal := u
	if sim.state == SkaterSim.S.RIDE or sim.state == SkaterSim.S.GRIND:
		var along := sim.fwd
		var ap := acc - along * acc.dot(along) * 0.72
		var felt := ap + Vector3(0, SkaterSim.G, 0)
		if felt.length() > 1.0:
			goal = felt.normalized()
		var ang := u.angle_to(goal)
		var wall_ := smoothstep(26.0, 48.0, rad_to_deg(acos(clampf(u.y, -1.0, 1.0)))) if sim.state == SkaterSim.S.RIDE and roofs.is_empty() else 0.0
		var mx := deg_to_rad(lerpf(36.0, 14.0, wall_))
		if ang > mx:
			goal = SkaterSim._turn(u, goal, mx / ang)
		if wall_ > 0.0:
			# (nobody hangs back off it: what is felt along the way he goes is leaned into, not away from)
			var back := -goal.dot(sim.fwd)
			if back > 0.0:
				goal = (goal + sim.fwd * (back * wall_)).normalized()
		if sim.slide_dir != 0 and not sim.reverting and sim.state == SkaterSim.S.RIDE:
			# a board that slides across pulls his feet: he leans back against it, the faster the further
			var go := sim.vel - u * sim.vel.dot(u)
			if go.length() > 0.5:
				goal = (goal - go.normalized() * (0.64 * smoothstep(10.0, 60.0, absf(sy)) * smoothstep(1.0, 4.5, go.length()))).normalized()
		if sim.state == SkaterSim.S.GRIND:
			var side := sim.fwd.cross(Vector3.UP).normalized()
			goal = (goal + side * sim.bal * 0.34).normalized()
		if sim.manual != 0:
			goal = (goal - sim.fwd * sim.bal * 0.16 * sim.manual).normalized()
		if drop_w > 0.0:
			# (who falls down a wall with his board feels nothing along it)
			goal = SkaterSim._turn(goal, u, drop_w)
	elif sim.state == SkaterSim.S.WALL:
		goal = SkaterSim._turn(u, Vector3.UP, 0.38)
	elif sim.state == SkaterSim.S.AIR and arc_on and arc_wall > 0.0:
		# (he is on his way there already, as he goes up to it)
		goal = SkaterSim._turn(u, Vector3.UP, 0.38 * arc_wall)
	# beside a wall nobody leans into it
	_find_by(u)
	for wl: Array in walls + walls_by:
		var n: Vector3 = wl[1]
		var off: float = (frame_pos + u * 1.2 - (wl[0] as Vector3)).dot(n) - float(wl[2])
		var most := clampf((off - 0.46) / 1.55, -0.16, 1.0)
		var toward := -goal.dot(n)
		if toward > most:
			goal = (goal + n * (toward - most)).normalized()
	# no more than a body can be thrown over at: the stiffness gives way when the goal jumps
	# (who goes down with his board has made up his mind)
	var lean_a := 58.0 if sim.state == SkaterSim.S.WALL else lerpf(95.0, 200.0, drop_w)
	var lean_hl := maxf(lerpf(lerpf(0.085, 0.115, smoothstep(0.75, 0.95, sim.up.y) * (1.0 - w_load)), 0.055, drop_w) if sim.state != SkaterSim.S.AIR else lerpf(0.12, 0.070, arc_wall if arc_on else 0.0), 1.386 / sqrt(lean_a / maxf((goal - lean_up).length(), 0.02)))
	var r := spring_v(lean_up, lean_v, goal, lean_hl, dt)
	lean_up = (r[0] as Vector3).normalized()
	lean_v = r[1]


## How far over he is (about the board), as drawn: rolling, the further the softer, for legs bend and hips go in before a
## body tips like a plank (tracked carves: 18 to 29 degrees from the board to the middle of the body).
func _lean_q() -> Quaternion:
	var lu := (Basis(Bq).inverse() * lean_up).normalized()
	var q := RiderRig._arc(Vector3.UP, lu)
	var ang := rad_to_deg(Vector3.UP.angle_to(lu))
	# (along an edge that bends it is the hips that go in, and he stays over them: "a straight plank tilted over for almost a second", three judges of round 5's pairs. What balance asks for is less than this)
	bend_w = lerpf(bend_w, smoothstep(9.0, 19.0, rad_to_deg(absf(atan2(lu.x, maxf(lu.y, 0.1))))) if sim.state == SkaterSim.S.GRIND else 0.0, 1.0 - exp(-_dt / 0.14))
	angle_w = lerpf(angle_w, 1.0 if sim.state == SkaterSim.S.RIDE else 0.0, 1.0 - exp(-_dt / (0.06 if sim.state == SkaterSim.S.RIDE else 0.12)))
	carve = ang * (signf(lu.x) * facing) * angle_w
	if ang > 10.0:
		var room := lerpf(10.0, 8.0, smoothstep(0.75, 0.95, sim.up.y)) if carve > 0.0 else lerpf(14.0, 11.0, smoothstep(0.75, 0.95, sim.up.y))
		var soft := 10.0 + room * (1.0 - exp(-(ang - 10.0) / 16.0))
		q = Quaternion.IDENTITY.slerp(q, lerpf(1.0, soft / ang, angle_w))
		q = Quaternion.IDENTITY.slerp(q, lerpf(1.0, (10.0 + 17.0 * (1.0 - exp(-(ang - 10.0) / 18.0))) / ang, bend_w))
	return q


## Catching balance: the trunk swings one way, the arms the other, dying out.
func _wobble(tp: Pose, _bl: Vector3, dt: float) -> void:
	if wob <= 0.0:
		return
	wob_t += dt
	wob *= exp(-dt / 0.36)
	if wob < 0.01 or sim.state == SkaterSim.S.BAIL:
		wob = 0.0
		return
	var s := sin(wob_t * 11.5) * wob * wob_dir
	tp.q_chest = Quaternion(Vector3.BACK, deg_to_rad(15.0 * s * facing)) * tp.q_chest
	tp.q_hips = Quaternion(Vector3.BACK, deg_to_rad(-7.0 * s * facing)) * tp.q_hips
	tp.hips.x += -0.035 * s
	var lift := 0.55 * wob
	tp.ua[0] = ((tp.ua[0] as Vector3) + Vector3(lift * 0.8, lift * 0.7 + 0.55 * s, 0.0)).normalized()
	tp.ua[1] = ((tp.ua[1] as Vector3) + Vector3(lift * 0.8, lift * 0.7 - 0.55 * s, 0.0)).normalized()
	tp.la[0] = ((tp.la[0] as Vector3) + Vector3(lift * 0.5, lift * 0.6 + 0.4 * s, 0.0)).normalized()
	tp.la[1] = ((tp.la[1] as Vector3) + Vector3(lift * 0.5, lift * 0.6 - 0.4 * s, 0.0)).normalized()


## Nobody stands still on an edge or on two wheels: shoulders, hips and arms go about looking for the balance.
## Slow sums of sines that do not repeat; more of it the further off balance he is.
func _alive(tp: Pose, amt: float) -> void:
	var k := amt * (1.0 + 1.2 * absf(sim.bal))
	var s0 := sin(t * 5.9) * 0.6 + sin(t * 8.7 + 1.3) * 0.4
	var s1 := sin(t * 4.3 + 2.1) * 0.6 + sin(t * 10.1 + 0.4) * 0.4
	var s2 := sin(t * 6.8 + 4.0) * 0.6 + sin(t * 3.1 + 0.9) * 0.4
	var s3 := sin(t * 7.7 + 5.2) * 0.5 + sin(t * 4.9 + 3.3) * 0.5
	tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(4.0 * s0 * k)) * tp.q_chest * Quaternion(Vector3.BACK, deg_to_rad(3.0 * s1 * k)) * Quaternion(Vector3.RIGHT, deg_to_rad(1.6 * s2 * k))
	tp.q_hips = Quaternion(Vector3.UP, deg_to_rad(-2.0 * s0 * k)) * tp.q_hips
	tp.hips += Vector3(0.012 * s1, 0.009 * s3, 0.010 * s2) * k
	tp.ua[0] = ((tp.ua[0] as Vector3) + Vector3(0.03 * s1, 0.15 * s0 + 0.10 * s3, 0.09 * s2) * k).normalized()
	tp.ua[1] = ((tp.ua[1] as Vector3) + Vector3(0.03 * s2, -0.13 * s0 + 0.11 * s1, 0.08 * s3) * k).normalized()
	tp.la[0] = ((tp.la[0] as Vector3) + Vector3(0.05 * s3, 0.13 * s1 + 0.09 * s0, 0.07 * s0) * k).normalized()
	tp.la[1] = ((tp.la[1] as Vector3) + Vector3(0.05 * s0, -0.12 * s3 + 0.09 * s2, -0.07 * s1) * k).normalized()


## A grab that is pressed on the way up a wall is in him before he leaves it: the shoulder whose hand will take hold is down and the arm on its way, the other one goes out.
func _grab_ahead(tp: Pose, dt: float) -> void:
	var on: bool = sim.grab_buf_t >= 0.0 and sim.grab_id == "" and (sim.state == SkaterSim.S.RIDE and sim.up.y < 0.70 and sim.vel.y > 1.0 or sim.state == SkaterSim.S.AIR and sim.vert_air and sim.air_t < 0.10)
	if on:
		var b := sim.grab_buf
		ahead_side = 0 if b.y > 0.4 and b.x > -0.4 or b.y < -0.4 and b.x > 0.4 or absf(b.y) <= 0.4 and b.x < -0.4 else 1
	ahead_w = lerpf(ahead_w, 1.0 if on else 0.0, 1.0 - exp(-dt / (0.045 if on else 0.12)))
	if ahead_w < 0.01 or sim.state == SkaterSim.S.BAIL:
		return
	var sg := 1.0 if ahead_side == 0 else -1.0
	tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(-9.0 * sg * ahead_w)) * tp.q_chest * Quaternion(Vector3.BACK, deg_to_rad((-50.0 if ahead_side == 0 else 22.0) * ahead_w * lerpf(1.0, 1.9 if ahead_side == 0 else 4.0, lip_w))) * Quaternion(Vector3.RIGHT, deg_to_rad(5.0 * ahead_w))
	tp.q_hips = tp.q_hips * Quaternion(Vector3.BACK, deg_to_rad(-4.0 * sg * ahead_w))
	tp.ua[ahead_side] = (tp.ua[ahead_side] as Vector3).lerp(Vector3(0.52, -0.80, 0.30), 0.7 * ahead_w).normalized()
	tp.la[ahead_side] = (tp.la[ahead_side] as Vector3).lerp(Vector3(0.24, -0.80, 0.55), 0.7 * ahead_w).normalized()


## Who holds it loads his arms too: from before his knees down past them and back, the back one further than the front one.
const LOAD_UA := [Vector3(0.40, -0.76, -0.52), Vector3(0.38, -0.60, -0.72)]
const LOAD_LA := [Vector3(0.20, -0.95, 0.20), Vector3(0.28, -0.94, -0.14)]

func _load_arms(tp: Pose) -> void:
	for i in 2:
		# (who has them back and lets go at once for a grab across him is not quick enough: it comes with the second half of a second)
		var k := w_load * smoothstep(0.26 + 0.04 * i, 0.80 + 0.06 * i, sim.load_t)
		if k < 0.01:
			continue
		# (and they do not stay there: with his weight forward and back again, one after the other, never twice in the same time; held they were at one place for longer than a hand ever is.
		# One swing, its pace not its width changed: two of them added stand still where they meet)
		var ph := TAU * (sim.load_t - 0.5) / 1.45 - 0.9 * i + 0.6 * sin(TAU * sim.load_t / 3.7 + 1.3 * i)
		var sw := smoothstep(0.7, 1.1, sim.load_t)
		var u := (LOAD_UA[i] as Vector3) + Vector3(0.10 * cos(0.63 * ph), 0.05 * sin(ph), 0.36 * sin(ph)) * sw
		var l := (LOAD_LA[i] as Vector3) + Vector3(0.10 * cos(0.63 * ph), 0.10 * sin(ph - 0.5), 0.46 * sin(ph - 0.5)) * sw
		tp.ua[i] = (tp.ua[i] as Vector3).lerp(_level(tp.q_chest, u, i), 0.92 * k).normalized()
		tp.la[i] = (tp.la[i] as Vector3).lerp(_level(tp.q_chest, l, i), 0.92 * k).normalized()


func _breathe(tp: Pose) -> void:
	# a crouch that is held is not a statue either
	if w_load > 0.02 and sim.state == SkaterSim.S.RIDE:
		# (he feels for it: up and down a little on his legs, from foot to foot, the hands swing)
		var long := w_load * smoothstep(0.15, 0.6, sim.load_t)
		# (one that is about to go off is gathered; one that is held for longer lives: he settles lower, two small bounces, a moment's rest, and again; over to
		# the other foot, the shoulders round after it; and what his legs give as he rolls they give gathered as well)
		var held_ := w_load * smoothstep(0.55, 1.2, sim.load_t)
		var tb := fposmod(t, 1.9)
		var bob := sin(TAU * tb / 0.62) * smoothstep(0.0, 0.08, tb) * smoothstep(1.30, 1.18, tb)
		tp.hips += Vector3(0.012 * SW.wander(t, 0.74, 71), 0.017 * bounce - 0.8 * st_dip + 0.034 * bob - 0.016, 0.023 * SW.wander(t, 0.92, 73)) * held_
		tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(4.0 * SW.wander(t, 0.84, 74) * held_)) * tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad((6.0 + 3.0 * bob) * held_))
		var was_ := tp.q_chest
		var lk_ := 0.8 * w_load + 0.3 * long + 0.2 * held_
		_loose(tp, lk_, 0.4 * lk_)
		# (the trunk goes over and comes back between arms that hang where they hang: they are not carried along with it)
		var dq_ := Quaternion.IDENTITY.slerp(tp.q_chest.inverse() * was_, w_load)
		for i in 2:
			var out_ := Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)
			tp.ua[i] = (dq_ * ((tp.ua[i] as Vector3) * out_)) * out_
			tp.la[i] = (dq_ * ((tp.la[i] as Vector3) * out_)) * out_
		# (the one that goes first comes out to the side as he waits)
		var open_ := w_load * smoothstep(0.26, 0.66, sim.load_t)
		tp.ua[0] = ((tp.ua[0] as Vector3) + Vector3(0.11, 0.0, -0.14) * open_).normalized()
		tp.la[0] = ((tp.la[0] as Vector3) + Vector3(0.16, 0.0, -0.14) * open_).normalized()
		tp.hips += Vector3(0.018 * SW.wander(t, 0.74, 71), 0.022 * SW.wander(t, 0.56, 72) - 0.018, 0.032 * SW.wander(t, 0.92, 73)) * long
		tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(9.0 * SW.wander(t, 0.84, 74) * long)) * tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(6.0 * SW.wander(t, 0.66, 75) * long))
		for i in 2:
			var sg := 1.0 if i == 0 else -1.0
			var sw := SW.wander(t, 0.62 + 0.10 * i, 76 + i) * long
			tp.ua[i] = ((tp.ua[i] as Vector3) + Vector3(0.06 * sw + (0.03 * sw + 0.03 * bob) * held_, 0.0, 0.22 * sw + 0.08 * held_ * sw + 0.08 * sg * long * SW.wander(t, 0.84, 74))).normalized()
			tp.la[i] = ((tp.la[i] as Vector3) + Vector3(-0.10 * sw - 0.05 * held_ * sw, 0.10 * sw - 0.07 * held_ * sw + 0.02 * bob * held_, 0.30 * sw + 0.24 * held_ * sw)).normalized()
	var b := sin(t * 1.9) * 0.5 + sin(t * 3.1 + 1.0) * 0.25
	tp.hips.y += 0.0025 * b
	tp.hips.x += 0.004 * sin(t * 0.83)
	tp.q_chest = tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(0.5 * b))


const FAST_LOW := 0.080                # m, at ten metres a second

func _pose_ride(tp: Pose, dt: float) -> void:
	var sp := sim.vel.length()
	_stance(tp, dt, sp)
	var fast := smoothstep(4.5, 9.5, sp)
	var quick := smoothstep(7.6, 10.2, sp)
	var pump := clampf(sim.curve_acc / 26.0, 0.0, 1.0)
	# on a steep bank the legs reach further on one side than on the other: nobody stands tall there
	var bank := smoothstep(0.96, 0.76, sim.up.y)
	var ua_ := [tp.ua[0], tp.ua[1]]
	var la_ := [tp.la[0], tp.la[1]]
	tp.mix(P("ride_fast"), maxf(maxf(fast * 0.85, pump * 0.8), bank * 0.9), true)
	# (rolling fast and far, as he does now, not with the knees bent past a right angle: tracked people 95 to 150 degrees. The faster the lower: the last critic of round 6, "a post between tricks")
	tp.hips.y += 0.024 * fast - FAST_LOW * quick
	# (the arms are his own: they change about, however fast he is)
	for i in 2:
		tp.ua[i] = (tp.ua[i] as Vector3).lerp(ua_[i], 0.8).normalized()
		tp.la[i] = (tp.la[i] as Vector3).lerp(la_[i], 0.8).normalized()
	# a carve: low, knees bent, arms out; on the heels he sits into it
	var cw := smoothstep(6.0, 24.0, absf(carve)) * (1.0 - sim.braking)
	turn_w = lerpf(turn_w, cw if sim.manual == 0 and sim.slide_dir == 0 else 0.0, 1.0 - exp(-dt / 0.10))
	if cw > 0.003 and sim.manual == 0:
		# (on the flat a turn is ridden as one line: people's trunks are three degrees nearer upright than their legs; on a wall he leans off it)
		var fl := smoothstep(0.75, 0.95, sim.up.y)
		if carve > 0.0:
			tp.mix(P("carve_toe"), cw * 0.92, false)
			# (slow and easy on long legs; at speed they are bent, "a straight plank tilted over, knees hardly bent", three judges of round 5's pairs)
			tp.hips += Vector3(0.004, 0.060, 0.0).lerp(Vector3(-0.081, -0.070, 0.0), smoothstep(3.5, 5.6, sp)) * cw * fl
		else:
			tp.mix(P("carve_heel"), cw * 0.92 * (1.0 - fl), false)
			tp.mix(P("turn_heel"), cw * 0.92 * fl, false)
		for i in 2:
			tp.ua[i] = (tp.ua[i] as Vector3).lerp(ua_[i], 0.4 * cw).normalized()
			tp.la[i] = (tp.la[i] as Vector3).lerp(la_[i], 0.4 * cw).normalized()
		# (he works it: in and out of the turn, down and up, the shoulders round and back)
		var wk := smoothstep(0.35, 0.9, cw)
		tp.hips += Vector3(0.022 * SW.wander(t, 0.70, 81), lerpf(0.030, 0.0240, smoothstep(0.0, 8.0, carve) * smoothstep(3.5, 6.0, sp)) * SW.wander(t, 0.58, 82), 0.030 * SW.wander(t, 0.86, 83)) * wk
		tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(13.0 * SW.wander(t, 0.74, 84) * wk)) * tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(6.5 * SW.wander(t, 0.62, 85) * wk))
	# whoever has braked to a stop stands up
	var brk := sim.braking * smoothstep(0.4, 1.8, sp)
	if brk > 0.01:
		tp.mix(P("brake"), brk, false)
	drg = lerpf(drg, smoothstep(0.2, 1.2, sp) if dragging else 0.0, 1.0 - exp(-dt / (0.10 if dragging else 0.075)))
	if drg > 0.003:
		tp.mix(P("drag"), drg, true)
	# over the edge of a bank: he sinks before it, looks down it, the arms come out; on it the legs let him down (three judges: "the arms and shoulders do not react to the drop")
	var ow := smoothstep(0.10, 0.34, way_fall) * smoothstep(0.36, 0.10, way_edge) * smoothstep(1.0, 2.2, sp) * smoothstep(0.90, 0.97, sim.up.y) if sim.manual == 0 and sim.slide_dir == 0 and push_q < 0.0 else 0.0
	over_w = lerpf(over_w, ow, 1.0 - exp(-dt / (0.07 if ow > over_w else 0.22)))
	if over_w > 0.01:
		tp.hips += Vector3(0.0, -0.055, 0.015) * (over_w * (1.0 - w_load))
		tp.q_chest = tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(8.0 * over_w * (1.0 - w_load)))
		tp.q_head = tp.q_head * Quaternion(Vector3.RIGHT, deg_to_rad(10.0 * over_w))
	_stand_pose(tp)
	# (whatever else he does as he rolls, the weight goes from one foot to the other, and the knees give as it goes over)
	var goes := (1.0 - 0.35 * turn_w) * (1.0 - 0.8 * brk) * (1.0 - rest) * smoothstep(lerpf(1.2, 0.45, quick), lerpf(1.9, 1.0, quick), sim.since_land) if sim.manual == 0 and sim.slide_dir == 0 else 0.0
	bounce = sin(TAU * t / 1.85 + 0.9 * sin(t * 0.61)) * lerpf(0.6, 1.0, 0.5 + 0.5 * sin(t * 0.37)) * goes
	# (at speed he is never still: the weight goes to and fro between the feet, and the knees give as it goes over)
	var tf := quick * goes
	if tf > 0.003:
		var tp_ := TAU * t / 1.14 + 0.8 * sin(t * 0.83)
		tp.hips += Vector3(0.0, 0.030 * cos(tp_), 0.034 * sin(tp_)) * tf
		tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(5.0 * sin(tp_ + 0.7) * tf)) * Quaternion(Vector3.RIGHT, deg_to_rad(8.0 * sin(tp_) * tf)) * tp.q_chest
	tp.hips += Vector3(0.0, -st_dip + 0.0, st_z) * goes
	tp.hips.y += (0.007 + 0.009 * quick) * bounce + 0.0155 * goes
	tp.q_chest = Quaternion(Vector3.RIGHT, deg_to_rad(30.0 * st_z * goes)) * tp.q_chest
	var goes_up := 1.0 if sim.manual == 0 and sim.man_want == 0 and sim.slide_dir == 0 and push_q < 0.0 and sim.stumble_t <= 0.0 else 0.0
	goes_l = lerpf(goes_l, goes_up, 1.0 - exp(-dt / 0.08))
	_shuffle(tp, dt)
	_land_pose(tp, dt)
	_stomp(tp, dt)
	# (up again: people's trunks are 17 degrees over eight tenths of a second after the wheels, 13 at a second)
	var rises := smoothstep(0.34, 0.74, sim.since_land) * smoothstep(2.6, 1.3, sim.since_land) * (1.0 - smoothstep(0.0, 0.5, w_load)) * goes_l * (1.0 - cw) * smoothstep(0.75, 0.95, sim.up.y)
	tp.q_chest = tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad((-10.0 - 11.0 * smoothstep(5.0, 8.0, sim.vel.length()) - 8.0 * quick) * rises))
	tp.q_head = tp.q_head * Quaternion(Vector3.RIGHT, deg_to_rad(4.0 * rises))
	# (at ten metres a second nobody stands: down over it, the wind in his face)
	var tuck := smoothstep(9.0, 9.9, sp) * smoothstep(0.45, 0.95, sim.since_land) * goes_l * (1.0 - 0.5 * cw) * (1.0 - 0.8 * brk) * (1.0 - w_load) * smoothstep(0.75, 0.95, sim.up.y)
	if tuck > 0.003:
		tp.hips += Vector3(-0.030, -0.060, 0.0) * tuck
		tp.q_chest = tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(15.0 * tuck))
		tp.q_head = tp.q_head * Quaternion(Vector3.RIGHT, deg_to_rad(-11.0 * tuck))
	# (and he does not stop there as a post: the weight goes over to the heels and back, the shoulders round against it)
	var over_ := smoothstep(0.55, 0.85, sim.since_land) * smoothstep(2.2, 1.6, sim.since_land) * smoothstep(3.0, 4.5, sp) * (1.0 - smoothstep(0.0, 0.5, w_load)) * goes_l * (1.0 - cw) * smoothstep(0.75, 0.95, sim.up.y)
	if over_ > 0.003:
		var o_ := sin(TAU * (sim.since_land - 0.55) / lerpf(0.90, 1.15, SW.h(air_n, 463))) * -over_
		tp.hips.x += 0.020 * o_
		tp.q_hips = Quaternion(Vector3.UP, deg_to_rad(2.5 * o_)) * tp.q_hips
		tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(-5.5 * o_)) * Quaternion(Vector3.BACK, deg_to_rad(-2.5 * o_)) * tp.q_chest
	land_s2 += dt
	_sink(tp)
	if sim.manual == 0 and sim.slide_dir == 0:
		# (close by a wall he keeps still)
		var room := 1.0
		for w: Array in walls + walls_by:
			room = minf(room, smoothstep(0.25, 0.60, float(w[3])))
		surf_k = lerpf(surf_k, float(SURF_WORK.get(sim.surf, 1.0)), 1.0 - exp(-dt / 0.25))
		var ease_ := surf_k * smoothstep(0.75, 0.95, sim.up.y) * (1.0 - 0.8 * smoothstep(0.15, 0.6, way_rise)) * (1.0 + 0.5 * cw + 0.45 * fast + 0.20 * quick) * (1.0 - 0.8 * land_w * lerpf(1.0, smoothstep(0.80, 0.45, sim.since_land), quick)) * (1.0 - 0.56 * w_load) * (1.0 - 0.5 * rest) * lerpf(0.35, 1.0, room)
		_loose(tp, ease_, ease_ * (1.0 - cw))
	# (who is about to push goes down for it first, over the front foot, his eyes on the ground there)
	var spd := sim.vel.dot(sim.fwd)
	var soon_push: bool = push_q < 0.0 and sim.state == SkaterSim.S.RIDE and sim.push_rest > 0.0 and sim.push_rest < 0.26 and sim.manual == 0 and sim.man_want == 0 and sim.slide_dir == 0 and not sim.loading and sim.pop_wait < 0.0 and sim.stumble_t <= 0.0 and spd > 0.8 and (spd < SkaterSim.CRUISE_HARD - 0.15 and ((sim._bits & SkaterSim.B_PUSH) != 0 or sim._fwd_was) or spd < SkaterSim.CRUISE - 0.5)
	wind_w = lerpf(wind_w, 1.0 if soon_push else 0.0, 1.0 - exp(-dt / (0.075 if soon_push else 0.13)))
	# (and between two pushes he does not get up: knees and hips stay bent for the next one)
	var more := push_q < 0.0 and sim.state == SkaterSim.S.RIDE and sim.push_rest > 0.0 and sim.push_rest < 1.5 and sim.manual == 0 and sim.slide_dir == 0 and not sim.loading and spd > 1.2 and spd < SkaterSim.CRUISE - 0.5
	ready_w = lerpf(ready_w, 1.0 if more else 0.0, 1.0 - exp(-dt / (0.12 if more else 0.22)))
	if ready_w > 0.01:
		tp.hips += Vector3(0.010, 0.0, 0.0) * (ready_w * (1.0 - 0.7 * wind_w))
		tp.q_chest = tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(5.0 * ready_w * (1.0 - wind_w)))
	if wind_w > 0.01:
		tp.hips += Vector3(0.012, -0.042, -0.030) * (wind_w * smoothstep(2.0, 3.6, spd))
		tp.q_chest = tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(8.0 * wind_w))
		tp.q_head = tp.q_head * Quaternion(Vector3.RIGHT, deg_to_rad(9.0 * wind_w))
	if push_q >= 0.0 or push_w > 0.0:
		_push_pose(tp, dt)
	else:
		push_ct = -1.0
		push_rate = 1.0
		push_ff = 0.0
		push_low = 0.0
		push_hp = Vector3.INF
		push_ph = 0.0
	if sim.manual != 0:
		_manual_pose(tp, dt)
	else:
		man_w = 0.0
	if sim.slide_dir != 0 or absf(sy) > 0.5:
		var w := clampf(absf(sy) / 60.0, 0.0, 1.0)
		if sim.reverting:
			w *= 1.0 - smoothstep(120.0, 180.0, absf(sy)) * 0.5
		tp.mix(P("powerslide"), w, false)
		_fight(tp, 0.85 * w, Vector3.BACK)
	if stum > 0.0:
		var on: bool = sim.stumble_t > 0.20
		stum = lerpf(stum, 1.0 if on else 0.0, 1.0 - exp(-dt / (0.055 if on else 0.14)))
		if not on and stum < 0.004:
			stum = 0.0
		tp.mix(P("stumble"), stum, false)
	if dab_t >= 0.0:
		# down to meet the foot that catches him, before the leg has run out
		tp.hips.y -= 0.085 * (1.0 - smoothstep(0.10, 0.34, dab_t))
		if dab_side < 0.0:
			# (over the foot that is behind him: the seat goes back, the trunk stays over the board)
			tp.hips.x -= 0.095 * smoothstep(0.0, 0.12, dab_t) * smoothstep(0.46, 0.24, dab_t)
	# hips go round with the board, the shoulders hold the line
	var k := _slide_share(sy * facing)
	var rh := spring_f(sl_h, sl_hv, deg_to_rad(-sy * k.x), 0.030, dt)
	var rc := spring_f(sl_c, sl_cv, deg_to_rad(-sy * k.y), 0.095, dt)
	sl_h = rh[0]
	sl_hv = rh[1]
	sl_c = rc[0]
	sl_cv = rc[1]


## Rolling: ankles, knees and hips bent, the arms off the body, the weight going from one foot to the other; one stance for a few
## seconds, then another. Up straight only when he has all but stopped.
func _stance(tp: Pose, dt: float, sp: float) -> void:
	var stopped: bool = sim.push_t < 0.0 and sim.manual == 0 and sim.slide_dir == 0 and not sim.loading and sim.pop_wait < 0.0 and sim.stumble_t <= 0.0 and sim.up.y > 0.97
	var easy := 1.0 - smoothstep(0.5, 1.5, sp) if stopped else 0.0
	rest = lerpf(rest, easy, 1.0 - exp(-dt / (0.22 if easy > rest else 0.14)))
	st_t -= dt
	if st_t <= 0.0 and st_x <= 0.0:
		st_n += 1
		var two := ROLL_BODY.find(st_prev) < 2 and ROLL_BODY.find(st_now) < 2
		st_prev = st_now
		st_now = ROLL_BODY[(ROLL_BODY.find(st_now) + 1 + 2 * int(SW.h(st_n, 3) * 1.99)) % ROLL_BODY.size()]
		# (tall and tall again, then low)
		if two and ROLL_BODY.find(st_now) < 2:
			st_now = ROLL_BODY[2 + st_n % 2]
		st_t = lerpf(0.6, 1.1, SW.h(st_n, 4)) if st_now in ["roll_a", "roll_b"] else lerpf(0.6, 1.2, SW.h(st_n, 4))
		st_x = 1.0
	st_x = 0.0 if _first else maxf(0.0, st_x - dt / 0.74)
	_cb.take(tp)
	_cb.mix(P(st_now), 1.0, false)
	st_dip = 0.0
	st_z = float(ROLL_Z[ROLL_BODY.find(st_now)])
	if st_x > 0.0:
		var e := SW.reach(1.0 - st_x)
		_cb.mix(P(st_prev), 1.0 - e, false)
		_cb.hips.y -= 0.024 * sin(e * PI)
		st_dip = 0.037 * sin(e * PI) * lerpf(-0.5, 1.0, smoothstep(0.80, 0.85, _cb.hips.y))
		st_z = lerpf(float(ROLL_Z[maxi(ROLL_BODY.find(st_prev), 0)]), st_z, e)
	tp.mix(_cb, 1.0, false)
	# (he stays a little lower for a while after a landing)
	tp.hips.y -= 0.055 * (1.0 - smoothstep(1.8, 3.8, sim.since_land))
	tp.mix(P("cruise"), rest, false)
	if rest > 0.01:
		# on one leg, then on the other; the shoulders go round after the eyes
		# (over to the other leg every two seconds and some, and a little of everything in between)
		var tb := fposmod(t, 5.3)
		var over := smoothstep(0.0, 0.8, tb) - smoothstep(2.9, 3.7, tb)
		var dip := sin(PI * clampf(tb / 0.8, 0.0, 1.0)) + sin(PI * clampf((tb - 2.9) / 0.8, 0.0, 1.0)) + sin(PI * clampf((tb - 1.5) / 0.7, 0.0, 1.0)) + sin(PI * clampf((tb - 4.3) / 0.7, 0.0, 1.0))
		var a := 1.5 * (over - 0.5) + 0.5 * SW.wander(t, 2.1, 141)
		var b := SW.wander(t, 2.9, 142)
		tp.hips += Vector3(0.026 * b, -0.006 - 0.075 * dip, 0.056 * a) * rest
		tp.q_hips = Quaternion(Vector3.UP, deg_to_rad(5.0 * b * rest)) * Quaternion(Vector3.RIGHT, deg_to_rad(6.0 * a * rest)) * tp.q_hips
		tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(16.0 * b * rest)) * Quaternion(Vector3.RIGHT, deg_to_rad(-5.0 * a * rest)) * tp.q_chest


## Nobody stands still on a board: the weight goes from foot to foot and from heels to toes, the knees give and come back, the
## shoulders turn a little and the arms answer.
func _loose(tp: Pose, k: float, kc := -1.0) -> void:
	if k < 0.01:
		return
	_cb.take(tp)
	_loose_at(_cb, t + _dt, k, k if kc < 0.0 else kc)
	_loose_at(tp, t, k, k if kc < 0.0 else kc)
	_goes_on(tp, _cb)


static func _loose_at(p: Pose, at: float, k: float, kc: float) -> void:
	var x := SW.wander(at, 0.82, 1) * k           # + to the toes
	var z := SW.to_and_fro(at, 1.05, 2) * k           # + to the tail
	var y := SW.wander(at, 0.66, 3) * k
	var w := SW.wander(at, 0.90, 4) * k
	p.hips += Vector3(0.051 * x, 0.018 * y, 0.062 * z)
	p.q_hips = Quaternion(Vector3.UP, deg_to_rad(7.0 * w)) * Quaternion(Vector3.BACK, deg_to_rad(-3.0 * x)) * Quaternion(Vector3.RIGHT, deg_to_rad(7.0 * z)) * p.q_hips
	p.q_chest = Quaternion(Vector3.UP, deg_to_rad(13.0 * w)) * Quaternion(Vector3.BACK, deg_to_rad(-9.5 * x)) * Quaternion(Vector3.RIGHT, deg_to_rad(-3.0 * z)) * p.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(-2.5 * y))
	p.q_head = Quaternion(Vector3.UP, deg_to_rad(9.0 * _now_and_then(SW.wander(at, 2.3, 9)) * k)) * Quaternion(Vector3.BACK, deg_to_rad(-6.0 * x)) * p.q_head
	for i in 2:
		p.knee[i] += (6.0 * SW.wander(at, 0.70, 13 + i) + 5.0 * x) * k
	var c := _catch(at)
	if c != Vector4.ZERO:
		# the board goes off a little to one side: hips after it, the trunk the other way, the knees give, and back, past where he was
		p.hips += Vector3(0.056 * c.x, -0.052 * c.y, 0.036 * c.z) * kc
		p.q_hips = Quaternion(Vector3.UP, deg_to_rad(6.0 * c.w * kc)) * Quaternion(Vector3.BACK, deg_to_rad(-4.0 * c.x * kc)) * p.q_hips
		p.q_chest = Quaternion(Vector3.UP, deg_to_rad(16.0 * c.w * kc)) * Quaternion(Vector3.BACK, deg_to_rad(9.0 * c.x * kc)) * Quaternion(Vector3.RIGHT, deg_to_rad(5.0 * c.y * kc)) * p.q_chest
		p.q_head = Quaternion(Vector3.BACK, deg_to_rad(-4.0 * c.x * kc)) * p.q_head
		for i in 2:
			p.knee[i] += (9.0 * c.y * (1.0 if i == 0 else -1.0) + 6.0 * c.x) * kc
	for i in 2:
		var sg := 1.0 if i == 0 else -1.0
		var u := SW.wander(at, 0.72 + 0.08 * i, 5 + i) * k
		var l := SW.wander(at - 0.10, 0.72 + 0.08 * i, 5 + i) * k
		var f := SW.wander(at, 0.84, 7 + i) * k
		p.ua[i] = _lid((p.ua[i] as Vector3) + Vector3(0.10 * f, 0.18 * u + 0.09 * sg * z, 0.18 * f + 0.16 * sg * w - 0.12 * x), maxf(-0.46, (p.ua[i] as Vector3).y + 0.05), 0.14)
		f += 0.45 * SW.wander(at, 0.43, 11 + i) * k
		p.la[i] = _lid((p.la[i] as Vector3) + Vector3(0.16 * f, 0.28 * l + 0.10 * sg * z, 0.14 * l + 0.12 * sg * w + 0.10 * f), maxf(0.24, (p.la[i] as Vector3).y + 0.08), 0.20)


## Nobody rolls without catching himself now and then (three judges: "a rider never stops making small corrections in ankles, knees, hips and hands"): every one to two seconds something
## goes off to a side, a little or a little more, and he has it again within half a second. (to a side, down, along the board, round), by the clock alone.
const CATCH_EVERY := 1.45

static func _catch(at: float) -> Vector4:
	var v := Vector4.ZERO
	var n := int(floorf(at / CATCH_EVERY))
	for q in [n - 1, n]:
		var u := at - (float(q) + 0.06 + 0.58 * SW.h(q, 401)) * CATCH_EVERY
		if u <= 0.0 or u > 1.15:
			continue
		var e := smoothstep(0.0, 0.16, u) * smoothstep(0.62, 0.20, u) - 0.28 * smoothstep(0.42, 0.66, u) * smoothstep(1.15, 0.74, u)
		e *= lerpf(0.45, 1.0, SW.h(q, 402))
		v += Vector4((1.0 if SW.h(q, 403) < 0.5 else -1.0) * lerpf(0.5, 1.0, SW.h(q, 404)), lerpf(0.4, 1.0, SW.h(q, 405)), 2.0 * SW.h(q, 406) - 1.0, 2.0 * SW.h(q, 407) - 1.0) * e
	return v


## Nothing for most of the time.
static func _now_and_then(v: float) -> float:
	return signf(v) * maxf(0.0, absf(v) - 0.45) / 0.55


## What moves by itself in a pose, so that the springs do not come after it: where it is, and where it will be a picture from now.
func _goes_on(p: Pose, next: Pose) -> void:
	var inv := 1.0 / maxf(_dt, 1e-4)
	ff_h += ((next.hips - p.hips) * inv).limit_length(1.0)
	ff_qh += (_log(next.q_hips * p.q_hips.inverse()) * inv).limit_length(4.0)
	ff_qc += (_log(next.q_chest * p.q_chest.inverse()) * inv).limit_length(6.0)
	for i in 2:
		ff_u[i] = (ff_u[i] as Vector3) + (((next.ua[i] as Vector3) - (p.ua[i] as Vector3)) * inv).limit_length(8.0)
		ff_l[i] = (ff_l[i] as Vector3) + (((next.la[i] as Vector3) - (p.la[i] as Vector3)) * inv).limit_length(9.0)


## On two wheels, on an edge, sideways: the hips go out from under what falls, the trunk goes after it, and the arms fly. What the
## balance asks for and what nobody can keep from doing besides; the further gone, the wilder. `along` is the way he tips when the
## balance is positive, in rider space. (`level`: on an edge the arms have their own way, _edge_arms_at.)
func _fight(tp: Pose, k: float, along: Vector3, level := false, man := false, works := 1.0, lost_w := 0.0) -> void:
	bal_s = lerpf(bal_s, clampf(1.10 * sim.bal + 0.24 * sim.bal_v, -1.0, 1.0), 1.0 - exp(-_dt / 0.055))
	if k < 0.01:
		return
	_cb.take(tp)
	_fight_at(_cb, t + _dt, k, along, bal_s, level, man, works, lost_w)
	_fight_at(tp, t, k, along, bal_s, level, man, works, lost_w)
	_goes_on(tp, _cb)


static func _fight_at(p: Pose, at: float, k: float, along: Vector3, need: float, level := false, man := false, works := 1.0, lost_w := 0.0) -> void:
	var wild := k * (0.85 + 0.45 * absf(need))
	# (on two wheels it is hips and knees that hold him there: "balance from the hips and knees, arms low and wide, smaller")
	var hm := 1.35 if man else 1.0
	# (and now and then it is nearly lost: hips out to that side and the knees give, the shoulders against it, then the arms)
	var lost := SW.save(at, 1.25, 91) * lost_w
	var answer := SW.save(at - 0.06, 1.25, 91) * lost_w
	var late := SW.save(at - 0.12, 1.25, 91) * lost_w
	# (one time it is the hips that answer, one time the shoulders or the arms: what is asked comes and goes by itself every 0.8 s, and the same answer to it is a loop)
	var s := clampf(need * (0.55 + 0.45 * SW.wander(at, 1.15, 71)) + 0.75 * SW.wander(at, 0.54, 11), -1.3, 1.3) * k
	var r := SW.wander(at, 0.50, 12) * wild
	var y := SW.wander(at, 0.46, 13) * wild
	var w := SW.wander(at, 0.50, 14) * wild
	var across := along.cross(Vector3.UP)
	p.hips += along * (-0.075 * hm * s + 0.045 * lost.z) + across * (0.060 * hm * r + 0.075 * lost.x + 0.075 * lost_w * SW.at_work(at, 0.80, 93)) + Vector3(0.0, 0.055 * hm * y - 0.030 * absf(need) * k - 0.085 * lost.y + 0.052 * lost_w * SW.at_work(at, 0.62, 94), 0.0)
	var tip := Vector3.UP.cross(along)
	# (people's shoulders go through 30 to 42 degrees in 0.7 s on two wheels, their hips 0.14 to 0.20 m over their feet)
	var big_ := 1.0 + (0.30 if along.z < 0.0 else 0.08) * lost_w
	p.q_chest = Quaternion(Vector3.UP, deg_to_rad(21.0 * big_ * w)) * Quaternion(tip, deg_to_rad(13.0 * s)) * Quaternion(along, deg_to_rad(10.0 * big_ * r)) * p.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(5.0 * big_ * y))
	p.q_hips = Quaternion(Vector3.UP, deg_to_rad(-7.0 * w)) * Quaternion(tip, deg_to_rad(4.0 * s)) * Quaternion(along, deg_to_rad(3.0 * r)) * p.q_hips
	if lost_w > 0.0:
		p.q_chest = Quaternion(Vector3.UP, deg_to_rad(10.0 * answer.z)) * Quaternion(along, deg_to_rad(13.0 * answer.x)) * Quaternion(tip, deg_to_rad(7.0 * answer.z)) * p.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(7.0 * answer.y))
	if level:
		return
	for i in 2:
		var sg := 1.0 if i == 0 else -1.0
		# (in a manual the upper arms and the trunk settle, the forearms are at work all the while, and for that they go forwards and back and not up)
		var fore := wild / works * ((1.42 if along.z > 0.0 else 1.75) if man else 1.0)
		var u := SW.wander(at, 0.38 + 0.04 * i, 15 + i) * wild
		var l := SW.wander(at - 0.06, 0.38 + 0.04 * i, 15 + i) * (wild / works)
		var f := SW.wander(at, 0.46 - 0.04 * i, 17 + i) * wild
		var fb := SW.wander(at, 0.46 - 0.04 * i, 17 + i) * fore
		var see := s * along.z * sg
		var a := (p.ua[i] as Vector3).normalized() + Vector3(0.16 * f, 0.36 * see + 0.58 * u, 0.52 * f + 0.20 * sg * w - 0.40 * s * along.x)
		var b := (p.la[i] as Vector3).normalized() + Vector3(0.24 * u, 0.40 * see + 0.86 * l, 0.60 * fb - 0.30 * s * along.x)
		if lost_w > 0.0:
			# (out and back, never before his face)
			a += Vector3(0.14 * late.y, (0.20 if late.x * sg > 0.0 else 0.34) * late.x * sg, -0.26 * absf(late.z))
			b += Vector3(0.16 * late.y, (0.18 if late.x * sg > 0.0 else 0.44) * late.x * sg, -0.30 * absf(late.z))
		if i == 1:
			# (the back arm goes out to the side, not straight back, and not out before him: nobody balances with both arms there)
			if a.z < 0.1:
				a.z = -0.25 + 0.35 * exp((a.z - 0.1) / 0.35)
		if i == 1 and absf(along.x) > 0.5:
			a.z = minf(a.z, 0.45 - 0.35 * exp(-maxf(a.z - 0.1, 0.0) / 0.35))
			b.z = minf(b.z, 0.90 - 0.40 * exp(-maxf(b.z - 0.50, 0.0) / 0.40))
			b.x = maxf(b.x, 0.34)
		if man:
			# (the one ahead of him stays low, the other one is not left hanging)
			a.y += -0.08 if i == 0 else (0.10 if along.z > 0.0 else 0.06)
			b.y += -0.10 if i == 0 else (0.14 if along.z > 0.0 else 0.06)
			if i == 0:
				a.x += 0.16 if along.z > 0.0 else 0.34
				b.x += 0.28 if along.z > 0.0 else 0.46
				if along.z < 0.0:
					# (nor along where he looks: his chest is open to that, and the arm goes a little behind it)
					a.z -= 0.06
					b.z -= 0.10
				b.z = minf(b.z, 0.72 if along.z > 0.0 else 0.90)
		p.ua[i] = _lid(a, (-0.34 if i == 0 else -0.14) if man else 0.02)
		b = _lid(b, (-0.12 if i == 0 else (0.12 if along.z > 0.0 else 0.0)) if man else 0.34)
		if man and b.x < 0.30:
			# (and not before his face: out to the side they stay)
			b.x = 0.30 - 0.30 * (1.0 - exp((b.x - 0.30) / 0.30))
		if b.x < -0.20:
			# (nor does one that flies fold across his belly)
			b.x = -0.20 - 0.22 * (1.0 - exp((b.x + 0.20) / 0.22))
		p.la[i] = b.normalized()
		if man and along.z < 0.0:
			# (over the nose he leans forwards and back with all of him: however his chest lies, the hands stay under his shoulders)
			p.ua[i] = p.q_chest.inverse() * _lid(p.q_chest * (p.ua[i] as Vector3), -0.46 if i == 0 else -0.36, 0.24)
			p.la[i] = p.q_chest.inverse() * _lid(p.q_chest * (p.la[i] as Vector3), -0.28 if i == 0 else -0.14, 0.26)


## An arm (chest space) never higher than that.
static func _lid(v: Vector3, top: float, room := 0.30) -> Vector3:
	v = v.normalized()
	if v.y > top - room:
		v.y = top - room * exp(-(v.y - top + room) / room)
	return v.normalized()


## Whoever rides looks about: down at what he stands on, to a side, over his shoulder, far ahead. Where he goes most of the time; and at
## once when something is wanted of him.
func _look_about(dt: float) -> void:
	var busy: bool = sim.state != SkaterSim.S.RIDE or drop_w > 0.02 or sim.drop_t >= 0.0 or sim.manual != 0 or sim.man_want != 0 or sim.slide_dir != 0 or sim.loading or sim.pop_wait >= 0.0 or sim.stumble_t > 0.0 or sim.up.y < 0.86 or way_rise > 0.5 and way_foot < 0.5 or wob > 0.1
	if _first:
		gl = ""
		gl_out = 1.0
		gl_wait = lerpf(0.6, 1.8, SW.h(gl_n, 51))
	gl_out = maxf(gl_out - dt / 0.16, 0.0) if busy else gl_out
	if gl != "":
		gl_t += dt
		if gl_t >= gl_T or gl_out <= 0.0:
			gl = ""
			gl_wait = lerpf(0.7, 2.5, pow(SW.h(gl_n, 52), 1.5))
	elif not busy:
		gl_out = 1.0
		gl_wait -= dt
		if gl_wait <= 0.0 and push_w < 0.05:
			var r := SW.h(gl_n, 53)
			_glance(gl_next if gl_next != "" else "board" if r < 0.52 else ("side" if r < 0.74 else ("far" if r < 0.86 or sim.vel.length() < 2.5 else "back")))
	gl_now = Vector2.ZERO
	if gl != "":
		# (a head turns as it turns: off, over, in; by 90 degrees in three tenths of a second)
		var t_in := clampf(0.17 + 0.0016 * absf(gl_to.x), 0.17, 0.34)
		gl_now = gl_to * Vector2(1.0 - 0.75 * minf(absf(lead_h), 1.0), 1.0) * SW.reach(gl_t / t_in) * (1.0 - SW.reach((gl_t - (gl_T - t_in * 1.15)) / (t_in * 1.15))) * gl_out


func _glance(what: String) -> void:
	gl_n += 1
	gl_next = ""
	gl = what
	gl_t = 0.0
	gl_out = 1.0
	var a := SW.h(gl_n, 54)
	var b := SW.h(gl_n, 55)
	match what:
		"board":
			gl_T = lerpf(0.45, 0.80, a)
			gl_to = Vector2(lerpf(6.0, 24.0, b), lerpf(24.0, 34.0, a))
		"side":
			gl_T = lerpf(0.65, 1.15, a)
			gl_to = Vector2(lerpf(38.0, 66.0, b) if b > 0.35 else lerpf(-44.0, -34.0, a), lerpf(-3.0, 6.0, a))
		"far":
			gl_T = lerpf(0.6, 1.0, a)
			gl_to = Vector2(lerpf(-10.0, 12.0, b), -lerpf(9.0, 15.0, a))
		"back":
			gl_T = lerpf(0.85, 1.2, a)
			gl_to = Vector2(lerpf(98.0, 122.0, b), 4.0)


## His feet are never quite where they were: after a landing they go back over the bolts one after the other, and while he rolls one or
## the other is set anew, turned a little, further up or down the board.
func _shuffle(tp: Pose, dt: float) -> void:
	var quiet: bool = sim.manual == 0 and sim.man_want == 0 and sim.slide_dir == 0 and not sim.loading and sim.pop_wait < 0.0 and push_w <= 0.0 and sim.stumble_t <= 0.0 and dab_t < 0.0 and not dragging and sim.up.y > 0.9 and absf(sim.steer) < 0.5 and absf(sy) < 1.0
	if _first:
		fo = [Vector3.ZERO, Vector3.ZERO]
		fo_t = lerpf(1.0, 2.4, SW.h(fo_n, 61))
	if quiet:
		if fo_t > 0.30 and fo_t - dt <= 0.30 and gl == "" and rest < 0.5 and sim.since_land > 1.0 and SW.h(fo_n, 67) < 0.45:
			_glance("board")
			gl_T = lerpf(0.46, 0.58, SW.h(fo_n, 66))
		fo_t -= dt
		if fo_t <= 0.0:
			fo_n += 1
			var i := 0 if SW.h(fo_n, 62) < 0.5 else 1
			if sim.since_land < 2.0:
				i = fo_n % 2
			var a := SW.h(fo_n, 63)
			var b := SW.h(fo_n, 64)
			var to := Vector3(0.010 * (b - 0.5), lerpf(-0.034, 0.030, a), lerpf(-7.0, 17.0, b)) if i == 0 else Vector3(0.012 * (b - 0.5), lerpf(-0.030, 0.052, a), lerpf(-13.0, 9.0, b))
			# (far enough to be a step, no further)
			var d := to - (fo[i] as Vector3)
			if absf(d.y) < 0.032 and absf(d.z) < 12.5:
				to.y = (fo[i] as Vector3).y + (0.036 if (fo[i] as Vector3).y < 0.005 else -0.036)
			fo[i] = to
			fo_t = lerpf(1.5, 4.6, SW.h(fo_n, 65)) if sim.since_land > 1.6 or fo_n % 2 == 0 else lerpf(0.28, 0.6, a)
	for i in 2:
		tp.foot[i] = (tp.foot[i] as Vector3) + Vector3((fo[i] as Vector3).x, 0.0, (fo[i] as Vector3).y)
		tp.foot_yaw[i] = float(tp.foot_yaw[i]) + (fo[i] as Vector3).z


## Nobody pushes on a wall: where the ground is about to stand up by a third of a right angle the foot comes back, whatever is left of the
## push.
func _call_push(dt: float) -> void:
	var th := acos(clampf(sim.up.y, -1.0, 1.0))
	th_v = lerpf(th_v, clampf((th - th_was) / maxf(dt, 1e-4), -6.0, 6.0) if not _first else 0.0, 1.0 - exp(-dt / 0.05))
	th_was = th
	# (how far it will stand up in the time that takes; a bank that is flat stands as it stands)
	push_off = sim.push_t >= 0.0 and (push_off or th + minf(maxf(th_v, 0.0) * 0.26, way_rise) > 0.58)
	var was := push_q
	push_q = -1.0 if push_off else sim.push_t
	if push_q < 0.0 and push_again:
		# (the foot that swung through beside the board waits for the next one; if that does not come it goes up on the board)
		var busy: bool = sim.loading or sim.pop_wait >= 0.0 or sim.manual != 0 or sim.man_want != 0 or sim.slide_dir != 0 or sim.stumble_t > 0.0
		# (it comes at once or not at all: where there is a wall ahead, or a lip, he is kept from it for as long as it is there)
		var later := again_r >= 0.0 and sim.push_rest > again_r + 0.01
		again_r = sim.push_rest
		again_let = later
		if was >= 0.0 and not busy and not push_off and not later and sim.state == SkaterSim.S.RIDE and sim.push_rest > 0.0 and sim.push_rest < 0.30:
			push_q = was
		else:
			push_again = false
	else:
		again_r = -1.0
		again_let = again_let and push_q < 0.0


## Pushing: up on the leg that stands, down over it as the other sweeps back (the hips stay behind the standing foot), up again as it
## comes in. Arms swing against the legs. The bodies of three people who were filmed at it, in turn.
func _push_pose(tp: Pose, dt: float) -> void:
	var on := push_q >= 0.0
	var more := false
	var q := push_q if on else 9.0
	push_fast = lerpf(push_fast, smoothstep(1.5, 6.0, sim.vel.dot(sim.fwd)), 1.0 - exp(-dt / 0.10))
	if on:
		push_on_t = 0.0
		push_air = push_u if plant_done else 0.0
		push_w = maxf(push_w - dt / 0.5, smoothstep(0.0, 0.9, q / push_dn))
	else:
		# with the foot back he sinks into the stance he rolls in; into a trick at once
		var busy: bool = sim.loading or sim.pop_wait >= 0.0 or sim.manual != 0 or sim.man_want != 0 or sim.slide_dir != 0
		# (not if he is going to push on in a moment)
		var sp := sim.vel.dot(sim.fwd)
		var hard: bool = sp < SkaterSim.CRUISE_HARD - 0.15 and ((sim._bits & SkaterSim.B_PUSH) != 0 or sim._fwd_was)
		more = not busy and sim.stumble_t <= 0.0 and sim.state == SkaterSim.S.RIDE and sim.push_rest > 0.0 and sim.push_rest < 0.30 and (hard or sp < SkaterSim.CRUISE - 0.5)
		push_on_t += dt
		push_w = maxf(push_w - dt / (0.10 if busy else (0.38 if more else (0.36 if sim.stumble_t <= 0.0 else 0.24))), 0.0)
	var air := push_air
	var a := smoothstep(0.0, 1.0, push_w)
	# up on the leg that stands, over its foot; then he lets himself fall on to the one that comes down, a moment before it is there
	var pp := P("push_plant").copy()
	var dr := P("push_drive").copy()
	var bk := P("push_back")
	var f := push_fast * 2.0 - 1.0
	var long := maxf(push_up - push_dn, 0.05)
	var drop0 := push_dn - lerpf(0.03, 0.06, push_fast)
	var drop1 := push_up + 0.10 * long
	# slowly he pushes standing up, fast he is low and long: as low as the leg needs to stay on the ground to the end
	dr.hips.z += 0.03 * f - 0.012
	dr.hips.y -= 0.016 * push_big
	pp.hips.y -= 0.025 * (1.0 - push_fast)
	var full: float = (rig.len_ul[0] + rig.len_ll[0]) * PUSH_REACH
	# (he gains some speed meanwhile; the hip of that leg is behind the other one)
	var z := _push_start(push_v0) - toe_j.z - TOE_TIP.x + 0.105 + (push_v0 + 0.5 * clampf(SkaterSim.CRUISE_HARD - push_v0, 0.0, 1.7)) * long - dr.hips.z - 0.05
	var need := 0.235 + sqrt(maxf(full * full - z * z - 0.008, 0.0))
	need = pp.hips.y - (pp.hips.y - need) / smoothstep(drop0, drop1, push_up)
	dr.hips.y = clampf(need, minf(PUSH_LOW - 0.016 * push_big, dr.hips.y), dr.hips.y)
	var drive := smoothstep(push_dn - 0.04, push_dn + 0.66 * long, q)
	var back := smoothstep(0.02, 0.50, air)
	var rise := smoothstep(0.0, 0.75, air)
	var hips := Vector3(lerpf(pp.hips.x, dr.hips.x, drive), lerpf(pp.hips.y, dr.hips.y, smoothstep(drop0, drop1, q)), lerpf(pp.hips.z, dr.hips.z, smoothstep(push_dn - 0.03, push_up, q))).lerp(bk.hips, rise)
	# under a ceiling he pushes low, and where he leans away from a wall, because the leg has further to go out to the side
	var hj: Vector3 = C.affine_inverse() * (h + qh * (rig.hip_local[1 if facing > 0.0 else 0] as Vector3))
	var side := PUSH_SIDE * signf(facing) - hj.x
	var over := sqrt(full * full - 0.03) - sqrt(full * full - 0.03 - clampf(side * side - 0.05, 0.0, 0.20)) if on else 0.0
	for w: Array in roofs:
		over = maxf(over, hips.y + 0.79 - ((w[0] as Vector3) - sim.pos).dot(sim.up))
	push_low = lerpf(push_low, over, 1.0 - exp(-dt / 0.04))
	hips.y -= push_low
	# (whose foot waits beside the board for a second push waits on a bent knee)
	again_w = lerpf(again_w, 1.0 if on and push_again and air > 0.62 else 0.0, 1.0 - exp(-dt / 0.07))
	hips.y -= 0.085 * again_w
	pp.mix(dr, drive, true)
	pp.mix(bk, back, true)
	pp.hips = hips
	f *= 1.0 - back
	pp.q_chest = pp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(f * lerpf(4.0, 8.0, drive)))
	if on:
		var ph := lerpf(-0.45, 1.0, smoothstep(0.0, 1.0, drive)) * smoothstep(0.0, 0.10, q)
		ph = lerpf(ph, -0.55, smoothstep(0.02, 0.62, air))
		push_ph = lerpf(ph, 0.10, smoothstep(0.66, 1.0, air))
	else:
		push_ph = lerpf(push_ph, 0.0, 1.0 - exp(-dt / 0.14))
	# the front foot turns to point where he is going before the other one comes past it, and back when that is on the board again (not
	# quite all the way between two pushes)
	var fw := 0.15 if on or more else 0.0
	if on and air < 0.92:
		fw = 1.0
	push_ff = lerpf(push_ff, fw, 1.0 - exp(-dt / 0.02))
	var ff := (tp.foot[0] as Vector3).lerp(pp.foot[0], push_ff)
	var fy := lerpf(tp.foot_yaw[0], pp.foot_yaw[0], push_ff)
	# (the arms are his own again as the foot comes in)
	var own := smoothstep(0.15, 0.75, air)
	for i in 2:
		pp.ua[i] = (pp.ua[i] as Vector3).lerp(tp.ua[i], own).normalized()
		pp.la[i] = (pp.la[i] as Vector3).lerp(tp.la[i], own).normalized()
	tp.mix(pp, a, true)
	tp.foot[0] = ff
	tp.foot_yaw[0] = fy
	var nm: String = PUSH_BODY[pushes % PUSH_BODY.size()]
	var pc: MotionClip = clips[nm]
	var from := maxf(pc.ev("plant") - push_dn, 0.0)
	if push_ct < 0.0:
		push_ct = from
	var ct := 0.0
	if q < push_dn:
		ct = lerpf(from, pc.ev("plant"), q / push_dn)
	elif on and not plant_done:
		ct = lerpf(pc.ev("plant"), pc.ev("toe_off"), plant_k)
		off_t = 0.0
	else:
		off_t += dt
		ct = minf(pc.ev("toe_off") + off_t, pc.ev("recover"))
	# never faster than twice life, never backward
	var was := push_ct
	push_ct = clampf(ct, was, was + dt * 2.0)
	push_rate = lerpf(push_rate, (push_ct - was) / maxf(dt, 1e-4), 1.0 - exp(-dt / 0.035))
	var ua_ := [tp.ua[0], tp.ua[1]]
	var la_ := [tp.la[0], tp.la[1]]
	var hp := tp.hips
	_clip(tp, nm, push_ct, push_rate, 0.75 * a, dt)
	# (the hips go where the legs need them, without lagging behind)
	tp.hips = hp
	ff_h = ((hp - push_hp) / maxf(dt, 1e-4)).limit_length(2.5) if push_hp != Vector3.INF else Vector3.ZERO
	push_hp = hp
	# he throws his weight into it, over the leg that stands (not into a wall)
	var room := 1.0
	var room_f := 1.0                      # (and over it: what he goes along is not in the way of that)
	for w: Array in walls + walls_by:
		var by_ := smoothstep(0.25, 0.75, (frame_pos - (w[0] as Vector3)).dot(w[1]) - float(w[2]))
		room = minf(room, by_)
		room_f = minf(room_f, lerpf(1.0, by_, smoothstep(0.15, 0.50, -(w[1] as Vector3).dot(sim.fwd))))
	# (the third of them was filmed standing up, 13 degrees forward where the other two are 42 and 50: "small pushes ... with the torso hung upright", three judges of round 5's pairs)
	var up_ := (15.0 + 5.0 * rise) * push_third
	push_third = lerpf(push_third, 1.0 if nm == "push_c" else 0.0, 1.0 - exp(-dt / 0.06))
	push_room = lerpf(push_room, room, 1.0 - exp(-dt / 0.05))
	tp.q_chest = tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad((12.0 + up_ + 3.0 * push_big) * a * room_f * (1.0 - lerpf(0.28, 0.10, push_third) * rise) - 10.0 * a * (1.0 - room_f)))
	tp.q_head = tp.q_head * Quaternion(Vector3.RIGHT, deg_to_rad(4.0 * a))
	push_sink = lerpf(push_sink, 0.0 if on or push_on_t > 0.6 else 0.082, 1.0 - exp(-dt / 0.06))
	tp.hips.y -= push_sink * smoothstep(0.0, 0.12, push_w)
	# (people's shoulders turn fifty degrees against the leg from the touch to the toe-off, and the one on its side goes down with it and comes up as it swings)
	push_ph2 = lerpf(push_ph2, push_ph, 1.0 - exp(-dt / 0.085))
	tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(16.0 * push_ph * a * room)) * Quaternion(Vector3.BACK, deg_to_rad((-15.0 * push_ph - 3.0 * drive * (1.0 - back)) * a * room)) * tp.q_chest
	# filmed hands are carried lower than they read from behind: half of the swing is ours, half of it theirs (and all his own again as
	# the foot comes in)
	var mine := lerpf(0.85, 0.95, smoothstep(0.0, 0.45, air))
	# (they hang back along the trunk as the foot comes down, and by the toe-off have swung to where arms hang, the one over that foot
	# further)
	var g := tp.q_chest.inverse() * Vector3.UP
	var lean := clampf(atan2(-g.z, g.y), 0.0, 1.0) * a
	var swing := smoothstep(push_dn, lerpf(push_dn, push_up, 0.9), q) * lerpf(1.0, 0.45, smoothstep(0.15, 0.80, air)) * (1.0 + 0.22 * push_big)
	for i in 2:
		var k := -lean * swing * (0.25 if i == 0 else 0.6)
		tp.ua[i] = (Quaternion(Vector3.RIGHT, k) * ((tp.ua[i] as Vector3).lerp(ua_[i], mine) + Vector3(0.10, 0.0, 0.0) * a)).normalized()
		tp.la[i] = (Quaternion(Vector3.RIGHT, 0.2 * k) * (tp.la[i] as Vector3).lerp(la_[i], mine)).normalized()


## On two wheels. Over the tail he sits back on a bent leg; over the nose he stands up over it, arms wide.
func _manual_pose(tp: Pose, dt: float) -> void:
	var nose := sim.manual < 0
	var mp := P("nosemanual" if nose else "manual")
	tp.mix(mp, 1.0, true)
	man_w = minf(man_w + dt / 0.16, 1.0)
	var c: MotionClip = clips["n_man" if nose else "manual"]
	# the filmed body, to and fro in its footage
	var mc := clampf(c.ev("hold") + 0.20 * SW.wander(t, 0.9, 21) * _works(sim.manual_t) + 0.12 * bal_s, c.ev("lock"), c.ev("end"))
	_clip(tp, "n_man" if nose else "manual", mc, 0.0, 0.75, dt)
	for i in 2:
		tp.ua[i] = (tp.ua[i] as Vector3).lerp(mp.ua[i], 0.85).normalized()
		tp.la[i] = (tp.la[i] as Vector3).lerp(mp.la[i], 0.85).normalized()
	tp.hips.z = lerpf(tp.hips.z, mp.hips.z, 0.5)
	# (as low as he rolls at that speed)
	tp.hips.y -= 0.045 * smoothstep(7.6, 10.2, sim.vel.length()) * smoothstep(0.0, 1.0, man_w)
	var w_ := _works(sim.manual_t, 0.58, 1.0)
	_fight(tp, smoothstep(0.0, 1.0, man_w) * (1.36 if nose else 1.12) * w_, Vector3.BACK * float(sim.manual), false, true, w_, smoothstep(0.75, 1.15, sim.manual_t) * smoothstep(0.0, 1.0, man_w))


## After a touchdown the body does what bodies do after touchdowns: the trunk and arms of the footage, at their own pace.
## How deep it goes is the legs' business (comp), because that depends on the drop.
func _land_pose(tp: Pose, dt: float) -> void:
	if land_w <= 0.001 or land_clip == "":
		land_w = 0.0
		return
	land_ct += dt
	land_s += dt
	var c: MotionClip = clips[land_clip]
	if sim.loading or sim.push_t >= 0.0 or sim.manual != 0 or sim.slide_dir != 0 or sim.pop_wait >= 0.0:
		land_w = lerpf(land_w, 0.0, 1.0 - exp(-dt / 0.10))
	var L := c.length()
	var w := land_w * (1.0 - smoothstep(L - 0.12, L + 0.28, land_ct))
	if land_in > 0.0:
		w *= smoothstep(0.0, land_in, land_s)
	if w <= 0.001:
		land_w = 0.0
		return
	var y0 := tp.hips.y
	var ua_ := [tp.ua[0], tp.ua[1]]
	var la_ := [tp.la[0], tp.la[1]]
	var qh_ := tp.q_hips
	var qc_ := tp.q_chest
	var qd_ := tp.q_head
	_clip(tp, land_clip, land_ct, 1.0 if land_ct < L - 0.02 else 0.0, w, dt, 1.0, 0.06)
	# he looks where he goes again, and the shoulders come round after the eyes (who was filmed looked back at his board)
	var bk := smoothstep(0.10, 0.42, land_s)
	tp.q_hips = tp.q_hips.slerp(qh_, 0.7 * bk)
	tp.q_chest = tp.q_chest.slerp(qc_, bk)
	tp.q_head = tp.q_head.slerp(qd_, smoothstep(0.03, 0.30, land_s))
	ff_qc *= 1.0 - bk
	ff_qh *= 1.0 - 0.7 * bk
	_over_his_feet(tp, w)
	# the arms come down with him and are on their way up again before he is
	var aw := smoothstep(0.10, 0.42, land_s)
	for i in 2:
		tp.ua[i] = (tp.ua[i] as Vector3).lerp(ua_[i], aw).normalized()
		tp.la[i] = (tp.la[i] as Vector3).lerp(la_[i], aw).normalized()
	tp.hips.y = lerpf(y0, land_y, w * (1.0 - smoothstep(0.05, 0.50, land_s)))
	ff_h.y = 0.0


## ... and out of a jump of his own on the street he goes on sinking hard for a tenth of a second, the chest comes down over the knees a beat later, the arms are late and come down last (three judges of the
## flips: "he meets the ground at his tallest, then sinks a hand's width slowly; no hips down, no arms or head dropping").
var stomp_t := -1.0
var stomp_k := 0.0
var stomp_l := 0.0
const STOMP := 0.140                   # m

func _stomp(tp: Pose, dt: float) -> void:
	if stomp_t < 0.0:
		return
	stomp_t += dt
	if sim.manual != 0 or sim.slide_dir != 0 or sim.push_t >= 0.0 or sim.pop_wait >= 0.0 or sim.loading:
		stomp_k *= exp(-dt / 0.05)
		stomp_l *= exp(-dt / 0.05)
	var t_ := stomp_t
	# (all of it in the first tenth of a second, and up again at once)
	tp.hips.y -= stomp_l * smoothstep(0.40, 0.08, t_) + STOMP * stomp_k * smoothstep(0.0, 0.085, t_) * smoothstep(0.40, 0.12, t_)
	tp.hips.y += 0.030 * stomp_k * smoothstep(0.26, 0.42, t_) * smoothstep(0.66, 0.50, t_)
	tp.hips.x -= 0.04 * stomp_k * smoothstep(0.0, 0.10, t_) * smoothstep(0.46, 0.16, t_)
	var c := stomp_k * smoothstep(0.07, 0.19, t_) * smoothstep(0.50, 0.23, t_)
	tp.q_chest = _not_back(tp.q_chest, (tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(44.0 * c - 5.0 * stomp_k * smoothstep(0.0, 0.03, t_) * smoothstep(0.14, 0.06, t_)))).normalized())
	tp.q_hips = _not_back(tp.q_hips, (tp.q_hips * Quaternion(Vector3.RIGHT, deg_to_rad(12.0 * c))).normalized())
	# (and the head last)
	tp.q_head = (tp.q_head * Quaternion(Vector3.RIGHT, deg_to_rad(9.0 * stomp_k * smoothstep(0.06, 0.15, t_) * smoothstep(0.42, 0.20, t_)))).normalized()
	var ar := stomp_k * smoothstep(0.0, 0.08, t_) * smoothstep(0.30, 0.12, t_)
	for i in 2:
		tp.ua[i] = ((tp.ua[i] as Vector3).normalized() + Vector3(0.30, 0.34 if i == 0 else 0.22, 0.06 if i == 0 else -0.14) * ar).normalized()
		tp.la[i] = ((tp.la[i] as Vector3).normalized() + Vector3(0.28, 0.40 if i == 0 else 0.26, 0.0) * ar).normalized()
	if t_ > 0.66 or stomp_k < 0.01 and stomp_l < 0.002:
		stomp_t = -1.0


## Where he faces a little to the tail his trunk bends over his toes and not back along the board (people come down with it at most 19 degrees behind, t82).
static func _not_back(was: Quaternion, is_: Quaternion) -> Quaternion:
	var u := is_ * Vector3.UP
	var most := maxf((was * Vector3.UP).z, 0.12)
	if u.z <= most:
		return is_
	return (RiderRig._arc(u, Vector3(u.x, u.y, most).normalized()) * is_).normalized()


## Down from standing on a deck: the weight goes on to the front foot as the board tips, and stays there until the wall runs out (tracked drop-ins, the trunk against the
## board's upright: 10 to 28 degrees behind it as it tips in one, 10 to 48 in front in the other four, then 10 to 20 in front on the way down; the back knee 80 to 104, the
## front leg 110 to 159, hips 0.67 to 0.82). A body that only follows its board is late: it sat 21 degrees behind it at the bottom.
var drop_w := 0.0

func _drop_in(tp: Pose, dt: float, hl: Array) -> void:
	var on: bool = sim.state == SkaterSim.S.RIDE and sim.drop_t >= 0.0
	var go := 0.0
	if on:
		go = smoothstep(0.0, 0.16, sim.drop_t)
	elif sim.state == SkaterSim.S.RIDE and drop_w > 0.02:
		# (down the wall as it turns to the flat)
		go = smoothstep(0.999, 0.86, sim.up.y)
	drop_w = lerpf(drop_w, go, 1.0 - exp(-dt / (0.030 if go > drop_w else 0.10)))
	rig.neck_k = lerpf(0.45, 1.52, drop_w) if drop_w >= 0.004 else 0.45
	if drop_w < 0.004:
		drop_w = 0.0
		return
	var w := drop_w
	tp.q_chest = (Quaternion(Vector3.RIGHT, -deg_to_rad(87.0 * w)) * tp.q_chest).normalized()
	tp.q_hips = (Quaternion(Vector3.RIGHT, -deg_to_rad(16.0 * w)) * tp.q_hips).normalized()
	tp.hips += Vector3(0.0, 0.09 * w, 0.25 * w)
	# (the hands are told level: what goes up is the one behind him)
	var lev := RiderRig._arc(Vector3.UP, tp.q_chest.inverse() * Vector3.UP)
	for i in 2:
		var out := Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)
		var u := (lev * (_told(25.0 if i == 0 else -20.0, -48.0 if i == 0 else 2.0) * out)) * out
		var l := (lev * (_told(70.0 if i == 0 else 40.0, -22.0 if i == 0 else 26.0) * out)) * out
		tp.ua[i] = (tp.ua[i] as Vector3).lerp(u, 0.85 * w).normalized()
		tp.la[i] = (tp.la[i] as Vector3).lerp(l, 0.85 * w).normalized()
	hl[0] = lerpf(hl[0], 0.050, w)
	hl[1] = lerpf(hl[1], 0.050, w)


## Who was filmed on his way off the back of his board is not followed there: the trunk stays behind his feet by a few degrees at the most.
const BEHIND := 4.0                    # degrees; what there is more of it, he keeps a quarter

func _over_his_feet(tp: Pose, w: float) -> void:
	var c := tp.q_chest * Vector3.UP
	var over := maxf(0.0, rad_to_deg(atan2(c.z, maxf(c.y, 0.2))) - BEHIND) * 0.75 * w
	if over < 0.01:
		return
	var q := Quaternion(Vector3.RIGHT, -deg_to_rad(over))
	var was := tp.q_chest
	tp.q_chest = (q * tp.q_chest).normalized()
	# (the arms stay where they were told under the sky)
	var back := tp.q_chest.inverse() * was
	for i in 2:
		var out := Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)
		tp.ua[i] = (back * ((tp.ua[i] as Vector3) * out)) * out
		tp.la[i] = (back * ((tp.la[i] as Vector3) * out)) * out
	tp.q_hips = (Quaternion(Vector3.RIGHT, -deg_to_rad(over * 0.3)) * tp.q_hips).normalized()


## Out of a drop the legs stop him first and then he sinks, down on to his heels if it was a long one, and is up again when he has it
## (people off eight stairs: lowest 0.22 to 0.36 s after the wheels, hips 0.29 to 0.45 of standing, the trunk 22 to 40 degrees over).
func _sink(tp: Pose) -> void:
	if land_deep + land_lite <= 0.001 or sim.state != SkaterSim.S.RIDE:
		return
	var at := smoothstep(0.0, 0.15, land_s2) * (1.0 - smoothstep(0.24 + 0.07 * land_deep, 0.64 + 0.12 * land_deep, land_s2))
	at *= 1.0 - smoothstep(0.0, 0.5, w_load)
	tp.hips.y -= SINK * (1.0 + 1.2 * land_soft) * land_deep * at
	if land_lite > 0.01:
		# (off a kerb too the knees take it, and the trunk comes over them)
		var soft := smoothstep(0.05, 0.22, land_s2) * (1.0 - smoothstep(0.27, 0.56, land_s2)) * (1.0 - smoothstep(0.0, 0.5, w_load))
		tp.hips.y -= 0.050 * land_lite * soft
		tp.q_chest = tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(9.0 * land_lite * soft))
		# (and he comes up out of it a little further than he rolls on)
		tp.hips.y += 0.024 * land_lite * smoothstep(0.36, 0.60, land_s2) * smoothstep(1.45, 0.95, land_s2) * (1.0 - smoothstep(0.0, 0.5, w_load))
	var hard := smoothstep(0.72, 1.0, land_deep) * at
	if hard > 0.01:
		tp.hips.y -= 0.03 * hard
		tp.q_chest = tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(6.0 * hard))
		# the hand on the side he leans to all but touches the ground
		var k := land_hand
		tp.ua[k] = (tp.ua[k] as Vector3).lerp(Vector3(0.46, -0.86, 0.24), 0.85 * hard).normalized()
		tp.la[k] = (tp.la[k] as Vector3).lerp(Vector3(0.30, -0.94, 0.16), 0.85 * hard).normalized()
	# the arms go out to the sides and down with it, and hang from there
	for i in 2:
		var u: Vector3 = tp.ua[i]
		tp.ua[i] = u.lerp(Vector3(0.78, -0.60, 0.16), 0.55 * land_deep * at).normalized()
		tp.la[i] = (tp.la[i] as Vector3).lerp(Vector3(0.62, -0.50, 0.60), 0.45 * land_deep * at).normalized()


## The same shape with the other foot doing the popping.
func _nollie(p: Pose) -> Pose:
	var o := p.copy()
	o.hips.z = -p.hips.z
	o.foot[0] = Vector3(p.foot[1].x, p.foot[1].y, -p.foot[1].z)
	o.foot[1] = Vector3(p.foot[0].x, p.foot[0].y, -p.foot[0].z)
	o.foot_roll[0] = 0.0
	o.foot_roll[1] = p.foot_roll[0]
	o.knee[0] = p.knee[1]
	o.knee[1] = p.knee[0]
	return o


func _air_u() -> float:
	var T := sim.air_t + maxf(sim.land_t, 0.0)
	return clampf(sim.air_t / maxf(T, 0.05), 0.0, 1.0)


func _pose_air(tp: Pose, dt: float, free: Array, slide_ok: Array) -> void:
	var u := _air_u()
	var T := sim.air_t + maxf(sim.land_t, 0.0)
	var big := clampf((T - 0.30) / 0.45, 0.0, 1.0)
	var popk := sim.takeoff_kind == "pop" or sim.takeoff_kind == "hop"
	var nose := sim.pop_nose and popk
	guess = sim.lock_guess() if grab_w < 0.2 else {}
	if guess.is_empty() and grab_w < 0.2:
		guess = lie.soon
	if popk:
		tp.take(_nollie(P("pop")) if nose else P("pop"))
	else:
		tp.take(P("ride"))
		tp.mix(P("pop"), 0.35 * smoothstep(0.0, 0.15, sim.air_t), false)
	var rise := smoothstep(0.03, 0.12 + 0.03 * big, sim.air_t)
	var fold := smoothstep(0.10, 0.22 + 0.08 * big, sim.air_t)
	var down := smoothstep(0.58, 0.95, u)
	var deep := lerpf(0.55, 1.0, big)
	# (rolled off an edge with a way down: his knees come up at once, under him and not out of it, and go down for the ground at the last)
	drops_w = lerpf(drops_w, (smoothstep(0.36, 0.50, T) * smoothstep(0.78, 0.66, T) * (1.0 - flip_w) * (1.0 - grab_w) if not popk and sim.takeoff_kind == "roll" and not sim.loading and not sim.vert_air and sim.land_known else 0.0), 1.0 - exp(-dt / 0.05)) if sim.air_t > 0.02 else (smoothstep(0.36, 0.50, T) * smoothstep(0.78, 0.66, T) if not popk and sim.takeoff_kind == "roll" and not sim.loading and not sim.vert_air and sim.land_known else 0.0)
	fold = lerpf(fold, smoothstep(0.0, 0.15, sim.air_t), drops_w)
	down = lerpf(down, smoothstep(0.70, 0.98, u), drops_w)
	if not popk:
		deep = lerpf(deep * 0.75, 1.0, drops_w)
		rise *= lerpf(0.6, 0.0, drops_w)
	tp.mix(_nollie(P("rise")) if nose else P("rise"), rise, true)
	tp.mix(P("tuck"), fold * deep, true)
	tp.mix(P("reach"), down, true)
	var fi := 0 if facing > 0.0 else 1
	slide_ok[1 - fi if nose else fi] = popk and u < 0.45
	slide_ok[fi if nose else 1 - fi] = popk and u < 0.2
	# flips
	var fw := 1.0 if sim.flip_id != "" else 0.0
	flip_w = lerpf(flip_w, fw, 1.0 - exp(-dt / (0.035 if fw > flip_w else 0.07)))
	# an air longer than any footage has its own course in the middle of it: the pop, the flick and the way down are footage
	var lw := smoothstep(0.92, 1.25, T) * smoothstep(0.20, 0.42, sim.air_t) * smoothstep(0.12, 0.40, sim.land_t) if air_clip != "" else smoothstep(0.56, 0.88, T) * smoothstep(0.0, 0.05, sim.air_t)
	long_w = lerpf(long_w, lw, 1.0 - exp(-dt / 0.05)) if sim.air_t > 0.02 else lw
	if air_clip != "":
		var cw := smoothstep(0.16, 0.42, T) * (1.0 - long_w * (1.0 - flip_w * 0.9))
		var zl := lerpf(0.13, 0.06, smoothstep(0.45, 0.95, u))
		if air_x > 0.01 and air_prev != "":
			var pw := _air_time(clips[air_prev])
			var pr := clampf((pw - air_prev_ct) / maxf(dt, 1e-4), -1.0, 3.0)
			air_prev_ct += pr * dt
			_clip(tp, air_prev, air_prev_ct, pr, cw, dt, 1.0, zl)
			air_x *= exp(-dt / 0.055)
		else:
			air_x = 0.0
		var want := _air_time(clips[air_clip])
		# the place in the footage follows the flight; when the flight is cut short it hurries, it does not skip
		var own := clampf((want - air_want) / maxf(dt, 1e-4), 0.0, 2.0) if air_want >= 0.0 else 1.0
		air_want = want
		air_rate = lerpf(air_rate, clampf(own + (want - air_ct) / 0.07, 0.0, 2.6), 1.0 - exp(-dt / 0.030))
		var rate := air_rate
		air_ct += rate * dt
		if nose:
			_ca.take(tp)
			(clips[air_clip] as MotionClip).sample(air_ct, _ca, rig, DECK)
			var nc := _nollie(_ca)
			nc.ua = [_ca.ua[1], _ca.ua[0]]
			nc.la = [_ca.la[1], _ca.la[0]]
			for k in 2:
				nc.foot[k] = tp.foot[k]
			_within_reach(nc)
			tp.mix(nc, cw, false)
		else:
			_clip(tp, air_clip, air_ct, rate, cw * (1.0 - air_x), dt, smoothstep(0.0, 0.10, sim.air_t), zl)
	elif flip_w > 0.01:
		tp.mix(P("float"), flip_w * (1.0 - down * 0.6), false)
	if popped > 0.02 and sim.land_known:
		# (over his knees before the ground is there)
		# (who is over them already is not folded further: the chest comes down after the touch)
		var over_ := popped * smoothstep(0.26, 0.06, sim.land_t) * (1.0 - smoothstep(60.0, 200.0, absf(sim.spin_v))) * smoothstep(0.80, 0.93, (Bq * (tp.q_chest * Vector3.UP)).y)
		tp.q_chest = (tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(15.0 * over_))).normalized()
		tp.q_hips = (tp.q_hips * Quaternion(Vector3.RIGHT, deg_to_rad(8.0 * over_))).normalized()
	if flip_w > 0.02 and not sim.vert_air:
		# ("the same shape each time": no two flips are, in how far he is turned and folded over them and which leg he is over)
		tp.q_chest = (Quaternion(Vector3.UP, deg_to_rad(20.0 * (SW.h(cl_n, 81) - 0.5) * flip_w)) * tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(14.0 * (SW.h(cl_n, 82) - 0.5) * flip_w))).normalized()
		tp.q_hips = (Quaternion(Vector3.UP, deg_to_rad(-12.0 * (SW.h(cl_n, 83) - 0.5) * flip_w)) * tp.q_hips).normalized()
		tp.hips.z += 0.08 * (SW.h(cl_n, 84) - 0.5) * flip_w
	if long_w > 0.002:
		_pose_long(tp, long_w * (1.0 - flip_w * 0.9) if air_clip != "" else long_w)
	if air_clip == "" and sim.land_known:
		# coming down after that: how a man comes down, on legs as long as the drop wants them
		var dc: MotionClip = clips[DOWN]
		# (in a hop of his own the legs come down for it at the last, and not 0.3 s before: r04's at 3.9 s hung)
		down_w = lerpf(smoothstep(0.34, 0.14, sim.land_t), smoothstep(0.20, 0.06, sim.land_t), popped * smoothstep(0.95, 0.80, T)) * smoothstep(0.38, 0.60, T) * (1.0 - grab_w) * (0.25 if sim.vert_air else 1.0)
		# (he comes down straight: whoever is still turning has an axis to keep to)
		down_w *= 1.0 - smoothstep(330.0, 520.0, absf(sim.spin_v))
		down_w *= 1.0 - 0.85 * drops_w
		if down_w > 0.002:
			var y0 := tp.hips.y
			_clip(tp, DOWN, maxf(dc.ev("touch") - sim.land_t, dc.ev("apex")), 1.0, down_w, dt, 1.0, 0.06)
			tp.hips.y = maxf(tp.hips.y, lerpf(y0, maxf(y0, P("air_open").hips.y), down_w))
			ff_h.y = 0.0
	else:
		down_w = 0.0
	if sim.flip_id != "":
		last_flip = sim.flip_id
		free[0] = sim.flip_phase > 0.04
		free[1] = sim.flip_phase > 0.04
	if grab_w > 0.01:
		var bh := tp.hips
		var bq := tp.q_chest
		tp.mix(P(grab_pose), grab_w, true)
		clip_w *= 1.0 - grab_w
		_tweak(tp)
		if sim.land_known:
			# legs and back straighten for the ground while the hand is still leaving the board
			var from := clampf(0.45 * T, 0.18, 0.60)
			# (out of a hop he does not stand up in the air to sit down again on the ground: he comes out of the grab into the landing. "A sudden kneeling drop with a hand plant, then pops upright": a grab of 0.4 s off a kerb)
			var o := smoothstep(from, from * 0.45, sim.land_t) * lerpf(0.42, 1.0, smoothstep(0.55, 0.85, T))
			tp.hips = tp.hips.lerp(bh, o)
			tp.q_chest = tp.q_chest.slerp(bq, o)
	if sim.vert_air:
		# in the air above a wall the body stays folded over the board
		tp.mix(P("tuck"), 0.35 * (1.0 - down) * (1.0 - long_w), false)
	if not sim.vert_air and sim.spin_wound > 0.02:
		# (footage goes straight on: in a whole turn the hips keep to its axis, and the arms go round with it)
		var keep := sim.spin_wound * smoothstep(0.02, 0.16, sim.air_t)
		tp.hips.x *= 1.0 - 0.75 * keep
		tp.hips.z *= 1.0 - 0.75 * keep
		ff_h.x *= 1.0 - keep
		ff_h.z *= 1.0 - keep
		_turn_arms(tp, WHIP_T, WHIP_UA, WHIP_LA, clampf((sim.air_t - 0.03) / maxf(T - 0.12, 0.25), 0.0, 1.0), 0.85 * keep * smoothstep(0.0, 0.14, sim.land_t) * (1.0 - grab_w))
		for k in 2:
			ff_u[k] = (ff_u[k] as Vector3) * (1.0 - keep)
			ff_l[k] = (ff_l[k] as Vector3) * (1.0 - keep)
	var half := _half_turn()
	if half > 0.01:
		# (half a turn of a hop: the arm on the side he turns to is thrown back and down, the other one across him, his shoulder on that side goes down and his hips go out over the other edge: he leans into it;
		# "the half turn swings round a pole", "flat, with the arms hanging, like on a turntable", judges of round 5's pairs)
		var hs := smoothstep(0.0, 0.16, sim.air_t) * smoothstep(0.02, 0.18, sim.land_t)
		var lead_ := 1.0 if (sim.spin_v > 0.0) == (facing > 0.0) else -1.0
		_turn_arms(tp, HALF_T, HALF_UA, HALF_LA, clampf((sim.air_t - 0.02) / maxf(T - 0.10, 0.25), 0.0, 1.0), 0.62 * half * (1.0 - sim.spin_wound) * smoothstep(0.0, 0.24, sim.air_t) * smoothstep(0.0, 0.14, sim.land_t))
		tp.q_chest = (Quaternion(Vector3.BACK, deg_to_rad(HALF_LEAN * lead_ * half * hs)) * tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(6.0 * half * hs))).normalized()
		tp.q_hips = (Quaternion(Vector3.BACK, deg_to_rad(0.5 * HALF_LEAN * lead_ * half * hs)) * tp.q_hips).normalized()
		tp.hips.x -= 0.08 * lead_ * half * hs
	if not sim.vert_air:
		# whoever turns on the flat stays upright over the board: a trunk that lies over is thrown about by it
		var sw := lerpf(0.42, 0.70, sim.spin_wound) * smoothstep(140.0, 420.0, absf(sim.spin_v)) * smoothstep(0.0, 0.10, sim.air_t) * (1.0 - 0.6 * half)
		# (and who has let go of his board in a turn comes up from it at once: "the trunk folds flat over straight legs", a judge of the final pairs)
		if grab_off and grab_w > 0.01:
			sw = maxf(sw, 0.80 * smoothstep(1.0, 0.5, fold_w) * smoothstep(140.0, 240.0, absf(sim.spin_total)) * smoothstep(0.05, 0.20, sim.land_t))
		if sw > 0.01:
			var c := tp.q_chest * Vector3.UP
			tp.q_chest = (RiderRig._arc(c, SkaterSim._turn(c, Vector3.UP, sw)) * tp.q_chest).normalized()
			c = tp.q_hips * Vector3.UP
			tp.q_hips = (RiderRig._arc(c, SkaterSim._turn(c, Vector3.UP, 0.5 * sw)) * tp.q_hips).normalized()
	if sim.land_known and not sim.vert_air and sim.land_n.y > 0.8:
		_over_his_feet(tp, smoothstep(0.36, 0.14, sim.land_t) * (1.0 - 0.7 * grab_w))
	_air_arms(tp)
	if sim.flip_id == "hardflip" and not sim.vert_air:
		# (half way through it the two arms hang alike for a moment: the front one is a few degrees further back, t57)
		tp.ua[0] = ((tp.ua[0] as Vector3) + Vector3(0.0, 0.0, -0.26) * smoothstep(0.42, 0.58, sim.flip_phase) * smoothstep(1.0, 0.84, sim.flip_phase)).normalized()
	_arc_pose(tp, dt)
	# a board across the way he flies takes the hips most of the way with it, the shoulders less
	if absf(bp.y) > 1.0:
		var to := _yaw_of(guess.type, float(guess.side)) if not guess.is_empty() else 0.0
		if absf(to) > 60.0:
			# into a slide: on the way to how he will stand on it
			var sc: MotionClip = clips["s_board" if to * facing > 0.0 else "s_tail"]
			_ca.take(tp)
			sc.sample(sc.ev("lock"), _ca, rig, DECK)
			var q := Quaternion(Vector3.UP, deg_to_rad(to * facing))
			var w := clampf(bp.y / to, 0.0, 1.0)
			# (shoulders and hips are ahead of it)
			w *= lerpf(1.25, 1.0, w)
			# (the chest goes round with the hips: between the two it would be anyone's guess which way is the shorter)
			var twist := (tp.q_hips.inverse() * tp.q_chest).slerp(_ca.q_hips.inverse() * _ca.q_chest, 0.80 * w)
			tp.q_hips = tp.q_hips.slerp(q * _ca.q_hips, 0.85 * w)
			tp.q_chest = (tp.q_hips * twist).normalized()
		else:
			tp.q_hips = Quaternion(Vector3.UP, deg_to_rad(bp.y * facing * 0.62)) * tp.q_hips
			tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(bp.y * facing * 0.40)) * tp.q_chest


## A jump off the legs: he leaves with what they gave him and falls as anything falls; the board is brought up under him and let down
## again. The hips go by that and not by the board, which is thrown up and down at three times the pace.
func _arc_step() -> void:
	var on := sim.state == SkaterSim.S.AIR and not sim.vert_air and sim.takeoff_up.y > 0.55
	var over := sim.state == SkaterSim.S.AIR and sim.vert_air
	if over and not va_on:
		va_t = -1.0
		va_w = 0.0
	# (off a lip with a pop the legs have all of it to take: they go on doing so)
	if on and (not arc_on or sim.air_t < arc_leg) or over and not va_on and not (sim.takeoff_kind in ["pop", "hop"]):
		# what the legs had in them is in the way he goes now
		h.y -= comp_now
		h_v.y -= comp_v
		comp = 0.0
		_comp0 = 0.0
		comp_v = 0.0
		comp_now = 0.0
		arc_t = -1.0
		# rolled off with POP still held he is as low as he was, there may be a pop yet; and the later that comes the less his
		# body has of it: at the end it is only his knees
		arc_keep = 0.0
		if over:
			pass
		elif sim.takeoff_kind == "roll":
			arc_keep = maxf(1.0 if sim.loading else 0.0, smoothstep(0.15, 0.45, edge_w) * (smoothstep(0.78, 0.66, sim.air_t + sim.land_t) if sim.land_known else 0.0))
		elif arc_on and roll_air > 0.0:
			# (how late it was is the simulation's to say: off a kerb it is not)
			arc_keep = clampf((1.0 - sim.pop_most / SkaterSim.POP_V_MAX) / SkaterSim.LATE_LOSS, 0.0, 1.0) if sim.takeoff_up.y > 0.8 else smoothstep(0.02, SkaterSim.COYOTE, roll_air)
	roll_air = sim.off_t + sim.air_t if on and sim.takeoff_kind == "roll" else 0.0
	if arc_on and not on:
		# the board has stopped, wherever legs were taking it: what is between it and the hips from here on is the body's way alone
		h_v += arc_ax * arc_lv
		# (where it was put on an edge with a jerk, the hips have not had that jerk)
		var up := Bq * Vector3.UP
		if up.y > 0.8 and (sim.state == SkaterSim.S.GRIND or sim.state == SkaterSim.S.RIDE):
			h.y += clampf((hip_w + arc_bv * _dt - frame_pos).dot(up) - (h.y - comp_now + h_v.y * _dt) - hip_low, 0.0, 0.04)
	arc_bv = sim.vel - Vector3(0, sim.legs_seen_v(), 0) if on else Vector3.ZERO
	arc_lv = sim.legs_seen_v() if on else 0.0
	arc_on = on
	va_on = over
	arc_leg = sim.air_t


const LIP_SOFT := 1.0                  # of what a pop at a lip does to the board at once (and the turning of the wall under him no more): so much of it his hips have not got with it, they come after it ...
const LIP_SOFT_T := 0.12               # s: ... for so long
const LIP_LET := 30.0                  # m/s2: so much hips may be accelerated at the lip without it being noticed (the motion audit asks for 108)
const LIP_BACK := 0.075                 # s: ... and as slowly


## Off a lip it is the same: from where he has stretched out over it until the wheels are back on the wall the hips go as a stone goes.
## Where they have to be at its end is known, and so how fast they fall; the legs are drawn up and let down under them by it.
const LAND_H := 0.88
const LIP_PUSH := 55.0                 # m/s2

func _over_lip(dt: float) -> void:
	var T := sim.air_t + maxf(sim.land_t, 0.0)
	if va_t < 0.0:
		if sim.air_t < 0.08 or T < 0.50 or not sim.land_known or sim.land_t < 0.30 or (Bq * Vector3.UP).y < 0.20:
			return
		va_t = 0.0
		# (how he would go without what he is still behind)
		va_y = hip_w.y - lip_s.y
		va_v = hip_wv.y - lip_sv.y
	va_t += dt
	var a := -SkaterSim.G
	var left := sim.land_t + dt
	if sim.land_known and left > 0.10:
		# (he is not straight over the middle of the board, and the board is on a slope)
		var b := Basis(Bq)
		# (and far down the wall, where it stops him instead of turning him, on legs that are giving already)
		var hard := smoothstep(6.8, 8.2, -(sim.vel + Vector3(0, -SkaterSim.G * sim.land_t, 0)).dot(sim.land_n))
		# (out of a big air he meets it on knees that are bent and go on giving)
		var to := sim.land_pos.y + sim.land_n.y * (LAND_H - maxf(0.12 * hard, BigAir.LOWER * big.len_w * (1.0 if big.came_of != "" else 0.6))) + h.x * b.x.y + h.z * b.z.y
		a = clampf(2.0 * (to - va_y - va_v * left) / (left * left), -SkaterSim.G - 3.0, -SkaterSim.G + 3.0)
	va_y += va_v * dt + 0.5 * a * dt * dt
	va_v += a * dt
	va_w = smoothstep(0.0, 0.07, va_t) * smoothstep(0.16, 0.34, (Bq * Vector3.UP).y)


## ... in rider space: how high over the wheels that is.
func _lip_h(at: Vector3) -> float:
	var b := Basis(Bq)
	return (va_y - frame_pos.y - at.x * b.x.y - at.z * b.z.y) / maxf(b.y.y, 0.20)


const FLAT_STREET := 56.0              # degrees from the sky: no further does his trunk go over for a board he holds in a jump

func _arc_pose(tp: Pose, dt: float) -> void:
	var goal := 0.0
	if arc_on:
		# (whoever comes down hard is met by legs that are already giving: tracked, 134 degrees at the touch of a small one, 115 of a big one.
		# How hard it will be is known when he leaves)
		var hard := smoothstep(4.4, 6.6, -sim.body_vel().y + SkaterSim.G * sim.land_t) if sim.land_known else 0.0
		# (a flip is caught and met on bent knees: "down on straight legs, and bends a beat later", three judges of the blind pairs)
		flew_s = lerpf(flew_s, flew if not sim.vert_air else 0.0, 1.0 - exp(-dt / 0.10))
		# (nor is any street jump met as tall as he rode into it, three judges of the flips; on an edge he comes as tall as it wants him)
		var pops := 1.0 if sim.takeoff_kind == "pop" and not sim.vert_air and sim.aim_poly < 0 and arc_wall < 0.1 and (sim._bits & SkaterSim.B_LOCK) == 0 else 0.0
		popped = lerpf(popped, pops, 1.0 - exp(-dt / (0.07 if pops > popped else 0.16)))
		low_by = maxf(0.055 * hard, lerpf(POP_LOW * popped, FLIP_LOW, flew_s))
		var tall := ARC_H - low_by
		if arc_t < 0.0:
			arc_h = lerpf(tall, minf((hip_w - frame_pos).dot(Bq * Vector3.UP) - hip_low, tall), arc_keep)
			arc_hv = 0.0
			arc_from = maxf(arc_h, tall - DROP_LOW)
			arc_low = arc_from - arc_h
		elif arc_keep <= 0.0:
			arc_h = lerpf(arc_h, tall, 1.0 - exp(-dt / 0.20))
		elif drops_w > 0.5:
			# (a way down that he goes into low: his legs are as long as for any jump as the wheels touch, and how much he was lower he comes up by little by little: he falls as anything falls)
			arc_h = lerpf(arc_from, tall, _air_u() * _air_u()) - arc_low * exp(-sim.air_t / 0.055)
			arc_hv = 0.0
		elif not (roll_air > 0.0 and roll_air < SkaterSim.COYOTE and sim.loading):
			var up_ := spring_f(arc_h, arc_hv, tall, 0.10, dt)
			arc_h = up_[0]
			arc_hv = up_[1]
		var room := _under(arc_h - lerpf(_l0, _l1, _frac))
		var tc := sim.land_t if sim.land_known else 0.0
		if sim.aim_poly >= 0 and sim.aim_in > 0.0:
			tc = minf(tc, sim.aim_in)
		# a longer way down than the jump was: the legs stay up until there is something to reach for
		var T := sim.air_t + maxf(sim.land_t, 0.0)
		# (a flip goes on as it was: the board has to turn under him)
		var fl_ := 1.0 if sim.flip_id != "" or flip_w > 0.05 or flew_s > 0.05 else 0.0
		var own := smoothstep(lerpf(OWN_FROM.x, 1.08, fl_), lerpf(OWN_FROM.y, 1.40, fl_), T / sim.legs_T) if sim.legs_T > 0.0 and sim.legs_A > 0.05 else 1.0
		# (tracked, down six stairs: knees at 95 degrees until a fifth of a second before the ground, then down to it)
		# (nor with the hips further down on it than legs fold)
		var want := clampf(tp.hips.y, 0.58, lerpf(0.70, 0.78, lerpf(smoothstep(0.55, 0.28, tc), smoothstep(0.28, 0.10, tc), popped * smoothstep(0.95, 0.80, T))))
		# (a jump of his own on the street: the knees stay up to the last, people's are at 102 degrees a tenth of a second before the touch and at 138 as they touch; "he unfolds in the air from 0.45")
		goal = clampf(room - want, 0.0, 0.45) * lerpf(lerpf(smoothstep(0.08, 0.34, tc), smoothstep(0.095, 0.235, tc), drops_w), lerpf(smoothstep(LEGS_LAST.x, LEGS_LAST.y, tc), smoothstep(0.055, 0.20, tc), smoothstep(60.0, 150.0, absf(sim.spin_total))), popped) * own * smoothstep(0.02, lerpf(0.22, 0.11, drops_w), sim.air_t)
		# a board that flips has its room under him (tracked: hips 0.63 m over it at the least; a whole jump's legs leave 0.43)
		# (what is missing at the top is known when he leaves; on the way down it is given back as legs let the board down)
		var least := minf(room, arc_h - sim.legs_A) if sim.legs_v() > 0.0 else room
		var drop := clampf(0.68 - least, 0.0, 0.34 * lerpf(_l0, _l1, _frac)) * flip_w * smoothstep(0.04, 0.26, tc)
		if drop > 0.005:
			goal -= minf(drop, _free_below())
		# a wall he is going to ride is no ground to be fallen on: the legs go to it, and what is under them is not what is below
		if arc_t < 0.0:
			arc_wall = 0.0
		arc_wall = lerpf(arc_wall, 1.0 if _wall_next() else 0.0, 1.0 - exp(-dt / 0.036))
		# (and they are met by knees that are giving already)
		tp.hips.y = lerpf(room, lerpf(tp.hips.y, minf(tp.hips.y, 0.60), smoothstep(0.20, 0.06, sim.land_t)), arc_wall)
		arc_room = room
	elif va_on:
		_over_lip(dt)
		if va_t >= 0.0:
			var room := clampf(_lip_h(h), 0.44, 1.0)
			goal = clampf(room - tp.hips.y, -0.06, 0.36) * smoothstep(0.12, 0.40, sim.land_t) * smoothstep(0.14, 0.36, sim.air_t) * va_w
			tp.hips.y = room
	# (in a big air that comes round the body he holds says where board and hips are; by how high his hips happen to be the board went up a foot on the way out of it, and he with it)
	if va_on:
		goal = lerpf(goal, 0.10 * smoothstep(0.12, 0.40, sim.land_t) * smoothstep(0.14, 0.36, sim.air_t), big.w * big.gb * maxf(big.side_w, 0.0))
	var r := spring_f(lift, lift_v, goal, lerpf(0.035, 0.026, popped * smoothstep(0.30, 0.15, sim.land_t) * (1.0 - smoothstep(60.0, 150.0, absf(sim.spin_total)))) if arc_on else 0.035, dt)
	lift = r[0]
	lift_v = r[1]


## How much of a hop is a half turn that he did not wind up for.
const HALF_LEAN := 17.0                # degrees
# the arms of it: the one he turns to is thrown back and out, the other one across him; then they change, and go out wide for the ground
const HALF_T := [[0.0, 0.30, 0.62, 1.0], [0.0, 0.30, 0.62, 1.0]]
const HALF_UA := [
	[Vector3(0.80, -0.10, -0.50), Vector3(0.84, 0.12, -0.56), Vector3(0.78, -0.10, 0.50), Vector3(0.84, -0.40, 0.30)],
	[Vector3(0.64, -0.20, 0.66), Vector3(0.20, -0.36, 0.90), Vector3(0.52, -0.66, -0.10), Vector3(0.82, -0.46, -0.30)]]
const HALF_LA := [
	[Vector3(0.66, 0.02, -0.10), Vector3(0.80, 0.20, -0.30), Vector3(0.46, 0.10, 0.84), Vector3(0.62, -0.30, 0.70)],
	[Vector3(0.10, 0.10, 0.90), Vector3(-0.60, -0.04, 0.74), Vector3(0.20, -0.50, 0.70), Vector3(0.72, -0.34, 0.30)]]

func _half_turn() -> float:
	if sim.vert_air or sim.state != SkaterSim.S.AIR or grab_w > 0.5:
		return 0.0
	var T := sim.air_t + maxf(sim.land_t, 0.0)
	var v := sim.spin_v
	var all_ := absf(sim.spin_total + (v * maxf(sim.land_t, 0.0) if sim.turn_held() != 0 else v * absf(v) / 5200.0))
	return smoothstep(80.0, 140.0, all_) * smoothstep(470.0, 390.0, all_) * smoothstep(0.95, 0.75, T) * (1.0 - flip_w) * (1.0 - grab_w)


## How much room there is under a board that is in the air, here and where it is going: so much lower it may be drawn and no more.
func _free_below() -> float:
	var best := 0.4
	for s: float in [0.0, 0.09, 0.18]:
		var q := frame_pos + sim.vel * s
		if sim.wq.ray(q + Vector3(0, 0.30, 0), q - Vector3(0, 0.45, 0)):
			best = minf(best, q.y - sim.wq.hit_pos.y - 0.03)
	return maxf(best, 0.0)


## Is it a wall to be ridden that he is on his way to?  (What the simulation asks before it brings the wheels up to one; the face of a ledge
## he is going to be on top of is none.)
func _wall_next() -> bool:
	if not sim.land_known or absf(sim.land_n.y) > 0.35 or sim.land_t > 0.40 or sim.aim_poly >= 0 or sim.flip_id != "" or (sim._bits & SkaterSim.B_LOCK) == 0:
		return false
	return (sim._wall_ok(sim.land_n) or sim._plant_ok(sim.land_n)) and sim._wall_there(sim.land_pos, sim.land_n)


## ... and no higher than leaves room for what is above them, where there is a ceiling.
var under_by := 0.0
var under_v := 0.0

func _under(y: float) -> float:
	var y0 := y
	for w: Array in roofs:
		# (what stands opposite while he tips over to a wall is no ceiling)
		if (w[1] as Vector3).y > -0.45:
			continue
		var top := (w[0] as Vector3).y - frame_pos.y - 0.68
		var x := y - (top - 0.12)
		if x > 0.0:
			y = maxf(top - 0.12 * exp(-x / 0.12), 0.42)
	# (one that is not over him any more lets him up as fast as legs go, and not at once: he was knocked out from under it in the picture after the pop, hips 236 mm)
	# (and one that comes over where he will be takes him down as fast as legs go, not in the picture it is seen in: random play, hips 337 mm)
	var want_by := y0 - y
	if arc_t < 0.0:
		under_by = want_by
		under_v = 0.0
	else:
		var down := want_by > under_by
		var e := RiderRig._ease_to(Vector3(under_by, 0, 0), Vector3(under_v, 0, 0), Vector3(want_by, 0, 0), 0.035 if down else 0.060, _dt, 90.0 if down else 45.0)
		under_by = maxf((e[0] as Vector3).x, 0.0)
		under_v = (e[1] as Vector3).x
	return y0 - under_by


## How high the hips are drawn and how fast that changes: on the arc, or on the way on to it from the crouch he left with.
const ARC_OWN := 6.0                   # m/s: no hips go faster than this against the body's own way


func _arc_at(goal: float, dt: float) -> Vector2:
	var gv := -sim.legs_seen_v()
	if arc_t < 0.0:
		# on from where they were and as fast as they went; the legs are already pushing
		arc_t = 0.0
		var up := Bq * Vector3.UP
		var bv := sim.body_vel().dot(up)
		# (hips that a ceiling has just put somewhere else in one picture do not go on at the speed of that: off under one they hung 1.9 m under the board, one ride of 300)
		var v := bv + clampf(hip_wv.dot(up) - bv, -ARC_OWN, ARC_OWN)
		var short := clampf((frame_pos + up * goal - hip_w).dot(up) + hip_low, -0.7, 0.7)
		var a := 45.0 * smoothstep(0.05, 0.16, short)
		arc_e = Vector3(-short + v * dt + 0.5 * a * dt * dt, v + a * dt - bv, a)
		# as quickly as hips go
		# (where his frame is still turning into or out of a slope that turning has its share of it)
		# (and legs that a ramp has pressed together have further to go: they take longer over it)
		var most := ARC_PUSH * (1.0 - 0.26 * smoothstep(0.4, 2.4, Bw.length())) * (1.0 - 0.28 * smoothstep(0.31, 0.39, short))
		arc_T = 0.085
		while arc_T < 0.22 and _arc_most(arc_T) > most:
			arc_T += 0.004
		return Vector2(goal + arc_e.x, gv + arc_e.y)
	arc_t += dt
	var x := arc_t / arc_T
	if x >= 1.0:
		return Vector2(goal, gv)
	var x2 := x * x
	var x3 := x2 * x
	var x4 := x3 * x
	var T := arc_T
	var e := arc_e.x * (1.0 - 10.0 * x3 + 15.0 * x4 - 6.0 * x4 * x) + arc_e.y * T * (x - 6.0 * x3 + 8.0 * x4 - 3.0 * x4 * x) + arc_e.z * T * T * (0.5 * x2 - 1.5 * x3 + 1.5 * x4 - 0.5 * x4 * x)
	var d := arc_e.x / T * (-30.0 * x2 + 60.0 * x3 - 30.0 * x4) + arc_e.y * (1.0 - 18.0 * x2 + 32.0 * x3 - 15.0 * x4) + arc_e.z * T * (x - 4.5 * x2 + 6.0 * x3 - 2.5 * x4)
	return Vector2(goal + e, gv + d)


# (one arm half a step ahead of the other: they do not come to a stop together)
const ARC_PUSH := 104.0                # m/s2 that legs give hips at the most (over a picture less: the motion audit asks for less than 108)

## The most that takes if it is to be done in T seconds.
func _arc_most(T: float) -> float:
	var most := 0.0
	for k in 11:
		var x := 0.1 * k
		var x2 := x * x
		var x3 := x2 * x
		most = maxf(most, absf(arc_e.x / (T * T) * (-60.0 * x + 180.0 * x2 - 120.0 * x3) + arc_e.y / T * (-36.0 * x + 96.0 * x2 - 60.0 * x3) + arc_e.z * (1.0 - 9.0 * x + 18.0 * x2 - 10.0 * x3)))
	return most


const LONG_T := [[0.0, 0.12, 0.33, 0.50, 0.67, 0.84, 1.0], [0.0, 0.09, 0.22, 0.40, 0.58, 0.76, 1.0]]
const LONG_UA := [
	[Vector3(0.80, 0.10, 0.50), Vector3(0.82, 0.18, 0.50), Vector3(0.46, -0.72, 0.50), Vector3(0.86, -0.12, -0.48), Vector3(0.66, -0.14, 0.72), Vector3(0.80, -0.55, 0.06), Vector3(0.90, -0.28, 0.24)],
	[Vector3(0.90, 0.00, -0.10), Vector3(0.92, 0.10, -0.30), Vector3(0.80, -0.20, -0.58), Vector3(0.44, -0.74, 0.50), Vector3(0.90, 0.06, -0.36), Vector3(0.64, -0.40, 0.64), Vector3(0.88, -0.32, -0.20)]]
const LONG_LA := [
	[Vector3(0.50, 0.40, 0.70), Vector3(0.40, 0.46, 0.78), Vector3(0.25, -0.62, 0.74), Vector3(0.55, 0.10, 0.80), Vector3(0.50, 0.02, 0.86), Vector3(0.15, -0.30, 0.94), Vector3(0.66, -0.10, 0.70)],
	[Vector3(0.60, 0.20, 0.70), Vector3(0.56, 0.34, 0.72), Vector3(0.66, 0.05, 0.45), Vector3(0.25, -0.66, 0.70), Vector3(0.50, 0.26, 0.80), Vector3(0.50, -0.30, 0.80), Vector3(0.60, -0.20, 0.72)]]


## What a body does in an air that lasts: thrown up off the legs, knees drawn up, open over the top with the arms at work, the
## landing looked for, legs let down for it. Never one thing for longer than it takes: in seconds from the take-off at one end,
## from the touchdown at the other.
func _pose_long(tp: Pose, w: float) -> void:
	var T := maxf(sim.air_t + maxf(sim.land_t, 0.0), 0.3)
	var a := sim.air_t
	var t1 := minf(0.13, 0.15 * T)
	var t2 := minf(0.38 + 0.28 * maxf(T - 1.15, 0.0), 0.33 * T)
	var t5 := T - clampf(0.34 * T, 0.12, 0.29)
	var t4 := T - clampf(0.54 * T, 0.22, 0.54)
	var t3 := lerpf(t2, t4, 0.55)
	var ts := [0.0, t1, t2, t3, t4, t5]
	var by := ["", "air_throw", "air_tuck", "air_top", "air_spot", "air_open"]
	_ca.take(tp)
	var i := 0
	while i < 5 and a >= float(ts[i + 1]):
		i += 1
	if i >= 1:
		_ca.take(P(by[i]))
	if i < 5:
		var k := clampf((a - float(ts[i])) / maxf(float(ts[i + 1]) - float(ts[i]), 0.02), 0.0, 1.0)
		_ca.mix(P(by[i + 1]), lerpf(k, smoothstep(0.0, 1.0, k), 0.5), true)
	_alive(_ca, (1.0 + 0.5 * spin_w) * lerpf(0.9, 1.6, smoothstep(1.1, 1.8, T)) * smoothstep(0.10, 0.30, a) * smoothstep(0.02, 0.25, sim.land_t))
	# the arms are never still: thrown up with the body, one down to the knees as they come, the other back; over the top they change
	# places, and go out wide and down for the landing
	var q := clampf(a / T, 0.0, 1.0)
	var aw := 0.85 * smoothstep(0.10, 0.26, a) * smoothstep(0.02, 0.22, sim.land_t) * smoothstep(0.55, 0.95, T)
	if aw > 0.01:
		for k in 2:
			_ca.ua[k] = (_ca.ua[k] as Vector3).lerp(_path(LONG_UA[k], LONG_T[k], q).normalized(), aw).normalized()
			_ca.la[k] = (_ca.la[k] as Vector3).lerp(_path(LONG_LA[k], LONG_T[k], q).normalized(), aw).normalized()
	if air_n % 2 == 1 and grab_w < 0.5:
		# the other arm up
		var m0: Vector3 = _ca.ua[0]
		var m1: Vector3 = _ca.la[0]
		var swap := smoothstep(0.16, 0.36, a) * smoothstep(0.10, 0.34, sim.land_t)
		_ca.ua[0] = m0.lerp(_ca.ua[1], swap).normalized()
		_ca.la[0] = m1.lerp(_ca.la[1], swap).normalized()
		_ca.ua[1] = (_ca.ua[1] as Vector3).lerp(m0, swap).normalized()
		_ca.la[1] = (_ca.la[1] as Vector3).lerp(m1, swap).normalized()
	tp.mix(_ca, w, true)
	# whoever turns draws in his arms, and they go on round him: the one he turns away from thrown across his chest, down past his knees and
	# out on the other side; the one behind him pulled in, along his side, back, and out to stop
	var in_ := smoothstep(150.0, 340.0, absf(sim.spin_v)) * smoothstep(0.05, 0.22, a) * smoothstep(0.14, 0.38, sim.land_t)
	spin_w = lerpf(spin_w, in_, 1.0 - exp(-_dt / (0.10 if in_ > spin_w else 0.08)))
	if spin_w > 0.01 and w > 0.01:
		_turn_arms(tp, TURN_T, TURN_UA, TURN_LA, clampf((a - 0.08) / maxf(T - 0.42, 0.25), 0.0, 1.0), 0.88 * spin_w * w)


## No two jumps are the same: where the arms go a little further, sooner, higher in this one. By the place he leaves the ground at, so that it
## is the same again when the run is shown again.
func _arm_seed() -> void:
	var q := sim.pos * 37.0
	var x := absi(hash(Vector3i(roundi(q.x), roundi(q.y), roundi(q.z)))) & 0x7fffffff
	for i in arm_s.size():
		x = (x * 1103515245 + 12345) & 0x7fffffff
		arm_s[i] = float((x >> 8) & 0xffff) / 32767.5 - 1.0
	arm_d = Vector3(0, sin(0.6 + 0.25 * float(arm_s[8])), cos(0.6 + 0.25 * float(arm_s[8])))
	for k in 2:
		arm_ph[k] = TAU * ((0.10 if k == 0 else 0.46) + 0.09 * float(arm_s[2 + k]))
		arm_was[k] = Vector3.ZERO
		arm_v[k] = Vector3.ZERO
		arm_pp[k] = Vector3.ZERO
		# (arms that hung before it are thrown a little differently each time, and come up as the ground goes away under him)
		var sg := 1.0 if k == 0 else -0.7
		kick_u[k] += Vector3(0.70 * float(arm_s[9]), 0.45 * float(arm_s[10]), 0.85 * float(arm_s[11])) * sg
		kick_l[k] += Vector3(0.75 * float(arm_s[10]), 0.75 * float(arm_s[11]), 0.75 * float(arm_s[9])) * sg
		if sim.takeoff_kind == "roll":
			kick_u[k] += Vector3(0.8, 1.5, 0.3 * sg)
			kick_l[k] += Vector3(0.5, 1.5, 0.4 * sg)


## Arms in an air. Footage that lasts half a second has an arm out straight for a moment; stretched to a second he stands there with it, and
## what he does with his arms is what one sees. So: elbows bent (tracked: 140 degrees in the middle, 100 to 164), each hand on its way round
## all the time and never both the same way, up with the body, out over the top, forward and down for the landing.
const ELBOW_LO := 0.90                 # an elbow is bent by so much at the least (rad: 128 degrees)
const ARMS_APART := 0.68
const APART_LEAST := 0.54
const FOREARMS_HANG := 1.0

func _air_arms(tp: Pose) -> void:
	var T := maxf(sim.air_t + maxf(sim.land_t, 0.0), 0.25)
	var a := sim.air_t
	var u := clampf(a / T, 0.0, 1.0)
	var late := sim.land_t if sim.land_known else T - a
	var long := smoothstep(0.58, 0.86, T)
	if air_clip != "" and long > 0.01 and not sim.vert_air:
		# (after the catch footage has nothing more to say until the ground comes)
		var aw := 0.80 * long * (1.0 - flip_w) * (1.0 - long_w) * smoothstep(0.22, 0.40, u) * smoothstep(0.04, 0.22, late) * (1.0 - sim.spin_wound)
		if aw > 0.01:
			for k in 2:
				tp.ua[k] = (tp.ua[k] as Vector3).lerp(_path(LONG_UA[k], LONG_T[k], u).normalized(), aw).normalized()
				tp.la[k] = (tp.la[k] as Vector3).lerp(_path(LONG_LA[k], LONG_T[k], u).normalized(), aw).normalized()
				ff_u[k] = (ff_u[k] as Vector3) * (1.0 - aw)
				ff_l[k] = (ff_l[k] as Vector3) * (1.0 - aw)
	# (who spins has his arms where the turn wants them, and they go round with him; and off a wall the hand is on its way back from it first)
	var on := (1.0 - smoothstep(0.02, 0.20, wall_w)) * smoothstep(0.02, 0.20, a) * (1.0 - arc_wall * (1.0 if arc_on else 0.0)) * (1.0 - 0.85 * sim.spin_wound)
	# (beside a wall he is narrow)
	for wl: Array in walls:
		on *= smoothstep(0.30, 0.60, (hip_w - (wl[0] as Vector3)).dot(wl[1]))
	var up := Bq.inverse() * Vector3.UP
	up.x *= facing
	up = tp.q_chest.inverse() * up
	var turns := maxf(0.90, T * 1.5)
	var one_ := clampf(arm_d.dot(Vector3(0, 1, 0)) * 1.6, -1.0, 1.0)      # which arm is the higher and the straighter one
	var uus := [tp.ua[0], tp.ua[1]]
	var lls := [tp.la[0], tp.la[1]]
	var ws := [0.0, 0.0]
	for k in 2:
		var w := on * (1.0 - (grab_w if k == grab_side else 0.0))
		lid_to[k] = 0.0
		lid_by[k] = 0.0
		if w < 0.01:
			continue
		var sg := 1.0 if k == 0 else -1.0
		var one := sg * one_
		var uu: Vector3 = tp.ua[k]
		var ll: Vector3 = tp.la[k]
		var s0: float = arm_s[k]
		var s1: float = arm_s[2 + k]
		var s2: float = arm_s[4 + k]
		var s3: float = arm_s[6 + k]
		# with the body: against the hips at the pop and back over the top, up and out, then forward and down
		var own := Vector3(up.x * sg, up.y, up.z)
		var e2 := own - uu * own.dot(uu)
		e2 = e2.normalized() if e2.length() > 0.15 else Vector3(0, 0, 1)
		var e1 := uu.cross(e2)
		var i := k if facing > 0.0 else 1 - k
		var out := Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)
		var cq := (Bq * qc).normalized()
		var hang := smoothstep(-0.60, -0.92, (cq * (uu * out)).y) * smoothstep(0.10, 0.30, u) * smoothstep(0.10, 0.30, late)
		var twist := sg * (0.12 * smoothstep(0.30, 0.0, u) - 0.10 * smoothstep(0.30, 0.62, u) * smoothstep(1.0, 0.75, u))
		var sink := smoothstep(0.26 + 0.05 * s1, 0.0, late)
		var az := twist + 0.08 * s0 + 0.16 * sink - 0.10 * smoothstep(0.25, 0.6, u) * (1.0 - sink)
		var el := 0.10 * smoothstep(0.02, 0.35, u) * smoothstep(0.9, 0.5, u) + 0.06 * s1 - 0.28 * sink + 0.36 * hang
		uu = (uu + (e1 * az + e2 * el) * w).normalized()
		ll = (ll + (e1 * 0.7 * az + e2 * 0.8 * el) * w).normalized()
		# (arms that would be higher than arms are held are at their lid, and that comes down for the landing)
		lid_to[k] = one * 0.08 * w - (0.38 if k == 0 else 0.46) * smoothstep(0.34 + 0.04 * s1, 0.05, late) * (1.0 if not sim.vert_air else 0.5)
		# (they do not reach for the sky, however the chest is folded under them: what is to be different is different under that lid)
		var dn: float = lid[k]
		uu = uu.lerp(cq.inverse() * _no_higher(cq * (uu * out), lerpf(-0.14, 0.10, arm_hi) + dn, lerpf(0.20, 0.34, arm_hi)) * out, w).normalized()
		ll = ll.lerp(cq.inverse() * _no_higher(cq * (ll * out), lerpf(-0.06, 0.16, arm_hi) + dn, lerpf(0.28, 0.42, arm_hi)) * out, w).normalized()
		uus[k] = uu
		lls[k] = ll
		ws[k] = w
		lid_by[k] = w
	# the two are never each other's mirror image: where they are apart they are so much apart at the least, and which of them is the higher
	# or the further forward changes the way round, not through each other
	var m := (uus[0] as Vector3) + (uus[1] as Vector3)
	m = m.normalized() if m.length() > 0.2 else Vector3(0.6, -0.8, 0)
	var dd := (uus[0] as Vector3) - (uus[1] as Vector3)
	dd -= m * dd.dot(m)
	arm_d -= m * arm_d.dot(m)
	arm_d = arm_d.normalized() if arm_d.length() > 0.05 else m.cross(Vector3(0.3, 0.2, 1.0)).normalized()
	if dd.length() > 0.05:
		# (nearly opposite it goes on the way it goes, whichever is shorter by a hair: two jumps from places a hand apart are the same jump)
		var by := wrapf(arm_d.signed_angle_to(dd, m), 2.0 - TAU, 2.0) * (1.0 - exp(-_dt / 0.08)) * smoothstep(0.15, 0.60, dd.length())
		arm_d = arm_d.rotated(m, clampf(by, -9.0 * _dt, 9.0 * _dt)).normalized()
	var apart := ARMS_APART - dd.dot(arm_d)
	apart = 0.5 * (apart + sqrt(apart * apart + 0.03)) * float(ws[0]) * float(ws[1]) * smoothstep(0.06, 0.22, a)
	var up_m := Vector3(0.0, up.y, up.z).normalized()
	for k in 2:
		var w: float = ws[k]
		if w < 0.01:
			continue
		var sg := 1.0 if k == 0 else -1.0
		var one := sg * one_
		var s2: float = arm_s[4 + k]
		var s3: float = arm_s[6 + k]
		# (the one that would go up less than the one that goes down)
		var mine := (0.5 - lerpf(0.3, 0.5, smoothstep(0.30, 0.08, late)) * sg * arm_d.dot(up_m)) * apart
		var uu := ((uus[k] as Vector3) + arm_d * sg * mine).normalized()
		var ll := ((lls[k] as Vector3) + arm_d * 0.7 * sg * mine).normalized()
		# round it goes: the front hand one way, the back one the other, not together; with what the rest of him does, not against it: the two
		# are never to cancel out, nothing of it stands still for a tenth of a second
		var own := Vector3(up.x * sg, up.y, up.z)
		var e2 := own - uu * own.dot(uu)
		e2 = e2.normalized() if e2.length() > 0.15 else Vector3(0, 0, 1)
		var e1 := uu.cross(e2)
		var i := k if facing > 0.0 else 1 - k
		var out := Vector3(1.0 if i == 0 else -1.0, 1.0, 1.0)
		var cq := (Bq * qc).normalized()
		var size := lerpf(0.145, 0.195, long) * (1.04 + 0.12 * s3) * lerpf(1.0, 1.45, grab_w) * (smoothstep(-0.14, 0.08, late) if sim.vert_air else smoothstep(-0.06, 0.20, late))
		var pv := TAU * turns * (1.0 + 0.12 * s2 * minf(1.0, 0.5 / T)) / T * sg
		var ph: float = arm_ph[k]
		var vb: Vector3 = arm_v[k]
		var x1 := vb.dot(cq * (e1 * out)) * signf(pv)
		var x2 := vb.dot(cq * (e2 * out)) * signf(pv)
		var lead_ := wrapf(atan2(-x1, x2) - ph, -PI, PI)
		# (it is hurried on to it or waits for it; it does not turn back, for then it goes against it all the way, nor stop)
		var way := pv
		pv += smoothstep(0.5, 2.0, Vector2(x1, x2).length()) * clampf(lead_ / 0.07, -16.0, 16.0)
		pv = maxf(pv * sg, 0.4 * absf(way)) * sg
		ph += pv * _dt
		arm_ph[k] = ph
		arm_own[k] = cq * ((e1 * -sin(ph) + e2 * 0.85 * cos(ph)) * size * pv * w * out)
		uu = (uu + (e1 * cos(ph) + e2 * 0.85 * sin(ph)) * size * w).normalized()
		ll = (ll + (e1 * cos(ph - 0.7) + e2 * sin(ph - 0.7)) * 0.6 * size * w).normalized()
		# (none behind his back, across to the other side)
		var over := 0.28 - uu.x
		if over > 0.0:
			uu.x += w * (over - 0.16 * (1.0 - exp(-over / 0.16)))
			uu = uu.normalized()
		# (and they are down when the ground is there)
		var low := smoothstep(0.24, 0.04, late) * w * (0.35 if sim.vert_air else 1.0)
		if low > 0.0:
			uu = uu.lerp(cq.inverse() * _no_higher(cq * (uu * out), -0.42 + 0.06 * float(arm_s[2 + k]), 0.14) * out, low).normalized()
		# the elbow
		var c := clampf(uu.dot(ll), -1.0, 1.0)
		var bend := acos(c)
		var want := bend + (0.14 * s2 - one * 0.16) * w
		var x := ELBOW_LO + (0.12 if sim.vert_air else 0.0) + 0.06 * s3 - one * 0.12 - want
		want += 0.5 * (x + sqrt(x * x + 0.04)) * w
		# (bent and let out again by turns, at another pace than it goes round)
		want += 0.18 * sin(TAU * (turns * 1.35 * u + 0.5 * s3) + float(k) * 2.2) * w
		# (tracked: nine in ten are under 100 degrees; no hand is up beside his ear)
		want = clampf(want if want < 1.15 else 1.15 + 0.38 * (1.0 - exp(-(want - 1.15) / 0.38)), 0.05, 1.60)
		var perp := ll - uu * c
		var pref := Vector3(0.30, 0.10 + 0.30 * s2, 0.90)
		pref -= uu * pref.dot(uu)
		perp += pref.normalized() * 0.30 * smoothstep(1.1, 0.4, bend)
		# (tracked: forearms hang, 13 to 39 degrees under the level in the middle, lower than the upper arms; an elbow bent across the level is a robot's)
		perp += (uu * own.dot(uu) - own) * FOREARMS_HANG * w * (0.5 if sim.vert_air else 1.0) * (1.0 - maxf(grab_w, fold_w))
		# (an elbow is bent and turned over as fast as muscles do it)
		if arm_pp[k] != Vector3.ZERO:
			var q: Vector3 = arm_pp[k]
			q -= uu * q.dot(uu)
			var ke := 1.0 - exp(-_dt / lerpf(1e-3, 0.055, w))
			want = lerpf(arm_el[k], want, ke)
			perp = q.normalized().lerp(perp.normalized(), ke)
			perp -= uu * perp.dot(uu)
		if perp.length() > 0.02:
			perp = perp.normalized()
			arm_pp[k] = perp
			arm_el[k] = want
			ll = (uu * cos(want) + perp * sin(want)).normalized()
		tp.ua[k] = uu
		tp.la[k] = ll
	# (what they are apart the two circles do not take back)
	var both := float(ws[0]) * float(ws[1]) * smoothstep(0.10, 0.24, a)
	if both > 0.01:
		var off := (tp.ua[0] as Vector3) - (tp.ua[1] as Vector3)
		var l := off.length()
		var short := APART_LEAST - l
		short = 0.5 * (short + sqrt(short * short + 0.01)) * both
		var way := (off + arm_d * 0.12).normalized()
		tp.ua[0] = ((tp.ua[0] as Vector3) + way * 0.5 * short).normalized()
		tp.ua[1] = ((tp.ua[1] as Vector3) - way * 0.5 * short).normalized()


func _turn_arms(tp: Pose, at: Array, uas: Array, las: Array, p: float, k: float) -> void:
	# (the arm on the side he turns to is the one behind him)
	var lead := 1 if (sim.spin_v > 0.0) == (facing > 0.0) else 0
	for b in 2:
		var arm := lead if b == 0 else 1 - lead
		tp.ua[arm] = (tp.ua[arm] as Vector3).lerp(_path(uas[b], at[b], p).normalized(), k).normalized()
		tp.la[arm] = (tp.la[arm] as Vector3).lerp(_path(las[b], at[b], p).normalized(), k).normalized()


# a whole turn on the flat, in the 0.6 s of a jump: thrown round, in to the body, out again to stop
const WHIP_T := [[0.0, 0.34, 0.66, 1.0], [0.0, 0.30, 0.60, 1.0]]
const WHIP_UA := [
	[Vector3(0.86, -0.10, -0.46), Vector3(0.66, -0.66, 0.24), Vector3(0.70, -0.62, -0.26), Vector3(0.88, -0.34, 0.10)],
	[Vector3(0.76, -0.05, 0.62), Vector3(0.44, -0.62, 0.62), Vector3(0.56, -0.68, 0.36), Vector3(0.86, -0.36, 0.20)]]
const WHIP_LA := [
	[Vector3(0.66, 0.02, 0.60), Vector3(-0.28, 0.02, 0.92), Vector3(0.34, -0.06, 0.86), Vector3(0.64, -0.20, 0.72)],
	[Vector3(0.36, 0.20, 0.86), Vector3(-0.44, 0.06, 0.84), Vector3(-0.06, -0.12, 0.94), Vector3(0.58, -0.24, 0.76)]]
const TURN_T := [[0.0, 0.17, 0.36, 0.60, 0.83, 1.0], [0.0, 0.12, 0.28, 0.50, 0.72, 1.0]]
const TURN_UA := [
	[Vector3(0.86, 0.02, -0.48), Vector3(0.58, -0.52, 0.50), Vector3(0.44, -0.86, 0.10), Vector3(0.66, -0.52, -0.48), Vector3(0.90, -0.12, -0.36), Vector3(0.88, -0.36, 0.12)],
	[Vector3(0.70, 0.10, 0.68), Vector3(0.34, -0.50, 0.78), Vector3(0.50, -0.82, 0.22), Vector3(0.62, -0.66, -0.36), Vector3(0.66, -0.44, 0.56), Vector3(0.86, -0.36, 0.20)]]
const TURN_LA := [
	[Vector3(0.60, 0.20, 0.62), Vector3(-0.46, 0.10, 0.86), Vector3(0.42, -0.80, 0.42), Vector3(0.62, -0.05, 0.55), Vector3(0.92, 0.10, 0.02), Vector3(0.62, -0.16, 0.74)],
	[Vector3(0.20, 0.42, 0.86), Vector3(-0.62, 0.14, 0.74), Vector3(0.30, -0.92, 0.25), Vector3(0.45, -0.15, 0.70), Vector3(0.50, -0.30, 0.81), Vector3(0.58, -0.20, 0.76)]]


## A board that is held is worked: pulled in, pushed out, shown, brought back, and no two parts of him come to a stop together: the trunk
## is ahead of the legs, the free arm goes right round, up with the pull, back behind him, down and forward for the landing.
## [hips (m), chest turned, leant and arched (degrees), where the board goes (m, -z to the nose), its pitch, yaw, roll (degrees, + roll
## lifts the toe edge)] at the most
const TWEAK_MORE := 0.28
const TWEAK := {
	"indy": [Vector3(-0.06, 0.12, 0.11), -28.0, -20.0, -12.0, Vector3(0.00, 0.0, -0.10), Vector3(-36, -40, 22)],
	"melon": [Vector3(-0.07, 0.11, 0.10), 30.0, 20.0, -12.0, Vector3(0.02, 0.0, -0.09), Vector3(-34, 34, -26)],
	"mute": [Vector3(-0.06, 0.09, 0.08), 26.0, 15.0, -12.0, Vector3(0.00, 0.0, -0.08), Vector3(-24, 44, 24)],
	"stale": [Vector3(-0.03, 0.09, -0.09), -14.0, -11.0, -14.0, Vector3(0.02, 0.0, 0.08), Vector3(28, -34, -22)],
	"nose": [Vector3(0.00, 0.10, 0.11), 20.0, 15.0, -10.0, Vector3(0.00, 0.0, -0.07), Vector3(28, 10, 14)],
	"tail": [Vector3(0.02, 0.12, -0.11), -26.0, -18.0, -12.0, Vector3(0.00, 0.0, 0.08), Vector3(-30, -20, 16)],
	"method": [Vector3(0.07, 0.14, 0.02), 28.0, 20.0, -16.0, Vector3(-0.05, 0.0, 0.02), Vector3(-16, 36, -32)],
	"crail": [Vector3(-0.05, 0.09, 0.08), 22.0, -15.0, -10.0, Vector3(0.00, 0.0, -0.06), Vector3(24, -28, 14)],
	"lien": [Vector3(0.05, 0.13, 0.12), 30.0, 26.0, -15.0, Vector3(0.04, 0.0, -0.09), Vector3(26, 42, -26)],
}
const FREE_T := [0.0, 0.17, 0.35, 0.53, 0.70, 0.86, 1.0]
# the front arm, when the back hand has the board; the back arm, when the front one has it (an arm thrown out is straight, one that passes
# him is bent)
const FREE_UA := [
	[Vector3(0.74, -0.25, 0.60), Vector3(0.94, 0.16, 0.06), Vector3(0.74, 0.20, -0.62), Vector3(0.62, -0.50, -0.58), Vector3(0.74, -0.62, 0.02), Vector3(0.72, -0.36, 0.58), Vector3(0.84, -0.28, 0.42)],
	[Vector3(0.80, -0.30, -0.30), Vector3(0.94, 0.14, -0.04), Vector3(0.70, 0.22, 0.64), Vector3(0.46, -0.62, 0.62), Vector3(0.36, -0.90, -0.20), Vector3(0.64, -0.42, -0.58), Vector3(0.86, -0.34, -0.12)]]
const FREE_LA := [
	[Vector3(0.40, 0.10, 0.90), Vector3(0.62, 0.36, 0.64), Vector3(0.84, 0.16, -0.40), Vector3(0.46, -0.72, 0.40), Vector3(-0.10, -0.34, 0.93), Vector3(0.62, 0.10, 0.72), Vector3(0.66, -0.15, 0.70)],
	[Vector3(0.70, 0.00, 0.45), Vector3(0.70, 0.36, 0.52), Vector3(0.44, 0.30, 0.80), Vector3(-0.30, -0.45, 0.80), Vector3(0.22, -0.62, 0.50), Vector3(0.60, 0.15, 0.45), Vector3(0.76, -0.25, 0.45)]]


## How far it is shown, `late` of the hold later.
func _tweak_w(late := 0.0) -> float:
	if grab_w < 0.02:
		return 0.0
	var q := hold_q - late
	return grab_w * _there_and_back(q, 0.12, 0.55, 0.95) * _hold_w() * _more()


## An air that lasts over a second and is not one over a wall (off a wall and out over the deck, down into a pool) is worked more: what is made for half a second was a pose carried through the air.
func _more() -> float:
	return 1.0 + TWEAK_MORE * smoothstep(0.95, 1.35, sim.air_t + maxf(sim.land_t, 0.0)) * (1.0 - big.w)


## Up from `a` to `b` and down again to `c`: round where it starts and ends, and hardly at the top, where nothing is to come to rest.
static func _there_and_back(q: float, a: float, b: float, c: float) -> float:
	var x := clampf((q - a) / (b - a), 0.0, 1.0) if q < b else clampf((c - q) / (c - b), 0.0, 1.0)
	return lerpf(x * x * (2.0 - x), x * x * (3.0 - 2.0 * x), 0.4)


## A board only just touched is not worked.
func _hold_w() -> float:
	return smoothstep(0.20, 0.50, grab_len + maxf(sim.land_t - 0.41, 0.0))


func _tweak(tp: Pose) -> void:
	var tw: Array = TWEAK.get(grab_pose.trim_prefix("grab_"), [])
	if tw.is_empty():
		return
	var k := _tweak_w(-0.02)
	var q := hold_q
	var all := grab_w * _hold_w()
	# in, out (the trunk before the legs), in again; no two of him turn back at once
	var more := _more()
	var pull := sin(clampf(q / 0.36, 0.0, 1.0) * PI) * all * more
	var bone := sin(clampf((q - 0.40) / 0.22, 0.0, 1.0) * PI) * all * more          # (and between the two he stretches it out as far as it goes)
	var back := sin(clampf((q - 0.58) / 0.34, 0.0, 1.0) * PI) * all * more
	var kc := all * more * _there_and_back(q, 0.02, 0.48, 0.80)
	var kb := all * _there_and_back(q, 0.64, 0.92, 1.0)
	var oh: Vector3 = tw[0]
	tp.hips += Vector3(oh.x * k, oh.y * _tweak_w(-0.06) - 0.07 * pull + 0.05 * bone - 0.055 * back + 0.07 * all * smoothstep(0.76, 1.0, q), oh.z * _tweak_w(0.06))
	var turn := float(tw[1]) * (1.3 * all * more * _there_and_back(q, 0.16, 0.64, 1.0) - 0.45 * pull)
	tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(turn)) * tp.q_chest * Quaternion(Vector3.BACK, deg_to_rad(float(tw[2]) * (kc - 0.30 * kb))) * Quaternion(Vector3.RIGHT, deg_to_rad(float(tw[3]) * kc + 9.0 * pull - 12.0 * bone + 14.0 * kb))
	tp.q_hips = Quaternion(Vector3.UP, deg_to_rad(float(tw[1]) * 0.6 * k)) * tp.q_hips * Quaternion(Vector3.RIGHT, deg_to_rad(0.5 * float(tw[3]) * k + 5.0 * kb))
	# (the arm goes by what is up and not by a chest that lies over towards the hand)
	var fa := 1 if grab_side == 0 else 0
	var u := _path(FREE_UA[fa], FREE_T, q)
	var l := _path(FREE_LA[fa], FREE_T, q)
	if grab_pose == "grab_lien":
		# (the hand behind him stays out at the height of his shoulder: held up beside his head it was a post)
		u = (u + Vector3(0.10, -0.26, -0.05)).normalized()
		l = (l + Vector3(0.20, -0.50, 0.05)).normalized()
	# (in a long air it goes about, up and down and out)
	var about := 0.14 * all * smoothstep(0.9, 1.6, sim.air_t + maxf(sim.land_t, 0.0))
	if about > 0.001:
		u = (u + Vector3(0.0, 0.9 * SW.wander(t, 0.62, 97), 0.9 * SW.wander(t, 0.55, 98)) * about).normalized()
		l = (l + Vector3(0.0, 1.1 * SW.wander(t - 0.08, 0.62, 97), 1.1 * SW.wander(t - 0.08, 0.55, 99)) * about).normalized()
	tp.ua[fa] = (tp.ua[fa] as Vector3).lerp(_level(tp.q_chest, u, fa), 0.94 * all).normalized()
	tp.la[fa] = (tp.la[fa] as Vector3).lerp(_level(tp.q_chest, l, fa), 0.94 * all).normalized()
	_alive(tp, 1.2 * all)


## A direction told as [out, up, forward] of one who stands upright, for an arm on a chest that does not: pose space.
func _level(chest: Quaternion, d: Vector3, arm: int) -> Vector3:
	var up := Bq.inverse() * Vector3.UP
	up.x *= facing
	var z := chest * Vector3.BACK
	z -= up * z.dot(up)
	var sg := 1.0 if arm == 0 else -1.0
	if z.length() < 0.15:
		return d.normalized()
	z = z.normalized()
	var v := chest.inverse() * (up.cross(z) * (d.x * sg) + up * d.y + z * d.z)
	return Vector3(v.x * sg, v.y, v.z).normalized()


## How far the hand is on its way to the board or back from it. Goes on after a landing: an arm is not put away at once.
func _grab_step(dt: float) -> void:
	var gw := 1.0 if sim.state == SkaterSim.S.AIR and sim.grab_id != "" else 0.0
	# (in an air that lasts he has it until just before the wheels, whatever the thumb does)
	var bw := big.len_w if sim.vert_air and sim.state == SkaterSim.S.AIR else 0.0
	var kept := gw == 0.0 and bw > 0.5 and grab_len > 0.10 and not grab_off and sim.land_known and sim.land_t > big.hold_to and sim.flip_id == ""
	grab_kept = kept
	if kept:
		gw = 1.0
	if gw == 0.0:
		grab_off = false
	elif sim.land_known and sim.land_t < lerpf(clampf(0.36 * (sim.air_t + sim.land_t), 0.16, 0.43), big.hold_to, bw):
		# nobody lands with a hand on the board
		grab_off = true
	if grab_off:
		gw = 0.0
	grab_len = grab_len + dt if gw > 0.0 else (grab_len if grab_w > 0.02 else 0.0)
	# how far through the hold he is, 0 to 1: let go of early, what is left of it goes by quickly, but it goes by
	var left := maxf(sim.land_t - lerpf(0.41, big.hold_to, bw), 0.0) if gw > 0.0 else 0.0
	hold_q = move_toward(hold_q, clampf(grab_len / maxf(grab_len + left, 0.30), 0.0, 1.0), 4.0 * dt) if grab_len > 0.0 else 0.0
	# quick to the board, unhurried back from it
	# (right across him: before the knees are in its way. Later it had to get round them, and jumped)
	var far_ := 0.92 if sim.grab_id == "crail" else 1.0
	grab_goal = lerpf(grab_goal, gw, 1.0 - exp(-dt / (lerpf(0.060 * far_, 0.090, bw) if gw > 0.0 else (lerpf(0.050, 0.036, bw) if grab_off else 0.085))))
	fold_w = lerpf(fold_w, gw, 1.0 - exp(-dt / (lerpf(0.035, lerpf(0.16, 0.060, smoothstep(0.0, 0.06, grab_len)), bw) if gw > 0.0 else (lerpf(0.050, 0.040, bw) if grab_off else 0.085))))
	var gr := spring_f(grab_w, grab_v, grab_goal, lerpf(0.048 * far_, 0.080, bw) if gw > 0.0 else (lerpf(0.052, 0.040, bw) if grab_off else 0.070), dt)
	grab_w = clampf(gr[0], 0.0, 1.0)
	grab_v = gr[1]
	if bw > 0.5 and gw > 0.0:
		# (in an air that lasts: the way a hand goes to a place, off slowly and slowly in; the trunk is on its way before it)
		var by := SW.reach(grab_len / big.arrive)
		if by > grab_w or grab_len > big.arrive:
			grab_v = (maxf(by, grab_w) - grab_w) / maxf(dt, 1e-4)
			grab_w = maxf(by, grab_w)
			grab_goal = maxf(grab_goal, grab_w)
		fold_w = maxf(fold_w, SW.reach(grab_len / (big.arrive * 0.85)))
	if gw > 0.0 and not kept and grab_was != sim.grab_id:
		_grab_target()
		grab_pose = "grab_" + sim.grab_id
		grab_hand = (0 if facing > 0.0 else 1) if grab_side == 0 else (1 if facing > 0.0 else 0)
	if not kept:
		grab_was = sim.grab_id if gw > 0.0 else ""


func _grab_target() -> void:
	var m := facing
	match sim.grab_id:
		"indy":
			grab_side = 1
			grab_point = Vector3(0.115 * m, DECK - 0.005, 0.02)
		"melon":
			grab_side = 0
			grab_point = Vector3(-0.115 * m, DECK - 0.005, -0.04)
		"mute":
			grab_side = 0
			grab_point = Vector3(0.115 * m, DECK - 0.005, -0.03)
		"stale":
			grab_side = 1
			grab_point = Vector3(-0.115 * m, DECK - 0.005, 0.08)
		"nose":
			grab_side = 0
			grab_point = Vector3(0.0, DECK + 0.03, -0.405)
		"tail":
			grab_side = 1
			grab_point = Vector3(0.0, DECK + 0.03, 0.405)
		"method":
			grab_side = 0
			grab_point = Vector3(-0.115 * m, DECK - 0.005, -0.12)
		"crail":
			grab_side = 1
			grab_point = Vector3(0.06 * m, DECK + 0.03, -0.39)
		"lien":
			grab_side = 0
			grab_point = Vector3(-0.108 * m, DECK, -0.27)


func _board_air() -> Vector3:
	var u := _air_u()
	var out := Vector3.ZERO
	var sgn := -1.0 if sim.pop_nose else 1.0
	if sim.takeoff_kind == "pop" and not sim.vert_air:
		# the tail stays down while the nose comes up, so the back leg can straighten against the ground
		var mx := lerpf(34.0, 51.0, sim.pop_pow)
		var up_t := 0.085
		var a := sim.air_t
		var pitch := 0.0
		if a < up_t:
			pitch = lerpf(0.0 if grind_pop else POP_PITCH, mx, smoothstep(0.0, up_t, a))
		else:
			pitch = mx * (1.0 - smoothstep(0.0, 1.0, clampf((a - up_t) / maxf(0.27 * (sim.air_t + sim.land_t), 0.10), 0.0, 1.0)))
			# (not the same nose-low tilt in all of them: three judges of the flips)
			pitch -= (lerpf(12.0, 4.0, SW.h(air_n, 241)) if flew < 0.5 else lerpf(8.0, -7.0, SW.h(cl_n, 75))) * smoothstep(0.36, 0.56, u) * (1.0 - smoothstep(0.72, 0.97, u))
		out.x = pitch * sgn
	elif sim.vert_air:
		# above a wall the front foot comes up first and goes down first
		var T := sim.air_t + maxf(sim.land_t, 0.0)
		out.x = (11.0 * smoothstep(0.10, 0.34, u) * (1.0 - smoothstep(0.34, 0.60, u)) - 9.0 * smoothstep(0.52, 0.76, u) * (1.0 - smoothstep(0.80, 0.97, u))) * smoothstep(0.8, 1.3, T) * (1.0 - grab_w) * (1.0 - 0.5 * big.w)
	else:
		out.x = -5.0 * smoothstep(0.1, 0.4, u) * (1.0 - smoothstep(0.7, 0.96, u))
	if sim.flip_id != "":
		out.x = lerpf(out.x, 9.0 * (1.0 - sim.flip_phase), smoothstep(0.0, 0.35, sim.flip_phase))
	else:
		# caught: what the flight asks of it comes back as the feet take it, not in a frame
		out.x *= 1.0 - flip_w
	# on to an edge with both trucks the front one is there first, the nose a little down ("front truck first", three judges of round 6's pairs)
	if not guess.is_empty() and String(guess.type) == "5050" and grab_w < 0.2:
		out.x -= sgn * NOSE_FIRST * smoothstep(0.16, 0.05, float(guess.t)) * smoothstep(0.10, 0.22, sim.air_t)
	# an edge is coming and he means to go across it: the legs bring the board round while it is still in the air, over the whole
	# of the way down and not in the last tenth of a second
	if not guess.is_empty():
		var over := clampf(0.72 * (sim.air_t + float(guess.t)) - 0.04, 0.20, 0.42)
		out.y = _yaw_of(guess.type, float(guess.side)) * smoothstep(over, 0.0, float(guess.t) - 0.045)
	# the end he holds comes up to his hand, the leg at the other end straightens
	var gw_ := grab_w * (1.0 - big.w)
	match grab_pose:
		"grab_tail":
			out.x -= 20.0 * gw_
		"grab_nose", "grab_crail":
			out.x += 20.0 * gw_
		"grab_lien":
			out.x += 10.0 * gw_
			out.z += 14.0 * gw_ * -facing
		"grab_method":
			out.z += 26.0 * gw_ * -facing
		# ... and the edge he holds is pulled up
		"grab_indy", "grab_mute":
			out.z += 17.0 * gw_ * facing
		"grab_melon", "grab_stale":
			out.z += 17.0 * gw_ * -facing
	var tw: Array = TWEAK.get(grab_pose.trim_prefix("grab_"), [])
	if not tw.is_empty() and gw_ > 0.02:
		var by: Vector3 = tw[5]
		out += Vector3(by.x * _tweak_w(0.05), by.y * facing * _tweak_w(0.12), by.z * facing * _tweak_w(-0.10)) * (1.0 - big.w)
	return out


func _board_air_off(dt: float) -> float:
	pop_off = maxf(0.0, pop_off - dt * 1.25)
	return pop_off


## He settles on it first (games 0.31 s, people's lowest point 0.14 s after the lock), moving a little, and works for his balance from there on more and more: from 0.8 s on an edge (or on two
## wheels) it is what it was, and it never stands still. (Before 011f4241, Nov 27, the body on an edge was a statue that was measured as settled in 0.40 s; since then it worked at full width from the
## first picture on and was settled after 0.62 s on the mean, measured as Nov 25 was, game/tests/measure_ours.gd.)
var corner_h := 0.0
const LOCK_SINK := 0.085               # m, how far he sinks into a lock
const SINKS := {"lip": 0.25, "board": 0.6, "tailslide": 0.6, "noseslide": 0.6}      # (across an edge the knees have enough to do: t43)
const SETTLE_TURN := 1.0               # how much more than elsewhere a trunk may be turned on to an edge
const GETS_ON := 1.26                  # how much faster than the footage he goes from the touch to what he holds
const QUIET := 0.45                    # of the working width, until ...
const LEGS_QUIET := {"board": 0.80, "lip": 0.76, "tailslide": 0.86, "smith": 0.63}      # (the knees that go across an edge are at it all the while: t80)
const QUIET_TO := 0.82                 # ... so many seconds after the contact (s), ...
const WORKS_AT := 1.35                 # ... and all of it from here on

static func _works(since: float, quiet := QUIET, most := 1.0) -> float:
	return lerpf(quiet, most, smoothstep(QUIET_TO, WORKS_AT, since))


func _pose_grind(tp: Pose, dt: float) -> void:
	tp.take(P("grind"))
	var yaw := _grind_yaw()
	var across: bool = sim.grind_type in ["board", "lip", "noseslide", "tailslide"]
	# every grind has a stance of its own, over the truck that is on the edge
	var own: Pose = poses.get("edge_" + sim.grind_type, P("grind"))
	tp.mix(own, 1.0, true)
	var list: Array = GRIND_BODY.get(sim.grind_type, GRIND_BODY["5050"])
	if across:
		# across it he faces the way he slides, or has his back to it
		list = ["s_board" if yaw * facing > 0.0 else "s_tail"]
		if sim.grind_type == "noseslide" and yaw * facing > 0.0:
			list = ["s_nose"]
	var want: String = list[gb_n % list.size()]
	if want != gb:
		gb_prev = gb
		gb_prev_t = gb_t
		gb_x = 1.0 if gb != "" else 0.0
		gb = want
		gb_t = (clips[gb] as MotionClip).ev("lock")
	var c: MotionClip = clips[gb]
	var going := gb_t < c.ev("hold")
	gb_t = minf(gb_t + GETS_ON * dt, maxf(c.ev("hold"), gb_t))
	# the filmed body as he gets on; standing there he is half of it and half his own, for one piece of film is not ten grinds
	var film := lerpf(0.85, 0.50, smoothstep(0.08, 0.31, sim.grind_t))
	if gb_x > 0.01 and gb_prev != "":
		_grind_clip(tp, gb_prev, gb_prev_t, 0.0, film, dt)
		gb_x *= exp(-dt / 0.085)
	else:
		gb_x = 0.0
	# once it stands it is not a statue: it goes to and fro in its footage, with what the balance asks of it
	var works := _works(sim.grind_t)
	# (round a corner he holds himself: his shoulders do not work against what carries him)
	if sim.grind_t < 0.04:
		corner_h = 0.0
	corner_h = maxf(corner_h * exp(-dt / 0.55), smoothstep(0.02, 0.12, look.length()) if bend_was else 0.0)
	var holds := 1.0 - 0.82 * corner_h
	var live := clampf(gb_t + 0.07 * SW.wander(t, 0.8, 22) * smoothstep(0.2, 0.6, sim.grind_t) * works + 0.06 * sim.bal, c.ev("lock"), c.ev("end"))
	_grind_clip(tp, gb, live, GETS_ON if going else 0.0, film * (1.0 - gb_x), dt)
	# low as he gets on (somebody was filmed sitting on his heels: the legs give by themselves, and that is enough), and nobody stays down
	tp.hips.y = maxf(tp.hips.y, own.hips.y - lerpf(0.16, 0.06, smoothstep(0.15, 0.48, sim.grind_t)))
	var along := Vector3.BACK * (signf(yaw * facing) * facing) if across else Vector3.RIGHT * facing
	# (up a slope it is work: he is lower and over it, hips and knees go at it half as much again, the slower he gets the more. "Uphill grind, mannequin stance", three judges)
	var v_ := sim.vel.length()
	climb_w = lerpf(climb_w, smoothstep(0.10, 0.36, sim.vel.y / maxf(v_, 0.5)) * smoothstep(0.35, 0.8, sim.grind_t) * lerpf(1.0, 0.6, smoothstep(3.0, 7.0, v_)), 1.0 - exp(-dt / 0.15))
	_fight(tp, (1.0 + 0.55 * climb_w) * (1.5 if sim.grind_type == "crook" else 1.4) * smoothstep(0.04, 0.24, sim.grind_t) * _works(sim.grind_t, 0.50, {"crook": 1.22, "nose": 1.0}.get(sim.grind_type, 1.14)) * holds, along, true)
	# (and on a lipslide he does not come up to stand on it)
	if sim.grind_type == "lip":
		tp.hips.y -= 0.050 * smoothstep(0.40, 0.80, sim.grind_t) * (1.0 - w_load)
	# his arms are for the balance: told level, not to the trunk, which lies over; and never still
	var arms: Array = EDGE_ARMS.get(sim.grind_type, EDGE_ARMS["5050"])
	var aw := lerpf(0.25, 0.94, smoothstep(0.03, 0.17, sim.grind_t))
	var swing := smoothstep(0.02, 0.22, sim.grind_t)
	_cb.take(tp)
	var lost_w := smoothstep(QUIET_TO, WORKS_AT, sim.grind_t) * holds
	_edge_arms_at(_cb, t + _dt, aw, swing, arms, bal_s, along, works * lerpf(1.0, holds, 0.7), lost_w)
	_edge_arms_at(tp, t, aw, swing, arms, bal_s, along, works * lerpf(1.0, holds, 0.7), lost_w)
	_goes_on(tp, _cb)
	# (and as he loads to jump off, or where the edge ends, it has come to an end by itself)
	tp.hips += Vector3(0.035 * SW.wander(t, 0.62, 171), -0.050 + 0.048 * SW.at_work(t, 0.50, 172), -0.020 + 0.034 * SW.at_work(t - 0.10, 0.50, 172)) * climb_w
	tp.q_chest = tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad((6.0 + 11.0 * SW.at_work(t - 0.06, 0.50, 172)) * climb_w)) * Quaternion(Vector3.BACK, deg_to_rad(8.0 * SW.wander(t, 0.48, 173) * climb_w))
	_legs_work(tp, (1.0 + 0.6 * climb_w) * smoothstep(0.08, 0.30, sim.grind_t) * _works(sim.grind_t, LEGS_QUIET.get(sim.grind_type, 0.58)) * (1.0 - w_load) * smoothstep(0.03, 0.26, lie.ahead() / maxf(absf(sim.grind_v), 1.0)))
	# (its end is seen coming: he gathers for it and pushes himself off as the board comes to it, the nose up; "drifts off the end without a real pop out", judges)
	var left := lie.ahead() / maxf(absf(sim.grind_v), 1.5)
	var off_it := (1.0 - w_load) * smoothstep(0.25, 0.45, sim.grind_t)
	var gather := off_it * smoothstep(0.30, 0.13, left) * smoothstep(0.0, 0.10, left)
	var push_off := off_it * smoothstep(0.085, 0.0, left)
	tp.hips.y += -0.075 * gather + 0.060 * push_off
	tp.q_chest = tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(9.0 * gather - 7.0 * push_off))
	for i in 2:
		tp.ua[i] = ((tp.ua[i] as Vector3) + Vector3(0.0, -0.30, -0.36) * gather + Vector3(0.16, 0.46, 0.22) * push_off).normalized()
		tp.la[i] = ((tp.la[i] as Vector3) + Vector3(0.0, -0.20, -0.30) * gather + Vector3(0.16, 0.50, 0.16) * push_off).normalized()
	# (a kink in the edge: where it goes down under him the legs let it go and where it comes up again they give, as deep as it is steep and no sooner than they see it)
	tp.hips.y += _kink(dt)
	# the board is across the edge: the body it was filmed with stands on it, twist and all
	if absf(yaw) > 4.0:
		var q := Quaternion(Vector3.UP, deg_to_rad(yaw * facing))
		tp.q_hips = q * tp.q_hips
		tp.q_chest = q * tp.q_chest
		tp.hips = q * tp.hips
	# (the lock is seen: he sinks into it for an eighth of a second and comes up again as it slides. "Knees fold and rise as it slides ... the lock is not shown", three judges of round 6's pairs)
	var sink_ := smoothstep(0.0, 0.125, sim.grind_t) * (1.0 - smoothstep(0.14, 0.36, sim.grind_t)) * (1.0 - w_load) * (0.0 if sim.stall else 1.0)
	tp.hips.y -= LOCK_SINK * float(SINKS.get(sim.grind_type, 1.0)) * lerpf(0.66, 1.10, SW.h(gb_n, 311)) * sink_
	tp.hips.x += 0.030 * (SW.h(gb_n, 312) - 0.5) * 2.0 * sink_
	tp.q_chest = tp.q_chest * Quaternion(Vector3.BACK, deg_to_rad(9.0 * (SW.h(gb_n, 313) - 0.5) * sink_))
	tp.q_chest = tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(4.0 * sink_))
	# (and no two are stood alike: "the same crouch-and-arms pose on the ledge again and again", a judge of round 6's pairs)
	var alike := smoothstep(0.06, 0.36, sim.grind_t) * (1.0 - w_load) if not (sim.grind_type in ["lip", "nose"]) else 0.0
	tp.hips += Vector3(0.020 * (SW.h(gb_n, 321) - 0.5), 0.0, 0.026 * (SW.h(gb_n, 323) - 0.5)) * alike
	tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(14.0 * (SW.h(gb_n, 324) - 0.5) * alike)) * tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(9.0 * (SW.h(gb_n, 325) - 0.5) * alike)) * Quaternion(Vector3.BACK, deg_to_rad(9.0 * (SW.h(gb_n, 326) - 0.5) * alike))
	# (an edge that bends is leaned into on bent knees)
	tp.hips.y -= 0.050 * bend_w
	# balance shows in the body, not only in a meter
	tp.hips.x += sim.bal * 0.05 * facing * lerpf(1.0, 0.5 + 0.5 * SW.wander(t, 0.95, 77), smoothstep(QUIET_TO, WORKS_AT, sim.grind_t))


## How high the hips are kept over the board where the line of an edge bends up or down: the body goes on as it was, the board goes with the edge (m; critic of round 2:
## "on the kinked rail he goes over every kink without a knee").
var kink_y := 0.0
var kink_v := 0.0

func _kink(dt: float) -> float:
	var want := 0.0
	if sim.state == SkaterSim.S.GRIND and sim.grind_poly >= 0 and absf(sim.grind_v) > 1.0:
		var P := sim.edges.polys[sim.grind_poly]
		if P.pts.size() > 2:
			var at := func(x: float) -> float:
				x = fposmod(x, P.length) if P.closed else clampf(x, 0.001, P.length - 0.001)
				return (sim.edges.at(sim.grind_poly, x)[1] as Vector3).y * sim.grind_dir
			var v := absf(sim.grind_v)
			var before := 0.0
			var after := 0.0
			for k in 3:
				before += at.call(sim.grind_s + sim.grind_dir * v * lerpf(-0.10, 0.02, k / 2.0)) / 3.0
				after += at.call(sim.grind_s + sim.grind_dir * v * lerpf(0.05, 0.22, k / 2.0)) / 3.0
			var diff := clampf(after - before, -0.6, 0.6)
			want = (-0.62 * maxf(diff, 0.0) - 0.20 * minf(diff, 0.0)) * smoothstep(1.5, 4.0, v)
	var r := spring_f(kink_y, kink_v, want, 0.050, dt)
	kink_y = r[0]
	kink_v = r[1]
	return kink_y


## His arms on an edge, each grind its own: front upper arm, front forearm, back upper arm, back forearm, each [which way (degrees from straight out to his
## side towards the front of his chest), how far over the level]. Tracked people have them half a metre over their hips (tools/anim/arms_on_edges.py: ten short cuts); Ryan, who played it,
## does not want him about with his arms in the air (Nov 27): they are low, at the waist, and at work. Which way each of them is stays what it was.
const EDGE_ARMS := {
	"5050": [[20, -48], [80, -27], [-5, -50], [60, -29]], "50": [[10, -46], [75, -24], [-20, -52], [55, -42]], "nose": [[10, -48], [70, -20], [-12, -74], [55, -40]],
	"crook": [[38, -51], [99, -21], [-25, -52], [50, -13]], "smith": [[22, -38], [58, -12], [-20, -50], [44, -36]], "feeble": [[-14, -56], [50, -40], [10, -40], [66, -16]],
	"board": [[20, -43], [80, -16], [5, -47], [60, -35]], "lip": [[20, -44], [80, -20], [0, -50], [50, -28]], "noseslide": [[42, -56], [98, -42], [-18, -44], [40, -24]],
	"tailslide": [[25, -42], [80, -18], [5, -50], [65, -28]],
}

static func _told(way: float, over: float) -> Vector3:
	var w := deg_to_rad(way)
	var e := deg_to_rad(over)
	return Vector3(cos(e) * cos(w), sin(e), cos(e) * sin(w))


## One up and the other down, each besides on its own, the forearm a little after the upper arm; with what the balance asks for more of it.
## (`works`: the trunk and the upper arms settle; the forearms and the hands are at it all the while.)
static func _edge_arms_at(p: Pose, at: float, aw: float, swing: float, arms: Array, need: float, along: Vector3, works := 1.0, lost_w := 0.0) -> void:
	# (the hips are gone already, the shoulders answer, and the arms after them)
	var lost := SW.save(at - 0.05, SAVES, 61) * lost_w
	var late := SW.save(at - 0.11, SAVES, 61) * lost_w
	var lev := RiderRig._arc(Vector3.UP, p.q_chest.inverse() * Vector3.UP)
	var wild := swing * (0.90 + 0.50 * absf(need))
	# (the trunk works as well: he bows and straightens and goes over to one side and back, shoulders and arms with him; not round, that is the legs' own, and the two took each other's
	# turn away)
	var act := swing * works * (0.90 + 0.30 * absf(need))
	p.q_chest = p.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(act * lerpf(10.5 * SW.to_and_fro(at, 0.53, 25), 12.0 * SW.at_work(at, 0.52, 25, 0.42), lost_w) + 10.0 * lost.y)) * Quaternion(Vector3.BACK, deg_to_rad(act * lerpf(10.0 * SW.to_and_fro(at, 0.49, 24), 13.5 * SW.at_work(at, 0.46, 24, 0.40), lost_w) + 11.0 * lost.x))
	# (half of what the trunk does besides is taken out of them again: they are told under the sky)
	lev = lev.slerp(RiderRig._arc(Vector3.UP, p.q_chest.inverse() * Vector3.UP), 0.60 * lost_w)
	for i in 2:
		var sg := 1.0 if i == 0 else -1.0
		var out := Vector3(sg, 1.0, 1.0)
		var up: Array = arms[2 * i]
		var fore: Array = arms[2 * i + 1]
		var see := need * (0.5 + 0.5 * SW.wander(at, 1.25, 73 + i)) * along.z * sg * swing
		# (one swing to an arm, of its own pace, which is changed all the while, and of its own width: two swings added stood still where they met, for 0.4 s on a bar, t80; and the two of them in step were
		# a loop of 0.8 s, judges of the final pairs)
		var ph0 := TAU * at / (0.66 + 0.05 * i) + 0.9 * SW.wander(at, 1.2, 15) + (0.0 if i == 0 else PI + 0.8 * SW.wander(at, 1.0, 16))
		# (while he settles they are in step, against each other)
		var u := lerpf((0.95 + 0.17 * SW.wander(at, 0.9, 17 + 4 * i)) * sin(ph0), (1.12 - 0.14 * i) * SW.at_work(at, 0.335 + 0.03 * i, 101 + i, 0.40 - 0.10 * i), lost_w)
		var l := lerpf((0.95 + 0.17 * SW.wander(at, 0.9, 17 + 4 * i)) * sin(ph0 - 0.85), 1.12 * SW.at_work(at - 0.085, 0.335 + 0.03 * i, 101 + i, 0.40 - 0.10 * i), lost_w)
		# (where he has them goes about as well, slowly; and what was nearly lost throws them: the one it went to up, the other one down and back)
		var goes := SW.wander(at, 1.7, 63 + i) * wild * works * lost_w
		var flung := late.x * sg * (1.0 if along.x == 0.0 else 0.8) + 0.5 * late.z
		var over := float(up[1]) + (20.0 if i == 0 else 22.0) * wild * works * u + 12.0 * see + (4.5 if i == 0 else -3.0) * goes - (1.5 if i == 0 else (-6.0 if float(up[1]) < -70.0 else 8.0)) * lost_w + (17.0 if i == 0 else 8.0) * flung
		var top := float(fore[1]) + (60.0 if i == 0 else 74.0) * wild * l + 10.0 * wild * lost_w * SW.to_and_fro(at, 0.20 + 0.03 * i, 105 + i) + 15.0 * see + 17.0 * flung
		var way := float(up[0]) + 13.0 * wild * works * SW.wander(at, 0.44, 18 + i) - 16.0 * need * (0.5 + 0.5 * SW.wander(at, 1.05, 75 + i)) * along.x * swing + 15.0 * SW.wander(at, 2.1, 67 + i) * wild * works * lost_w - 14.0 * late.z
		var turn := float(fore[0]) - float(up[0]) + 40.0 * wild * lerpf(SW.to_and_fro(at - 0.04, 0.38 - 0.03 * i, 20 + i), SW.at_work(at - 0.04, 0.43 - 0.06 * i, 20 + i), lost_w)
		# (the elbow stays under the shoulder, the hand well under the chin: from the camera a forearm that comes up is one before his face; the forearm in front of the upper arm, or it would turn the hand over)
		var lid_ := -16.0 if i == 0 else -22.0 - 8.0 * lost_w
		over = over if over < lid_ - 16.0 else lid_ - 16.0 * exp(-(over - lid_ + 16.0) / 16.0)
		var most := 12.0 if i == 0 else 8.0
		top = top if top < most - 18.0 else most - 18.0 * exp(-(top - most + 18.0) / 18.0)
		turn = turn if turn > 45.0 else 20.0 + 25.0 * exp((turn - 45.0) / 25.0)
		p.ua[i] = (p.ua[i] as Vector3).lerp((lev * (_told(way, over) * out)) * out, aw).normalized()
		p.la[i] = (p.la[i] as Vector3).lerp((lev * (_told(minf(way + turn, 100.0 if i == 0 else 84.0), top) * out)) * out, aw).normalized()
		# (a trunk that lies over to an arm that is low is not in its way: it goes out from his side)
		p.ua[i] = Vector3(maxf((p.ua[i] as Vector3).x, 0.32 * aw), (p.ua[i] as Vector3).y, (p.ua[i] as Vector3).z).normalized()
		p.la[i] = Vector3(maxf((p.la[i] as Vector3).x, -0.10), (p.la[i] as Vector3).y, (p.la[i] as Vector3).z).normalized()


## Legs that stand on metal: they give and come up, the weight goes from the one to the other, the hips turn under the shoulders, each grind in its own
## way. [how far down and up (m), along the board from leg to leg (m), hips turned (deg), aside (m), about every so many seconds]
const GRIND_LEGS := {
	"5050": [0.056, 0.072, 10.0, 0.024, 0.38], "50": [0.078, 0.084, 9.0, 0.026, 0.38], "nose": [0.062, 0.076, 10.0, 0.024, 0.39],
	"crook": [0.062, 0.060, 14.0, 0.028, 0.36], "smith": [0.080, 0.076, 11.0, 0.028, 0.37], "feeble": [0.074, 0.072, 12.0, 0.028, 0.40],
	"board": [0.066, 0.034, 15.0, 0.036, 0.41], "lip": [0.064, 0.036, 15.0, 0.036, 0.39], "noseslide": [0.078, 0.054, 13.0, 0.030, 0.34], "tailslide": [0.064, 0.056, 13.0, 0.030, 0.39],
}

func _legs_work(tp: Pose, k: float) -> void:
	if k < 0.01:
		return
	var how: Array = GRIND_LEGS.get(sim.grind_type, GRIND_LEGS["5050"])
	# (round a corner of it the hips have enough to turn)
	var turns := 1.0 - 0.7 * smoothstep(0.04, 0.22, look.length())
	_cb.take(tp)
	var lost_w := k * turns
	_legs_at(_cb, t + _dt, sim.grind_t + _dt, gb_n, k, how, turns, lost_w)
	_legs_at(tp, t, sim.grind_t, gb_n, k, how, turns, lost_w)
	_goes_on(tp, _cb)


static func _legs_at(p: Pose, at: float, on: float, n: int, k: float, how: Array, turns := 1.0, lost_w := 0.0) -> void:
	var T: float = how[4]
	# (down as he gets on and up from there: it goes on with what the lock has done to his legs, not against it)
	var y := SW.to_and_fro((on / T + 2.0 * float(n % 50) + 1.0 - 17.0 * SW.h(41, 5)) * T, T, 41) * k
	# (and then at a pace of its own that is changed all the while: from the one to the other in no time, for between them they stand still)
	var own := smoothstep(0.75, 1.30, on)
	y = lerpf(y, (2.35 if float(how[1]) < 0.04 else 1.45) * (SW.at_work(at, T * 0.86, 45, 0.36) + (0.40 if float(how[1]) < 0.04 else 0.10) * SW.to_and_fro(at, 0.19, 47)) * k, smoothstep(0.88, 1.10, on))
	# (on a lipslide he is not stood up on a straight leg: lower, and up out of it only half as far as down into it. "Like a figure on a stand", the last critic of round 6)
	if float(how[1]) == 0.036:
		y = (y if y < 0.0 else 0.6 * y / (1.0 + 0.6 * y)) - 0.20 * own * k
	var z := lerpf(SW.to_and_fro(at, T * 0.86, 42), 1.15 * SW.at_work(at, T * 0.97, 42), own) * k
	var w := lerpf(SW.to_and_fro(at, T * 1.13, 43), SW.at_work(at, T * 1.65, 43), own) * k * turns
	var x := lerpf(SW.to_and_fro(at, T * 0.93, 44), 1.5 * SW.at_work(at, T * 1.35, 44), own) * k
	# (nearly lost: the hips are out to that side and the knees give, and come up again)
	var lost := SW.save(at, SAVES, 61) * lost_w * own
	p.hips += Vector3(float(how[3]) * x + 0.060 * lost.x, float(how[0]) * y - 0.062 * (lost.y if lost.y > 0.0 or float(how[1]) != 0.036 else 0.4 * lost.y) + (0.034 if float(how[2]) == 14.0 else 0.012) * own * k, float(how[1]) * z + 0.045 * lost.z)
	p.q_hips = Quaternion(Vector3.UP, deg_to_rad(float(how[2]) * w)) * p.q_hips
	# (and the shoulders against them)
	p.q_chest = Quaternion(Vector3.UP, deg_to_rad(-0.40 * float(how[2]) * w)) * p.q_chest


const SAVES := 1.55                    # s: about so often it is nearly lost on an edge (one time sooner, one time later)


## A tracked body on an edge.
func _grind_clip(tp: Pose, nm: String, ct: float, rate: float, w: float, dt: float) -> void:
	_clip(tp, nm, ct, rate, w, dt, 1.0, 0.20, 0.35)


## Board yaw against the edge in actual rider space (degrees, + = nose to the left).
func _grind_yaw() -> float:
	return _yaw_of(sim.grind_type, float(sim.grind_side))


## side +1: the edge's body is to the right.
static func _yaw_of(type: String, s: float) -> float:
	return LIE.yaw_of(type, s)


## What the board's pose is told against: the rider's frame, on an edge the edge itself. From the one to the other it stays where it is.
func _board_base(dt: float) -> void:
	var was: Transform3D = lie.base
	var moved := frame_pos - lie.frame.origin
	var v: Vector3 = lie.base_v
	var off := lie.on
	var flown: bool = lie.near
	var stood: bool = lie.stalled
	var pin: Vector3 = lie.pin
	if sim.state != SkaterSim.S.AIR and lift != 0.0:
		# (so high over its place it was drawn)
		b_off.y += lift * (1.0 - come)
		b_off_v.y += lift_v * (1.0 - come)
		lift = 0.0
		lift_v = 0.0
	if sim.state != SkaterSim.S.AIR and grab_pull != Vector3.ZERO:
		# (nor is it up at his hand any more)
		b_off += grab_pull
		b_off_v += grab_pull_v
		grab_pull = Vector3.ZERO
		grab_pull_v = Vector3.ZERO
	var w: Vector3 = lie.base_w
	var again: bool = lie.step(sim, Transform3D(frame_basis, frame_pos), frame_pos - sim.pos - sim.snap_off, dt)
	# off an edge, and down again before it has come round
	var down: bool = sim.state == SkaterSim.S.RIDE and lie.leaving() and not b_ran and Vector3(bp.x, wrapf(bp.y, -180.0, 180.0), bp.z).length() > 8.0
	if not again and not down or _first:
		return
	# (along the edge it keeps up; across it and down it has its own speed, and goes on by itself)
	was.origin += moved.project(lie.base.basis.z) if lie.on else moved
	# (an edge that turns there has turned in this picture already)
	was = _turned(was, lie.turns * dt, lie.base.origin)
	# (what lies there is another part of it only: it goes on as it went)
	var rel: Transform3D = lie.base.affine_inverse() * was if lie.other or down else Transform3D.IDENTITY
	var x := rel * _board_at(bp, b_off, pin, b_turn)
	var on := rel * _board_at(bp + bp_v * 0.001, b_off + b_off_v * 0.001, pin, b_turn + b_turn_v * 0.001)
	# (and it goes on turning as it turned, whatever it is told against now)
	if (lie.other or down) and (flown or off):
		on = _turned(on, lie.base.basis.inverse() * w * 0.001, rel.origin)
		on = _turned(on, lie.base.basis.inverse() * lie.turns * -0.001, Vector3.ZERO)
	# it meets the edge with the speed it has; what he jumps off with it has at once, off a coping it stood on as soon as it can
	v = (v - sim.fwd * sim.grind_v).limit_length(4.0) if lie.on and not off else (-sim.vel.limit_length(4.0) if stood and not lie.on else Vector3.ZERO)
	b_off_v = (on * lie.pin - x * lie.pin) / 0.001 + lie.base.basis.inverse() * v
	b_off = x * lie.pin - lie.pin
	if lie.on and not off:
		# the shortest way round to how it will lie
		bp = _board_grind()
		bp_v = Vector3.ZERO
		b_off.y -= lie.bed                   # (across a bend it lies lower than that: it goes there as it goes anywhere)
		var g := _board_at(bp, Vector3.ZERO, lie.pin).basis
		b_turn = LIE.rotvec(x.basis * g.inverse())
		b_turn_v = LIE.rotvec(on.basis * x.basis.inverse()) / 0.001
		b_first = not flown
		if sim.stall:
			lie.set_from(b_off, b_off_v, b_turn, b_turn_v)
		return
	var e := x.basis.get_euler()
	var f := on.basis.get_euler()
	if sim.state == SkaterSim.S.RIDE:
		# round to how he rolls, the shortest way
		bp = Vector3(0, roundf(bp.y / 360.0) * 360.0, 0)
		bp_v = Vector3.ZERO
		b_turn = LIE.rotvec(x.basis)
		b_turn_v = LIE.rotvec(on.basis * x.basis.inverse()) / 0.001
		b_first = false
		b_ran = true
		return
	bp = Vector3(rad_to_deg(e.x), bp.y + wrapf(rad_to_deg(e.y) - bp.y, -180.0, 180.0), rad_to_deg(e.z))
	bp_v = Vector3(angle_difference(e.x, f.x), angle_difference(e.y, f.y), angle_difference(e.z, f.z)) * (57.2958 / 0.001)
	b_turn = Vector3.ZERO
	b_turn_v = Vector3.ZERO


static func _turned(x: Transform3D, w: Vector3, about: Vector3) -> Transform3D:
	var l := w.length()
	if l < 1e-7:
		return x
	var b := Basis(w / l, l)
	return Transform3D(b * x.basis, about + b * (x.origin - about))


## Pitch, yaw, roll (degrees), a turn besides, and where `pin` of it is, as a place.
static func _board_at(p: Vector3, off: Vector3, pin: Vector3, turn := Vector3.ZERO) -> Transform3D:
	var q := Basis(Vector3.UP, deg_to_rad(p.y)) * Basis(Vector3.RIGHT, deg_to_rad(p.x)) * Basis(Vector3.BACK, deg_to_rad(p.z))
	var l := turn.length()
	if l > 1e-5:
		q = Basis(turn / l, l) * q
	return Transform3D(q, off + pin - q * pin)


## An edge is coming: over the last of the way down the legs bring the board to how it will lie there (one that will lie on its nose or tail
## has further to go and begins sooner).
func _board_coming(bl: Vector3, bo: Vector3, dt: float) -> Array:
	var w := 0.0
	var far := 0.0
	var turn := 0.0
	if not guess.is_empty() and lie.near:
		var left := float(guess.t)
		w = smoothstep(0.15, 0.03, left)
		turn = smoothstep(clampf(0.72 * (sim.air_t + left) - 0.04, 0.20, 0.42), 0.0, left - 0.045)
		far = turn if guess.type in ["noseslide", "tailslide", "smith", "feeble"] else 0.0
	# (known late it comes late, but not in one picture; nor is it given up in one)
	come = clampf(lerpf(come, w, 1.0 - exp(-dt / 0.02)), come - dt / (0.05 if not lie.leaving() else 0.01), come + dt / 0.05)
	if come < 0.002 and turn == 0.0 or not lie.near:
		come_as = ""
		return [bl, bo]
	if guess.is_empty() and come_as != "" and not lie.leaving():
		# (nothing comes any more: back from how it was coming, not by way of another grind)
		return [Vector3(lerpf(bl.x, come_b.x, come), bl.y, lerpf(bl.z, come_b.z, come)), bo.lerp(come_o, come)]
	# (by then his wheels are a hanger, or the deck, lower than the edge)
	var A: Transform3D = lie.pose(0.0)
	A.origin.y += SkaterSim.DECK_UNDER if lie.type in LIE.SLIDES else SkaterSim.HANGER
	# (and so far to the side of it as he comes down)
	if not guess.is_empty():
		come_x = float(guess.get("x", 0.0))
	elif lie.leaving():
		come_x = 0.0
	A.origin.x -= come_x
	var r: Basis = frame_basis.inverse() * lie.to
	var b := r * A.basis
	var e := b.get_euler()
	var y := bp.y + wrapf(rad_to_deg(e.y) - bp.y, -180.0, 180.0)
	var o := r * A.origin - LIE.MIDDLE + b * LIE.MIDDLE
	# (the thumb asks for another grind when he is nearly there: it goes over to that one)
	if come_as != lie.type:
		if come_as != "":
			come_db += Vector3(come_b.x - rad_to_deg(e.x), 0, wrapf(come_b.z - rad_to_deg(e.z), -180.0, 180.0))
			come_do += come_o - o
		else:
			come_db = Vector3.ZERO
			come_dbv = Vector3.ZERO
			come_do = Vector3.ZERO
			come_dov = Vector3.ZERO
		come_as = lie.type
	come_b = Vector3(rad_to_deg(e.x), 0, rad_to_deg(e.z))
	come_o = o
	var d := spring_v(come_db, come_dbv, Vector3.ZERO, 0.028, dt)
	come_db = d[0]
	come_dbv = d[1]
	d = spring_v(come_do, come_dov, Vector3.ZERO, 0.028, dt)
	come_do = d[0]
	come_dov = d[1]
	o += come_do
	bl = Vector3(lerpf(bl.x, rad_to_deg(e.x) + come_db.x, come), y * maxf(turn, come) if not guess.is_empty() else bl.y, lerpf(bl.z, rad_to_deg(e.z) + come_db.z, come))
	return [bl, Vector3(lerpf(bo.x, o.x, maxf(come, far)), lerpf(bo.y, o.y, come), lerpf(bo.z, o.z, come))]


func _board_grind() -> Vector3:
	lie_to = lie.goal(sim)
	var e := lie_to.basis.get_euler()
	return Vector3(rad_to_deg(e.x), bp.y + wrapf(rad_to_deg(e.y) - bp.y, -180.0, 180.0), rad_to_deg(e.z))


func _board_grind_off() -> Vector3:
	return lie_to * lie.pin - lie.pin


func _place_board(dt: float) -> void:
	var yaw := bp.y - sy
	if sim.state == SkaterSim.S.AIR and sim.spin_wound > 0.0 and not sim.vert_air:
		# shoulders, hips, board, one after the other: it comes round last, off a tail that has to leave the ground first
		yaw += signf(sim.spin_v) * 36.0 * sim.spin_wound * smoothstep(0.0, 0.10, sim.air_t) * smoothstep(0.38, 0.10, sim.air_t) * smoothstep(0.03, 0.15, sim.land_t)
	var roll := bp.z
	var flip_r := 0.0
	var flip_y := 0.0
	if sim.state == SkaterSim.S.AIR and sim.flip_id != "":
		var p := sim.flip_phase
		# the flick starts fast and the catch stops it dead: ease only at the very ends
		var e := _flip_ease(p)
		var T: Dictionary = SkaterSim.FLIPS[sim.flip_id]
		flip_r = (sim.flip_cycles + e) * float(T.roll) * 360.0 * facing
		flip_y = -(sim.flip_cycles + e) * float(T.yaw) * 180.0 * facing
		var short := float(sim.flip_cycles) + e - roundf(float(sim.flip_cycles) + e)
		flip_res = Vector2(short * float(T.roll) * 360.0 * facing, -short * float(T.yaw) * 180.0 * facing)
	else:
		# caught a moment before it was all the way round: the feet press out what is left
		flip_res *= exp(-dt / 0.022)
		flip_r = flip_res.x
		flip_y = flip_res.y
	# (as he catches it the board comes in a little crooked, and the feet press it straight before the wheels are down)
	var c_to := Vector3.ZERO
	if sim.state == SkaterSim.S.AIR and sim.flip_id != "":
		c_to = cl_lean * (0.0 if sim.flip_held else smoothstep(0.70, 1.0, sim.flip_phase)) * Vector3(1.0, facing, facing)
	elif sim.state == SkaterSim.S.AIR and cl_t < 0.5:
		c_to = cl_lean * exp(-cl_t / 0.055) * (smoothstep(0.0, 0.10, sim.land_t) if sim.land_known else 1.0) * Vector3(1.0, facing, facing)
	cl_t += dt
	if cl_caught and not cl_felt and cl_t >= 0.037 and sim.state == SkaterSim.S.AIR:
		# (the front foot stamps it level: the board goes down under it, chest and arms answer)
		cl_felt = true
		var far := smoothstep(0.05, 0.12, sim.land_t) if sim.land_known else 1.0
		lift_v -= 2.4 * catch_jolt * far
		kick_c += (qc * Vector3.RIGHT) * (6.5 * catch_jolt * far)
		for i in 2:
			kick_u[i] += Vector3(0.0, -9.5, 1.0) * (catch_jolt * far)
			kick_l[i] += Vector3(0.0, -13.0, 1.2) * (catch_jolt * far)
	cl_now = Vector3.ZERO if sim.state != SkaterSim.S.AIR else cl_now.lerp(c_to, 1.0 - exp(-dt / 0.012))
	var rev := 180.0 if sim.board_rev else 0.0
	var half_turns := roundf(flip_y / 180.0)
	flip_y -= 180.0 * half_turns
	rev += 180.0 * half_turns
	if sim.state != SkaterSim.S.AIR:
		lift = 0.0
		lift_v = 0.0
	# (where an edge is coming the legs let it down to it)
	var off := b_off + Vector3(0, lift * (1.0 - come), 0)
	board_local = lie.hold(_board_at(Vector3(bp.x + cl_now.x, yaw + flip_y + cl_now.y, roll + flip_r + cl_now.z), off, lie.pin, b_turn), dt)
	board.transform = C * board_local * Transform3D(Basis(Vector3.UP, deg_to_rad(rev)), Vector3.ZERO)
	board_xf = Transform3D(frame_basis, frame_pos) * board_local
	var roll_v := sim.vel.dot(sim.fwd)
	if sim.state == SkaterSim.S.RIDE:
		board.roll((roll_v * dt * cos(deg_to_rad(sim.slide_yaw)) + kt_rd) * (-1.0 if sim.board_rev else 1.0))
		board.lean(-sim.steer * 9.0)
	else:
		board.spin += dt * 40.0 * exp(-sim.air_t)
		board.lean(0.0)


static func _flip_ease(p: float) -> float:
	# the flick takes a moment to bite (tracked: the back foot is off the tail before the board is on its edge); then it
	# turns at one speed until the catch
	var a := 0.24
	var x := maxf(0.0, p - 0.05)
	if x < a:
		return x * x / a * 0.5 / (0.95 - a * 0.5)
	return (x - a * 0.5) / (0.95 - a * 0.5)


## Where each foot wants to be, stepping and sliding rules, free feet in flips and pushes.
func _feet(tp: Pose, dt: float, free: Array, slide_ok: Array, fi: int, m: float) -> void:
	var flipping := sim.state == SkaterSim.S.AIR and sim.flip_id != ""
	for i in 2:
		var src := 0 if i == fi else 1
		var goal := Vector3((tp.foot[src] as Vector3).x * m, (tp.foot[src] as Vector3).y, (tp.foot[src] as Vector3).z)
		var toe := m * (90.0 + float(tp.foot_yaw[src]))
		toe_bend[i] = float(toe_bend[i]) * exp(-dt / (0.070 if off_job[i] == "push" and plant_done else 0.030))
		ft_roll[i] = lerpf(ft_roll[i], float(tp.foot_roll[src]) * m, 1.0 - exp(-dt / 0.04))
		if _first:
			# put down as he stands, whichever foot is in front, whatever he was doing before
			ft[i] = Vector3(goal.x, 0.0, goal.z)
			ft_toe[i] = toe
			ft_roll[i] = float(tp.foot_roll[src]) * m
			ft_att[i] = 1.0
			ft_att_v[i] = 0.0
			step_t[i] = -1.0
			off_job[i] = ""
			var lies := _lies(goal.z, toe, ft_roll[i])
			foot_now[i] = board_local * Vector3(goal.x, DECK + lies.x, goal.z)
			foot_vel[i] = Vector3.ZERO
			foot_q_now[i] = board_local.basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, -lies.y) * Quaternion(Vector3.UP, deg_to_rad(toe))
			ft_free[i] = foot_now[i]
			ft_free_q[i] = foot_q_now[i]
		contact[i] = true
		sliding[i] = false
		var is_free: bool = free[i]
		# --- free foot targets
		# (caught: the back foot has met the board, the front one comes down on it a beat later)
		var late_ := src == 0 and not flipping and sim.state == SkaterSim.S.AIR and cl_t < CATCH_LATE and cl_caught and not sim.pop_nose
		if late_:
			var up_ := smoothstep(CATCH_LATE, 0.012, cl_t)
			is_free = true
			ft_free[i] = board_local * (Vector3(0.0, DECK, -0.195) + Vector3(CATCH_HOVER.x * m, CATCH_HOVER.y, CATCH_HOVER.z) * up_)
			ft_free_q[i] = board_local.basis.get_rotation_quaternion() * Quaternion(Vector3.UP, deg_to_rad(m * 90.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-9.0 * up_))
			ff_p[i] = ft_free[i]
			ff_q[i] = ft_free_q[i]
			off_job[i] = ""
		elif flipping:
			off_job[i] = ""
			var fr := _flip_foot(src, m)
			# (one that is off the board when the flick starts is not put back on it for a moment first)
			is_free = fr[2] or (ft_att[i] < 0.5 and sim.flip_phase < 0.3)
			var k0 := 1.0 if sim.flip_cycles > 0 else smoothstep(0.0, 0.30, sim.flip_phase)
			# a foot already on its way somewhere goes on for a moment
			fr[0] = (fr[0] as Vector3) + Vector3(0, lift, 0)
			ff_s[i] = (ff_s[i] as Vector3) + (ff_c[i] as Vector3) * dt
			ff_c[i] = (ff_c[i] as Vector3) * exp(-dt / 0.045)
			var fs := spring_v(ff_p[i], ff_v[i], (ff_s[i] as Vector3).lerp(fr[0], k0), 0.022, dt)
			ff_p[i] = fs[0]
			ff_v[i] = fs[1]
			ff_q[i] = (ff_q[i] as Quaternion).slerp(fr[1] as Quaternion, 1.0 - exp(-dt / 0.035)).normalized()
			ft_free[i] = ff_p[i]
			ft_free_q[i] = ff_q[i]
		else:
			var want := ""
			if src == 1 and sim.state == SkaterSim.S.RIDE and push_q >= 0.0:
				want = "push"
			elif src == 1 and sim.state == SkaterSim.S.RIDE and dab_t >= 0.0:
				want = "dab"
			elif src == 1 and stand_on:
				want = "stand"
			elif src == 1 and dragging:
				want = "drag"
			if want != "" and (off_job[i] != want or want == "push" and push_new and plant_done):
				if off_job[i] == want:
					push_ct = -1.0
				push_new = false
				# (a push off the ground he stands on: the foot is down already)
				push_stood = want == "push" and off_job[i] == "stand" and planted
				off_job[i] = want
				job_t = 0.0
				job_from = foot_now[i] if not _first else board_local * Vector3(ft[i].x, DECK, ft[i].z)
				job_v = (foot_vel[i] as Vector3).limit_length(5.0) if not _first else Vector3.ZERO
				job_q = foot_q_now[i]
				planted = false
				plant_done = false
			elif want == "" and off_job[i] in ["push", "dab", "drag", "stand"]:
				# called back, done, or the other way round all of a sudden: from wherever it is to the bolts, at the pace
				# the trick needs
				# (one that is all but there is put down, not called back)
				if ft_att[i] < 0.97 and (push_u < 0.9 or off_job[i] in ["drag", "stand"]):
					off_job[i] = "back"
					back_t[i] = 0.0
					var far: float = (foot_now[i] as Vector3).distance_to(board_local * Vector3(goal.x, DECK, goal.z))
					back_T[i] = maxf(sim.foot_t, clampf(0.06 + far * 0.22, 0.07, 0.17))
					if push_off or again_let and not (sim.loading or sim.pop_wait >= 0.0):
						# (nothing hurries him: the wall is there, and he has both feet on again)
						back_T[i] = maxf(back_T[i], 0.10 + far * 0.24)
					back_from[i] = foot_now[i]
					back_v[i] = (foot_vel[i] as Vector3).limit_length(6.0)
					back_home[i] = Vector3(goal.x, 0.0, goal.z)
					back_q[i] = foot_q_now[i]
				else:
					off_job[i] = ""
			match off_job[i]:
				"push":
					is_free = _push_foot(i, m, dt, push_q, goal, toe)
				"dab":
					is_free = _push_foot(i, m, dt, dab_t * 1.66, goal, toe, 1.66)
				"drag":
					is_free = _drag_foot(i, m, dt)
				"stand":
					is_free = _stand_foot(i, m, dt)
				"back":
					back_t[i] += dt
					var k := clampf(float(back_t[i]) / float(back_T[i]), 0.0, 1.0)
					back_home[i] = (back_home[i] as Vector3).lerp(Vector3(goal.x, 0.0, goal.z), 1.0 - exp(-dt / 0.05))
					var bh: Vector3 = back_home[i]
					var home: Vector3 = board_local * Vector3(bh.x, DECK, bh.z)
					ft_free[i] = _hermite(back_from[i], back_v[i], home, back_T[i], k) + board_local.basis.y * (0.05 * sin(k * PI) * (1.0 - k * 0.5))
					# from beside the board and below it: up first, then in
					var low: float = DECK + 0.02 - float((board_local.affine_inverse() * (back_from[i] as Vector3)).y)
					if low > 0.0:
						var up_k := smoothstep(0.0, 0.62, k)
						var in_k := smoothstep(0.12, 1.0, k)
						var fr0: Vector3 = back_from[i]
						var aim := Vector3(lerpf(fr0.x, home.x, in_k), lerpf(fr0.y, home.y + 0.045 * (1.0 - smoothstep(0.6, 1.0, k)), up_k), (ft_free[i] as Vector3).z)
						ft_free[i] = (ft_free[i] as Vector3).lerp(aim, smoothstep(0.0, 0.06, low) * smoothstep(0.0, 0.25, k))
					ft_free_q[i] = (back_q[i] as Quaternion).slerp(board_local.basis.get_rotation_quaternion() * Quaternion(Vector3.UP, deg_to_rad(toe)), smoothstep(0.0, 1.0, k)).normalized()
					ft[i] = bh
					ft_toe[i] = toe
					is_free = k < 1.0
					if not is_free:
						off_job[i] = ""
		# --- attachment weight
		var aw := 0.0 if is_free else 1.0
		if not flipping or not is_free and ft_att[i] > 0.98:
			# wherever it is now: that is where a flick starts from
			var lies := _lies((ft[i] as Vector3).z, ft_toe[i], ft_roll[i])
			var on: Vector3 = board_local * Vector3((ft[i] as Vector3).x, DECK + (ft[i] as Vector3).y + lies.x, (ft[i] as Vector3).z)
			if ft_att[i] > 0.98:
				ff_v[i] = ((on - ff_p[i]) / maxf(dt, 1e-4)).limit_length(6.0)
				ff_p[i] = on
				ff_q[i] = board_local.basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, -lies.y) * Quaternion(Vector3.UP, deg_to_rad(ft_toe[i]))
			else:
				# (where it was drawn last, and where that takes it this frame)
				ff_v[i] = (foot_vel[i] as Vector3).limit_length(6.0)
				ff_p[i] = (foot_now[i] as Vector3) + (ff_v[i] as Vector3) * dt
				ff_q[i] = foot_q_now[i]
			ff_s[i] = ff_p[i]
			ff_c[i] = ff_v[i] if ft_att[i] < 0.98 else Vector3.ZERO
		var r := spring_f(ft_att[i], ft_att_v[i], aw, 0.020 if aw < ft_att[i] else 0.024, dt)
		ft_att[i] = clampf(r[0], 0.0, 1.0)
		ft_att_v[i] = r[1]
		if ft_att[i] < 0.985:
			contact[i] = false
		# --- where on the deck
		var cur: Vector3 = ft[i]
		var d := Vector2(goal.x - cur.x, goal.z - cur.z).length()
		var dt_toe := wrapf(toe - ft_toe[i], -180.0, 180.0)
		if is_free or ft_att[i] < 0.5:
			# in the air off the board: simply aim for the goal, nothing is touching
			ft[i] = cur.lerp(Vector3(goal.x, 0, goal.z), 1.0 - exp(-dt / 0.05))
			ft_toe[i] = wrapf(ft_toe[i] + dt_toe * (1.0 - exp(-dt / 0.05)), -180.0, 180.0)
			step_t[i] = -1.0
		elif slide_ok[i] and step_t[i] < 0.0:
			var sl := 1.0 - exp(-dt / 0.055)
			if lie.leaving():
				# (off an edge, where he stood another way: it begins to slide, it does not jump)
				sl *= smoothstep(0.0, 0.045, sim.air_t)
			if d > 0.002:
				sliding[i] = true
			ft[i] = cur.lerp(Vector3(goal.x, 0, goal.z), sl)
			ft_toe[i] = wrapf(ft_toe[i] + dt_toe * sl, -180.0, 180.0)
		elif step_t[i] >= 0.0:
			step_t[i] += dt
			var T := 0.13
			var k := clampf(step_t[i] / T, 0.0, 1.0)
			var e := smoothstep(0.0, 1.0, k)
			# (called somewhere else on its way it goes there, no quicker than a foot goes)
			step_goal[i] = (step_goal[i] as Vector3).move_toward((step_goal[i] as Vector3).lerp(Vector3(goal.x, 0, goal.z), 1.0 - exp(-dt / 0.030)), 1.2 * dt)
			var base: Vector3 = (step_from[i] as Vector3).lerp(step_goal[i], e)
			base.y = sin(k * PI) * minf(0.028, 0.012 + d * 0.15)
			ft[i] = base
			step_tw[i] = float(step_tw[i]) + clampf(wrapf(toe - float(step_tw[i]), -180.0, 180.0), -240.0 * dt, 240.0 * dt)
			ft_toe[i] = wrapf(step_toe[i] + wrapf(float(step_tw[i]) - step_toe[i], -180.0, 180.0) * e, -180.0, 180.0)
			contact[i] = false
			if k >= 1.0:
				step_t[i] = -1.0
		else:
			var other_ok: bool = step_t[1 - i] < 0.0 or sim.loading
			# (a foot that has only just caught the board stands where it caught it: nobody shuffles as the wheels touch)
			if (d > 0.028 or absf(dt_toe) > 11.0) and other_ok and sim.state != SkaterSim.S.BAIL and not (cl_caught and cl_t < 0.22):
				step_t[i] = 0.0
				step_from[i] = Vector3(cur.x, 0, cur.z)
				step_goal[i] = Vector3(goal.x, 0, goal.z)
				step_toe[i] = ft_toe[i]
				step_tw[i] = toe
				contact[i] = false


## From a with speed v to b with speed w, in T seconds; k from 0 to 1.
static func _hermite(a: Vector3, v: Vector3, b: Vector3, T: float, k: float, w := Vector3.ZERO) -> Vector3:
	var k2 := k * k
	var k3 := k2 * k
	return a * (2.0 * k3 - 3.0 * k2 + 1.0) + v * T * (k3 - 2.0 * k2 + k) + b * (-2.0 * k3 + 3.0 * k2) + w * T * (k3 - k2)


## Braking is the sole of the back shoe on the ground, where there is ground beside the board for it.
func _drag_step(dt: float) -> void:
	var can: bool = sim.state == SkaterSim.S.RIDE and sim.braking > 0.2 and sim.manual == 0 and sim.slide_dir == 0 and not sim.loading and sim.pop_wait < 0.0 and sim.stumble_t <= 0.0 and sim.push_t < 0.0 and dab_t < 0.0 and sim.up.y > 0.93
	brk_t = brk_t + dt if can else 0.0
	if brk_t < 0.10:
		dragging = false
		return
	var gp := Transform3D(frame_basis, frame_pos) * Vector3(0.20 * facing, 0.0, -0.06)
	if not sim.wq.ray(gp + frame_basis.y * 0.3, gp - frame_basis.y * 0.4):
		dragging = false
		return
	drag_y = (sim.wq.hit_pos - gp).dot(frame_basis.y)
	dragging = absf(drag_y) < 0.07


## He stands (the player: "he must be able to stop and stand"): the board is still under him, the pushing foot is down beside it, the other one on it; the weight on the leg that stands,
## now and then on the other. To turn on the spot the foot goes up on the tail and he swings the board round on its rear wheels, in strides. (Asked of the simulation: `stands`, vel nought
## as long as it is true; `stand_turn` -1 to 1.)
var stand_on := false                  # the foot is down, or on its way there
var stand_w := 0.0                     # how much of him stands like that
var stand_home := Vector3.ZERO         # where beside the board the foot stands
var stand_at := Vector3.ZERO           # where its ankle's place is (over the board's ground)
var stand_tip := Vector3.ZERO          # the end of the shoe (world)
var stand_q := Quaternion.IDENTITY
var stand_go := 0.0                    # how long he stands already
var push_third := 0.0                  # it is the push of the third of them
var push_dab := false                  # it is the foot that is put down to catch him
var push_room := 1.0                   # how much room there is beside him for one (0 to 1): close by a wall he makes himself small, and the foot comes back low
var push_stood := false                # ... and pushes off it
var kt_on := 0.0                       # he turns on the spot (how much of him does)
var kt_psi := 0.0                      # where the board is drawn round to, less where the simulation has it (rad)
var kt_s := -1.0                       # how far in a swing (s)
var kt_T := 0.26
var kt_from := 0.0
var kt_dir := 0.0
var kt_up := 0.0                       # how far the nose is up
var kt_wait := 0.0
var kt_piv := Vector3.ZERO             # where the rear wheels stand
var kt_shift := Vector3.ZERO
var kt_f := Vector3.ZERO

func _kickturn(dt: float, pos: Vector3, F: Basis) -> Basis:
	var fw := -F.z
	# (where he steps aside to a place the board lies on, it goes under his foot and he with it)
	var is_on: bool = sim.stands and sim.state == SkaterSim.S.RIDE and not sim.stand_q.is_finite()
	if _first or kt_f == Vector3.ZERO:
		kt_f = fw
	if not is_on:
		# (what is left of it goes at once as he goes; slower where he only steps aside)
		kt_psi *= exp(-dt / (0.17 if sim.stands else 0.05))
		kt_shift *= exp(-dt / (0.17 if sim.stands else 0.06))
		kt_s = -1.0
		kt_up = lerpf(kt_up, 0.0, 1.0 - exp(-dt / 0.03))
		kt_on = lerpf(kt_on, 0.0, 1.0 - exp(-dt / 0.06))
		kt_wait = 0.0
		if absf(kt_psi) < 0.0005:
			kt_psi = 0.0
		if kt_shift.length() < 0.0005:
			kt_shift = Vector3.ZERO
	else:
		var turned := kt_f.signed_angle_to(fw, F.y)
		kt_psi = wrapf(kt_psi - turned, -PI, PI)
		var turn: float = sim.stand_turn
		var busy := absf(turn) > 0.05 or absf(kt_psi) > 0.02 or kt_s >= 0.0
		kt_wait = 0.30 if busy else maxf(kt_wait - dt, 0.0)
		kt_on = lerpf(kt_on, 1.0 if kt_wait > 0.0 else 0.0, 1.0 - exp(-dt / (0.06 if kt_wait > 0.0 else 0.12)))
		var rate := -turn * deg_to_rad(SkaterSim.STAND_TURN)
		# (the foot has to be up on the tail before the nose can be)
		var ready: bool = (off_job[1 if facing > 0.0 else 0] == "" or off_job[1 if facing > 0.0 else 0] == "back" and float(back_t[1 if facing > 0.0 else 0]) > 0.7 * float(back_T[1 if facing > 0.0 else 0])) and kt_on > 0.4
		if kt_s < 0.0 and ready and (absf(kt_psi) > (0.42 if absf(turn) > 0.05 else 0.02)):
			kt_s = 0.0
			kt_from = kt_psi
			kt_dir = -signf(kt_psi)
			kt_T = lerpf(0.20, 0.28, smoothstep(0.1, 0.6, absf(kt_psi)))
			kt_piv = pos + kt_shift + Basis(Quaternion(F.y, kt_psi + turned)) * F * Vector3(0, 0, AXLE)
		if kt_s >= 0.0:
			kt_s += dt
			kt_from -= turned
			var k := clampf(kt_s / kt_T, 0.0, 1.0)
			var e := smoothstep(0.08, 0.96, k)
			var lead := rate * maxf(kt_T - kt_s, 0.0) + signf(rate) * 0.28 * minf(absf(turn), 1.0)
			kt_lead = lerpf(kt_lead, lead if absf(turn) > 0.05 else 0.0, 1.0 - exp(-dt / 0.05)) if kt_s > dt * 1.5 else lead
			kt_psi = lerpf(kt_from, kt_lead, e)
			kt_up = smoothstep(0.0, 0.30, k) * smoothstep(1.0, 0.70, k)
			if k >= 1.0:
				kt_s = -1.0
				kt_up = 0.0
			# the rear wheels stay where they stand (and roll back a little to where they are)
			kt_piv = kt_piv.move_toward(pos + F * Vector3(0, 0, AXLE), 0.20 * dt)
			var d := kt_piv - Basis(Quaternion(F.y, kt_psi)) * F * Vector3(0, 0, AXLE) - pos
			kt_shift = d - F.y * d.dot(F.y)
		else:
			kt_up = 0.0
			kt_shift = kt_shift.move_toward(Vector3.ZERO, 0.45 * dt)
	kt_f = fw
	# (now and then he rolls the board a little under his foot)
	var rk := 0.085 * _now_and_then(SW.wander(t, 3.7, 213)) * SW.to_and_fro(t, 0.95, 211) if is_on and kt_wait <= 0.0 else 0.0
	kt_rd = -kt_rock
	kt_rock = lerpf(kt_rock, rk * smoothstep(0.7, 1.0, stand_w), 1.0 - exp(-dt / 0.14))
	if absf(kt_rock) < 0.0002:
		kt_rock = 0.0
	kt_rd += kt_rock
	return Basis(Quaternion(F.y, kt_psi)) * F if kt_psi != 0.0 else F

var kt_lead := 0.0
var kt_rd := 0.0
var kt_rock := 0.0                     # ... and how far he has rolled it under his foot as he stands (m)


func _stand_step(dt: float) -> void:
	var can: bool = sim.stands and sim.state == SkaterSim.S.RIDE and not sim.loading and sim.pop_wait < 0.0 and sim.push_t < 0.0 and sim.manual == 0 and sim.stumble_t <= 0.0 and kt_wait <= 0.0
	stand_go = stand_go + dt if can else 0.0
	if not can:
		stand_on = false
	elif not stand_on:
		# where there is ground beside the board for it, about as high, and room for a leg
		var FX := Transform3D(frame_basis, frame_pos)
		var side := frame_basis.x * facing
		var mid := frame_pos + frame_basis.y * 0.45
		stand_on = not sim.wq.ray(mid, mid + side * 0.48)
		# (under the whole of the shoe: its heel and its end)
		for q: Vector3 in [Vector3(0.18 * facing, 0.0, 0.11), Vector3(0.315 * facing, 0.0, -0.11)]:
			var gp := FX * q
			stand_on = stand_on and sim.wq.ray(gp + frame_basis.y * 0.3, gp - frame_basis.y * 0.4) and absf((sim.wq.hit_pos - gp).dot(frame_basis.y)) < 0.045 and sim.wq.hit_n.dot(frame_basis.y) > 0.95
	stand_w = lerpf(stand_w, 1.0 if stand_on else 0.0, 1.0 - exp(-dt / (0.20 if stand_on else 0.055)))
	if stand_w < 0.002 and not stand_on:
		stand_w = 0.0


## Upright on the leg on the ground, the other knee bent over the board; the hips go from one to the other, he looks about.
func _stand_pose(tp: Pose) -> void:
	if stand_w > 0.003:
		tp.mix(P("stand"), stand_w, true)
		# (the board has stopped, and he goes on for a moment, and comes back over it)
		if walls.is_empty() and walls_by.is_empty():
			tp.hips.z -= 0.045 * sin(minf(stand_go * 7.0, PI)) * exp(-stand_go * 2.2) * smoothstep(0.0, 0.1, stand_go)
			tp.q_chest = tp.q_chest * Quaternion(Vector3.RIGHT, deg_to_rad(7.0 * sin(minf(stand_go * 6.0, PI)) * exp(-stand_go * 2.0)))
		var s_ := SW.to_and_fro(t, 2.9, 201)
		var b_ := SW.wander(t, 1.3, 203)
		tp.hips += Vector3(0.042 * s_ + 0.010 * b_, -0.010 * absf(s_), 0.016 * SW.wander(t, 1.9, 205)) * stand_w
		tp.q_hips = Quaternion(Vector3.UP, deg_to_rad(5.0 * b_ * stand_w)) * Quaternion(Vector3.BACK, deg_to_rad(-4.5 * s_ * stand_w)) * tp.q_hips
		tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(9.0 * SW.wander(t, 2.3, 207) * stand_w)) * Quaternion(Vector3.BACK, deg_to_rad(5.0 * s_ * stand_w)) * tp.q_chest
	if kt_on > 0.003:
		tp.mix(P("kickturn"), kt_on, true)
		if kt_s >= 0.0:
			# the shoulders go first, the arms with them, and the hips after
			var k := clampf(kt_s / kt_T, 0.0, 1.0)
			var tw := sin(k * PI) * kt_dir * facing
			tp.q_chest = Quaternion(Vector3.UP, deg_to_rad(20.0 * tw * kt_on)) * tp.q_chest
			tp.hips += Vector3(0.0, -0.02 * sin(k * PI), 0.03 * kt_up) * kt_on


## What somebody who stands about does with a hand now and then: up to the edge of his beanie and down again; or nothing (and he looks about). (A hand on the hip for five seconds is
## arms that are not down when nothing happens, which is what the player does not want: t67.)
const ACT_EVERY := 8.0
var act_w := [0.0, 0.0]                # how much of an arm does it

func _stand_acts(dt: float) -> void:
	var n := int(floorf(stand_go / ACT_EVERY))
	var u := stand_go - n * ACT_EVERY
	var kind := 2 if SW.h(n, 501) < 0.40 else 0
	var long := 1.9
	var on := stand_w > 0.9 and stand_on and kt_on < 0.05 and kind > 0 and walls.is_empty() and walls_by.is_empty()
	var w := smoothstep(0.0, 0.55, u - 1.3) * smoothstep(long, long - 0.6, u - 1.3) if on else 0.0
	var arm := 0 if SW.h(n, 502) < 0.5 else 1
	for i in 2:
		var to := w if i == arm else 0.0
		act_w[i] = to if to >= float(act_w[i]) and on else lerpf(act_w[i], to, 1.0 - exp(-dt / (0.09 if not on else 0.04)))
		if float(act_w[i]) < 0.002:
			act_w[i] = 0.0


## Where that hand goes, the elbow out: from the shoulder there by two bones (chest space, x outward).
func _act_arm(i: int, gu: Vector3, gl: Vector3, out: Vector3, cb: Quaternion, cb_inv: Quaternion) -> Array:
	var sg := 1.0 if i == 0 else -1.0
	var sh := (rig.g[RiderRig.LUA if i == 0 else RiderRig.RUA] as Transform3D).origin
	var to := (rig.g[RiderRig.HEAD] as Transform3D).origin + qc.slerp(qd, 0.4) * Vector3(0.175 * sg, 0.115, 0.075)
	var pole := qc * Vector3(0.80 * sg, -0.35, 0.55)
	var l1: float = rig.len_ua[i]
	var l2: float = rig.len_la[i]
	var d := to - sh
	var far := clampf(d.length(), absf(l1 - l2) + 0.04, l1 + l2 - 0.012)
	d = d.normalized()
	pole = (pole - d * pole.dot(d)).normalized()
	var ca := clampf((l1 * l1 + far * far - l2 * l2) / (2.0 * l1 * far), -1.0, 1.0)
	var u := d * ca + pole * sqrt(1.0 - ca * ca)
	var l := (d * far - u * l1).normalized()
	var w: float = act_w[i]
	var uu := (cb * (gu * out)).slerp(Quaternion(Bq) * u, w).normalized()
	var ll := (cb * (gl * out)).slerp(Quaternion(Bq) * l, w).normalized()
	return [(cb_inv * uu) * out, (cb_inv * ll) * out]


func _stand_foot(i: int, m: float, dt: float) -> bool:
	job_t += dt
	var FX := Transform3D(frame_basis, frame_pos)
	var inv := FX.affine_inverse()
	if not planted:
		if job_t <= dt * 1.5:
			# (one that has dragged is down already, and stays where it is)
			var dragged: bool = absf(job_from.y - plant_y) < 0.03 and job_from.x * m > 0.14 and job_from.x * m < 0.28 and absf(job_from.z) < 0.16
			stand_home = Vector3(job_from.x, 0.0, job_from.z) if dragged else Vector3(0.205 * m, 0.0, 0.055)
		var gp := FX * stand_home
		var gy := 0.0
		if sim.wq.ray(gp + frame_basis.y * 0.3, gp - frame_basis.y * 0.4):
			gy = (sim.wq.hit_pos - gp).dot(frame_basis.y)
		plant_y = lerpf(gy if job_t < 0.05 else plant_y, gy, 1.0 - exp(-dt / 0.03))
		var q := Quaternion(Vector3.UP, deg_to_rad(148.0 * m))
		var to := Vector3(stand_home.x, plant_y, stand_home.z)
		# (one that has dragged is down already: it goes no further than it has to)
		var near := smoothstep(0.16, 0.05, Vector2(job_from.x - to.x, job_from.z - to.z).length()) * smoothstep(0.05, 0.02, absf(job_from.y - plant_y))
		var T := lerpf(0.34, 0.20, near)
		var k := clampf(job_t / T, 0.0, 1.0)
		var p := _hermite(job_from, job_v, to, T, k, Vector3(0, -0.10, 0))
		# out to the side first, then down
		p.x = _hermite(job_from, job_v, to, T * 0.75, minf(k / 0.75, 1.0)).x
		p.y = maxf(p.y, minf(plant_y, 0.0)) + sin(k * PI) * lerpf(0.06, 0.012, near)
		ft_free[i] = p
		ft_free_q[i] = job_q.slerp(q, smoothstep(0.0, 0.9, k)).normalized()
		if k >= 1.0:
			planted = true
			plant_world = FX * to
			if near < 0.5:
				touched.emit({"e": "foot_down", "v": clampf((foot_vel[i] as Vector3).length(), 0.2, 3.0), "pos": plant_world})
			stand_q = frame_basis.get_rotation_quaternion() * q
	if planted:
		stand_at = inv * plant_world
		if Vector2(stand_at.x - stand_home.x, stand_at.z - kt_rock - stand_home.z).length() > 0.11:
			# (the board was moved, or turned, under him: he steps after it)
			planted = false
			job_t = 0.0
			job_from = stand_at
			job_v = Vector3.ZERO
			job_q = (frame_basis.get_rotation_quaternion().inverse() * stand_q).normalized()
		ft_free[i] = stand_at
		ft_free_q[i] = (frame_basis.get_rotation_quaternion().inverse() * stand_q).normalized()
		stand_tip = FX * (stand_at + (ft_free_q[i] as Quaternion) * Vector3(0, 0, toe_j.z + TOE_TIP.x))
	return true


func _drag_foot(i: int, m: float, dt: float) -> bool:
	job_t += dt
	plant_y = lerpf(drag_y if job_t < 0.05 else plant_y, drag_y, 1.0 - exp(-dt / 0.03))
	var go := clampf(sim.vel.length() / 3.0, 0.0, 1.0)
	var to := Vector3(0.20 * m, plant_y + 0.003 * absf(sin(t * 41.0)) * go, -0.06 + (0.018 * sin(t * 5.3) + 0.008 * sin(t * 23.0)) * go)
	var T := 0.24
	var k := clampf(job_t / T, 0.0, 1.0)
	var p := _hermite(job_from, job_v, to, T, k, Vector3(0, -0.25, 0))
	p.y = maxf(p.y, minf(plant_y, 0.0)) + sin(k * PI) * 0.06
	ft_free[i] = p
	ft_free_q[i] = job_q.slerp(Quaternion(Vector3.UP, deg_to_rad(160.0 * m)) * Quaternion(Vector3.RIGHT, deg_to_rad(-5.0)), smoothstep(0.0, 1.0, k)).normalized()
	return true


func _push_foot(i: int, m: float, dt: float, q: float, goal: Vector3, toe: float, rate := 1.0) -> bool:
	var FX := Transform3D(frame_basis, frame_pos)
	var inv := FX.affine_inverse()
	var roll_v := maxf(sim.vel.dot(sim.fwd), 0.0)
	push_dab = rate > 1.0
	if job_t <= 0.0:
		# (a foot that is up behind him has further to go)
		push_dn = sim.push_down if rate <= 1.0 else float(DAB[0]) + (0.115 if dab_side < 0.0 else 0.0) + 0.15 * smoothstep(0.17, 0.42, job_from.y)
		# (behind him it is down for as long as it takes to catch him, no longer: he goes on from it)
		push_again = false
		push_up = sim.push_down + sim.push_on * (1.0 - 0.10 * maxf(-push_big, 0.0) * smoothstep(5.0, 3.0, roll_v)) if rate <= 1.0 else (float(DAB[1]) if dab_side > 0.0 else 0.53)
		push_end = sim.push_len if rate <= 1.0 else float(DAB[2])
		push_v0 = roll_v
		push_q0 = q - dt * rate
		plant_k = 0.0
		push_u = 0.0
		push_tt = TOUCH_TIP
	job_t += dt
	# (a foot put down behind his heels comes down as it stood, across; beside his toes it runs along)
	var behind := rate > 1.0 and dab_side < 0.0
	var yq := Quaternion(Vector3.UP, deg_to_rad((98.0 if behind else (150.0 if push_stood and rate <= 1.0 else 170.0)) * m))
	var ground_x := (-0.33 if behind else PUSH_SIDE) * m
	var start_z := _push_start(push_v0)
	if push_stood and rate <= 1.0:
		ground_x = stand_at.x
		start_z = stand_at.z
	var hipj: Vector3 = C.affine_inverse() * (h + qh * (rig.hip_local[i] as Vector3))
	var full: float = (rig.len_ul[i] + rig.len_ll[i]) * PUSH_REACH
	if q < push_dn:
		# lift off and swing down beside the board
		var T := maxf(push_dn - push_q0, 0.05) / rate
		var k := clampf((q - push_q0) / (T * rate), 0.0, 1.0)
		# the ground there may be a little higher or lower than under the wheels; far off it, the foot keeps to their level
		var gp := FX * Vector3(ground_x, 0.0, start_z)
		var gy := 0.0
		if sim.wq.ray(gp + frame_basis.y * 0.3, gp - frame_basis.y * 0.4):
			gy = (sim.wq.hit_pos - gp).dot(frame_basis.y)
			if absf(gy) > 0.07:
				gy = 0.0
		plant_y = lerpf(gy if k < 0.15 else plant_y, gy, 1.0 - exp(-dt / 0.03))
		# the ball of the foot comes down first, the heel as far up as the leg needs it
		var end := Vector3(ground_x, plant_y, start_z) + yq * Vector3(0, 0, toe_j.z + TOE_TIP.x)
		var tt := TOUCH_TIP
		while tt < TOUCH_MOST and (end + _rolled(yq, tt, 0.0)).distance_to(hipj) > full:
			tt += 2.0
		push_tt = lerpf(push_tt, tt, 1.0 - exp(-dt / 0.02))
		var tq := yq * Quaternion(Vector3.RIGHT, deg_to_rad(push_tt))
		var to := end + _hinge(yq, push_tt) - tq * toe_j
		# it meets the ground already moving back with it
		var p := _hermite(job_from, job_v, to, T, k, Vector3(0, -0.25, minf(roll_v, 6.0)))
		# out to the side first, round the front leg (one that is up in the air already has no board to come over)
		var high := smoothstep(0.17, 0.32, job_from.y)
		var first := lerpf(0.62, 1.0, high)
		p.x = _hermite(job_from, job_v, to, T * first, minf(k / first, 1.0)).x
		p.y = maxf(p.y, minf(plant_y, 0.0)) + sin(k * PI) * 0.075 * (1.0 - high) * (0.0 if push_stood else 1.0)
		ft_free[i] = p
		ft_free_q[i] = job_q.slerp(tq, smoothstep(0.0, 0.8, k)).normalized()
		if push_stood:
			# (it stays where it stands, on its ball; only the heel comes up and round)
			var ek := smoothstep(0.0, 0.9, k)
			var yk := job_q.slerp(yq, ek)
			ft_free_q[i] = (yk * Quaternion(Vector3.RIGHT, deg_to_rad(push_tt * ek))).normalized()
			p = inv * stand_tip + _hinge(yk, push_tt * ek) - (ft_free_q[i] as Quaternion) * toe_j
			ft_free[i] = p
		planted = false
		plant_done = false
		plant_k = 0.0
		push_u = 0.0
		push_turn = [30.0 if push_stood else 10.0, push_tt]
		push_ank = p + (ft_free_q[i] as Quaternion) * Vector3(0, rig.ankle_h, -rig.sole_shift)
		return true
	if not plant_done:
		if not planted:
			planted = true
			push_at = q
			# the end of the shoe stays where it has been put (and it was there a moment before this frame)
			plant_world = stand_tip if push_stood else FX * (Vector3(ground_x, plant_y, start_z + roll_v * (q - push_dn) / rate) + yq * Vector3(0, 0, toe_j.z + TOE_TIP.x))
		var tip := inv * plant_world
		# (a toe needs a moment to come away)
		var t_left := (push_up - lerpf(0.034, 0.014, clampf(push_v0 / 3.0, 0.0, 1.0)) - q) / rate
		var t_on := (q - push_at) / rate
		plant_k = maxf(plant_k, t_on / maxf(t_on + maxf(t_left, 0.0), 0.001))
		var roll := 1.0 - clampf(t_left / PUSH_ROLL, 0.0, 1.0)
		var tipd: float = push_tt * (1.0 - smoothstep(0.0, 0.06, t_on)) + float(BACK_TIP[0]) * pow(roll, 1.5)
		# the heel comes up as the leg runs out, and when that is all it can do the foot is off
		var out := false
		var give := TOE_MOST * smoothstep(0.0, 0.06, t_on)
		while not out and (tip + _rolled(yq, tipd, give)).distance_to(hipj) > full:
			out = tipd >= float(BACK_TIP[0])
			tipd = minf(tipd + 3.0, BACK_TIP[0])
		tipd = minf(tipd, float(push_turn[1]) + 900.0 * dt)
		var bent := minf(tipd, give)
		var fq_ := yq * Quaternion(Vector3.RIGHT, deg_to_rad(tipd))
		ft_free[i] = tip + _hinge(yq, tipd - bent) - fq_ * toe_j
		ft_free_q[i] = fq_
		toe_bend[i] = deg_to_rad(bent)
		push_turn = [30.0 if push_stood else 10.0, tipd]
		var ank: Vector3 = (ft_free[i] as Vector3) + fq_ * Vector3(0, rig.ankle_h, -rig.sole_shift)
		if out and ank.distance_to(hipj) > full:
			# the leg ends here: the toes are off
			ank = hipj + (ank - hipj).normalized() * full
			ft_free[i] = ank - fq_ * Vector3(0, rig.ankle_h, -rig.sole_shift)
		push_v = (ank - push_ank) / maxf(dt, 1e-4)
		push_ank = ank
		if t_left <= dt * 0.5 or out or tip.z > 1.1:
			plant_done = true
			planted = false
			push_from = ank
			push_b = frame_basis
			push_far = minf(ank.distance_to(hipj), full)
			push_k = 0.0
			push_T = clampf((push_end - q) / rate - 0.012, 0.16, PUSH_AIR)
			# two in a row: slow, and more of it asked for
			push_again = rate <= 1.0 and SW.h(pushes, 303) < 0.55 and roll_v < 4.2 and roll_v > 0.8 and sim.up.y > 0.97 and ((sim._bits & SkaterSim.B_PUSH) != 0 or sim._fwd_was or roll_v < 2.6)
			if push_again:
				push_T = minf(push_T, 0.40)
			push_v = push_v.limit_length(6.0)
		return true
	# back to the board: up behind him with the heel first, in behind the tail, forward over it, down on the bolts
	push_k += dt
	push_u = clampf(push_k / push_T, 0.0, 1.0)
	var u := push_u
	var on_q := board_local.basis.get_rotation_quaternion()
	var home := board_local * Vector3(goal.x, DECK, goal.z) + on_q * Quaternion(Vector3.UP, deg_to_rad(toe)) * Vector3(0, rig.ankle_h, -rig.sole_shift)
	if push_again:
		# through beside the board, low, to where it comes down again
		home = Vector3(ground_x * 1.02, plant_y + 0.055 + rig.ankle_h, start_z + 0.015 - rig.sole_shift)
	# (it does not turn with the board before it is over it)
	var off := frame_basis.inverse() * (push_b * push_from)
	var at := _way_back(off, home, u)
	# what it was doing when it left the ground dies away
	var was := (_way_back(off, home, 0.02) - off) / (0.02 * push_T)
	at += (push_v - was) * (push_k * exp(-push_k / 0.030))
	# (as far as the leg goes: the rest of it swings the foot up behind him)
	var arm := at - hipj
	var most := lerpf(push_far, 0.93 / PUSH_REACH * full, smoothstep(0.0, 0.30, u))
	if arm.length() > most:
		at = hipj + arm * (most / arm.length())
	# (nor is it folded right up, where he is low: people's knees 61 degrees and more as it swings back)
	arm = at - hipj
	var few := 0.535 - arm.length()
	if few > 0.0 and not push_dab:
		at = hipj + arm * ((0.535 - 0.06 * (1.0 - exp(-few / 0.06))) / maxf(arm.length(), 0.1))
	var fade := pow(1.0 - u, 3.0)
	var yaw: float = row(BACK_YAW, u) + (float(push_turn[0]) - float(BACK_YAW[0])) * fade
	# (across the board is where he stands; a foot that goes on past it points where he goes)
	if push_again:
		yaw = lerpf(minf(yaw, 22.0), 12.0, smoothstep(0.2, 0.7, u))
	else:
		yaw += (180.0 - toe * m - float(BACK_YAW[10])) * smoothstep(0.45, 1.0, u)
	var tipd2: float = row(BACK_TIP, u) + (float(push_turn[1]) - float(BACK_TIP[0])) * fade
	# (over a board that leans the shoe leans with it)
	var lies := Quaternion.IDENTITY.slerp(on_q, smoothstep(0.50, 0.95, u) if not push_again else 0.0)
	ft_free_q[i] = (lies * Quaternion(Vector3.UP, deg_to_rad((180.0 - yaw) * m)) * Quaternion(Vector3.RIGHT, deg_to_rad(tipd2))).normalized()
	ft_free[i] = at - (ft_free_q[i] as Quaternion) * Vector3(0, rig.ankle_h, -rig.sole_shift)
	if ft_att[i] < 0.5:
		# still off the board: this is where it will come down
		ft[i] = Vector3(goal.x, 0.0, goal.z)
		ft_toe[i] = toe
	return u < 1.0 or push_again


## Where the foot is put down to push (the middle of its sole; + is behind the board's middle): behind the foot that stands, the faster the
## ground goes by the further ahead. The ankle is 0.16 m behind the middle at walking pace and over it at 6 m/s (people 0.17 m on average).
static func _push_start(v: float) -> float:
	return lerpf(0.085, -0.095, clampf((v - 1.0) / 6.0, 0.0, 1.0))


## Where the hinge of a shoe is whose end stays where it is (on the ground), its toes pointing down by so much.
func _hinge(yq: Quaternion, deg: float) -> Vector3:
	var a := deg_to_rad(deg)
	return yq * Vector3(0, 0, -(TOE_TIP.x * cos(a) - TOE_TIP.y * sin(a))) + Vector3(0, _hinge_up(a), 0)


## ... and how high that is over the ground.
func _hinge_up(a: float) -> float:
	var y := toe_j.y * cos(a)
	for e: Vector2 in TOE_EDGE:
		y = maxf(y, e.y * cos(a) + e.x * sin(a))
	return y


## From the end of a shoe that stands on it, heel up by so much, to the ankle (its toes bend as far as they do, or so far at most).
func _rolled(yq: Quaternion, deg: float, most := TOE_MOST) -> Vector3:
	return _hinge(yq, maxf(deg - most, 0.0)) + yq * Quaternion(Vector3.RIGHT, deg_to_rad(deg)) * (Vector3(0, rig.ankle_h, -rig.sole_shift) - toe_j)


## Where the ankle is on its way back from the ground to the board (u from 0 to 1).
func _way_back(from: Vector3, home: Vector3, u: float) -> Vector3:
	# (one that caught him comes back low, as quick as it is)
	if push_dab:
		return Vector3(lerpf(home.x, from.x, row(DAB_X, u)), lerpf(from.y, home.y, u) + row(DAB_UP, u) * (1.0 + 0.22 * push_big), lerpf(home.z, from.z, row(DAB_Z, u)))
	return Vector3(lerpf(home.x, from.x, row(BACK_X, u)), lerpf(from.y, home.y, u) + row(BACK_UP, u) * (1.0 + (0.42 if push_big < 0.0 else 0.12) * push_big * smoothstep(0.04, 0.26, u)) * (0.75 if push_again else 1.0) * lerpf(0.62, 1.0, push_room), lerpf(home.z, from.z, row(BACK_Z, u)))


## A row of numbers at equal steps, read at u (0 to 1), smoothly.
static func row(list: Array, u: float) -> float:
	var x := clampf(u, 0.0, 1.0) * (list.size() - 1)
	var k := mini(int(x), list.size() - 2)
	return cubic_interpolate(list[k], list[k + 1], list[maxi(k - 1, 0)], list[mini(k + 2, list.size() - 1)], x - k)


## Where the back foot goes while a board turns under it: [to the toe side, over the deck, behind the middle of the board].
## (Tracked: 18 cm either side of the middle line in a kickflip, the other side from the front foot in all that spin as well;
## 26 to 44 cm up.)
const BACK_FOOT := {
	"kickflip": [Vector3(0.0, 0.0, 0.29), Vector3(0.02, 0.06, 0.29), Vector3(0.055, 0.25, 0.25), Vector3(0.05, 0.29, 0.235), Vector3(0.03, 0.22, 0.23)],
	"heelflip": [Vector3(0.0, 0.0, 0.29), Vector3(-0.02, 0.06, 0.29), Vector3(-0.07, 0.25, 0.25), Vector3(-0.06, 0.29, 0.235), Vector3(-0.03, 0.22, 0.23)],
	"treflip": [Vector3(0.0, 0.0, 0.29), Vector3(0.09, 0.05, 0.33), Vector3(0.25, 0.26, 0.27), Vector3(0.18, 0.30, 0.24), Vector3(0.06, 0.22, 0.23)],
	"laser": [Vector3(0.0, 0.0, 0.29), Vector3(-0.09, 0.05, 0.33), Vector3(-0.25, 0.26, 0.27), Vector3(-0.18, 0.30, 0.24), Vector3(-0.06, 0.22, 0.23)],
	"hardflip": [Vector3(0.0, 0.0, 0.29), Vector3(-0.03, 0.06, 0.31), Vector3(0.05, 0.26, 0.26), Vector3(0.05, 0.29, 0.24), Vector3(0.03, 0.22, 0.23)],
	"inward": [Vector3(0.0, 0.0, 0.29), Vector3(0.0, 0.06, 0.31), Vector3(-0.10, 0.26, 0.26), Vector3(-0.07, 0.29, 0.24), Vector3(-0.03, 0.22, 0.23)],
}


# s before the catch: the front foot begins to come back from its kick, and is over the board
const FOOT_BACK := {"kickflip": [0.145, 0.075], "heelflip": [0.150, 0.080], "treflip": [0.205, 0.115], "laser": [0.205, 0.120], "hardflip": [0.200, 0.110], "inward": [0.190, 0.110]}
const FLIP_TUCK := Vector2(0.50, 0.44) # how far the front and the back leg are drawn up in a flip (hip to ankle, of the leg's length)
const POP_LOW := 0.053                 # m: so much shorter are the legs that come down with a pop ...
const FLIP_LOW := 0.070                # ... and with a flip
const FLIP_KICK := 0.56                # how much further out than in that film the front foot goes in a flick

## Free-foot path in a flip: [position, whole rotation, off the board?]. A flick is the tracked one: up the board, out
## past its edge and forward, both feet high over it while it turns, and down on to the bolts for the catch.
func _flip_foot(src: int, m: float) -> Array:
	var pc := sim.flip_phase
	var T: Dictionary = SkaterSim.FLIPS[sim.flip_id]
	# holding the button keeps the feet up, where the board will go round once more (the simulation asks at the end of this turn whether
	# there is time for another); letting go brings them down to catch
	var end := (1.0 - pc) * float(T.dur) / maxf(sim.flip_rate, 0.1)
	var more: bool = sim.flip_held and (not sim.land_known or sim.land_t - end > float(T.dur) * 0.66)
	var p := pc
	if sim.flip_cycles > 0:
		p = 0.62 if more else maxf(0.62, pc)
	elif more:
		p = minf(pc, 0.62)
	# (the front one comes down a beat after the back one: it is over the board when that has it)
	var late := src == 0 and not sim.pop_nose
	var off := (pc > 0.05 or sim.flip_cycles > 0) and (pc < (1.1 if late else 0.955) or more)
	var home_at := Vector3(CATCH_HOVER.x * m, DECK + CATCH_HOVER.y, -0.195 + CATCH_HOVER.z) if late else Vector3(0.0, DECK, -0.195)
	# a body still folded from the last landing cannot lift its feet as high
	# (nor does one that is not draw both up as far as they go, the same each time: 23 tracked flips, the front knee 92 degrees in the middle and the back one 61; tools/anim/flip_people.py)
	var tuck_ := (FLIP_TUCK.x if src == 0 else FLIP_TUCK.y) + 0.10 * (SW.h(cl_n, 74 + src) - 0.5)
	var top := DECK + maxf(0.12, h.y - comp_now - lift - DECK - rig.ankle_h - tuck_ * float(rig.len_ul[0] + rig.len_ll[0]))
	if int(T.roll) != 0:
		var c: MotionClip = clips["kickflip"]
		var tf := lerpf(0.455, 0.805, p)
		var f := c.foot_at(src, tf)
		var side := -1.0 if int(T.roll) < 0 and src == 0 else 1.0      # a heelflip goes out over the toes
		# (the leg that flicks goes all the way out: it is the one that is long in the middle of it)
		var kick := FLIP_KICK * smoothstep(0.02, 0.16, p) * (1.0 - smoothstep(0.34, 0.66, p)) if src == 0 else 0.0
		var pos := Vector3(f[0] * side * m * (1.0 + kick), minf(DECK + maxf(f[1], 0.0), top) - (0.21 if sim.flip_id == "treflip" else 0.13) * kick, f[2] - 0.07 * kick)
		if src == 1:
			# the back foot leaves to the other side: off the tail, the knee straight up under him, out of the way of the board
			# (a shove in it: it scoops first, and goes where the scoop took it)
			pos = _path(BACK_FOOT.get(sim.flip_id, BACK_FOOT["kickflip"]), [0.0, 0.17, 0.42, 0.72, 1.0], p)
			pos = Vector3(pos.x * m, minf(DECK + maxf(pos.y, 0.0), top), pos.z)
		# the feet come home to where they are wanted, not to where they were in the film
		var home := smoothstep(0.72, 1.0, p)
		# (the kick is all the way out; then the knee comes up, the foot comes in over the board and meets it from above: "full kick, knee drawn in, shoe over the bolts waiting for the board", judges of the
		# flips; by what is left of the turn and not by how far it is, for a treflip's is longer)
		var te := 9.0 if more else end
		if src == 0:
			var w_: Array = FOOT_BACK.get(sim.flip_id, FOOT_BACK["kickflip"])
			var back_ := smoothstep(float(w_[0]), float(w_[1]), te)
			var over_ := Vector3(0.03 * side * m, minf(top, DECK + 0.17), -0.19)
			pos = pos.lerp(over_, back_) + Vector3(0.0, 0.05 * sin(PI * back_), 0.0)
			home = smoothstep(float(w_[1]), 0.0, te)
			pos = pos.lerp(home_at, home)
			home = maxf(home, back_)
		else:
			var was_y := pos.y
			pos = pos.lerp(Vector3(0.0, DECK, 0.225), home)
			# (nor does the back foot lie on a board that is still on its edge)
			pos.y = lerpf(was_y, DECK, smoothstep(0.075, 0.014, te))
		var yw := clampf(f[3] * side, -40.0, 50.0) * (1.0 - home)
		var pt := clampf(f[4], -42.0, 34.0) * (1.0 - home)
		if src == 1:
			# (its toes do not hang down to where the board's edge comes round)
			pt *= lerpf(1.0, 0.15, smoothstep(0.1, 0.3, p))
		return [pos, Quaternion(Vector3.UP, deg_to_rad(m * (90.0 + yw))) * Quaternion(Vector3.RIGHT, deg_to_rad(-pt)), off]
	var lift := minf(0.25, top - DECK)
	var wob2 := pow(sin(clampf(p, 0.0, 1.0) * PI), 2.0)
	if src == 0:
		var a := Vector3(0.0, DECK + 0.10, -0.18)
		var b := Vector3(0.02, DECK + 0.19, -0.23)
		var c2 := Vector3(0.02, DECK + lift, -0.21)
		var d := Vector3(0.01, DECK + lift * 0.86, -0.19)
		var e := Vector3(home_at.x * m, home_at.y, home_at.z)
		var pos := _path([a, b, c2, d, e], [0.0, 0.16, 0.34, 0.66, 1.0], p)
		pos.x *= m
		return [pos, Quaternion(Vector3.UP, deg_to_rad(m * 100.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(14.0 * wob2)), off]
	var sc := -0.13 if int(T.yaw) > 0 else 0.13
	var a2 := Vector3(0.0, DECK, 0.31)
	var b2 := Vector3(sc, DECK + 0.06, 0.33)
	var c3 := Vector3(sc * 0.7, DECK + lift, 0.33)
	var d2 := Vector3(0.0, DECK + lift * 0.92, 0.25)
	var e2 := Vector3(0.0, DECK, 0.225)
	var pos2 := _path([a2, b2, c3, d2, e2], [0.0, 0.14, 0.36, 0.66, 0.92], p)
	pos2.x *= m
	return [pos2, Quaternion(Vector3.UP, deg_to_rad(m * (90.0 - 6.0))) * Quaternion(Vector3.RIGHT, deg_to_rad(22.0 * wob2)), off]


static func _path(pts: Array, ts: Array, x: float) -> Vector3:
	x = clampf(x, 0.0, 1.0)
	var n := pts.size()
	var i := 0
	while i < n - 2 and x > float(ts[i + 1]):
		i += 1
	var k: float = (x - float(ts[i])) / (float(ts[i + 1]) - float(ts[i]))
	var p0: Vector3 = pts[maxi(i - 1, 0)]
	var p1: Vector3 = pts[i]
	var p2: Vector3 = pts[i + 1]
	var p3: Vector3 = pts[mini(i + 2, n - 1)]
	return p1.cubic_interpolate(p2, p0, p3, k)


## An arm is as long as it is: what it is short of the board the body goes after it, the shoulder first, the hips a little.
func _reach_for(hd: Vector3, qh_: Quaternion, qc_: Quaternion, at: Vector3, w: float, who: int, least: float, down := 1.0) -> Array:
	var full: float = float(rig.len_ua[who]) + float(rig.len_la[who]) + 0.06
	var want := full * 0.95
	var hips := hd
	var a := qh_
	var b := qc_
	if down < 1.0:
		# (he bends to it when it comes within reach, not while it is a leg's length away)
		w *= lerpf(smoothstep(2.1, 1.4, (at - rig.shoulder(hd, qh_, qc_, who)).length() / full), 1.0, down)
	for k in 4 if down > 0.99 else 6:
		var sp := rig.shoulder(hips, a, b, who)
		var dv := at - sp
		var need := dv.length() - want
		# softly from a few centimetres before it is short
		need = 0.5 * (need + sqrt(need * need + 0.0004)) if need > -0.2 else 0.0
		if need < 0.001:
			break
		var arm := sp - hips
		var ax := arm.cross(dv)
		if ax.length() > 1e-4:
			var ang := clampf(need / maxf(arm.length(), 0.2) * 1.1, 0.0, 0.16)
			b = (Quaternion(ax.normalized(), ang) * b).normalized()
			a = (Quaternion(ax.normalized(), ang * 0.45) * a).normalized()
		hips += dv.normalized() * minf(need * 0.25, 0.02) * Vector3(1.0, down, 1.0)
	var street := 1.0 if sim.state == SkaterSim.S.AIR and not sim.vert_air and fold_w > 0.02 else 0.0
	if down < 1.0 or street > 0.0:
		# he does not lie down in the air for it: the board comes up to the hand (tracked: the trunk 51 to 53 degrees over, in bowls 46 at the most)
		var up := Bq.inverse() * Vector3.UP
		var flat := (b * Vector3.UP).angle_to(up)
		var most := maxf(deg_to_rad(lerpf(68.0, FLAT_STREET, street)), (qc_ * Vector3.UP).angle_to(up))
		if flat > most:
			var back := RiderRig._arc(b * Vector3.UP, SkaterSim._turn(b * Vector3.UP, up, (flat - most) / flat))
			b = (Quaternion.IDENTITY.slerp(back, maxf(1.0 - down, street)) * b).normalized()
	# nor is the arm folded up under a chest that lies on the knees (tracked: 135 degrees at the elbow); above a wall he hangs from a
	# longer one
	for k in 3:
		var sp := rig.shoulder(hips, a, b, who)
		var dv := at - sp
		var spare := full * least - dv.length()
		if spare < 0.002:
			break
		var arm := sp - hips
		var ax := dv.cross(arm)
		if ax.length() > 1e-4:
			var ang := clampf(spare / maxf(arm.length(), 0.2), 0.0, 0.16)
			b = (Quaternion(ax.normalized(), ang) * b).normalized()
			a = (Quaternion(ax.normalized(), ang * 0.3) * a).normalized()
	return [hd.lerp(hips, w), qh_.slerp(a, w), qc_.slerp(b, w)]


## What the trunk has not gone to the board the board comes to the hand: the legs bring it up.
func _board_to_hand(dt: float) -> void:
	var goal := Vector3.ZERO
	if grab_w <= 0.02:
		grab_need = 9.0
	if grab_w > 0.02 and (sim.grab_id != "" or grab_kept) and sim.state == SkaterSim.S.AIR:
		var sh: Vector3 = rig.g[RiderRig.LUA if grab_hand == 0 else RiderRig.RUA].origin
		var d := sh - (C * (board_local * grab_point) - C.basis * grab_pull)
		# (and half way through the hold the arm bends and pulls it in)
		var arm := (float(rig.len_ua[grab_hand]) + float(rig.len_la[grab_hand]) + 0.06) * (0.955 - 0.20 * _hold_w() * _there_and_back(hold_q, 0.40, 0.56, 0.94))
		var need := d.length() - arm
		# (legs that are just being drawn up bring it to him by themselves)
		var soon := clampf((need - grab_need) / maxf(dt, 0.004) * 0.06, -0.15, 0.0) if grab_need < 9.0 else 0.0
		grab_need = need
		need += soon
		# (as far as knees and chest have room for it: tracked, hips 0.41 to 0.54 m over a board that is held)
		var room := minf(hd_end.distance_to(C * (board_local * Vector3(0, DECK, 0)) - C.basis * grab_pull) - 0.44, leg_spare + grab_pull.length())
		if need > 0.0 and room > 0.0:
			goal = C.basis.inverse() * (d.normalized() * minf(need, minf(room, 0.19))) * (smoothstep(0.30, 0.95, grab_w) * smoothstep(0.10, 0.35, sim.land_t) * (1.0 - big.w))
	if _first:
		grab_pull = Vector3.ZERO
		grab_pull_v = Vector3.ZERO
	var e := RiderRig._ease_to(grab_pull, grab_pull_v, goal, 0.045, dt, 60.0)
	grab_pull = e[0] if (e[0] as Vector3).length() > 1e-4 or goal != Vector3.ZERO else Vector3.ZERO
	grab_pull_v = e[1]


## How far up a sole has to go to be above the board, wherever the board has turned to.
func _over_board(at: Vector3, q: Quaternion) -> float:
	var inv := board_local.affine_inverse()
	var up := inv.basis * Vector3.UP
	var need := 0.0
	for e: float in [-0.10, -0.03, 0.04, 0.10]:
		var p := inv * (at + q * Vector3(0, 0, e))
		# the way up through the board: a box the size of the deck and what is under it
		var t0 := -10.0
		var t1 := 10.0
		for ax in 3:
			var lo: float = [-0.100, DECK - 0.030, -0.40][ax]
			var hi: float = [0.100, DECK, 0.40][ax]
			if absf(up[ax]) < 1e-5:
				if p[ax] < lo or p[ax] > hi:
					t1 = -10.0
			else:
				var a := (lo - p[ax]) / up[ax]
				var b := (hi - p[ax]) / up[ax]
				t0 = maxf(t0, minf(a, b))
				t1 = minf(t1, maxf(a, b))
		if t1 > t0 and t1 > need and t1 < 0.25:
			need = t1
	return need


## How a shoe lies on the deck, so far along it: how much higher than flat in the middle (over the rise of nose and tail, and on its
## edge where it is rolled), and how far it is tipped along the board (rad, the end towards the tail up).
const SHOE_HALF := 0.105               # m from the middle of a sole to where it bends at the toes, and to the heel's edge

static func _lies(z: float, toe: float, roll: float) -> Vector2:
	var e := absf(0.045 * sin(deg_to_rad(toe))) + absf(0.11 * cos(deg_to_rad(toe)))
	var a := Board.rise(z - e)
	var b := Board.rise(z + e)
	return Vector2((a + b) * 0.5 + 0.045 * absf(sin(deg_to_rad(roll))), atan2(b - a, 2.0 * e))


func _solve(dt: float, fi: int, m: float) -> void:
	var fpos := [Vector3.ZERO, Vector3.ZERO]
	var fq := [Quaternion.IDENTITY, Quaternion.IDENTITY]
	var kd := [Vector3.ZERO, Vector3.ZERO]
	var bq := board_local.basis.get_rotation_quaternion()
	var cq := C.basis.get_rotation_quaternion()
	for i in 2:
		var lies := _lies((ft[i] as Vector3).z, ft_toe[i], ft_roll[i])
		var on: Vector3 = board_local * Vector3((ft[i] as Vector3).x, DECK + (ft[i] as Vector3).y + lies.x, (ft[i] as Vector3).z)
		var onq := bq * Quaternion(Vector3.RIGHT, -lies.y) * Quaternion(Vector3.UP, deg_to_rad(ft_toe[i])) * Quaternion(Vector3.BACK, deg_to_rad(ft_roll[i]))
		var heel: float = big.heel[i]
		if heel != 0.0:
			# (on its toes, or on its heel: what it turns about stays where it is)
			var by := deg_to_rad(heel)
			on += onq * (Vector3(0.0, sin(absf(by)), (1.0 - cos(by)) * signf(by)) * SHOE_HALF)
			onq = onq * Quaternion(Vector3.RIGHT, by)
		var w: float = ft_att[i]
		var at: Vector3 = (ft_free[i] as Vector3).lerp(on, w)
		# a shoe over a board that turns is over the whole of it, toes and heel
		var was_over: float = ft_over[i]
		ft_over[i] = was_over * exp(-dt / 0.045)
		if sim.state == SkaterSim.S.AIR and w < 0.99 and off_job[i] == "":
			# (as far as there is leg left to fold)
			var room := maxf(0.0, h.y - comp_now - rig.ankle_h - 0.36 * float(rig.len_ul[0] + rig.len_ll[0]) - at.y)
			ft_over[i] = clampf(minf(_over_board(at, (ft_free_q[i] as Quaternion).slerp(onq, w).normalized()), room), ft_over[i], was_over + 3.0 * dt)
		at.y += ft_over[i]
		foot_vel[i] = (at - (foot_now[i] as Vector3)) / maxf(dt, 1e-4) if not _first else Vector3.ZERO
		foot_now[i] = at
		foot_q_now[i] = (ft_free_q[i] as Quaternion).slerp(onq, w).normalized()
		fpos[i] = C * at
		fq[i] = (cq * (foot_q_now[i] as Quaternion)).normalized()
		var toe_dir: Vector3 = (fq[i] as Quaternion) * Vector3.BACK
		toe_dir.y = 0.0
		var front := i == fi
		var sw: float = (kn[i] - (big.knees_in.x if front else big.knees_in.y) * big.w) * (1.0 if front else -1.0) * m
		var hip_f := (Quaternion(Vector3.UP, sl_h) * qh) * Vector3.BACK
		hip_f.y = 0.0
		hip_f = hip_f.normalized()
		if toe_dir.length() < 0.2:
			toe_dir = hip_f
		# (toes that point away from the hips say less and less about where the knee goes)
		toe_dir = toe_dir.normalized()
		var off := toe_dir.dot(hip_f)
		toe_dir = toe_dir.lerp(hip_f, smoothstep(-0.50, -0.85, off) if sim.state == SkaterSim.S.GRIND or sim.state == SkaterSim.S.AIR else (1.0 if off < -0.4 else 0.0))
		toe_dir = toe_dir.normalized().rotated(Vector3.UP, deg_to_rad(sw))
		# knees follow the toes and the hips
		var want: Vector3 = (toe_dir * 0.75 + hip_f * 0.45 + Vector3(0, 0.15 + (big.knees_up.x if front else big.knees_up.y) * big.w, 0)).normalized()
		if _first:
			kdir[i] = want
			kdir_v[i] = Vector3.ZERO
		else:
			var ks := spring_v(kdir[i], kdir_v[i], want, 0.070, dt)
			kdir[i] = (ks[0] as Vector3).normalized()
			kdir_v[i] = ks[1]
		kd[i] = kdir[i]
	# the hips as drawn: pose, minus what the legs are absorbing, plus the body's own momentum
	var Rh := Quaternion(Vector3.UP, sl_h)
	var qh_ := (Rh * qh).normalized()
	var qc_ := (Quaternion(Vector3.UP, sl_c) * qc).normalized()
	var hd := Rh * h + Basis(Bq).inverse() * carry_now
	var lw_now := global_transform * hd
	if _first:
		lip_h1 = Vector3.INF
		lip_h2 = Vector3.INF
	if sim.state == SkaterSim.S.AIR and sim.vert_air and sim.takeoff_kind in ["pop", "hop"] and not _first or lip_s.length() > 0.0005 and not _first:
		# (off a lip with a pop the board goes another way at once, and the turning of the wall under him is over: hips and trunk go after it)
		var lw := smoothstep(LIP_SOFT_T + 0.04, LIP_SOFT_T, sim.air_t) if sim.state == SkaterSim.S.AIR and sim.vert_air and sim.takeoff_kind in ["pop", "hop"] else 0.0
		# (as much of it as is more than legs let through: what they would have had his hips do in this picture, over that)
		if lip_h1 != Vector3.INF and lip_h2 != Vector3.INF:
			var da := (lw_now - 2.0 * lip_h1 + lip_h2) / maxf(dt * dt, 1e-6)
			if da.length() > LIP_LET:
				lip_sv += da * ((da.length() - LIP_LET) / da.length()) * dt * (LIP_SOFT * lw) * -1.0
		# (a board that flips under him has no room for it)
		var back_ := lerpf(LIP_BACK, 0.022, smoothstep(0.0, 0.35, flip_w))
		var lr := spring_v(lip_s, lip_sv, Vector3.ZERO, back_, dt)
		lip_s = lr[0]
		lip_sv = lr[1]
		hd += Basis(Bq).inverse() * lip_s
	else:
		lip_s = Vector3.ZERO
		lip_sv = Vector3.ZERO
	lip_h2 = lip_h1
	lip_h1 = lw_now
	comp_lim = clampf(hd.y - 0.40, 0.12, 0.43)
	hd.y -= comp_now
	# (he does not sit down on the board: tracked, the hardest landings down stairs end with the hips 0.28 to 0.37 m over it)
	var seat := 0.48 if sim.state == SkaterSim.S.RIDE else 0.42
	seat = lerpf(seat, 0.26, big.w)
	var sits := maxf(0.0, seat - hd.y)
	sits -= 0.11 * (1.0 - exp(-sits / 0.11))
	# (a board that has gone over on to a wall is beside him all at once: he gets away from it as fast as hips do)
	seat_by = 1.0 if sim.state == SkaterSim.S.WALL else seat_by * exp(-dt / 0.10)
	if _first or seat_by < 0.01:
		seat_up = sits
		seat_upv = 0.0
	else:
		var e := RiderRig._ease_to(Vector3(seat_up, 0, 0), Vector3(seat_upv, 0, 0), Vector3(sits, 0, 0), 0.016, dt, 90.0)
		seat_up = (e[0] as Vector3).x
		seat_upv = (e[1] as Vector3).x
	hd.y += lerpf(sits, seat_up, seat_by)
	# a foot off the board stays clear of the hip it belongs to
	for i in 2:
		var loose: float = 1.0 - float(ft_att[i])
		var pull := Vector3.ZERO
		if loose > 0.001:
			var ank: Vector3 = fpos[i] + (fq[i] as Quaternion) * Vector3(0, rig.ankle_h, -rig.sole_shift)
			var dv := ank - (hd + qh_ * (rig.hip_local[i] as Vector3))
			var mn: float = (rig.len_ul[i] + rig.len_ll[i]) * 0.40
			var sm := mn * 1.30
			var dl := dv.length()
			if dl < sm:
				var nl := mn + (sm - mn) * exp(-(sm - dl) / (sm - mn))
				fpos[i] = (fpos[i] as Vector3) + dv / maxf(dl, 0.01) * (nl - dl) * loose
			elif sim.state == SkaterSim.S.AIR:
				# nor further out than a bent leg goes
				var mx0: float = (rig.len_ul[i] + rig.len_ll[i]) * 0.84
				var rm: float = (rig.len_ul[i] + rig.len_ll[i]) * 0.095
				if dl > mx0:
					fpos[i] = (fpos[i] as Vector3) - dv / dl * (dl - mx0 - rm * (1.0 - exp(-(dl - mx0) / rm))) * loose * smoothstep(0.0, 0.12, sim.air_t)
			elif sim.state == SkaterSim.S.RIDE and plant_done and off_job[i] in ["push", "dab"]:
				# the foot that has left the ground follows the hip, it does not hold it back (at the foot of a bank it did)
				var full0: float = rig.len_ul[i] + rig.len_ll[i]
				var mx1 := full0 * 0.925
				var rm1 := full0 * 0.03
				if dl > mx1:
					pull = -dv / dl * (dl - mx1 - rm1 * (1.0 - exp(-(dl - mx1) / rm1))) * loose * smoothstep(0.0, 0.18, push_k)
		foot_in[i] = (foot_in[i] as Vector3).lerp(pull, 1.0 - exp(-dt / (0.010 if pull.length() > (foot_in[i] as Vector3).length() else 0.06)))
		fpos[i] = (fpos[i] as Vector3) + (foot_in[i] as Vector3) * loose
	# a leg folds only so far: past that the hips come up over the foot, as fast as hips do
	var need := 0.0
	leg_spare = 1.0
	for i in 2:
		var on_board: float = ft_att[i]
		if on_board > 0.001:
			var ank: Vector3 = fpos[i] + (fq[i] as Quaternion) * Vector3(0, rig.ankle_h, -rig.sole_shift)
			var dv := hd + qh_ * (rig.hip_local[i] as Vector3) - ank
			var full: float = rig.len_ul[i] + rig.len_ll[i]
			var mn := full * 0.24
			# (with nothing on it a leg folds further)
			var sm := full * lerpf(0.36, 0.31, leg_air)
			var dl := dv.length()
			leg_spare = minf(leg_spare, dl - sm - 0.02)
			if dl < sm:
				var nl := mn + (sm - mn) * exp(-(sm - dl) / (sm - mn))
				var side2 := dv.x * dv.x + dv.z * dv.z
				if nl * nl > side2:
					need = maxf(need, (sqrt(nl * nl - side2) - dv.y) * on_board)
	var fo := spring_f(fold, fold_v, minf(need, 0.30), 0.062 if need > fold else 0.10, dt)
	fold = maxf(fo[0], 0.0)
	fold_v = fo[1]
	hd.y += fold
	_knees_clear(hd, qh_, fpos, fq, kd, dt)
	# (walls and ceilings have the last word)
	var clear_ := _off_the_knees(hd, qh_, qc_, qd, fpos, fq, kd, dt)
	clear_ = _off_the_walls(hd, clear_[0], clear_[1], clear_[2], fpos, fq, kd, dt)
	hd = clear_[0]
	qh_ = clear_[1]
	qc_ = clear_[2]
	var qd_: Quaternion = clear_[3]
	if big.w > 0.0:
		var rb := big.reach(self, hd, qh_, qc_)
		hd = rb[0]
		qh_ = rb[1]
		qc_ = rb[2]
	# legs never stretch: the hips give way first, smoothly
	leg_air = lerpf(leg_air, 1.0 if sim.state == SkaterSim.S.AIR and sim.air_t > 0.12 else 0.0, 1.0 - exp(-dt / (0.10 if sim.state == SkaterSim.S.AIR else 0.25)))
	leg_soft = lerpf(leg_soft, 0.925 if arc_on else lerpf(0.93, 0.970, pump_s), 1.0 - exp(-dt / 0.030) if not _first else 1.0)
	var unheld := hd
	if not _first:
		# what the hips gave they get back slowly, so the legs' own give starts from where the body is
		hd += leg_hold * exp(-dt / lerpf(0.06, 0.15, smoothstep(0.0, 0.05, comp_now)))
	# (the pushing leg goes out straight from a moment before it is on the ground)
	var coming: float = smoothstep(push_dn - 0.07, push_dn, push_q) if push_q >= 0.0 and push_q < push_dn else 0.0
	push_out = 1.0 if planted else maxf(push_out * exp(-dt / 0.07), coming)
	for pass_ in 2:
		for i in 2:
			if ft_att[i] < 0.5 and sim.state == SkaterSim.S.AIR:
				continue
			var ankle: Vector3 = fpos[i] + (fq[i] as Quaternion) * Vector3(0, rig.ankle_h, -rig.sole_shift)
			var hip := hd + qh_ * (rig.hip_local[i] as Vector3)
			var full: float = rig.len_ul[i] + rig.len_ll[i]
			# a leg coming down to land is never nearly straight: a straight knee has to snap to give
			# (and one that has pushed him off comes to its end in its own time)
			var soft := full * lerpf(leg_soft, 0.89, leg_air)
			var mx := full * lerpf(0.985, 0.955, leg_air)
			if off_job[i] in ["push", "dab"]:
				# (a leg that pushes goes out straight)
				soft = lerpf(soft, full * 0.968, push_out)
				mx = lerpf(mx, full * 0.994, push_out)
			var d := ankle - hip
			var L := d.length()
			if L > soft:
				# approach the limit asymptotically instead of hitting it
				var over := L - soft
				var room := mx - soft
				var allowed := soft + room * (1.0 - exp(-over / room))
				hd += d / L * (L - allowed)
	_no_split(hd, qh_, fpos, fq, kd, dt)
	leg_hold = hd - unheld
	hip_low = hd.y - ((Rh * h + Basis(Bq).inverse() * carry_now).y - comp_now)
	if TRACE:
		print("      hd %.4f want %.4f x %.3f z %.3f att %.2f %.2f bp %.2f carry %s up %s" % [hd.y, (Rh * h).y - comp_now, hd.x, hd.z, ft_att[0], ft_att[1], bp.x, carry_now, Bq * Vector3.UP])
	var hand := [null, null]
	if grab_w > 0.02:
		if sim.grab_id != "" or grab_kept:
			grab_at = C * (board_local * grab_point)
		# the elbow keeps to one side of the legs: between the knees for the toe edge, behind them for the heel edge
		var bend := Vector3.ZERO
		var way := Vector3.ZERO
		match grab_was if grab_was != "" else grab_pose.trim_prefix("grab_"):
			"indy":
				bend = Vector3(0.75 * facing, 0.35, -0.8)
			"crail":
				bend = Vector3(1.0 * facing, 0.6, 0.0)
			"mute":
				bend = Vector3(0.6 * facing, 0.6, 0.3)
			"stale":
				bend = Vector3(-0.4 * facing, 0.3, 1.0)
				# (round behind the back leg, there and back)
				# (frontside he comes round to it from further: his hand was before his shin and then behind it, three judges)
				way = Vector3(-0.30 * facing, 0.12, 0.34) * (1.0 + 0.80 * big.front()) * sin(PI * clampf(maxf(grab_w / lerpf(0.94, 0.86, big.w), 0.5 * big.front()), 0.0, 1.0))
		# (a hand that is as good as there is there: what is left of the way is a spring's, not his)
		# (in an air that lasts the palm is on the rail a moment before he has come to it with all of him)
		if way != Vector3.ZERO and big.front() > 0.5:
			# (and not round the front of it, as a hand does that is on its way to the toes)
			rig.reach_t[grab_hand] = maxf(rig.reach_t[grab_hand], RiderRig.REACH)
		hand[grab_hand] = [grab_at + way, lerpf(grab_w, 1.0, smoothstep(lerpf(0.84, 0.70, big.w), lerpf(0.97, 0.90, big.w), grab_w)), bend]
		for w: Array in _planes():
			# (no room beside a wall for a hand to go round the knee)
			if (grab_at - (w[0] as Vector3)).dot(w[1]) < 0.42:
				rig.reach_t[grab_hand] = maxf(rig.reach_t[grab_hand], RiderRig.REACH)
	elif wall_w > 0.02:
		if sim.state == SkaterSim.S.WALL:
			wall_at = global_transform * _wall_point() + sim.wall_n * wall_off
			wall_up = sim.wall_n
		else:
			# off it already: the hand comes away from where it was, as he does
			wall_at += (sim.vel - wall_up * minf(sim.vel.dot(wall_up), 0.0)) * dt
		hand[wall_hand] = [global_transform.affine_inverse() * wall_at, wall_w, Vector3.ZERO]
	rig.hand_ik = hand
	rig.dt = dt if not _first else 1.0
	# (and one that is still on its way round as the air ends goes on at that pace)
	rig.elbow_fast = 9.0 if not _first and big.w > 0.3 else 0.0
	rig.knee_fast = 17.0 if not _first and (big.w > 0.3 or float(rig.knee_way[0]) != 0.0 or float(rig.knee_way[1]) != 0.0) else 0.0
	var hw := global_transform * hd
	hip_wv = (hw - hip_w) / maxf(dt, 1e-4) if not _first else Vector3.ZERO
	hip_w = hw
	hd_end = hd
	var arms_ := _arms_drawn(hd, qh_, qc_, fpos, fq, kd)
	rig.solve(hd, qh_, qc_, qd_, arms_[0], arms_[1], fpos, fq, kd)
	for i in 2:
		if absf(toe_bend[i]) > 0.002:
			_bend_toes(i, fq[i])
	_board_to_hand(dt)
	big.settle(self, dt)
	skel.transform = Transform3D.IDENTITY
	if over.is_valid():
		over.call(dt)
	if rig.dress != null:
		rig.dress.dress(dt)
	if (wall_w > 0.02 or flat_r.length() > 0.002 or flat_k > 0.005) and grab_w <= 0.02:
		# (on its way there an arm is half where it was, and that can be nearer than either end of it: what the hand is short of is what it is told next)
		var off := 0.0
		if sim.state == SkaterSim.S.WALL:
			var palm := skel.get_bone_global_pose(rig.idx[RiderRig.LH if wall_hand == 0 else RiderRig.RH])
			# (as far as it has been turned by now: the arm by itself points its fingers into the wall for as long as he has a hand on it)
			var tip := (palm.basis.orthonormalized() * skel.get_bone_global_rest(rig.idx[RiderRig.LH if wall_hand == 0 else RiderRig.RH]).basis.orthonormalized().inverse()) * Basis(_exp(flat_r)) * Vector3(0.165 if wall_hand == 0 else -0.165, 0, 0)
			off = (global_transform * palm.origin - sim.pos).dot(sim.wall_n)
			# (and with the fingertips first, as long as it does not lie flat)
			off = maxf(lerpf(0.062, 0.034, _lies_flat()) - off, 0.022 - off - (Bq * tip).dot(sim.wall_n) * (1.0 - 0.5 * _lies_flat())) + 0.006
		if off > 0.0:
			wall_off = clampf(wall_off + off * (1.0 - exp(-dt / 0.020)), -0.08, 0.14)
		else:
			# (an arm is told where its palm is to be, as if that went straight on from it: a hand that is bent back flat has its wrist there)
			wall_off = maxf(lerpf(wall_off * exp(-dt / 0.08), wall_off + off * (1.0 - exp(-dt / 0.06)), _lies_flat()), -0.08)
		_flat_hand(wall_hand, smoothstep(0.20, 0.70, wall_w))
	else:
		wall_off = 0.0
		flat_r = Vector3.ZERO
		flat_v = Vector3.ZERO
		flat_k = 0.0


## A shoe bends at the ball: the toes stay on the ground while the heel comes up.
func _bend_toes(i: int, q: Quaternion) -> void:
	var b := RiderRig.LT if i == 0 else RiderRig.RT
	rig._chain(b, (q * Quaternion(Vector3.RIGHT, -float(toe_bend[i]))).normalized())
	var l: Transform3D = (rig.g[rig.parent[b]] as Transform3D).affine_inverse() * (rig.g[b] as Transform3D)
	rig.skel.set_bone_pose_rotation(rig.idx[b], l.basis.get_rotation_quaternion())
