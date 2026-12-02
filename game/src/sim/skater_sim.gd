class_name SkaterSim
extends RefCounted
## The skater as a simulation: one board, one body, explicit states, 120 ticks a second.
## No nodes, no animation, no randomness that is not seeded. Everything the animator, the
## camera, the sound and the score need is in public fields and in `events`.

enum S { RIDE, AIR, GRIND, WALL, BAIL }

const B_POP := 1
const B_FLIP := 2
const B_GRAB := 4
const B_LOCK := 8
const B_LEFT := 16
const B_RIGHT := 32
const B_PUSH := 64

# ---- tuning -------------------------------------------------------------------------
const G := 9.81
const AXLE := 0.19               # half wheelbase
const DECK_HALF := 0.40
const POP_DELAY := 0.0250        # tail strike, three ticks
const POP_V_MIN := 2.60
const POP_V_MAX := 4.20
const LOAD_FULL := 0.30            # POP held this long is the whole jump
const EARLY_LIP := 0.21            # seconds before a lip in which POP let go on the wall is the jump at the lip ...
const EARLY_LOSS := 0.45           # ... and what it loses for that
const COYOTE := 0.14             # seconds after the last wheel has left in which a pop is still one
const LATE_POP := 0.14           # ... and in which it loses LATE_LOSS of itself: at their end it is a lift of the knees, the fall goes on
const LATE_LOSS := 0.70
const REST_W := 20.0              # 1/s: how quickly what lay between body and board goes out of it when legs go off in the air
const HELD_OFF := 0.28             # m: POP held over the edge of a drop of this and more is a jump at the edge (less he just rolls off)
const MEANT := 0.13                # seconds after a jump that came by itself in which POP let go says that it was meant
const LATE_FREE := 0.04           # (so long after the last wheel the tail is still over the edge: a hand's moment)
# Legs. A board goes up higher than the body that jumps: it is brought up under it. The tracked ollies (tools/measure/ollies.py) take
# 0.61 to 0.79 of the time a stone takes to where the board goes; the bigger the jump, the more of it is legs.
const LEGS_SMALL := 0.80         # how much of the smallest jump (POP_V_MIN, what a stone would need) is the body's
const LEGS_BIG := 0.71           # ... and of the whole one
const RAMP_V0 := 0.4             # m/s upwards the ramp gives him: from here on the jump is more and more the ramp's
const RAMP_V1 := 2.2             # ... and all of it
const CRUISE := 6.0
const CRUISE_HARD := 8.45
# ("Speed" in Settings, Ryan, Dec 2: beside the Tony Hawk games "it is obvious that ours is like much slower"; "Let's go with the bolder option". Fast is as the game comes;
# a simulation is Usual until it is told (session.gd), so tapes, tests and the title's rides are what they were. Theirs: 13.5 and 17.7 m/s; filmed people 3.3.)
const FAST_CRUISE := 8.0
const FAST_CRUISE_HARD := 12.0
var fast := false
# A push, from eleven of eight real skaters between 1.5 and 5.4 m/s (Ryan: "doesn't really feel long enough ... turns back ... too quickly"):
# the foot is on the ground 0.17 to 0.36 s, the shorter the faster he rolls, and 0.36 to 0.57 s in the air before it is on the board.
const PUSH_ON := 0.14            # the shortest it is on the ground
const PUSH_AIR := 0.47           # from the toes leaving the ground to the foot over the bolts
const PUSH_AGAIN := 0.22         # with PUSH held: until the foot goes down again
const SPEED_CAP := 14.0
const BRAKE := 6.5
const PUMP_T := 0.55              # seconds of pumping in one push of the legs
const PUMP_V := 9.8               # m/s at the foot of a wall beyond which there is nothing to be had by it
const PUMP_SELF := 6.4            # ... as far as the legs go by themselves
const PUMP_SELF_HARD := 8.6       # ... with PUSH held
const PUMP_TOLD := 0.5            # what one push of the legs must have given to be told
const PLANT_MAX := 6.8            # m/s into a wall that legs can turn upwards
const KNEES_T := 0.14             # seconds ahead in which knees are drawn up over an edge
const LIFT_MAX := 0.145           # how much too low the board may come to it
const KNEES_MOST := 0.20          # how far knees bring it up in one flight, whatever comes
const GRIP := 9.0                 # m/s2 to the side that wheels hold in a carve
const AIR_STEER := 22.0           # degrees a hop is turned by the stick alone
const BIG_AIR := 0.85             # seconds of air from which the stick spins him
const NOSE_FIRST := 112.0         # degrees he turns in the air to come down nose first rather than fakie
const REACH := 0.28              # how far legs can extend to keep wheels down over a crest
const WALL_V := 1.5               # m/s along a wall to ride it
const WALL_STEEP := 1.1           # ... and so many times as fast into it, no more
const WALL_SWING := 7.0               # m/s: legs swinging the board to a wall he has touched
const WALL_REACH := 0.19              # metres the wheels may have to go to it then
const ACROSS := 1.46              # metres across from a wall a man takes up
const WALL_LATE := 0.24           # seconds after touching it in which LOCK still finds it
const WALL_BESIDE := 0.80         # a wall this near beside him is jumped to
const WALL_N := 0.55             # normals below this against board up are walls
const STUMBLE_V := 2.5           # speed into a thing below which nothing happens but a bump
const DOWN_T := 2.6              # he is back on his board this long after a fall, or sooner if asked
const WAIT_T := 7.5              # ... or, where there is a body to be seen, when that is up, and this long at the most
const FALL_R := 0.25              # a fall is a ball that slides: this big,
const FALL_UP := 0.30             # and its middle this far over the place that is told, once he lies
const BACK_V := 2.4              # ... rolling this fast (a kerb in his way is stepped up at that)
const TAP_FROM := 0.10            # so long after a fall has begun a tap of POP is meant for it (what is pressed in the moment of the blow was to be a jump)
const CHEST_OFF := 0.66          # ... and his chest is turned that far to the toe side of the way he rolls (measured: t26, 22 to 60 degrees)
const BACK_FAR := 9.0            # ... and it is free that far, rather
const BAIL_V := 5.0              # and above which it is a fall
const GLANCE := 0.50             # shallower than this (sine of the angle) and it takes one step more
const NARROW := 0.42             # ... but a post or a free corner does not turn him by more than this without a flinch
const HOP_V := 2.5               # slower than this into a kerb and the wheels are lifted on to it; faster it takes a crouch
const STUMBLE_T := 0.55
const BODY_R := 0.22             # his own half width, for what he is about to meet
const TURNS_TO := 0.93            # off a wall he comes round nose first for whatever is no flatter than that (21 degrees)
const UP_WALL := 2.1              # rad/s: crouched for the lip over him and with the stick left alone he comes round to straight up
const UP_LEFT := 0.05             # ... but for three degrees: nobody is a plumb line
const LAND_REST := 0.8            # s after a landing before he pushes by himself
const STAND_V := 0.35             # m/s under which one who brakes has stopped
const STAND_OUT := 1.5            # m/s from which he rolls again, whatever gave it him
const STAND_UP := 0.9925          # ... on what is no steeper than this (7 degrees: the haul road has 5)
const STAND_TURN := 140.0         # deg/s he turns on the spot
const STAND_NOSE := 0.41          # ... with room for the whole board (NOSE: what rolls at something gives a little)
const STAND_STEP := 0.9           # m/s he steps aside with, where the board would be over an edge or in a wall
const STAND_FAR := 0.40           # m from where he came to stand, at most
const REST_V := 0.12              # m/s at which one who pushes only when told has rolled out
const LAND_PUSH := 12.0           # m/s2: ... so quickly
const LAND_KEEP := 0.5            # of what a clean landing in the wall he has left would take of his speed stays with him: he comes down crouched, and pumps it
const WALL_HEAVY := 0.82           # of his weight that pulls him down a wall he rides, with no speed along it ...
const WALL_LIGHT := 0.38           # ... and at 5 m/s and more, on the way down
const WALK := 1.5                # m/s: what takes less than a walking pace from him is a brush: told at once, and it ends nothing
const BRUSH := 0.55              # ... and less than this is nothing
const SHOVED_LEAST := 0.22       # m/s a touch has to take from him in a tick to be one of those that turn him (the stick into the side of something is none)
const STEPS_OFF := 4             # stairs rattled down on the wheels, or dropped past, until he is off balance
const STEPS_FALL := 6            # ... and until he is off the board
const STEP_RISE := 0.155         # how much of a drop is one of them
const STEPS_HARD := 3.4          # m/s: a drop on to the edges of steps that nobody rides away from
# Balance. The needle goes outwards by itself, the faster the further off it is (so many times what it is off, a second), but never faster than
# an eye and a hand can follow; a key moves it, and what the key has moved it by it keeps: there is no swing in it that goes on by itself.
const BAL_T := 0.35              # seconds on an edge before it has to be balanced
const BAL_OUT := 1.35            # 1/s: how fast what is off grows on an edge, at first
const BAL_OUT_T := 0.22          # ... and so much more with every second on it
const BAL_OUT_LOAD := 0.055      # ... and with every balance spent in this line
const BAL_OUT_MOST := 0.55       # (no more than this of that)
const MAN_OUT := 2.0             # the same in a manual, at first
const MAN_OUT_T := 0.35
const STALL_OUT := 0.8           # ... and set down on a coping
const BAL_FAST := 0.95           # halves of the arc a second it goes outwards by itself at most, at first
const BAL_FAST_T := 0.10         # ... and so much more with every second
const BAL_D := 8.0               # 1/s: how quickly it takes up a speed, and loses it again
const BAL_KEY := 18.0            # what a key does to it (2.25 halves of the arc a second, held)
const BAL_RED := 0.72            # from here on it is red
const KINK_T := 0.35             # seconds between two kinks that shake him
const BAL_KINK := 1.4            # what a kink adds of what he leans already, a radian
const BAL_HARD := {"5050": 0.92, "50": 1.12, "nose": 1.12, "crook": 1.12, "smith": 1.15, "feeble": 1.12, "board": 1.0, "lip": 1.05, "noseslide": 1.0, "tailslide": 1.05}
const LOCK_SIDE := 0.10
const MOVED := 0.117             # m: so far, and no further, a lock moves the board to the side, from where its own flight had it to where it lies on the edge
const SMITH_IN := 0.42             # sine of how far the board may be turned towards the ledge for a smith grind
const MOVED_END := 0.070           # ... for what turns about its nose or its tail as it lies down there: that moves the middle of it some more
# where the middle of the board lies beside an edge that is ground (m, + in front of what the edge belongs to, - over it; beside a bar + on the side it came from): as it is drawn (t43's table)
const LIES := {"5050": -0.042, "50": -0.035, "nose": -0.035, "crook": 0.04, "smith": 0.035, "feeble": 0.035, "board": -0.087, "lip": -0.087, "noseslide": 0.24, "tailslide": 0.24}
const LIES_BAR := {"5050": 0.0, "50": 0.0, "nose": 0.0, "crook": 0.077, "smith": 0.07, "feeble": -0.07, "board": 0.0, "lip": 0.0, "noseslide": 0.265, "tailslide": 0.265}
const TURNED_TO := 0.12          # seconds of the stick for a slide after which the board has been turned across for it
const DECK_SIDE := 0.1025          # half a deck
const BAR_SIDE := 0.1275           # ... and half a bar: this is where wood meets steel
const LOCK_KEEP := 0.10            # LOCK let go this long before contact still counts
const FLICK_WAIT := 0.15           # FLIP while POP is held waits this long for POP to be let go
const LOCK_LOW := -0.09
const LOCK_ANGLE := 50.0
const AIM_MAX_OFF := 0.35          # m: how far somebody who leans to it in the air comes to the side for an edge ...
const MISS_FAR := 1.30            # an edge further away than this was not meant
const MISS_BESIDE := 0.85         # ... nor one beside his way, if he did not lean to it
const MISS_LATE := 0.45           # ... and for whoever put LOCK down only on his way down again, this far (what he wants may be a manual)
const MISS_LATE_T := 0.26         # ... which is so long after the pop
const MISS_SOON := 2.0            # metres after he is down in which his way would have met it: he jumped too early
const AIM_MAX_DV := 1.00           # ... and how fast (m/s)
const PUSH_OFF_T := 0.115         # seconds after the pop in which that is still the jump itself
const LEAN_OFF := 0.75             # m: how far to the side of the arc an edge may be for whoever leans to it as he jumps (the stick, or the carve he is in),
const LEAN_DV := 1.00              # ... and how much faster legs send him there (m/s)
const AIM_REST := 0.14            # m: no further from the edge than this is the middle of the board then
const DRIFT := 1.5                # m/s2: what the stick moves him to the side in the air
const LOCK_HIGH := 0.0995          # m over an edge: from higher than that nobody is taken down to it (PROMPT: 0.10)
const UNASKED := 0.10              # m: no further than this from where the board lies may anybody else come down for the jump to be made as high as the edge needs
const AIM_TOUCH := 0.095          # so far from the middle of the board to the edge is as good as over it: the wood is
const WOOD := 0.36                # how far along it from its middle the board takes an edge that it comes to at an angle (the truck, and the nose before it kicks up)
const WOOD_FROM := 0.066           # (3.8 degrees: along it, for that)
const WOOD_T := 0.11              # ... if it would be there by itself in so many seconds: an edge that is taken moves nobody to the side faster than he came
const RETAKE_T := 0.20            # seconds after a pop out of a grind in which the same edge is not taken again
const SPIN_OUT := 0.18            # seconds after TURN is let go in which a landing is still part of the turn: it slides round
const LEAN_MAX := 14.0            # later in the air: how hard the feet can put the board to the side (m/s2)
const LEAN_BODY := 7.0            # ... of which the body goes along with this much; the rest is the feet alone
const FIT_MIN := 1.9              # with LOCK the pop is the size the edge needs: no less than this (m/s), no more than a full one
const KNEES_FREE := 0.02          # (all but) clear of everything on the way
const KNEES_OVER := 0.10          # what knees make up for on the way over the front of an edge
const FLICK_MAX := 1.75          # a late flick goes round this much faster, never more
const FLICK_KEEP := 0.30          # a flick that goes with a pop waits this long for the feet
const GRAB_KEEP := 0.95          # seconds that a GRAB pressed on the way up a wall, or crouched, is remembered for the air
const FLICK_LIP := 0.95           # ... and on the way up a wall, where a hop gives no room for it, for the lip
const FLOWN_OFF := 0.12          # m above or below where he left the ground, to be something flown over
const FLOWN_FAR := 3.0             # metres under the board that are still under him
const FLICK_NONE := 0.07         # seconds before the ground in which a foot can no longer start one
const HOLD_MAX := 4.6            # m/s into the ground with a hand still on the board that legs alone can save
const SPIN_HELP := 75.0          # degrees a second, in the last third of a second, a spin let go of is brought round by
const TURNED := 0.44              # rad: turned by more than this, by however many touches, and he has to put a foot down
const TURNED_FLAT := 0.52         # ... along a straight wall
const TURNED_T := 0.25           # ... within about so many seconds
const HUNG := 0.30               # this long after that he falls if he is still on it
const HUNG_V := 2.4                # m/s on to a bar with the deck or the trucks, no lock: nobody stays on the board (slower he is tipped off it)
const LOCK_AT_ONCE := 0.06       # LOCK this long after a hard touch of a wall was still meant for it
const CAME_FROM := 0.12           # m to the side of an edge: less, and he came along it
const SPIN_RATE := 500.0         # degrees a second with TURN held (470 left one shaken 360 in four short)
const WIND_FROM := 0.10          # seconds of TURN with the legs loaded that wind nothing up yet (a press meant for the pop, a tenth early),
const WIND_T := 0.12             # ... and then until the shoulders are wound up
const SLIDE_TAP := 0.22          # TURN let go of sooner than this is a revert; POP pressed sooner than this after it, a spin
const WOUND_MORE := 0.32         # ... and how much faster than SPIN_RATE he turns then: a whole turn fits a whole ollie, for who winds up
const SPIN_SHORT := 60.0         # degrees short of coming round that are slid, not well
const SPIN_YOUNG := 135.0        # a turn begun for a slide, not a spin
const SPIN_FAST := 250.0         # degrees a second: nobody stops that with wheels on the ground
const TIP_MOST := 0.65            # m: a drop no bigger than this he tips off with half a board over it and no speed; from a bigger one he steps back
const STALL_MAX := 3.2
const STALL_V := 1.95             # up the wall, a hand's height under the coping: so fast he is set down on it (what a tick takes of it is no stop: under 2 m/s)
const STALL_V_TOP := 1.95         # ... and so fast as he comes by it; faster and it is left behind, and met again from above
const ABSORB := 10.0              # m/s2: what legs take out of him on the way up to a coping LOCK is held for
const ABSORB_V := 4.9             # m/s at the coping, if they did not: more than this they cannot
const LIP_FALL := 4.6             # m/s: coming down on a coping faster than this nobody stays on it
const LIP_LEAN := 6.0             # m/s2 that he leans in or out to come down on it
const LIP_REACH := 0.115          # m: the trucks, to either side of it
const LIP_ALONG := 1.3            # m/s along it: faster than this it is a grind, slower he stands on it
const LIP_POP := 0.40             # m over the coping: with LOCK held a pop at the lip is no bigger than this (as it is the size the edge needs elsewhere)
const DROP_KEEP := 0.50            # of what he rolled over the lip with at 5.5 m/s and more (as energy) goes down the wall with him (of 2.5 m/s and less: all)
const DROP_V := 4.8               # m/s: rolling over a lip no faster than this he drops in; faster he flies, as its shape says
const DROP_FWD := 6.0             # ... with forward held, for whoever wants down it
const DROP_T := 0.36              # seconds from the front wheels over the coping to all of them on the wall
const OUT_VY := 0.25              # m/s: ... and so fast he comes up off it there
const ON_WHEELS := 0.06           # m under an edge: ground that has come up to that beside it takes the wheels
const HANGER := 0.022            # wheel bottoms hang this far under the edge in a grind
const DECK_UNDER := 0.085        # deck underside above wheel bottoms (slides)
const IMPACT_BAIL := 11.5
const SCRUB_T := 0.28             # what a bad landing or a knock costs is paid over this long (s)
const UNDER := 0.085              # the deck's underside over the wheels' bottoms
const ASKEW_DEEP := 0.0235       # dropping in askew: no deeper is the shallower truck in the corner (m),
const ASKEW_SOFT := 0.004        # and it comes to it softly, from so much before it
const MID := 0.165               # middle of the skater at board height: it is always on the free side of everything
const NOSE := 0.33
const CHEST := 0.90
const LEG_LO := 0.27             # the legs are a capsule from here to the head
const LEG_R := 0.11
const BARK := "bark"             # what trees are made of (nobody skates one: no wall, no ground)
const IN_TREE := "Caught in the tree"

const FRICTION := {
	"smooth": 0.10, "concrete": 0.13, "asphalt": 0.22, "brick": 0.26, "granite": 0.14, "tile": 0.10,
	"wood": 0.14, "bark": 0.14, "steel": 0.12, "gravel": 2.6, "grass": 3.2, "leaves": 0.8, "rough": 0.3,
}
const GRIND_FRICTION := {
	"steel": 0.45, "granite": 0.85, "concrete": 0.95, "smooth": 0.9, "wood": 0.8, "bark": 0.8, "brick": 1.7, "stone": 1.1, "coping": 0.7, "tile": 0.8,
}

## roll: turns of the board round its long axis per cycle (+ = kickflip way for a regular rider)
## yaw: half turns per cycle (+ = backside / scoop behind for regular), dur: seconds per cycle
const FLIPS := {
	"kickflip": {"name": "Kickflip", "roll": 1, "yaw": 0, "dur": 0.36, "pts": 120},
	"heelflip": {"name": "Heelflip", "roll": -1, "yaw": 0, "dur": 0.36, "pts": 120},
	"shove": {"name": "Pop Shove-It", "roll": 0, "yaw": 1, "dur": 0.34, "pts": 100},
	"fs_shove": {"name": "Frontside Shove-It", "roll": 0, "yaw": -1, "dur": 0.34, "pts": 110},
	"treflip": {"name": "360 Flip", "roll": 1, "yaw": 2, "dur": 0.46, "pts": 260},
	"laser": {"name": "Laser Flip", "roll": -1, "yaw": -2, "dur": 0.48, "pts": 290},
	"hardflip": {"name": "Hardflip", "roll": 1, "yaw": -1, "dur": 0.42, "pts": 220},
	"inward": {"name": "Inward Heelflip", "roll": -1, "yaw": 1, "dur": 0.42, "pts": 220},
}
const GRABS := {
	"indy": {"name": "Indy", "pts": 80}, "melon": {"name": "Melon", "pts": 80},
	"nose": {"name": "Nosegrab", "pts": 80}, "tail": {"name": "Tailgrab", "pts": 80},
	"mute": {"name": "Mute", "pts": 90}, "stale": {"name": "Stalefish", "pts": 100},
	"method": {"name": "Method", "pts": 120}, "crail": {"name": "Crail", "pts": 120},
}
const GRINDS := {
	"5050": {"name": "50-50", "pts": 100, "slide": false}, "50": {"name": "5-0", "pts": 120, "slide": false},
	"nose": {"name": "Nosegrind", "pts": 130, "slide": false}, "crook": {"name": "Crooked Grind", "pts": 160, "slide": false},
	"smith": {"name": "Smith Grind", "pts": 170, "slide": false}, "feeble": {"name": "Feeble Grind", "pts": 160, "slide": false},
	"board": {"name": "Boardslide", "pts": 120, "slide": true}, "lip": {"name": "Lipslide", "pts": 150, "slide": true},
	"noseslide": {"name": "Noseslide", "pts": 130, "slide": true}, "tailslide": {"name": "Tailslide", "pts": 160, "slide": true},
}

# ---- world --------------------------------------------------------------------------
var wq: WorldQuery
var edges: EdgeSet
var rng := RandomNumberGenerator.new()

# ---- state --------------------------------------------------------------------------
var state: int = S.RIDE
var time := 0.0
var ticks := 0
var pos := Vector3.ZERO          # ground point midway between the trucks (wheel bottoms)
var vel := Vector3.ZERO
var up := Vector3.UP             # board normal (no flip, no pitch)
var fwd := Vector3(0, 0, -1)     # direction of travel side of the board
var goofy := false               # natural stance of this skater
var switched := false            # riding with the other foot in front (switch or fakie)
var surf := "concrete"
var surf_group := 0              # obstacle number of the surface under the wheels
var grounded := true
var events: Array = []

var loading := false
var late_t := -9.0               # when a jump last came by itself
var pop_late := false            # this jump came by itself, at the last moment
var load_t := 0.0
var pop_wait := -1.0
var pop_early := 0.0             # seconds since a pop was asked for in the air, just before a landing
var pop_pow := 0.0
var pop_nose := false
var held_off := false            # POP is down, and he could not load yet: off balance
var nose_arm := false            # forward has been let go since the load began: pressing it now loads the nose
var coyote := 0.0
var legs_t := -1.0               # seconds since the jump whose legs these are, -1: none
var rest_y := 0.0                # metres that were between body and board when legs went off in the air, going out of it since ...
var rest_t := 0.0                # ... so long
var legs_T := 0.0                # how long that jump takes on the flat
var legs_A := 0.0                # how far the board is brought up under him, at most
var legs_mix := 0.0              # how much of the jump was a ramp's (which no legs shorten)
var off_t := 0.0                 # how long no wheel had touched anything when he was said to be in the air
var since_land := 9.0
var land_quality := 2            # 0 sketchy 1 clean 2 perfect
var land_impact := 0.0

var push_t := -1.0               # seconds into the current push, -1 when not pushing
var push_down := 0.15            # when in it the foot comes down, for how long it is down,
var push_on := 0.36
var push_hard := false           # it was asked for with PUSH: it is as long and as strong as if the key were held to its end
var push_len := 0.98             # ... and when it is over the bolts again: told when a push begins
var push_rest := 0.0
var foot_t := 0.0                # seconds until a pushing foot is back on the board, 0 when it is on
var man_want := 0                # a manual asked for while the foot is still coming back: 1 tail, -1 nose
var man_slide := false           # ... or while the board is still being brought round from a landing
var braking := 0.0
var stands := false              # braked to a standstill: he stands until he pushes (or is rolled, falls, leaves the ground)
var stand_t := 0.0               # ... for so long
var stand_turn := 0.0            # ... and turns on the spot (-1..1, + to the right)
var stand_keep := false          # braked to a standstill, but off it again without a push (popped, over an edge, down a slope): he means to stand
var stand_p := Vector3.ZERO      # where he came to stand
var stand_q := Vector3.INF       # where he is stepping to, ...
var stand_f := Vector3.ZERO      # ... which way the board is to lie there, ...
var stand_left := 0              # ... and for how many ticks more he tries
var stand_stop := 0              # the way he cannot turn any further (1 to the left, -1)
var _lay := 1.0                  # the steeper ground of the two under the trucks (its normal's y)
var own_push := true             # he pushes by himself; false: only with W or PUSH held (the session's: a reset or a snapshot leaves it)
var steer := 0.0                 # smoothed steering -1..1 (for lean)
var lat_acc := 0.0               # lateral acceleration felt (for lean)
var sep := 0.0                   # how far the body has come up off its legs over a crest
var sep_v := 0.0
var curve_acc := 0.0             # acceleration into the surface from its curvature (pumping)
var pump_left := 0.0             # what is left of this push of the legs (s)
var pump_y := 0.0                # height of the foot of the wall he is on
var pump_gain := 0.0             # what this push of the legs has given (m/s)

var manual := 0                  # 0 none, 1 manual, -1 nose manual
var manual_t := 0.0
var bal := 0.0
var bal_v := 0.0
var bal_stick := 0.0             # the stick that chose the grind is no hand on the balance until it has been let go
var bal_load := 0.0              # how many balances were already spent in this line
var slide_dir := 0               # powerslide / revert: -1 left, 1 right
var slide_t := 0.0
var slide_yaw := 0.0             # degrees the board is turned from travel
var slide_over := false          # POP went down as it began: it was no slide, TURN winds up a spin, and the board comes back
var reverting := false
var deck_turns := 0              # how often the board has been turned under the feet on the ground (for the animator)

var air_t := 0.0
var takeoff_pos := Vector3.ZERO
var takeoff_up := Vector3.UP
var takeoff_vel := Vector3.ZERO
var roll_vel := Vector3.ZERO     # ... and what it was before the legs did anything: which way he was riding the slope
var takeoff_kind := ""           # pop, roll, end, wall
var apex_y := 0.0
var spin_v := 0.0                # deg/s, + = right (clockwise from above the board)
var spin_total := 0.0            # player's own spin, degrees
var spin_hold := 0.0
var air_steer := 0.0             # radians the stick has turned him off his way in a hop
var face_v := 0.0                # deg/s at which he is being brought round to the way he will roll
var stick_done := false          # a spin by the stick has been ended in time for the landing
var auto_turn := 0.0             # vert: degrees still to turn by itself
var auto_turn_dir := 0
var to_fakie := false            # vert: back was held as he left the wall, and is
var land_t := 1.0                # predicted seconds to touchdown
var land_pos := Vector3.ZERO
var land_n := Vector3.UP
var land_known := false
var _pred_age := 0
var vert_air := false
var orient_w := 0.0              # how fast the board is being brought round, rad/s

var flip_id := ""
var flip_phase := 0.0
var flip_cycles := 0
var flip_held := false
var flip_rel_t := 9.0
var flip_caught_t := 9.0         # seconds since last catch
var flip_rate := 1.0             # how fast the board is going round
var flip_buf := false            # a flick waiting for the feet to be ready
var flip_buf_t := 0.0
var flip_keep := 0.30            # how long it waits: up a wall until he is over its lip
var flip_buf_x := 0.0
var flip_buf_y := 0.0
var off_end := false             # this air began where a ledge or a rail ended
var flick_wait := -1.0           # since FLIP was pressed with POP still held; -1: not waiting
var lock_rel_t := 9.0            # since LOCK was last down
var lock_air := false            # LOCK has been down in this air
var lock_man := false            # LOCK is still the one of the manual he has rolled off in: an edge asks for a new one
var lock_first := 9.0            # ... and first went down so long after it began
var left_pos := Vector3.ZERO     # where the wheels (or trucks) last were on something
var feet_kick := Vector3.ZERO    # what the feet alone did to the speed of the board this tick
var flip_roll := 0.0             # total turns, for the animator
var flip_yaw := 0.0              # total half turns, for the animator
var board_rev := false           # board has been turned an odd number of half turns under the feet
var grab_id := ""
var grab_t := 0.0
var grab_out := 0.0
var grab_buf_t := -1.0          # seconds since GRAB was pressed (and perhaps let go again) on the way to a jump; -1: it was not
var grab_buf := Vector2.ZERO
var grab_hold := 0.0             # ... held at least so long then
var grab_wait := false           # GRAB was already held when he left the ground
var flown: Array = []            # the obstacles he has had under him in this air
var tricks_this_air := 0

var grind_poly := -1
var grind_s := 0.0
var grind_dir := 1
var grind_v := 0.0
var grind_type := ""
var grind_side := 1              # +1 the solid/edge body is to the rider's right
var grind_fs := false
var grind_t := 0.0
var out_up := 0.0                # so fast he came up off the end of an edge that runs out (until he has landed, or popped instead)
var kink_t := 9.0                # since a kink shook him
var _lean_only := false
var _fit := ""                   # which grind the next _start_grind is (found out by whoever calls it; else it finds out itself)
var grind_lie := Vector3.ZERO    # from the edge to the middle of the board, as it lies on it
var slide_stick := 0.0           # seconds the stick has asked for a nose or tail slide in this air
var grind_len := 0.0
var stall := false               # set down on the coping, going nowhere
var stall_q0 := Quaternion.IDENTITY   # how the board came up, and how it sits
var stall_q1 := Quaternion.IDENTITY
var snap_off := Vector3.ZERO     # leftover offset at lock-on, decays; visual only
var snap_v := Vector3.ZERO
var lock_cool := 0.0
var last_poly := -1
var last_t := -9.0               # ... and when he left it
var popped_off := false          # ... which was left by a pop: LOCK takes it again (RETAKE_T)
var pop_lean := 0.0              # the stick, or the carve he was in, as he left the ground: the side he leans to
var aim_dv := Vector3.ZERO       # lateral velocity still to be added by aiming
var aim_t := 0.0
var aim_poly := -1
var aim_own := false             # ... that he comes down on by his own flight: the jump was only made to fit
var aim_total := 0.0
var aim_in := -1.0               # seconds until the board is there
var aim_vy := 0.0                # what is left to add to the rise, as long as he is still leaving the ground
var pop_most := POP_V_MAX        # what LOCK may make of this jump: no more than a full one, and of a late one no more than was left of it
var pop_v := 0.0                 # what the legs gave at the last pop
var turn_rel := 9.0              # seconds since TURN was let go in the air

var wall_n := Vector3.ZERO
var wall_t := 0.0
var wall_plant := 0.0            # > 0: straight up it and back, and how fast he will come off it
var touch_n := Vector3.ZERO      # the wall he last touched in this air, and how long ago
var touch_t := 9.0
var touch_v := 0.0               # how hard
var wall_gave := Vector3.ZERO     # what that has sent him to it with so far
var wall_aim := false            # he has jumped towards a wall beside him
var wall_hopped := false         # a hop along a wall has been given, and LOCK has been down ever since (and no wall been ridden)
var wall_hop_t := 9.0            # ... so long ago
var wall_rides := 0              # walls that have been ridden since he was last on the ground or on an edge (only the first gives anything up, and only one pop off one)
var wall_popped := false

var stumble_t := 0.0             # > 0 while catching balance after a knock
var shoved := 0.0                # rad he was turned by low, narrow or round things just now
var shove_dv := 0.0              # what those touches took from him, m/s
var shove_v := 0.0               # and how fast he came
var shoved_flat := true           # along a straight side and nothing else
var _met := ""                   # what did it
var _met_flat := true
var step_y := 0.0                # height of the last stair felt
var steps := 0                   # steps of a flight rattled down lately
var step_t := -9.0
var clipped := false             # knocked something in the air: comes down stumbling
var clip_why := ""               # ... and what it was
var rough := false               # brushed something in the air: lands badly, but lands
var stick_kept := false          # the stick is still where it was for a flick or a grab: that is not a spin
var turn_spin := false           # TURN has been down in this air
var wind_t := 0.0                # seconds TURN has been down while the legs are loaded, + right
var wound := 0.0                 # how far the shoulders are wound up for a spin by that: -1 left to 1 right
var spin_wound := 0.0            # how much of that is in the spin of this air
var fwd_press := 9.0             # seconds since the stick was last pushed forward
var fwd_lips := 0                # lips he has come up to with it held since, one soon after the other
var fwd_lip_at := -9.0
var _fwd_was := false
var lip_poly := -1               # the coping he left by, as long as he is in that air
var lip_high := false            # LOCK asked for it, and he comes down on it too fast
var drop_t := -1.0               # seconds into a drop-in, -1: none
var drop_c := Vector3.ZERO       # the place on the coping, the way out over the wall, and the wall's end of it: where, which way up, which way on, how fast
var drop_d := Vector3.ZERO
var drop_u := Vector3.ZERO
var drop_f := Vector3.ZERO
var drop_v := 0.0
var drop_k := 0.0                # how far along the board the coping was when it began
var lip_h := Vector3.ZERO        # horizontal direction out of the wall this air left
var bail_t := 0.0
var bail_why := ""
var bail_vel := Vector3.ZERO
var waits := false               # there is a body to be seen that falls and gets up in its own time (kept with the tape: Session.downs)
var is_up := false               # ... it is up
var taped := false               # ... and the tape that is played says when: nothing is asked
var hurried := -1.0              # since when (bail_t) it makes haste: who asks to go on makes it get up at once and run, who asks again is put on his board
var lies_at := Vector3.INF       # ... and where it is
var lies_dir := Vector3.ZERO     # ... and which way it faces (zero: it does not say)
var lies_still := false          # ... and he is put on his board there and stands, until he pushes (kept with the tape; a tape from before does not say it: he rolls)
var tapped := 0                  # how often POP has been pressed since he fell, where there is a body to be seen
var bail_off := Vector3.UP * 0.3  # from the place a fall tells (pos) to the middle of the ball that slides
var bail_r := 0.25               # how big that ball is: smaller where it began between two things
var respawn_ready := false
var stay_down := false           # tests: lie there until told otherwise
var kinds := {}                  # obstacle number -> kind (ledge, rail, stairs ...), for saying what was hit
var water: Array = []            # {name, level, min: [x, z], max: [x, z]}
var fell_at := Vector3(0, -999, 0)   # where the last fall began
var fell_t := -99.0
var fell_again := false          # the second fall in one place

var _prev_bits := 0
var _pressed := 0
var _released := 0
var _bits := 0
var _in: SimInput
var _safe: Array = []            # ring of safe states for respawn
var _safe_next := 0.0
var _began := {}                 # where this run began
var _contact_prev := true
var _hit_front := false
var _hit_back := false
var _gp := Vector3.ZERO
var _gn := Vector3.UP
var _blocked_t := 0.0
var side_n := Vector3.ZERO       # which way the last wall touched beside him faces
var side_t := 9.0                # seconds since
var blocked_turn := 0.0
var head := 1.38                 # height of the middle of the head; lower when crouched, and when there is no room
var bump_t := 9.0
var from_n := Vector3.ZERO       # which way the knock that is being told pushed him, and how hard
var from_dv := 0.0
var brush_t := 9.0               # since he last brushed something
var _g_used := Vector3.ZERO
var stood_into := 0.0            # how fast he was going into what he was last moved back off
var stood_n := Vector3.ZERO
var _taken := 0.0                # ticks taken back lately because the legs would have been through something
var wedge_t := 0.0               # how long nothing has moved in the air
var lifts := 0                   # low things lifted over in this air
var knees_t := 9.0               # since the knees were last drawn up over something
var knees_dv := 0.0              # what that adds to the speed of the board upwards
var knees_dy := 0.0              # ... and how much higher it is for it than the jump
var hold_t := 0.0                # the last stretch of this air: how long, and how fast and high it began
var hold_v := 0.0
var hold_y := 0.0
var hold_n := 0                  # stretches in a row in which he did not come down as he should
var let_go_n := 0
var hung_side := Vector3.ZERO    # ... and the way he tips off it
var hung_at := -1.0              # when he first came down on a bar in this air, without its taking him
var land_more := 0.0             # speed that a landing in a wall has yet to give back
var scrub := 0.0                 # speed a bad landing or a knock has yet to cost
var scrub_v := 0.0               # how fast it is paid (m/s per s)
var snap_hl := 0.060             # how fast snap_off is eased out (half life, s)


var _outs := {}                  # ends of edges that have been looked at -> do they run out level with the ground?
var _fresh := {}                 # what everything is before anything has happened


func _init() -> void:
	for f in SNAP:
		_fresh[f] = get(f)


func setup(world_query: WorldQuery, edge_set: EdgeSet) -> void:
	wq = world_query
	edges = edge_set
	_outs.clear()
	rng.seed = 1


## The board as it is drawn never leaves the simulated one through a face: what is left of the ease is shortened until its way there from the simulated board, and from where
## it was drawn a tick ago, is free, board and body. (Only the picture: nothing that he rides on reads it.)
const DRAWN_UP := 0.08
const DRAWN_BODY := 0.90
const DRAWN_PARTS: Array[float] = [1.0, 0.75, 0.5, 0.25, 0.0]

func _keep_drawn(e0: Vector3, u0: Vector3, l0: Vector3) -> void:
	var from := pos + up * DRAWN_UP
	var body := pos + up * DRAWN_BODY - legs_low()
	var e := e0 + u0 * DRAWN_UP
	var e1 := e0 + u0 * DRAWN_BODY - l0
	for part: float in DRAWN_PARTS:
		var o := snap_off * part
		if _in_the_way(from, from + o) or _in_the_way(e, from + o) or wq.ray(e1, body + o):
			continue
		if part < 1.0:
			_shorten(o)
		return
	_shorten(Vector3.ZERO)


## ... no more than DRAWN_STEP in a tick: what is left is drawn through, for a tick or two, and does not jump.
const DRAWN_STEP := 0.020         # riding; in the air:
const DRAWN_STEP_AIR := 0.012

func _shorten(o: Vector3) -> void:
	var d := o - snap_off
	var l := d.length()
	var most := DRAWN_STEP if state == S.RIDE else DRAWN_STEP_AIR
	if l > most:
		d *= most / l
		snap_v *= 0.5
	else:
		snap_v = snap_v * (o.length() / maxf(snap_off.length(), 1e-4))
	snap_off += d


## A face between a and b, and 3 cm higher too (wheels over a lip are not through a thing).
func _in_the_way(a: Vector3, b: Vector3) -> bool:
	return wq.ray(a, b) and wq.ray(a + Vector3.UP * 0.03, b + Vector3.UP * 0.03)


## The board is drawn over what he comes to: steps of at most 20 cm that the wheels will be on in a moment. It rises before them, by no more than AHEAD_RATE, so that its middle is over
## the nose when it gets there: the simulation lifts him in one tick. (Only the picture.)
const AHEAD_UP := 0.20
const AHEAD_RATE := 3.0         # 25 mm in a tick: less than what is told as a jump (30), and than a landing may move (45)
const AHEAD_FREE := 0.07
const AHEAD_STEP := 0.04
const AHEAD_NOSE := 0.22        # the wheels are there before his middle is

func _rise_ahead(dt: float) -> void:
	var v := Vector3(vel.x, 0.0, vel.z)
	var sp := v.length()
	if sp < 1.5 or up.y < 0.7 or state == S.AIR and vel.y > 1.5:
		return
	var h := v / sp
	var far := clampf(sp * 0.06, 0.25, 0.70)
	var slope := AHEAD_RATE / sp
	var before := -INF
	var level := true
	var want := -INF
	var d := 0.0
	while d <= far:
		var q := pos + h * d
		if wq.ray(q + Vector3.UP * 0.45, q - Vector3.UP * 0.35) and wq.hit_n.y > 0.5:
			var y := wq.hit_pos.y
			# (a step: from something level, or from nothing, on to something level)
			if before > -INF and level and wq.hit_n.y > 0.90 and y - before > 0.05 and y - pos.y > 0.03 and y - pos.y <= AHEAD_UP:
				want = maxf(want, y - AHEAD_FREE - slope * maxf(0.0, d - AHEAD_NOSE) - pos.y)
			before = y
			level = wq.hit_n.y > 0.90
		else:
			# (nothing to stand on within 0.35 m: what comes up out of that is a step as well)
			before = pos.y - 0.35
			level = true
		d += AHEAD_STEP
	if want > snap_off.y:
		var up_to := minf(want, snap_off.y + AHEAD_RATE * dt)
		snap_v.y = maxf(snap_v.y, (up_to - snap_off.y) / dt)
		snap_off.y = up_to
		snap_hl = 0.060


## The middle of the board: on an edge it lies beside it, as it is drawn.
func board_mid() -> Vector3:
	return pos + grind_lie if state == S.GRIND else pos


## ... and where it is seen: eased from where it was when it locked to where it lies.
func drawn_mid() -> Vector3:
	return pos + snap_off + (grind_lie * (1.0 - pow(0.5, grind_t / maxf(snap_hl, 0.060))) if state == S.GRIND else Vector3.ZERO)


func reset(p: Vector3, direction: Vector3, speed := 0.0, rseed := 1) -> void:
	for f: String in _fresh:
		set(f, _fresh[f])
	rng.seed = rseed
	state = S.RIDE
	time = 0.0
	ticks = 0
	pos = p
	up = Vector3.UP
	fwd = direction.slide(Vector3.UP).normalized()
	vel = fwd * speed
	switched = false
	events.clear()
	_prev_bits = 0
	_safe.clear()
	_safe_next = 0.0
	_began = {"pos": pos, "up": up, "fwd": fwd, "speed": BACK_V, "switched": false}
	_clear_ground()
	_clear_air()
	pop_wait = -1.0
	coyote = 0.0
	push_t = -1.0
	push_rest = 0.0
	stumble_t = 0.0
	clipped = false
	rough = false
	fwd_press = 9.0
	land_more = 0.0
	fwd_lips = 0
	fwd_lip_at = -9.0
	_fwd_was = false
	lip_h = Vector3.ZERO
	steer = 0.0
	pump_left = 0.0
	pump_gain = 0.0
	pump_y = pos.y
	since_land = 9.0
	grind_poly = -1
	stall = false
	flip_buf = false
	pop_nose = false
	lock_cool = 0.0
	last_poly = -1
	popped_off = false
	snap_off = Vector3.ZERO
	snap_v = Vector3.ZERO
	bail_t = 0.0
	bail_why = ""
	bal_load = 0.0
	board_rev = false
	_contact_prev = true
	grounded = true
	# settle on the ground
	var at := _put_down(pos, fwd)
	if wq.ray(at + up * 0.6, at - up * 1.5):
		pos = wq.hit_pos
		up = wq.hit_n
		fwd = fwd.slide(up).normalized()
		vel = fwd * speed
		surf = wq.hit_surf


## Where somebody is put down who was to be put down at p: there if there is room for a board, up on what p is the very edge of, else
## beside it and clear of its sides.
func _put_down(p: Vector3, d: Vector3) -> Vector3:
	for way in 3:
		for r: float in ([0.0] if way == 0 else [0.1, 0.2, 0.3] if way == 1 else [0.0, 0.1, 0.2, 0.3, 0.4, 0.5]):
			for i in (1 if r == 0.0 else 12):
				var q := p + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * i / 12.0)
				if not wq.ray(q + Vector3.UP * 0.6, q - Vector3.UP * 1.5):
					continue
				var g := wq.hit_pos
				# (a place to stand is more than a bar, and up there the whole of it is there)
				if way < 2 and absf(g.y - p.y) > (0.06 if way == 0 else 0.08):
					continue
				if _level_about(g, wq.hit_n) < (8 if way == 1 else 3):
					continue
				if _clear_about(g, d):
					return q
	return p


## In how many of eight directions a hand's breadth from g the ground goes on as it is there.
func _level_about(g: Vector3, n: Vector3) -> int:
	var k := 0
	for i in 8:
		var d := Vector3(0.13, 0, 0).rotated(Vector3.UP, TAU * i / 8.0)
		d.y = -(n.x * d.x + n.z * d.z) / maxf(n.y, 0.3)
		var q := g + d
		if wq.ray(q + Vector3.UP * 0.1, q - Vector3.UP * 0.06) and absf(wq.hit_pos.y - q.y) <= 0.03:
			k += 1
	return k


## No side of anything where the board is, put down along d (looked for from both sides: on the very plane of it one look sees nothing).
func _clear_about(g: Vector3, d: Vector3) -> bool:
	for h: float in [0.06, 0.30]:
		var m := g + Vector3.UP * h
		for i in 8:
			var a := TAU * i / 8.0
			var to := d.rotated(Vector3.UP, a) / sqrt(pow(cos(a) / 0.42, 2.0) + pow(sin(a) / 0.13, 2.0))
			if wq.ray(m, m + to) and absf(wq.hit_n.y) < 0.6 or wq.ray(m + to, m - to * 0.05) and absf(wq.hit_n.y) < 0.6:
				return false
	return true


func emit(e: String, d := {}) -> void:
	d["e"] = e
	d["t"] = time
	d["pos"] = pos
	events.append(d)


func right() -> Vector3:
	return fwd.cross(up)


func speed() -> float:
	return vel.length()


## True when the left foot is in front.
func left_foot_front() -> bool:
	return goofy == switched


## TURN as it is held right now: -1 left, 1 right.
func turn_held() -> int:
	return (1 if _bits & B_RIGHT else 0) - (1 if _bits & B_LEFT else 0)


# ---- main tick ------------------------------------------------------------------------

func tick(inp: SimInput, dt: float) -> void:
	time += dt
	ticks += 1
	_in = inp
	_bits = inp.bits()
	_pressed = _bits & ~_prev_bits
	_released = _prev_bits & ~_bits
	_prev_bits = _bits
	lock_cool = maxf(0.0, lock_cool - dt)
	since_land += dt
	flip_caught_t += dt
	foot_t = maxf(0.0, foot_t - dt)
	bump_t += dt
	brush_t += dt
	knees_t += dt
	flip_rel_t += dt
	stumble_t = maxf(0.0, stumble_t - dt)
	fwd_press += dt
	feet_kick = Vector3.ZERO
	lock_rel_t = 0.0 if (_bits & B_LOCK) else lock_rel_t + dt
	wall_hopped = wall_hopped and (_bits & B_LOCK) != 0
	wall_hop_t += dt
	if inp.y > 0.5 and not _fwd_was:
		fwd_press = 0.0
		fwd_lips = 0
	_fwd_was = inp.y > 0.5
	var eye0 := pos + snap_off
	var ev0 := vel + snap_v
	if snap_off != Vector3.ZERO:
		# leftover offset at a lock: eased out without a jump in position or in sideways speed
		var sy := 2.0 * 0.69314718 / snap_hl
		var sj := snap_v + snap_off * sy
		var se := exp(-sy * dt)
		snap_off = (snap_off + sj * dt) * se
		snap_v = (snap_v - sj * (sy * dt)) * se
		if snap_off.length_squared() < 1e-9:
			snap_off = Vector3.ZERO
			snap_v = Vector3.ZERO
			snap_hl = 0.060
	_set_head(dt)
	var was := state
	var p0 := pos
	var u0 := up
	var f0 := fwd
	var m0 := pos + up * MID
	var low0 := legs_low()
	var c0 := pos + up * CHEST - low0
	var d0 := pos + up * 0.08
	if state != S.AIR and state != S.WALL:
		wall_rides = 0
		wall_popped = false
	match state:
		S.RIDE:
			_tick_ride(inp, dt)
		S.AIR:
			_tick_air(inp, dt)
		S.GRIND:
			_tick_grind(inp, dt)
		S.WALL:
			_tick_wall(inp, dt)
		S.BAIL:
			_tick_bail(inp, dt)
	if state != S.BAIL and not water.is_empty():
		var w := in_water(pos)
		# (who falls fast, with nothing under him but water and no edge in reach, falls: not in the squat of a landing until he is in it)
		if w.is_empty() and state == S.AIR and vel.y < -4.2 and air_t > 0.4 and land_t < 0.75 and aim_poly < 0:
			w = in_water(land_pos)
		if not w.is_empty():
			_bail("In the " + String(w.name).to_lower())
			p0 = pos
			u0 = up
			f0 = fwd
	if was != S.BAIL and state == S.BAIL:
		# he falls from where he was: this side of what he hit
		pos = p0
		up = u0
		fwd = f0
		var from := _fall_from()
		bail_off = from - pos
	elif was != S.BAIL and (state == S.RIDE or state == S.AIR):
		_hold_side(m0, c0, d0, was == S.GRIND)
		_guard(p0, u0, f0, low0)
	if (stands or stand_keep) and state != S.RIDE:
		if stands:
			_stand_end("fall" if state == S.BAIL else "air")
		stand_keep = state == S.AIR
	if was != S.BAIL and state != S.BAIL:
		# what is drawn moves at the speed it had or the speed it has; anything else is eased in
		var m := pos + snap_off - eye0
		var odd := m - Geometry3D.get_closest_point_to_segment(m, ev0 * dt, (vel + snap_v) * dt)
		var ol := odd.length()
		if ol > 0.006:
			snap_off -= odd * (1.0 - 0.004 / ol)
			if snap_hl < 0.030 or snap_hl > 0.060:
				snap_hl = 0.045
	if state != S.BAIL and was != S.BAIL:
		if state == S.RIDE or state == S.AIR:
			_rise_ahead(dt)
		# (a landing and a lock keep the ease they had: they must not jump; what they cross is told)
		if snap_off != Vector3.ZERO and was == state and up.y > 0.7 and (state == S.RIDE or state == S.AIR):
			_keep_drawn(eye0, u0, low0)
	if state != S.AIR and state != S.BAIL and (state != S.RIDE or grounded):
		left_pos = pos
	_remember_safe()


## Is LOCK held, or was it until a moment ago in this air?
func _lock_on() -> bool:
	if lock_man:
		return false
	return (_bits & B_LOCK) != 0 or lock_air and lock_rel_t < LOCK_KEEP


## Crouched when the legs are loaded or have just landed; stands up only where there is room.
func _set_head(dt: float) -> void:
	var want := 1.38
	if state == S.RIDE and (loading or since_land < 0.15):
		want = 1.02
	elif state == S.AIR:
		want = 1.25
	if want <= head:
		head = want
	elif not wq.ray(pos + up * 0.9, pos + up * (minf(want, head + 3.0 * dt) + 0.18)):
		head = minf(want, head + 3.0 * dt)


func _load_power(t: float) -> float:
	var k := clampf(t / LOAD_FULL, 0.0, 1.0)
	return 1.0 - (1.0 - k) * (1.0 - k)


# ---- jumps ----------------------------------------------------------------------------
# A jump is told by what a stone would need to go as high (m/s). The body leaves with a share of it and falls as anything falls;
# the rest of the height is legs, which bring the board up under him and down again while his body is gone.

static func legs_share(v: float) -> float:
	return lerpf(LEGS_SMALL, LEGS_BIG, clampf((v - POP_V_MIN) / (POP_V_MAX - POP_V_MIN), 0.0, 1.0))


## A jump of `v`, of which `mix` is a ramp's: (what the body leaves with, seconds on the flat, what legs add to the height).
static func jump_of(v: float, mix := 0.0) -> Vector3:
	var k := lerpf(legs_share(v), 1.0, mix)
	return Vector3(k * v, 2.0 * k * v / G, v * v * (1.0 - k * k) / (2.0 * G))


static func legs_up(t: float, T: float, A: float) -> float:
	if t <= 0.0 or t >= T:
		return 0.0
	var s := sin(PI * t / T)
	return A * s * s


static func legs_vel(t: float, T: float, A: float) -> float:
	if t <= 0.0 or t >= T:
		return 0.0
	return A * PI / T * sin(TAU * t / T)


## How high the board is `t` seconds after a jump of `v` from the flat.
static func jump_y(v: float, t: float) -> float:
	var j := jump_of(v)
	return j.x * t - 0.5 * G * t * t + legs_up(t, j.y, j.z)


## Seconds until it has come down again to `h` over (or under) where it left, -1 if it does not get there.
static func jump_down(v: float, h: float) -> float:
	var j := jump_of(v)
	return arc_down(j.x, j.y, j.z, h)


## Seconds until it has gone up to `h`, -1 if it does not get there.
static func jump_up(v: float, h: float) -> float:
	if v * v < 2.0 * G * h:
		return -1.0
	var lo := 0.0
	var hi := 0.5 * jump_of(v).y
	for i in 14:
		var m := 0.5 * (lo + hi)
		if jump_y(v, m) < h:
			lo = m
		else:
			hi = m
	return hi


## The same for a body that left with `vb` upwards and legs (T, A).
static func arc_down(vb: float, T: float, A: float, h: float) -> float:
	var half := 0.5 * T
	var top_t := maxf(vb / G, 0.0) if A <= 0.0 else half
	var top := vb * top_t - 0.5 * G * top_t * top_t + legs_up(top_t, T, A)
	if A > 0.0 and vb > G * half:
		# (a ramp's share: his body is still going up when the legs are down again)
		var o := vb / G
		var y := 0.5 * vb * o + legs_up(o, T, A)
		if y > top:
			top = y
			top_t = o
	if top < h:
		return -1.0
	var disc := vb * vb - 2.0 * G * h
	var free := (vb + sqrt(disc)) / G if disc >= 0.0 else -1.0
	if A <= 0.0 or free >= T:
		return free
	# on the way down with the legs still in it
	var lo := top_t
	var hi := maxf(T, free)
	var t := clampf(top_t + (hi - top_t) * sqrt(clampf((top - h) / maxf(top, 0.01), 0.0, 1.0)), lo, hi)
	for i in 12:
		var f := vb * t - 0.5 * G * t * t + legs_up(t, T, A) - h
		if absf(f) < 0.0015:
			break
		if f > 0.0:
			lo = t
		else:
			hi = t
		var d := vb - G * t + legs_vel(t, T, A)
		var n := t - f / d if d < -0.05 else -1.0
		t = n if n > lo and n < hi else 0.5 * (lo + hi)
	return t


## How far his legs have the board up under him now (m), and what that adds to its speed upwards.
func legs() -> float:
	return legs_up(legs_t, legs_T, legs_A) if legs_t >= 0.0 else 0.0


func legs_v() -> float:
	return legs_vel(legs_t, legs_T, legs_A) if legs_t >= 0.0 else 0.0


## ... in a picture that lies between two ticks, so far on the way from the last to this one.
func legs_at(frac: float) -> float:
	return (legs_up(legs_t - (1.0 - frac) / 120.0, legs_T, legs_A) if legs_t >= 0.0 else 0.0) + _rest(rest_t - (1.0 - frac) / 120.0)


## ... with what is left of legs that went off in the air: so far his body is from standing on the board, whatever it does.
func legs_seen() -> float:
	return legs() + _rest(rest_t)


func legs_seen_v() -> float:
	return legs_v() - (rest_y * REST_W * REST_W * rest_t * exp(-REST_W * rest_t) if state == S.AIR else 0.0)


## (as knees give: from rest, and most of it gone in two tenths of a second)
func _rest(t: float) -> float:
	return rest_y * (1.0 + REST_W * maxf(t, 0.0)) * exp(-REST_W * maxf(t, 0.0)) if state == S.AIR and rest_y > 0.0 else 0.0


## What his body does, whatever the legs do with the board.
func body_vel() -> Vector3:
	return vel - Vector3(0, legs_v(), 0)


## How much quicker than anybody he turns who had wound himself up: it makes up for a flight that legs made shorter, where they did.
func wound_now() -> float:
	return spin_wound * (1.0 - legs_mix) if legs_t >= 0.0 else 0.0


## What legs add to the arc of the board in the next `t` seconds, over going on as it goes now.
func _legs_arc(t: float) -> float:
	if legs_t < 0.0:
		return 0.0
	return legs_up(legs_t + t, legs_T, legs_A) - legs_up(legs_t, legs_T, legs_A) - legs_vel(legs_t, legs_T, legs_A) * t


## `rests`: he is in the air still, and what lies between body and board does not go out of it in a tick.
func _legs_off(rests := false) -> void:
	if legs_t >= 0.0:
		if rests:
			rest_y = legs_seen()
			rest_t = 0.0
		vel.y -= legs_v()
		legs_t = -1.0
	# (what the knees lift the board with is no more his body's than what the legs do)
	vel.y -= knees_dv
	knees_dv = 0.0
	knees_dy = 0.0


# ---- riding ---------------------------------------------------------------------------

func _clear_ground() -> void:
	drop_t = -1.0
	loading = false
	load_t = 0.0
	manual = 0
	manual_t = 0.0
	slide_dir = 0
	slide_t = 0.0
	slide_yaw = 0.0
	reverting = false
	braking = 0.0
	wind_t = 0.0
	wound = 0.0


func _tick_ride(inp: SimInput, dt: float) -> void:
	if drop_t >= 0.0:
		_tick_drop(inp, dt)
		return
	var sp := vel.length()
	var slope_up := up.y

	# --- feet
	# (held through a stumble it loads when he has his balance)
	if stumble_t <= 0.12 and ((_pressed & B_POP) or held_off and (_bits & B_POP) and not loading and pop_wait < 0.0):
		held_off = false
		loading = true
		load_t = 0.0
		pop_nose = false
		nose_arm = inp.y < 0.4
		emit("load")
	held_off = held_off and (_bits & B_POP) != 0 or (_pressed & B_POP) != 0 and stumble_t > 0.12
	if (_pressed & B_GRAB) and (loading or pop_wait >= 0.0 or up.y < 0.995 and vel.y > 0.02 or curve_acc > 1.0):
		grab_buf_t = 0.0
		grab_buf = Vector2(inp.x, inp.y)
	elif grab_buf_t >= 0.0:
		grab_buf_t += dt
		if grab_buf_t > GRAB_KEEP:
			grab_buf_t = -1.0
	if loading:
		load_t += dt
		_feel_nose(inp)
	# TURN with the legs loaded winds the shoulders up for a spin
	var winds := turn_held() if (loading or pop_wait >= 0.0) and (slide_dir == 0 or slide_over) and manual == 0 else 0
	if winds == 0 or wind_t * winds < 0.0:
		wind_t = move_toward(wind_t, 0.0, 2.0 * dt)
	else:
		wind_t = clampf(wind_t + winds * dt, -WIND_FROM - WIND_T, WIND_FROM + WIND_T)
	wound = signf(wind_t) * clampf((absf(wind_t) - WIND_FROM) / WIND_T, 0.0, 1.0)
	if (_released & B_POP) and loading and pop_wait < 0.0:
		loading = false
		pop_wait = _pop_delay()
		pop_pow = maxf(_load_power(load_t), 0.42 if flick_wait >= 0.0 else 0.0)
		var lip := _lip_in()
		if lip < EARLY_LIP and lip > pop_wait:
			pop_wait = lip
			pop_pow *= 1.0 - EARLY_LOSS * clampf((lip - 0.04) / (EARLY_LIP - 0.04), 0.0, 1.0)
		flick_wait = -1.0
		pop_late = false
		emit("pop_start", {"pow": pop_pow, "nose": pop_nose})
	elif (_released & B_POP) and pop_wait < 0.0 and time - late_t < MEANT:
		emit("meant")
	elif (_released & B_POP) and pop_wait < 0.0 and stumble_t > 0.0 and (stumble_t < STUMBLE_T * 0.55 or _lip_in() < 0.4):
		# (nearly over it, or the lip is there: a jump, as much as he has in him)
		held_off = false
		pop_wait = maxf(_pop_delay(), minf(_lip_in(), EARLY_LIP) if _lip_in() < 0.4 else 0.0)
		pop_pow = 0.35
		pop_late = false
		emit("pop_start", {"pow": pop_pow, "nose": pop_nose})
	elif (_released & B_POP) and pop_wait < 0.0 and stumble_t > 0.0:
		emit("no_pop", {"why": "stumble"})
	elif loading and pop_wait < 0.0 and stumble_t <= 0.0 and _last_moment(dt):
		loading = false
		pop_wait = _pop_delay()
		pop_pow = _load_power(load_t)
		flick_wait = -1.0
		pop_late = true
		late_t = time
		emit("pop_start", {"pow": pop_pow, "nose": pop_nose, "last": true})
	if (_pressed & B_FLIP) and stumble_t <= 0.12:
		# flick from the ground pops by itself, with whatever is loaded, and the flick goes with it; but with POP still held
		# it waits a moment for POP to be let go, which is the jump that was meant
		_buffer_flick(inp)
		if pop_wait < 0.0:
			if loading and (_bits & B_POP):
				flick_wait = 0.0
				emit("flick_ready")
			elif not _flick_for_lip(0.42):
				_pop_by_flick()
	if flick_wait >= 0.0:
		flick_wait += dt
		if not loading:
			flick_wait = -1.0
		elif flick_wait >= FLICK_WAIT and not _flick_for_lip(_load_power(load_t)):
			_pop_by_flick()
	if flip_buf and pop_wait < 0.0 and flick_wait < 0.0:
		flip_buf_t += dt
		if flip_buf_t >= flip_keep or flip_keep > FLICK_KEEP and vel.y < 0.4:
			flip_buf = false

	_tick_manual(inp, dt, sp)
	_tick_slide(inp, dt, sp)

	# --- steering: trucks turn the board, the board carries the velocity with it
	var target := inp.x
	steer = move_toward(steer, target, dt * (7.5 if absf(target) > absf(steer) else 9.0))
	var rate := minf(deg_to_rad(165.0 if sp > 1.2 else STAND_TURN if stands else 150.0), GRIP / maxf(sp, 0.1))
	if manual != 0:
		rate *= 0.62 if up.y > 0.97 else 0.42
	if slide_dir != 0:
		rate *= 0.7
	# straight up to a coping with LOCK the stick says how he stands on it, it does not turn him away from it
	var to_lip := (_bits & B_LOCK) != 0 and up.y < 0.9 and vel.y > 0.3 and lock_cool <= 0.0
	if to_lip and _absorb(0.0) > 0.0:
		rate *= 0.15
	var dyaw := -steer * rate * dt
	side_t += dt
	if side_t < 0.30 and sp > 0.5:
		# beside a wall the board comes round to the way he is going along it, and turns no further into it for as long as it is there
		var tn := (side_n - up * side_n.dot(up)).normalized()
		var to := vel - up * vel.dot(up)
		to -= tn * to.dot(tn)
		if dyaw * tn.dot(up.cross(fwd)) < 0.0 and wq.sweep(pos + up * 0.72, tn * -0.26, 0.19) < 1.0:
			side_t = minf(side_t, 0.10)
		if side_t < 0.15 and to.length() > 0.5 and fwd.dot(to) > 0.0:
			# (a degree and a half into it is what keeps him beside it)
			var a := fwd.signed_angle_to(to.normalized(), up)
			var d := fwd.dot(tn)
			if d < -0.015 and dyaw * a < 0.0:
				dyaw = 0.0
			if d < -0.03 and absf(a) > 0.026:
				fwd = fwd.rotated(up, signf(a) * minf(absf(a) - 0.026, 6.5 * dt))
	if loading and absf(inp.x) < 0.2 and up.y < 0.85 and vel.y > 0.5 and sp > 1.0 and not to_lip and manual == 0 and slide_dir == 0 and _lip_over():
		# (nobody asked for a way along the wall: the board comes round to the fall line, and he comes back to where he left)
		var e := (vel / sp).signed_angle_to((Vector3.UP - up * up.y).normalized(), up)
		if absf(e) < 1.2:
			dyaw = clampf(e - UP_LEFT * signf(e), -UP_WALL * dt, UP_WALL * dt) if absf(e) > UP_LEFT else 0.0
	if stands and absf(dyaw) > 0.0:
		dyaw = _stand_round(dyaw, dt)
	if absf(dyaw) > 0.0:
		fwd = fwd.rotated(up, dyaw)
		vel = vel.rotated(up, dyaw)
	lat_acc = lerpf(lat_acc, steer * rate * sp, 1.0 - exp(-dt / 0.08))

	# --- drive
	_stand(inp, dt, sp)
	var drive := _tick_push(inp, dt, sp, slope_up)
	if pop_wait >= 0.0 and foot_t > pop_wait:
		pop_wait = foot_t
	var fr: float = FRICTION.get(surf, 0.15)
	var decel := fr + 0.0024 * sp * sp
	if (inp.y < -0.4 or stand_keep and up.y > STAND_UP) and manual == 0 and slide_dir == 0 and not loading and not ((_bits & B_LOCK) and up.y < 0.9):
		braking = move_toward(braking, 1.0, dt * 6.0)
	else:
		braking = move_toward(braking, 0.0, dt * 8.0)
	decel += BRAKE * braking
	if slide_dir != 0 and not reverting:
		decel += 5.2 * absf(sin(deg_to_rad(slide_yaw)))
	elif reverting:
		decel += 1.6

	# gravity along the surface only: the normal part is the ground's business
	var gt := Vector3(0, -G, 0)
	gt -= up * gt.dot(up)
	# wheels do not roll sideways: keep the part of gravity that acts along the board
	var along := fwd * gt.dot(fwd)
	_g_used = Vector3.ZERO
	if sp > 0.6 or absf(gt.dot(fwd)) > 1.0:
		_g_used = along
	if stands:
		_g_used = Vector3.ZERO
	elif sp < 1.0 and gt.length() > 0.8 and slide_dir == 0 and manual == 0:
		# almost stopped across a slope: he turns the board to the fall line, whichever end is nearer, and it rolls
		var e := fwd.signed_angle_to(gt.normalized(), up)
		if absf(e) > PI * 0.5:
			e -= PI * signf(e)
		var w := deg_to_rad(260.0) * clampf(gt.length() / 4.0, 0.3, 1.0) * (1.0 - sp) * (1.0 - 0.8 * absf(steer)) * dt
		e = clampf(e, -w, w)
		fwd = fwd.rotated(up, e)
		vel = vel.rotated(up, e)
		_g_used = fwd * gt.dot(fwd)
	vel += _g_used * dt
	vel += fwd * drive * dt
	# pumping: crouched through a concave curve. Legs have so much to give in one push of them; on a wall or upside down they
	# have nothing to push against, and there is a speed above which they cannot keep up with the curve
	if (_pressed & B_POP) != 0 or (curve_acc < 1.5 and up.y > 0.97):
		pump_left = PUMP_T
	if up.y > 0.97 and vel.y < 0.4:
		pump_y = pos.y
	if curve_acc > 1.2 and sp > 1.0 and up.y > 0.2 and not (to_lip and _absorb(0.0) > 0.0):
		var foot := sqrt(sp * sp + 2.0 * G * maxf(pos.y - pump_y, 0.0))
		if manual == 0 and man_want == 0 and slide_dir == 0 and stumble_t <= 0.0 and braking < 0.1 and since_land > 0.1:
			# legs that are not asked keep him rolling, as a foot does on the flat
			var most := PUMP_SELF_HARD if (_bits & B_PUSH) != 0 or inp.y > 0.35 else PUMP_SELF
			vel += vel.normalized() * 1.2 * clampf(curve_acc / 6.0, 0.0, 1.0) * clampf((most - foot) / 0.8, 0.0, 1.0) * dt
		if loading and pump_left > 0.0 and curve_acc > 3.0:
			var gain := minf(curve_acc, 22.0) * 0.12 * clampf((PUMP_V - foot) / 1.6, 0.0, 1.0) * dt
			vel += vel.normalized() * gain
			pump_gain += gain
			pump_left -= dt
	if pump_gain > 0.0 and (curve_acc < 1.5 or not loading):
		_tell_pump()
	sp = vel.length()
	if sp > 0.0:
		vel -= vel / sp * minf(sp, decel * dt)
	if land_more > 0.0 and since_land > 0.05:
		# legs that come up out of it push him down the wall
		var up_to := minf(land_more, LAND_PUSH * dt)
		land_more -= up_to
		if sp > 0.5:
			vel += vel.normalized() * up_to
	if scrub > 0.0:
		# what a bad landing costs, over the third of a second in which it is saved
		var d := minf(minf(scrub, scrub_v * dt), maxf(0.0, vel.length() - 0.2))
		scrub -= d
		if d <= 0.0:
			scrub = 0.0
		else:
			vel -= vel.normalized() * d
	if sp > SPEED_CAP:
		vel *= SPEED_CAP / sp
	if to_lip:
		_absorb(dt)

	# rolling backwards is riding fakie: relabel, do not turn the body
	var vf := vel.dot(fwd)
	if vf < -0.25:
		fwd = -fwd
		switched = not switched
		board_rev = not board_rev
		steer = -steer
		# the foot that was pushing is the front one now
		_end_push()
		push_rest = maxf(push_rest, 0.3)
		emit("fakie")
		if (_bits & B_LOCK) and manual == 0 and up.y < 0.8 and not _coping_at(pos, 0.9, 1.3).is_empty():
			emit("missed", {"why": "slow", "kind": "coping", "off": 0.0})

	if (_bits & B_LOCK) and pop_wait < 0.0 and stumble_t <= 0.0 and slide_dir == 0 and sp > 3.0 and _wall_hop():
		_coast(dt)
		return

	if sp > 0.35 and sp <= (DROP_FWD if inp.y > 0.35 else DROP_V) and (since_land > 0.3 or sp < 4.0) and up.y > 0.94 and manual == 0 and pop_wait < 0.0 and stumble_t <= 0.0 and _drop_in():
		_tick_drop(inp, dt)
		return

	# --- obstacles, then ground
	var motion := vel * dt
	var v_was := vel
	_met = ""
	_met_flat = true
	motion = _ride_obstacles(motion, dt)
	if state != S.RIDE:
		return
	var np := pos + motion
	# the side of something low, met at a slant: the wheels run along it, they do not come out on top of it
	if motion.length_squared() > 1e-8 and wq.ray(pos + up * 0.052, np + up * 0.052) and wq.hit_n.dot(up) < WALL_N and wq.hit_n.dot(up) > -0.5:
		var h := (wq.hit_n - up * wq.hit_n.dot(up)).normalized()
		var into := -vel.dot(h)
		if into > 0.0:
			vel += h * into * 1.02
		if _met == "" and into > 0.0:
			_met = _word(wq.hit_group, true)
			_met_flat = false
		np = wq.hit_pos - up * 0.052 + h * 0.012
		np += h * maxf(0.0, (pos - np).dot(h)) + (motion - h * motion.dot(h)) * 0.5
	# turned by a thing, at once or by a few touches in a row: that is felt
	shoved *= exp(-dt / TURNED_T)
	if _met != "" and vel.length() > 0.2 and v_was.length() > 0.2:
		var took := (v_was - vel).length()
		if shoved < 0.03:
			shove_v = v_was.length()
			shoved_flat = true
			shove_dv = 0.0
		shove_dv *= exp(-dt / TURNED_T)
		if took > SHOVED_LEAST:
			shoved_flat = shoved_flat and _met_flat
			shoved += v_was.angle_to(vel)
			shove_dv += took
		if shoved > (TURNED_FLAT if shoved_flat else TURNED) and shove_dv > WALK * 0.9 and maxf(shove_v, v_was.length()) > 3.0 and stumble_t <= 0.0:
			_knocked("Knocked %s" % _met, (vel - v_was).normalized(), shove_dv)
			shoved = 0.0
			shove_dv = 0.0
	_ride_ground(np, dt)
	if state != S.RIDE:
		return

	# --- coping and edges from the ground
	if (_bits & B_LOCK) and lock_cool <= 0.0 and up.y < 0.8 and vel.y > 0.05:
		if _try_lock(pos - vel * dt, pos, true):
			return

	# --- pop
	if pop_wait >= 0.0:
		pop_wait -= dt
		if pop_wait < 0.0:
			_launch()


## LOCK held straight up a wall: the legs take the speed out of it on the way, to arrive on the coping slowly. Returns how hard they have to
## (m/s2; 0: there is none, or it is too much for them or nothing to do).
func _absorb(dt: float) -> float:
	var h := Vector3(-up.x, 0, -up.z).normalized()
	var lat := h.cross(Vector3.UP)
	var sp := vel.length()
	if absf(vel.dot(lat)) > 0.30 * sp:
		return 0.0
	var far := pos + h * 2.6 + Vector3.UP * 3.4
	var best := 9.0
	var rise := 0.0
	for id in edges.in_box(pos.min(far) - Vector3(0.4, 0, 0.4), pos.max(far) + Vector3(0.4, 0, 0.4)):
		var P := edges.polys[edges.seg_poly[id]]
		if P.bar():
			continue
		var a := edges.seg_a[id]
		var ab := edges.seg_b[id] - a
		var across := ab.dot(lat)
		if absf(across) < 0.6 * ab.length() or absf(ab.y) > 0.3 * ab.length():
			continue
		var f := (pos - a).dot(lat) / across
		if f < -0.02 or f > 1.02:
			continue
		if P.out_at(lerpf(P.cum[edges.seg_index[id]], P.cum[edges.seg_index[id] + 1], clampf(f, 0.0, 1.0))).dot(h) > -0.5:
			continue
		var c := a + ab * f - pos
		if c.y < 0.02 or c.y > 3.4 or c.dot(h) < -0.15 or c.dot(h) > 2.6:
			continue
		if c.length() < best:
			best = c.length()
			rise = c.y
	if best > 8.0:
		return 0.0
	var there := sp * sp - 2.0 * G * rise
	if there > ABSORB_V * ABSORB_V:
		return 0.0
	var spare := (there - 1.05 * 1.05) * 0.5
	if spare <= 0.0:
		return 0.0
	var hard := minf(spare / maxf(best - 0.05, 0.05), ABSORB)
	vel -= vel / sp * minf(hard * dt, sp * 0.5)
	return hard


## Going up a wall: is there a coping at its top?
func _lip_over() -> bool:
	var h := Vector3(up.x, 0, up.z).normalized()
	for id in edges.in_box(pos - Vector3(1.8, 0.0, 1.8), pos + Vector3(1.8, 3.0, 1.8)):
		var P := edges.polys[edges.seg_poly[id]]
		if P.bar() or P.kind != "coping":
			continue
		var a := edges.seg_a[id]
		var b := edges.seg_b[id]
		var c := a.lerp(b, clampf(EdgeSet.closest_t(a, b, Vector3(pos.x, lerpf(a.y, b.y, 0.5), pos.z)), 0.0, 1.0)) - pos
		if c.y > -0.02 and c.dot(h) < 0.1 and Vector2(c.x, c.z).length() < 1.8:
			return true
	return false


## Going up a wall: seconds until he is at its coping (9: there is none, or he is not).
func _lip_in() -> float:
	if up.y > 0.80 or vel.y < 0.6:
		return 9.0
	var best := 9.0
	for id in edges.in_box(pos - Vector3(0.5, 0.0, 0.5), pos + Vector3(0.5, 1.8, 0.5)):
		var P := edges.polys[edges.seg_poly[id]]
		if P.bar() or P.kind != "coping":
			continue
		var a := edges.seg_a[id]
		var b := edges.seg_b[id]
		var c := a.lerp(b, clampf(EdgeSet.closest_t(a, b, Vector3(pos.x, lerpf(a.y, b.y, 0.5), pos.z)), 0.0, 1.0)) - pos
		if Vector2(c.x, c.z).length() > 0.75 or c.y < -0.02:
			continue
		best = minf(best, c.y / vel.y)
	return best


## A nollie is a gesture: forward pressed while the pop is held, not forward held to keep rolling.
func _feel_nose(inp: SimInput) -> void:
	if inp.y < 0.4:
		nose_arm = true
		pop_nose = false
	elif nose_arm and inp.y > 0.6:
		pop_nose = true


## POP held into something he can jump: is this the last moment in which it is a jump, and not a slam?
func _last_moment(dt: float) -> bool:
	var sp := vel.length()
	if sp < 1.5 or up.y < 0.92:
		return false
	var d := vel / sp
	# (a bench is open under its seat: looked for at the wheels and at the knees)
	var low := pos + up * 0.10
	var there := wq.ray(low, low + d * (AXLE + sp * 0.34)) and wq.hit_n.y <= 0.4 and wq.hit_n.dot(d) <= -0.5
	for up_by: float in [0.27, 0.40]:
		if there:
			break
		low = pos + up * up_by
		there = wq.ray(low, low + d * (AXLE + sp * 0.34)) and wq.hit_n.y <= 0.4 and wq.hit_n.dot(d) <= -0.5
	if not there:
		return false
	var face := (wq.hit_pos - low).dot(d)
	var p := wq.hit_pos + d * 0.06
	if not wq.ray(Vector3(p.x, pos.y + 1.1, p.z), Vector3(p.x, pos.y + 0.12, p.z)) or wq.hit_n.y < 0.85:
		return false
	var h := wq.hit_pos.y - pos.y
	if h <= 0.10 or h <= 0.19 and sp < 6.5:
		return false             # (rolled or hopped over)
	var v := lerpf(POP_V_MIN, POP_V_MAX, _load_power(load_t))
	if v * v < 2.0 * G * (h + 0.04):
		return false
	var t_up := jump_up(v, h + 0.02)
	var left := (face - AXLE) / sp - _pop_delay()
	if left > t_up + dt * 1.5:
		return false
	# too late even for that, unless the knees make up for it
	left = maxf(left, 0.0)
	return jump_y(v, left) > h - LIFT_MAX + 0.02


## Up a wall, where a pop would only be a hop on it: the flick waits for the lip.
func _flick_for_lip(pow: float) -> bool:
	if up.y > 0.95 or vel.y < 1.0:
		return false
	var v := lerpf(POP_V_MIN, POP_V_MAX, pow)
	var u := vel
	if up.y < 0.46:
		u.y += v * lerpf(0.30, 0.42, clampf(up.y / 0.46, 0.0, 1.0))
	else:
		var dir := up.lerp(Vector3.UP, 0.55).normalized() if up.y > 0.5 else up
		u += dir * jump_of(v * (1.0 - 0.34 * smoothstep(0.5, 4.5, vel.y)), smoothstep(RAMP_V0, RAMP_V1, vel.y)).x
	var need := float(FLIPS[flick_for(flip_buf_x, flip_buf_y)].dur) / FLICK_MAX + 0.08
	var p := pos + up * 0.03
	var t := 0.0
	const STEP := 1.0 / 30.0
	while t < need:
		var q := p + u * STEP + Vector3(0, -0.5 * G * STEP * STEP, 0)
		if t > 0.02 and wq.ray(p, q) and wq.hit_n.dot(u) < 0.0:
			flip_keep = FLICK_LIP
			flick_wait = -1.0
			return true
		p = q
		u.y -= G * STEP
		t += STEP
	return false


func _pop_by_flick() -> void:
	pop_pow = maxf(_load_power(load_t) if loading else 0.0, 0.42)
	if not loading:
		pop_nose = false
	loading = false
	flick_wait = -1.0
	pop_wait = _pop_delay()
	pop_late = false
	emit("pop_start", {"pow": pop_pow, "nose": pop_nose})


func _buffer_flick(inp: SimInput) -> void:
	flip_buf = true
	flip_buf_t = 0.0
	flip_keep = FLICK_KEEP
	flip_buf_x = inp.x
	flip_buf_y = inp.y


func _tick_push(inp: SimInput, dt: float, sp: float, slope_up: float) -> float:
	# (a push begun is finished: the key may be let go while the foot is on the ground)
	var want := inp.y > 0.35 or (_bits & B_PUSH) != 0
	var target := (FAST_CRUISE_HARD if fast else CRUISE_HARD) if want or push_t >= 0.0 and push_hard else (FAST_CRUISE if fast else CRUISE)
	var can := not loading and stumble_t <= 0.0 and (_blocked_t <= 0.0 or sp < 0.9) and pop_wait < 0.0 and manual == 0 and man_want == 0 and slide_dir == 0 and braking < 0.1 and slope_up > (0.84 if want or push_t >= 0.0 and push_hard else 0.96) and since_land > 0.35 and foot_t <= 0.0
	if can and push_t < 0.0 and slope_up < 0.96:
		# up a bank nobody pushes who will be rolling back down before the foot is on the board again; and down one it
		# goes by itself, with the kink at the bottom under a foot that would be on the ground
		can = vel.y > 0.0 and sp > G * sqrt(1.0 - slope_up * slope_up) * 0.86 - 1.3
	if push_t >= 0.0:
		push_t += dt
		if loading or pop_wait >= 0.0 or man_want != 0 or stumble_t > 0.0:
			# a trick is wanted: the foot comes straight back. The next push is when it would have been
			var rest := push_len - push_t + lerpf(0.10, PUSH_AGAIN if want else 0.45, clampf((sp - 2.5) / 2.0, 0.0, 1.0)) if push_t > push_down else 0.0
			_end_push()
			push_rest = maxf(0.15, rest)
			return 0.0
		if not can and push_t < push_down - 0.04:
			_end_push()
			push_rest = 0.15
			return 0.0
		if push_t > push_len:
			push_t = -1.0
			# from standing one push follows the other; once under way there is time to roll
			push_rest = lerpf(0.10, PUSH_AGAIN if want else 0.45, clampf((sp - 2.5) / 2.0, 0.0, 1.0))
			return 0.0
		# (with something in his way he only sets it down)
		if push_t > push_down and push_t < push_down + push_on and can and not (sp > 2.5 and _faces(sp * 1.1)):
			# (a push gives what it gave when every foot was down for 0.36 s)
			return clampf((target - sp) * 2.6, 0.0, lerpf(7.5, 5.0, clampf(sp / 3.5, 0.0, 1.0))) * 0.36 / push_on
		return 0.0
	push_rest = maxf(0.0, push_rest - dt)
	if can and push_rest <= 0.0 and sp < target - (0.15 if want else 0.5) and vel.dot(fwd) > -0.2 and absf(steer) < 0.8:
		# (down from something he rides away from it for a moment first: people take about a second; with PUSH held he does as he is told)
		if not want and (since_land < LAND_REST or stands or stand_keep or not own_push):
			return 0.0
		if not want and sp > 1.3 and _lip_ahead(3.2):
			push_rest = 0.12         # (nobody pushes just before he drops in)
			return 0.0
		# (nor at a wall that he would run into)
		if sp > 2.5 and _faces(sp * 1.3):
			push_rest = 0.12
			return 0.0
		push_t = 0.0
		push_hard = want
		push_down = lerpf(0.15, 0.20, clampf(sp / 7.0, 0.0, 1.0))
		push_on = maxf(PUSH_ON * minf(1.0, 6.9 / maxf(sp, 1.0)), 0.36 - 0.04 * sp)      # (no longer a stride than a leg has)
		push_len = push_down + push_on + PUSH_AIR
		emit("push", {"down": push_down, "on": push_on, "len": push_len})
	return 0.0


## Braked to a standstill he stands, and nothing moves him until he pushes, for as long as he likes; with a pop on the spot he stands again
## after it, as after anything else that ended it but a push: while he means to (stand_keep) he does not push by himself, and what is left of his
## speed is braked on the flat. (Who pushes only when he is told stands wherever he has rolled out.)
func _stand(inp: SimInput, dt: float, sp: float) -> void:
	var go := (inp.y > 0.35 or (_bits & B_PUSH) != 0) and not loading and pop_wait < 0.0
	var flat := up.y > STAND_UP or _lay > STAND_UP
	var by := 0.0
	if go or sp > STAND_OUT:
		if stands:
			_stand_end("push" if go else "rolled")
		stand_keep = false
	elif stands and not flat:
		_stand_end("rolled")
		stand_keep = true
	elif stands:
		stand_t += dt
		by = _stand_goes(dt)
	elif grounded and sp < STAND_V and manual == 0 and slide_dir == 0 and (stand_keep or inp.y < -0.4 and braking > 0.0 or not own_push and sp < REST_V):
		# (on what is too steep he rolls, but nobody who has braked to a standstill pushes by himself)
		stand_keep = stand_keep or braking > 0.5 and up.y > 0.94
		if flat and stumble_t <= 0.0:
			stands = true
			stand_t = 0.0
			stand_keep = false
			stand_p = pos
			stand_q = Vector3.INF
			stand_stop = 0
			emit("stand")
	if stands:
		vel = Vector3.ZERO
	stand_turn = 0.0 if not stands else steer if by == 0.0 else -by


## With half of the board out over an edge, the trucks on two steps, or an end of it in a wall he steps to where all of it lies, if there is such a
## place. Returns the way he turns in it.
func _stand_goes(dt: float) -> float:
	if not stand_q.is_finite():
		stand_left = mini(stand_left + 1, 0)
		if stand_left == 0 and (stand_t < dt * 1.5 or ticks % 24 == 0 and _hit_front != _hit_back) and not _stand_lies(pos, fwd).is_finite():
			for deg: float in [0.0, 30.0, -30.0, 60.0, -60.0, 90.0]:
				var f := fwd.rotated(up, deg_to_rad(deg))
				var q := _stand_spot(pos, f)
				if q.is_finite():
					_stand_to(q, f)
					break
		return 0.0
	stand_left -= 1
	var d := _stand_far(stand_q)
	pos += d.limit_length(STAND_STEP * dt)
	var e := fwd.signed_angle_to(stand_f.slide(up).normalized(), up)
	var w := deg_to_rad(STAND_TURN) * dt
	fwd = fwd.rotated(up, clampf(e, -w, w))
	if d.length() < STAND_STEP * dt and absf(e) < w:
		stand_q = Vector3.INF
		stand_left = 0
	elif stand_left <= 0:
		# (something is in the way: no other try for a while)
		stand_q = Vector3.INF
		stand_left = -60
	return signf(e) if absf(e) > w else 0.0


## (a chord over curved ground lies a little off it: that is no way to go)
func _stand_far(q: Vector3) -> Vector3:
	var d := q - pos
	var h := d.dot(up)
	return d if absf(h) > 0.04 else d - up * h


func _stand_to(q: Vector3, f: Vector3) -> void:
	var e := absf(fwd.signed_angle_to(f.slide(up).normalized(), up))
	stand_q = q
	stand_f = f
	stand_left = int(maxf(_stand_far(q).length() / STAND_STEP, e / deg_to_rad(STAND_TURN)) * 120.0) + 4


## Turned on the spot: how far in this tick. Where the board would come over an edge or into a wall he steps aside first, and where there is
## nowhere to step to the turn ends (the other way it goes back).
func _stand_round(dyaw: float, dt: float) -> float:
	if stand_q.is_finite() or stand_stop == int(signf(dyaw)) and ticks % 8 != 0:
		return 0.0
	if stand_left < 0 and not _stand_lies(pos, fwd.rotated(up, dyaw)).is_finite():
		return 0.0
	var f := fwd.rotated(up, dyaw)
	var q := _stand_spot(pos, f)
	stand_stop = 0
	if q.is_finite():
		var d := _stand_far(q)
		if d.length() < STAND_STEP * dt * 1.5:
			pos += d
			return dyaw
		_stand_to(q, f)
		return 0.0
	# (who hangs out over an edge already may turn as long as there is ground under one truck)
	if not _stand_lies(pos, fwd).is_finite():
		var was := _stand_was()
		fwd = f
		var on := _probe(pos) and absf((pos - _gp).dot(up)) < 0.03
		_stand_back(was)
		if on:
			return dyaw
	stand_stop = int(signf(dyaw))
	return 0.0


## Where near p (and near where he came to stand) the board lies, f ahead, with both trucks on the same ground and clear of what stands there;
## INF: nowhere within a step.
func _stand_spot(p: Vector3, f: Vector3) -> Vector3:
	var u := up if up.y > STAND_UP else Vector3.UP
	f = f.slide(u).normalized()
	var q := p
	for k in 2:
		for d: float in [STAND_NOSE, -STAND_NOSE]:
			for h: float in [0.06, MID]:
				var m := q + u * h
				if not wq.ray(m, m + f * d) or wq.hit_n.dot(u) > WALL_N:
					continue
				var n := wq.hit_n - u * wq.hit_n.dot(u)
				if n.length() > 0.2:
					n = n.normalized()
					q += n * maxf(0.0, (wq.hit_pos - m - f * d).dot(n) + 0.002)
			var c := q + u * MID + f * (d - signf(d) * 0.10)
			if wq.touch(c, 0.10) and wq.hit_n.dot(u) < WALL_N:
				var n := wq.hit_n - u * wq.hit_n.dot(u)
				if n.length() > 0.2:
					q += n.normalized() * maxf(0.0, 0.101 - (c - wq.hit_pos).length())
	var g := _stand_lies(q, f)
	if g.is_finite():
		return g
	for r: float in [0.06, 0.12, 0.20, 0.30]:
		for i in 8:
			q = p + f.rotated(u, TAU * i / 8.0) * r
			g = _stand_lies(q, f)
			if g.is_finite() and not wq.ray(p + u * MID, g + u * MID) and not wq.ray(p + u * CHEST, g + u * CHEST):
				return g
	return Vector3.INF


## The board at q, f ahead: its place on the ground there, if it lies on it with both trucks and is clear of everything; else INF.
func _stand_lies(q: Vector3, f: Vector3) -> Vector3:
	if (q - stand_p).length() > STAND_FAR or not wq.ray(q + up * 0.20, q - up * 0.20) or wq.hit_n.y <= STAND_UP:
		return Vector3.INF
	var g := wq.hit_pos if up.y <= STAND_UP or absf((q - wq.hit_pos).dot(up)) > 0.004 else q
	var n := wq.hit_n
	f = f.slide(n).normalized()
	for d: float in [AXLE + 0.03, -AXLE - 0.03]:
		# (an edge keeps three centimetres from the wheels)
		if not wq.ray(g + f * d + n * 0.10, g + f * d - n * 0.06):
			return Vector3.INF
	for d: float in [STAND_NOSE - 0.004, 0.004 - STAND_NOSE]:
		for h: float in [0.06, MID]:
			if wq.ray(g + n * h, g + n * h + f * d) and wq.hit_n.dot(n) <= WALL_N:
				return Vector3.INF
		if wq.touch(g + n * MID + f * (d - signf(d) * 0.10), 0.094) and wq.hit_n.dot(n) < WALL_N:
			return Vector3.INF
	if (g - pos).length_squared() > 1e-6 and wq.touch_capsule(g + n * LEG_LO, g + n * (head - 0.08), LEG_R - 0.02):
		return Vector3.INF
	var was := _stand_was()
	fwd = f
	up = n
	var on := _probe(g) and _hit_front and _hit_back and _gn.y > STAND_UP and absf((g - _gp).dot(up)) < 0.03
	_stand_back(was)
	return g if on else Vector3.INF


func _stand_was() -> Array:
	return [fwd, up, surf, surf_group, _hit_front, _hit_back, _lay]


func _stand_back(was: Array) -> void:
	fwd = was[0]
	up = was[1]
	surf = was[2]
	surf_group = was[3]
	_hit_front = was[4]
	_hit_back = was[5]
	_lay = was[6]


func _stand_end(why: String) -> void:
	stands = false
	stand_turn = 0.0
	emit("stand_end", {"why": why, "t": stand_t})


## A push of the legs through a curve is over: what it gave.
func _tell_pump() -> void:
	if pump_gain >= PUMP_TOLD:
		emit("pump", {"gain": pump_gain})
	pump_gain = 0.0


## The pushing foot is wherever it is; it needs this long to be back over the bolts.
func _end_push() -> void:
	if push_t < 0.0:
		return
	var q := push_t
	var back := 0.0
	if q < 0.03:
		back = 0.0
	elif q < push_down:
		back = lerpf(0.06, 0.17, (q - 0.03) / (push_down - 0.03))
	else:
		back = minf(0.17, push_len - q + 0.03)
	foot_t = maxf(foot_t, back)
	push_t = -1.0


func _tick_manual(inp: SimInput, dt: float, sp: float) -> void:
	if manual == 0:
		if (_pressed & B_LOCK) and sp > 1.6 and up.y > 0.9 and slide_dir == 0 and since_land > 0.02 and stumble_t <= 0.0 and not loading and pop_wait < 0.0:
			if push_t > 0.03 or foot_t > 0.02:
				man_want = -1 if inp.y > 0.35 else 1
			else:
				_start_manual(inp)
		elif man_want != 0:
			if not (_bits & B_LOCK) or slide_dir != 0 and not man_slide or stumble_t > 0.0:
				man_want = 0
				man_slide = false
			elif foot_t <= 0.02 and push_t < 0.0 and slide_dir == 0:
				if sp > 1.6 and not loading and pop_wait < 0.0:
					_start_manual(inp)
				else:
					man_want = 0
					man_slide = false
		return
	manual_t += dt
	if not (_bits & B_LOCK) or up.y < 0.95 and vel.y > 0.5 and curve_acc > 2.0 and _absorb(0.0) > 0.0:
		# (straight up to a coping all four come down: LOCK is for its lip now)
		_end_manual("set")
		return
	if sp < 1.0:
		_end_manual("slow")
		return
	_balance(MAN_OUT + MAN_OUT_T * manual_t + minf(BAL_OUT_LOAD * 1.5 * bal_load, BAL_OUT_MOST), manual_t, -_hand_y(inp) * (1.0 if manual == 1 else -1.0), dt)
	if absf(bal) > 1.0:
		if bal < 0.0:
			_end_manual("dropped")       # the lifted wheels came down: no harm, the line goes on
		else:
			_bail("Looped out of the manual" if manual == 1 else "Went over the nose")


## The needle: `out` is how fast what is off grows by itself (1/s), `t` how long it has gone on, `hand` what is done about it.
func _balance(out: float, t: float, hand: float, dt: float) -> void:
	var fast := BAL_FAST + BAL_FAST_T * t
	var v := clampf(out * (1.0 + out / BAL_D) * bal, -fast, fast)
	# (who sees it nearly gone puts all of himself into it)
	var key := BAL_KEY * hand * (1.0 + 1.4 * absf(bal) if hand * bal < 0.0 else 1.0)
	bal_v += (BAL_D * v + key + rng.randf_range(-1.6, 1.6)) * dt
	bal_v *= exp(-BAL_D * dt)
	bal += bal_v * dt


func _start_manual(inp: SimInput) -> void:
	manual = -1 if inp.y > 0.35 or man_want < 0 else 1
	man_want = 0
	man_slide = false
	manual_t = 0.0
	bal = rng.randf_range(0.09, 0.14) * (1.0 if rng.randf() < 0.5 else -1.0)
	bal_v = 0.0
	bal_stick = signf(inp.y) if absf(inp.y) > 0.3 else 0.0
	_end_push()
	emit("manual", {"nose": manual == -1, "group": surf_group})


func _end_manual(why: String) -> void:
	emit("manual_end", {"why": why, "dur": manual_t, "nose": manual == -1})
	bal_load += 1.0
	manual = 0
	manual_t = 0.0


func _tick_slide(inp: SimInput, dt: float, sp: float) -> void:
	if slide_dir == 0:
		var d := 0
		if _pressed & B_LEFT:
			d = -1
		elif _pressed & B_RIGHT:
			d = 1
		# while the legs are loaded the shoulders only wind up for a spin; on a transition they wait for the lip
		if d != 0 and sp > 1.2 and manual == 0 and pop_wait < 0.0 and stumble_t <= 0.0 and not loading and up.y > 0.80 and vel.y < 0.8:
			slide_dir = d
			slide_t = 0.0
			slide_yaw = 0.0
			slide_over = false
			reverting = false
			_end_push()
			emit("slide", {"dir": d})
		return
	slide_t += dt
	# TURN and POP pressed together are a spin, whichever went down first
	if (_pressed & B_POP) and not reverting and slide_t < SLIDE_TAP + dt:
		slide_over = true
	var held := not slide_over and (_bits & (B_LEFT if slide_dir < 0 else B_RIGHT)) != 0
	if reverting:
		slide_yaw = move_toward(slide_yaw, 180.0 * slide_dir, 620.0 * dt)
		if absf(slide_yaw) >= 179.9:
			switched = not switched
			board_rev = not board_rev
			deck_turns += 1
			slide_dir = 0
			slide_yaw = 0.0
			reverting = false
			emit("revert_end")
		return
	if held and slide_t < 1.6 and sp > 1.0 and up.y > 0.74:
		slide_yaw = move_toward(slide_yaw, 82.0 * slide_dir, 520.0 * dt)
	elif slide_t < SLIDE_TAP and not slide_over:
		reverting = true
		emit("revert", {"dir": slide_dir, "fs": (slide_dir > 0) == left_foot_front()})
	else:
		slide_yaw = move_toward(slide_yaw, 0.0, 480.0 * dt)
		if absf(slide_yaw) < 0.5:
			emit("slide_end", {"dur": slide_t})
			slide_dir = 0
			slide_yaw = 0.0
			slide_over = false


## Body and board against walls, kerbs, rails, posts. Returns the motion that is free.
func _ride_obstacles(motion: Vector3, dt: float) -> Vector3:
	var blocked := false
	var skip_low := false
	var done := false
	var v0 := vel
	for pass_i in 4:
		if motion.length_squared() < 1e-12:
			done = true
			break
		# the first thing met by the front of the board, the legs, the body or the head
		var f := 1.0
		var nh := Vector3.ZERO
		var hp := Vector3.ZERO
		var is_low := false
		for i in 4:
			var g := 1.0
			match i:
				0:
					if skip_low:
						continue
					g = wq.sweep(pos + fwd * 0.22 + up * MID, motion, 0.11)
				1:
					g = wq.sweep_capsule(pos + up * LEG_LO, pos + up * (head - 0.08), motion, LEG_R)
				2:
					g = wq.sweep(pos + up * 0.72, motion, 0.21)
				3:
					g = wq.sweep(pos + up * head, motion, 0.17)
			if g >= f:
				continue
			var n := wq.hit_n
			if n.dot(up) > WALL_N and _ground_for(n):
				continue
			# flatten the normal into the riding plane; what comes down on the head stops him like a wall
			var h := n - up * n.dot(up)
			if h.length() < 0.2:
				if n.dot(up) > 0.0:
					continue
				h = -motion
			h = h.normalized()
			if vel.dot(h) >= 0.0:
				continue
			f = g
			nh = h
			hp = wq.hit_pos
			is_low = i == 0
		for lift: float in [0.042, 0.085]:
			# lower than the board: the wheels meet it
			if skip_low or not wq.ray(pos + fwd * 0.04 + up * lift, pos + fwd * 0.25 + up * lift + motion * f):
				continue
			var n := wq.hit_n
			var h := n - up * n.dot(up)
			if n.dot(up) < -0.5:
				continue             # a crest coming up between the trucks, seen from under it
			if n.dot(up) < WALL_N and h.length() > 0.2 and vel.dot(h) < 0.0:
				f = 0.0
				nh = h.normalized()
				hp = wq.hit_pos
				is_low = true
				break
		if f >= 1.0:
			done = true
			break
		var into := -vel.dot(nh)
		var total_in := vel.length()
		if is_low and into > 0.25:
			# how tall is the thing in front of the wheels?
			var top := _step_height(nh, hp)
			if top > 0.0 and top <= 0.05:
				# (a lip that wheels take: it is felt, and at speed it is seen)
				if top > 0.03 and into > 2.5 and bump_t > 0.3:
					emit("bump", {"speed": minf(into * 0.25, 2.0)})
					bump_t = 0.0
					vel -= vel.normalized() * minf(into * 0.04, 0.4)
				skip_low = true
				continue
			if top > 0.05 and top <= 0.19:
				if (_bits & B_LOCK) and lock_cool <= 0.0 and _slappy():
					return Vector3.ZERO
				# crouched he lifts the wheels over it, at a walk he steps up it; nobody else's wheels go up a kerb
				if into > 0.4 and (loading or pop_wait >= 0.0 or (_bits & B_POP) != 0 or total_in <= HOP_V) and _runs_on(nh, hp, top):
					_hop_up(top)
					_coast(dt)
					return motion
		var total := vel.length()
		var hard := into > BAIL_V
		var mid := into > STUMBLE_V
		var post := into > 0.25 and total > 3.0 and _narrow(hp, nh, is_low)
		if into < GLANCE * total and not post:
			# along it rather than at it
			mid = hard
			hard = into > BAIL_V * 1.5
		elif post and into > maxf(NARROW * total, WALK * 0.9):
			mid = true
		# two touches in one tick turn him as far as one harder one would (along a straight wall he rides with a hand on it)
		if blocked and not mid and v0.length() > 3.0 and v0.angle_to(vel + nh * into * 1.02) > (TURNED_FLAT if not post and _flat_on(hp, nh) else TURNED):
			mid = true
			post = true
		if hard:
			var low := is_low and _step_height(nh, hp) > 0.0
			pos += motion * maxf(0.0, f - 0.02)
			var what := _thing(nh, hp, low, post)
			_bail(("Caught %s" if low else "Hit %s") % ("a ledge" if what == "the edge" else what), -nh)
			return Vector3.ZERO
		blocked = true
		# (along the side of a ledge as along a wall: the stick into it does not knock him off it again and again)
		side_n = nh
		side_t = 0.0
		if into > 0.05:
			# (along a straight wall he rides with a hand on it)
			_met_flat = _met_flat and not post and _flat_on(hp, nh)
			_met = _thing(nh, hp, is_low and _step_height(nh, hp) > 0.0, post)
		if mid:
			vel += nh * into * 1.10
			_knocked("Knocked %s" % _thing(nh, hp, is_low and _step_height(nh, hp) > 0.0, post), nh, into)
			motion = vel * dt
			continue
		vel += nh * into * 1.02
		if into > BRUSH and total > 1.2:
			_brush(nh, into, is_low and _step_height(nh, hp) > 0.0, _met)
		motion = vel * dt
		if into > 0.5 and bump_t > 0.3:
			emit("bump", {"speed": into})
			bump_t = 0.0
		# carry on along it
		var t := vel - up * vel.dot(up)
		if t.length() > 0.6 and side_t > 0.0:
			fwd = _turn(fwd, t.normalized(), 0.35).slide(up).normalized()
	if not done:
		motion = Vector3.ZERO
	# push out of anything the turning board or body now overlaps
	if _stand_clear():
		blocked = true
	for i in 4:
		var c := pos + up * MID
		var r := 0.10
		var hit := false
		match i:
			0:
				c += fwd * 0.22
				hit = wq.touch(c, r)
			1:
				c -= fwd * 0.22
				hit = wq.touch(c, r)
			2:
				c = pos + up * 0.72
				r = 0.20
				hit = wq.touch(c, r)
			3:
				r = LEG_R - 0.01
				hit = wq.touch_capsule(pos + up * LEG_LO, pos + up * (head - 0.08), r)
				c = wq._nearest(pos + up * LEG_LO, pos + up * (head - 0.08), wq.hit_pos)
		if not hit:
			continue
		var n := wq.hit_n
		if n.dot(up) >= WALL_N:
			continue
		var nh := n - up * n.dot(up)
		if nh.length() <= 0.2:
			continue
		nh = nh.normalized()
		var depth: float = r - (c - wq.hit_pos).length()
		if depth > 0.0:
			var d := minf(depth + 0.001, 0.06)
			# not on to something that stands higher than the wheels
			var q := pos + nh * d
			if wq.ray(q + up * 0.26, q + up * 0.05) and wq.hit_n.dot(up) > WALL_N:
				continue
			pos = q
			if d > 0.015:
				_ease(-nh * d)
			var into := -vel.dot(nh)
			if into > 0.0:
				vel += nh * into
			if fwd.dot(nh) < -0.25:
				blocked = true
			if i >= 2 or wq.touch(c + up * 0.25, r):
				side_n = nh
				side_t = 0.0
	if stands:
		# (nor does what he stands before turn him)
		_blocked_t = 0.0
		blocked_turn = 0.0
		return Vector3.ZERO
	if not blocked and vel.length() < 0.9 and braking < 0.1:
		# as good as stopped, with something straight ahead
		if wq.sweep(pos + fwd * 0.22 + up * MID, fwd * 0.08, 0.10) < 1.0 and wq.hit_n.dot(up) < WALL_N and fwd.dot(wq.hit_n) < -0.25:
			var tall := _step_height((wq.hit_n - up * wq.hit_n.dot(up)).normalized(), wq.hit_pos)
			blocked = tall > 0.19 or tall <= 0.0
	if blocked:
		_blocked_t += dt
		var sp := vel.length()
		if sp < 0.9 and _blocked_t > 0.05:
			# stopped against something: turn on the spot, away from it, the way there is more room
			if _in != null and absf(_in.x) > 0.4:
				blocked_turn = -signf(_in.x)
			elif blocked_turn == 0.0:
				blocked_turn = -signf(steer) if absf(steer) > 0.1 else _roomier()
			fwd = fwd.rotated(up, blocked_turn * 4.2 * dt)
			vel = fwd * maxf(sp, 0.5)
			motion = Vector3.ZERO
	else:
		_blocked_t = maxf(0.0, _blocked_t - dt * 2.0)
		if _blocked_t <= 0.0:
			blocked_turn = 0.0
	return motion


## Nose, tail and head stay on the same side of every face as the middle of the skater. Moves him back off
## whatever lies between; true if it had to.
func _stand_clear() -> bool:
	stood_into = 0.0
	var moved := Vector3.ZERO
	for k in 2:
		var again := false
		for i in 3:
			var mid := pos + up * MID
			var off := fwd * NOSE if i == 0 else (fwd * -NOSE if i == 1 else up * (head + 0.12 - MID))
			if not wq.ray(mid, mid + off):
				continue
			var n := wq.hit_n
			if n.dot(up) > WALL_N:
				continue
			var h := n - up * n.dot(up)
			if h.length() < 0.2:
				continue
			h = h.normalized()
			var d := (wq.hit_pos - mid - off).dot(h)
			if d <= 0.0:
				continue
			pos += h * (d + 0.002)
			moved += h * (d + 0.002)
			var into := -vel.dot(h)
			if into > 0.0:
				stood_into = maxf(stood_into, into)
				stood_n = h
				vel += h * into
			again = true
		if not again:
			break
	if moved == Vector3.ZERO:
		return false
	if moved.length() > 0.015:
		_ease(-moved)
	return true


## The last word of every tick: the middle of the skater and his chest have crossed nothing on their way.
func _hold_side(m0: Vector3, c0: Vector3, d0: Vector3, off_edge := false) -> void:
	for k in 3:
		# in a slide the board's middle is at the height of the stone or inside its corner: lifting it out of that is not
		# going through anything
		if k == 2 and off_edge:
			continue
		var b := pos + up * (MID if k == 0 else (CHEST if k == 1 else 0.08)) - (legs_low() if k == 1 else Vector3.ZERO)
		var a := m0 if k == 0 else (c0 if k == 1 else d0)
		if not wq.ray(a, b):
			continue
		var n := wq.hit_n
		if k == 2 and n.dot(up) > 0.5 and (state == S.RIDE or n.y > 0.35):
			continue             # ground
		if k == 2 and n.dot(up) < -0.5:
			continue             # the same, from inside it
		var d := (wq.hit_pos - b).dot(n) + 0.012
		pos += n * d
		_ease(-n * d)
		var into := -vel.dot(n)
		if into > 0.0:
			vel += n * into
		if state == S.AIR:
			_pred_age = 99


## The last line: legs and back are never through anything. A tick that would put them there is taken back.
func _guard(p0: Vector3, u0: Vector3, f0: Vector3, low0: Vector3) -> void:
	var top := minf(head - 0.08, 1.0 if loading or since_land < 0.15 else 1.30)
	if state == S.AIR:
		top = 1.30
	if not wq.ray(pos + up * 0.14, pos + up * top - legs_low()):
		_taken = maxf(0.0, _taken - 0.25)
		return
	if wq.ray(p0 + u0 * 0.14, p0 + u0 * top - low0):
		return                   # he was so already: the way out is free
	pos = p0
	up = u0
	fwd = f0
	vel *= 0.7
	_pred_age = 99
	_taken += 1.0
	if _taken > 10.0:
		_taken = 0.0
		_bail("Wedged in")


## From direction a towards b. (Vector3.slerp complains about axes when the two are all but the same.)
static func _turn(a: Vector3, b: Vector3, w: float) -> Vector3:
	var d := a.dot(b)
	if d > 0.9999 or d < -0.9999:
		var m := a.lerp(b, w)
		return m.normalized() if m.length_squared() > 1e-6 else b
	return a.slerp(b, w).normalized()


## +1 when there is more room to the left, -1 to the right.
func _roomier() -> float:
	var r := fwd.cross(up)
	var l := wq.sweep(pos + up * 0.6, (fwd * 0.2 - r).normalized() * 2.0, 0.18)
	var rr := wq.sweep(pos + up * 0.6, (fwd * 0.2 + r).normalized() * 2.0, 0.18)
	return 1.0 if l >= rr else -1.0


## Off balance: the line is over, the skater is not. Keeps some speed, no tricks for half a second.
func _stumble(why: String) -> void:
	var n := from_n
	var dv := from_dv
	from_n = Vector3.ZERO
	from_dv = 0.0
	if stumble_t > 0.0 or state == S.BAIL:
		return
	shoved = 0.0
	shove_dv = 0.0
	brush_t = 0.0
	if manual != 0:
		_end_manual("stumble")
	stumble_t = STUMBLE_T
	held_off = loading or (_bits & B_POP) != 0 and pop_wait < 0.0
	loading = false
	if flick_wait >= 0.0:
		flip_buf = false
	flick_wait = -1.0
	pop_wait = -1.0
	# a board across the way comes back round, it is not put back
	slide_t = maxf(slide_t, 2.0)
	_end_push()
	push_rest = 0.35
	bal_load = 0.0
	_scrub(vel.length() * 0.55)
	emit("stumble", {"why": why, "n": n, "dv": dv, "right": n.dot(fwd.cross(up)) < 0.0})


## ... pushed this way, so hard (m/s): for whoever draws it.
func _knocked(why: String, n: Vector3, dv: float) -> void:
	from_n = n
	from_dv = dv
	_stumble(why)


## Does something stand in his way, so near, that no wheel rolls up?
func _faces(far: float) -> bool:
	var d := vel.slide(Vector3.UP).normalized() if up.y > 0.88 else vel.normalized()
	for h: float in [0.14, 0.40]:
		var a := pos + Vector3.UP * h
		if wq.ray(a, a + d * far) and wq.hit_n.y < 0.35 and wq.hit_n.dot(d) < -0.5:
			return true
	return false


## What he is rolling at: {t: seconds to it, n, into: so fast, will: "brush", "knock" or "fall"}, nothing if there is nothing within `horizon`. For whoever draws him: hands and
## feet are out before it is there. Changes nothing.
func wall_ahead(horizon := 0.35) -> Dictionary:
	var sp := vel.length()
	if state != S.RIDE or sp < 1.5:
		return {}
	var d := vel / sp
	var best := {}
	for h: float in [0.16, 0.45, 0.95, 1.25]:
		var a := pos + up * h
		if not wq.ray(a, a + d * (sp * horizon + BODY_R)) or wq.hit_n.dot(up) > 0.5:
			continue
		var into := -vel.dot(wq.hit_n)
		if into < BRUSH:
			continue
		var t := maxf((wq.hit_pos - a).length() - BODY_R, 0.0) / sp
		if not best.is_empty() and t >= float(best.t):
			continue
		var glance := into < GLANCE * sp
		var fall := into > (BAIL_V * 1.5 if glance else BAIL_V)
		var knock := into > (BAIL_V if glance else STUMBLE_V)
		best = {"t": t, "n": wq.hit_n, "into": into, "low": h < 0.3, "will": "fall" if fall else ("knock" if knock else "brush")}
	return best


## Something touched him, or he it: a hand to the wall, a foot down. It ends nothing. Told once for one contact, and at once.
func _brush(n: Vector3, dv: float, low: bool, what: String) -> void:
	if brush_t < 0.45 or stumble_t > 0.0:
		brush_t = minf(brush_t, 0.3)
		return
	brush_t = 0.0
	emit("brush", {"n": n, "dv": dv, "right": n.dot(fwd.cross(up)) < 0.0, "front": n.dot(fwd) < -0.5, "low": low, "what": what})


func _scrub(v: float) -> void:
	scrub = maxf(scrub, v)
	scrub_v = maxf(scrub / SCRUB_T, 3.0)


## Trucks ridden straight up onto a low edge.
func _slappy() -> bool:
	var ids := edges.near(pos)
	for id in ids:
		var a := edges.seg_a[id]
		var ab := edges.seg_b[id] - a
		var L := ab.length()
		if L < 1e-4:
			continue
		var tan := ab / L
		var f := (pos - a).dot(tan)
		if f < 0.0 or f > L:
			continue
		var c := a + tan * f
		var side := tan.cross(Vector3.UP).normalized()
		var vup := side.cross(tan).normalized()
		var rel := pos - c
		var dl := rel.dot(side)
		var h := -rel.dot(vup)
		if absf(dl) > 0.27 or h < 0.02 or h > 0.21:
			continue
		var along := vel.dot(tan)
		var sp := vel.length()
		if absf(along) < 1.2 or absf(along) / maxf(sp, 0.01) < cos(deg_to_rad(48.0)):
			continue
		# how far the truck that meets the edge is from it
		var lead := (pos + fwd * AXLE - c).dot(side)
		if lead * dl < 0.0:
			lead = 0.0
		# (the truck is on it; where the board lies then is where it was)
		var fit := _fitting(edges.polys[edges.seg_poly[id]], edges.seg_index[id], f, along, dl, c, side, fwd, false, true)
		if fit == "":
			continue
		if manual != 0:
			_end_manual("lock")
		takeoff_pos = pos
		spin_total = 0.0
		_fit = fit
		_start_grind(edges.seg_poly[id], edges.seg_index[id], f, along, dl, h, c, side, vup, false, true)
		var on := grind_v / 120.0
		grind_s = clampf(grind_s + on * grind_dir, 0.0, edges.polys[grind_poly].length)
		pos += fwd * on
		return true
	return false


## Height of a low obstacle just ahead, or -1 if it is taller than a kerb.
func _step_height(nh: Vector3, hp: Vector3) -> float:
	var top := -1.0
	for d: float in [0.03, 0.06]:
		var ahead := hp - nh * d
		ahead -= up * (ahead - pos).dot(up)
		if wq.ray(ahead + up * 0.75, ahead - up * 0.05) and wq.hit_n.dot(up) > 0.8:
			top = maxf(top, (wq.hit_pos - pos).dot(up))
	if top > 0.0:
		# paving that goes on under a wall is not its top
		var front := hp + nh * 0.12
		front += up * (top + 0.03 - (front - pos).dot(up))
		if wq.ray(front, front - nh * 0.20) and wq.hit_n.dot(up) < WALL_N:
			return -1.0
	return top


## A post, or a corner he only just meets: nothing of it further along the way he would be turned.
func _narrow(hp: Vector3, nh: Vector3, low: bool) -> bool:
	var t := vel - nh * vel.dot(nh)
	t -= up * t.dot(up)
	if t.length() < 0.05:
		return false
	t = t.normalized()
	var kp := wq.hit_pos
	var kn := wq.hit_n
	var kg := wq.hit_group
	var out := true
	for h: float in ([0.0] if low else [0.0, 0.25]):
		var q := hp + t * 0.16 + up * h
		if wq.ray(q + nh * 0.22, q - nh * 0.16) and wq.hit_n.dot(nh) > 0.3:
			out = false
	wq.hit_pos = kp
	wq.hit_n = kn
	wq.hit_group = kg
	return out


## Does the wall go on, straight, the way he is turned along it?
func _flat_on(hp: Vector3, nh: Vector3) -> bool:
	var t := vel - nh * vel.dot(nh)
	t -= up * t.dot(up)
	if t.length() < 0.05:
		return true
	t = t.normalized()
	var kp := wq.hit_pos
	var kn := wq.hit_n
	var kg := wq.hit_group
	var q := hp + t * 0.45
	var flat := wq.ray(q + nh * 0.30, q - nh * 0.30) and wq.hit_n.dot(nh) > 0.97
	wq.hit_pos = kp
	wq.hit_n = kn
	wq.hit_group = kg
	return flat


## What he hit, in a skater's words.
func _thing(nh: Vector3, hp: Vector3, low: bool, narrow: bool) -> String:
	var q := hp + nh * 0.05
	var g := 0
	for h: float in [0.0, 0.03, -0.03, 0.12, -0.10]:
		if wq.ray(q + up * h, q + up * h - nh * 0.16):
			g = wq.hit_group
			break
	return _word(g, low, narrow)


func _word(g: int, low: bool, narrow := false) -> String:
	match String(kinds.get(g, "")):
		"ledge":
			return "the ledge"
		"hubba":
			return "the hubba"
		"rail":
			return "the rail"
		"stairs":
			return "the steps"
		"pad", "kicker", "bump":
			return "the block"
		"pipe":
			return "the pipe"
		"bank", "hip":
			return "the bank"
		"quarter", "bowl":
			return "the ramp"
		"wall":
			return "the wall"
	if narrow:
		return "the post" if not low else "the corner"
	return "the edge" if low else "the wall"


## Is there ground to ride on behind a low step, or is it the first of a flight?
func _runs_on(nh: Vector3, hp: Vector3, top: float) -> bool:
	for d: float in [0.25, 0.40, 0.55, 0.75]:
		var p := hp - nh * d
		p -= up * (p - pos).dot(up)
		if wq.ray(p + up * (top + 0.7), p + up * (top - 0.25)) and wq.hit_n.dot(up) > 0.8 and (wq.hit_pos - pos).dot(up) - top > 0.06:
			return false
	return true


## Low kerbs do not kill a line: the skater unweights and the wheels come up, for a price.
func _hop_up(h: float) -> void:
	var v := sqrt(2.0 * G * (h + 0.05))
	vel = vel * 0.93
	vel += up * v
	emit("hop", {"h": h})
	_to_air("hop")


func _probe(p: Vector3) -> bool:
	var a := p + fwd * AXLE
	var b := p - fwd * AXLE
	var pa := Vector3.ZERO
	var na := Vector3.UP
	var pb := Vector3.ZERO
	var nb := Vector3.UP
	_hit_front = _seam_ray(a + up * 0.26, a - up * 0.24)
	if _hit_front:
		pa = wq.hit_pos
		na = wq.hit_n
		_hit_front = _ground_for(na)
	var fs := wq.hit_surf
	var fg := wq.hit_group
	_hit_back = _seam_ray(b + up * 0.26, b - up * 0.24)
	if _hit_back:
		pb = wq.hit_pos
		nb = wq.hit_n
		_hit_back = _ground_for(nb)
	var bs := wq.hit_surf
	var bg := wq.hit_group
	_lay = minf(na.y if _hit_front else 1.0, nb.y if _hit_back else 1.0)
	if _hit_front or _hit_back:
		# bars and the tops of thin walls are not ground (plain ground is known by its middle and one side)
		var plain := false
		if _hit_front and _hit_back and na.dot(nb) > 0.98:
			var mid := (pa + pb) * 0.5
			plain = _carries(mid, na) and (_carries(mid + fwd.cross(up) * 0.08, na) or _carries(mid - fwd.cross(up) * 0.08, na))
		if not plain:
			_hit_front = _hit_front and not _thin(pa, na)
			_hit_back = _hit_back and not _thin(pb, nb)
	if _hit_front and _hit_back:
		# a step between the axles is an edge, not a slope: going from the lower wheel to the higher one meets its face
		var h := (pa - pb).dot(nb)
		if absf(h) > 0.05 and na.dot(nb) > 0.9:
			var lo := pa + na * 0.012
			var hi := pb + nb * 0.012
			if h > 0.0:
				lo = pb + nb * 0.012
				hi = pa + na * 0.012
			if wq.ray(lo, hi) and maxf(absf(wq.hit_n.dot(na)), absf(wq.hit_n.dot(nb))) < 0.9:
				if h < 0.0:
					_hit_front = false
				else:
					_hit_back = false
	if _hit_front and _hit_back and state == S.RIDE and na.dot(nb) < 0.985 and vel.dot(na) > sqrt(2.0 * G * REACH):
		# a corner the legs cannot follow: the board keeps its line until the back wheels leave it too
		_hit_front = false
	if _hit_front and _hit_back:
		var n := (na + nb).normalized()
		var f := (pa - pb).normalized()
		_gn = (n - f * n.dot(f)).normalized()
		_gp = (pa + pb) * 0.5
		if na.dot(nb) < 0.80 and wq.ray(_gp + _gn * 0.26, _gp):
			# a corner stands in between the wheels, further than the deck is over them: he goes over it on the deck
			_gp += _gn * maxf((wq.hit_pos - _gp).dot(_gn) - UNDER, 0.0)
	elif _hit_back:
		# front wheels past a lip: the board keeps its line until the back wheels leave too
		_gn = up if nb.dot(up) > 0.90 else nb
		_gp = pb + (fwd - _gn * fwd.dot(_gn)).normalized() * AXLE
		fs = bs
		fg = bg
		_lean(p, pb, nb, 1.0)
	elif _hit_front:
		_gn = up if na.dot(up) > 0.90 else na
		_gp = pa - (fwd - _gn * fwd.dot(_gn)).normalized() * AXLE
		_lean(p, pa, na, -1.0)
	else:
		return false
	if _gn.dot(up) < 0.985 and state == S.RIDE:
		var br := _bridge(_gp, _gn, up, fwd)
		_gp = br[0]
		_gn = br[1]
	if fs != "":
		surf = BARK if _hit_front and fs == BARK or _hit_back and bs == BARK else fs
		surf_group = fg
	return true


## One end of the board over something that stands higher than the ground under its middle (the end of a ledge behind him,
## on a bank): the deck lies on both until it is past it. Returns where its middle is and which way it stands.
func _bridge(p: Vector3, n: Vector3, u: Vector3, f: Vector3) -> Array:
	var fn := f.slide(n).normalized()
	for k: float in [-1.0, 1.0]:
		var q := p + fn * (NOSE * k)
		if not wq.ray(q + u * 0.45, q) or wq.hit_n.dot(u) < 0.5 or (wq.hit_pos - p).dot(n) < 0.07:
			continue
		var under := wq.hit_pos - u * 0.07
		var o := p - fn * (AXLE * k)
		var f2 := (under - o).normalized() * k
		return [o + f2 * (AXLE * k), (u - f2 * u.dot(f2)).normalized()]
	return [p, n]


## One truck on the ground and the ground rises between it and the middle of the board: the deck lies on both.
func _lean(p: Vector3, q: Vector3, n: Vector3, dir: float) -> void:
	if not _seam_ray(p + up * 0.26, p - up * 0.02) or not _ground_for(wq.hit_n):
		return
	var m := wq.hit_pos
	if (m - _gp).dot(_gn) < 0.004:
		return
	var f := (m - q).normalized()
	var g := n + wq.hit_n
	_gn = (g - f * g.dot(f)).normalized()
	_gp = m


## Ground for a board standing on `up`: not a wall met at once, and nothing near upright unless he has come round to it.
func _ground_for(n: Vector3) -> bool:
	var d := n.dot(up)
	return d >= 0.35 and (n.y >= 0.2 or d >= 0.80)


## The deck sits on something between the trucks and neither truck has ground at that height.
func _on_belly(p: Vector3) -> bool:
	if not _seam_ray(p + up * 0.12, p - up * 0.03) or wq.hit_n.dot(up) < 0.85:
		return false
	var q := wq.hit_pos
	var n := wq.hit_n
	var sf := wq.hit_surf
	for k: float in [AXLE, -AXLE]:
		if _carries(q + fwd.slide(n).normalized() * k, n):
			return false
	wq.hit_pos = q
	wq.hit_n = n
	wq.hit_surf = sf
	return true


func _ride_ground(np: Vector3, dt: float) -> void:
	var old_up := up
	var found := _probe(np)
	var gap := (np - _gp).dot(_gn) if found else 9.0
	if found and surf == BARK and gap <= 0.03:
		_bail(IN_TREE)
		return
	if stands and stand_q.is_finite() and gap > 0.002 or stands and gap > 0.03 and _seam_ray(np + up * 0.12, np - up * 0.06) and wq.hit_n.dot(up) > 0.85:
		# (a step aside: there is a foot on the ground, whatever is under the wheels; or the middle of the board lies on a step or a narrow top)
		pos = np if stand_q.is_finite() else wq.hit_pos
		grounded = true
		_contact_prev = true
		coyote = 0.0
		return
	if gap > 0.03 and vel.length() < 2.4 and pop_wait < 0.0 and _on_belly(np):
		if wq.hit_surf == BARK:
			_bail(IN_TREE)
			return
		# he slides on over it, the way he was going
		var d := vel.slide(up)
		d = d.normalized() if d.length() > 0.15 else (fwd if not found or not _hit_back or _hit_front else -fwd)
		pos = wq.hit_pos
		vel = d * maxf(vel.length(), 0.9)
		grounded = true
		coyote = 0.0
		return
	if not found:
		pos = np
		_free(dt, 9.0)
		return
	if not stands and _hit_front != _hit_back and up.y > 0.85 and vel.length() < 1.2 and pop_wait < 0.0 and not _flight_below() and manual == 0 and (gap <= 0.03 or _contact_prev):
		# half a board out over an edge at no speed: it tips and rolls off it, and where that is a drop he steps back
		var to := fwd if not _hit_front else -fwd
		var v := vel.dot(to)
		if v < 0.12 and not wq.ray(pos + to * (AXLE + 0.12) + Vector3.UP * 0.1, pos + to * (AXLE + 0.12) - Vector3.UP * TIP_MOST):
			to = -to
			v = -v
		vel += to * clampf(1.35 - v, 0.0, 60.0 * dt)
	var vn := vel.dot(_gn)
	var contact := false
	if gap <= 0.002 or stands and gap <= 0.03:
		contact = true
	elif _contact_prev and gap < 0.012 + 0.42 * vel.length() * dt and pop_wait < 0.0 and _hit_front and _hit_back:
		# over a crest the legs reach down, if the crest is gentle enough for the speed
		contact = true
	# Over a crest the body goes on and the legs reach down. How far it has come up off them is kept: when
	# they run out, the wheels leave with everything the crest took away, whether it was one corner or many.
	var fall_g := G * maxf(_gn.y, 0.0) * dt
	if contact:
		sep_v = maxf(sep_v + vn - fall_g, 0.0) if vn > 0.0 or sep > 0.0 else 0.0
		sep = maxf(0.0, sep + sep_v * dt)
		if sep_v <= 0.0:
			sep = maxf(0.0, sep - 1.6 * dt)
		if sep + sep_v * sep_v / (2.0 * G) > REACH and pop_wait < 0.0:
			var keep_v := vel.length()
			vel = (vel + _gn * maxf(0.0, sep_v - vn + fall_g)).normalized() * keep_v
			sep = 0.0
			sep_v = 0.0
			pos = np
			_contact_prev = false
			grounded = false
			emit("roll_off")
			_to_air("roll")
			return
	if contact:
		pos = np - _gn * gap
		if gap < -0.02:
			_ease(_gn * gap, 0.035)
		var sp := vel.length()
		vel -= _gn * vn
		if _contact_prev and sp > 0.01:
			var ang := absf(asin(clampf(vn / sp, -1.0, 1.0)))
			if ang < 0.30:
				vel = vel.normalized() * sp if vel.length() > 0.01 else vel
		# curvature felt through the legs: + when the surface pushes up into the feet
		var turn := old_up.angle_to(_gn) / dt
		var concave := signf((_gn - old_up).dot(-vel))
		curve_acc = lerpf(curve_acc, turn * sp * concave, 1.0 - exp(-dt / 0.05))
		up = _gn
		fwd = fwd.slide(up).normalized()
		grounded = true
		_contact_prev = true
		coyote = 0.0
	else:
		pos = np
		_free(dt, gap)


## No wheel contact this tick.
func _free(dt: float, gap: float) -> void:
	# the part of gravity along the board was already applied while riding
	vel += (Vector3(0, -G, 0) - _g_used) * dt
	_g_used = Vector3.ZERO
	_contact_prev = false
	grounded = false
	coyote += dt
	curve_acc = lerpf(curve_acc, 0.0, 1.0 - exp(-dt / 0.05))
	if flick_wait >= 0.0 and loading:
		_pop_by_flick()
	if pop_wait >= 0.0:
		_launch()
		return
	if gap > 0.10 or coyote > 0.08:
		if loading and load_t < 0.15 and up.y > 0.8 and not _drop_below(HELD_OFF):
			# POP gone down only just before the edge is a tap there, as it is just after it
			loading = false
			pop_pow = 0.35
			_launch()
			return
		emit("roll_off")
		_to_air("roll")


## Is there a drop of `h` and more under the back wheels and the middle of him?
func _drop_below(h: float) -> bool:
	for k: float in [0.0, -AXLE]:
		var q := pos + fwd * k
		if wq.ray(q + up * 0.10, q - Vector3.UP * h):
			return _flight_below()
	return true


## The edge he is over is the top of a flight of stairs: a step down here, another before he is a board's length further.
func _flight_below() -> bool:
	var d := Vector3(vel.x, 0, vel.z)
	if d.length() < 1.0:
		if state == S.AIR:
			return false
		d = fwd if not _hit_front else -fwd
		d.y = 0.0
	d = d.normalized()
	var y := takeoff_pos.y if state == S.AIR else pos.y
	var at := func(x: float) -> float:
		var q := Vector3(pos.x, y, pos.z) + d * x
		return y - wq.hit_pos.y if wq.ray(q + Vector3.UP * 0.3, q - Vector3.UP * 1.2) and wq.hit_n.y > 0.97 else 9.0
	var a: float = at.call(0.22)
	var b: float = at.call(0.62)
	var c: float = at.call(1.05)
	return a > 0.06 and a < 1.2 and (b > a + 0.06 and b > HELD_OFF or b > HELD_OFF and c > b + 0.06)


## How long until the tail is down: at once, except that the legs take a landing first.
func _pop_delay() -> float:
	return maxf(POP_DELAY, clampf(0.028 + 0.017 * land_impact + 0.03 * maxf(0.0, land_impact - 4.4), 0.03, 0.16) - since_land)


func _launch() -> void:
	var v := lerpf(POP_V_MIN, POP_V_MAX, pop_pow)
	# the tail has nothing left to hit: later is less
	var late := smoothstep(LATE_FREE, LATE_POP, off_t + air_t if state == S.AIR else coyote)
	if late > 0.0:
		# (off a kerb it has the road, a hand's height further down)
		late *= smoothstep(0.05, 0.20, _gap_below())
	v *= 1.0 - LATE_LOSS * late
	var told := clampf(inverse_lerp(POP_V_MIN, POP_V_MAX, v), 0.0, 1.0)
	var rolled := vel
	var legs_of := Vector3.ZERO
	pop_wait = -1.0
	if manual != 0:
		_end_manual("pop")
	# pop along the board normal, biased to the vertical on slopes a person can stand on;
	# near vertical the wall gives nothing to jump off, so the legs only add a little lift
	if up.y < 0.46:
		var more := v * lerpf(0.30, 0.42, clampf(up.y / 0.46, 0.0, 1.0)) * (1.0 if vel.y > 1.0 else 0.4)
		if (_bits & B_LOCK) and vel.y > 0.0:
			var lip := _coping_at(pos, 0.45, 0.9)
			if not lip.is_empty():
				more = clampf(sqrt(2.0 * G * maxf(LIP_POP - float(lip.h), 0.05)) - vel.y, 0.0, more)
		vel.y += more
	else:
		var dir := up
		if up.y > 0.5:
			dir = up.lerp(Vector3.UP, 0.55).normalized()
		var keep := vel - dir * minf(vel.dot(dir), 0.0) * (1.0 - late)
		v *= 1.0 - 0.34 * smoothstep(0.5, 4.5, keep.y)
		var mix := smoothstep(RAMP_V0, RAMP_V1, keep.y)
		var j := jump_of(v, mix)
		vel = keep + dir * j.x
		# (where nobody can stand it goes off along the wall's own normal, and legs do no more than that)
		legs_of = Vector3(j.y, j.z * (dir.y * dir.y if up.y <= 0.5 else 1.0), mix)
	if up.y < 0.6:
		pop_nose = false
	pop_v = v
	pop_lean = _lean_now()
	emit("pop", {"pow": told, "surf": surf, "v": v, "nose": pop_nose})
	var wind := absf(wound) if wound * turn_held() > 0.0 and up.y > 0.8 else 0.0
	# off a slope the jump is what the slope makes of it, and a late one is what is left of it: LOCK makes no more of either
	var most := POP_V_MAX * (1.0 - LATE_LOSS * late) if up.y > 0.8 else v
	_to_air("pop", legs_of)
	pop_most = most
	spin_wound = wind
	wind_t = 0.0
	wound = 0.0
	roll_vel = rolled
	if flip_buf and flip_buf_t >= flip_keep:
		flip_buf = false
	if flip_buf and _flick_fits():
		_start_flip_at(flip_buf_x, flip_buf_y)
	elif flip_buf and land_known and land_n.y < 0.9 and vel.y > 1.5:
		flip_keep = FLICK_LIP    # only a hop on the way up a wall: at the lip, then


## The side he leans to: the stick, or what is left of the carve he was in.
func _lean_now() -> float:
	return _in.x if _in != null and absf(_in.x) > 0.4 else steer


## The edge he has just left is not taken again by itself; popped off, with LOCK down, it is, a moment later.
func _spent(poly: int, ahead := 0.0) -> bool:
	return poly == last_poly and lock_cool - ahead > (0.45 - RETAKE_T if popped_off else 0.0)


## How far the nearer wheels are over the ground under them (0.3: nothing is that near).
func _gap_below() -> float:
	var best := 0.3
	for k: float in [0.0, -AXLE]:
		var q := pos + fwd * k
		if wq.ray(q + up * 0.10, q - up * 0.30) and wq.hit_n.dot(up) > 0.7:
			best = minf(best, maxf((q - wq.hit_pos).dot(up), 0.0))
	return best


## Is there time for the flick that is waiting, and is the board off what it was popped from?
func _flick_fits() -> bool:
	if grab_id != "" or up.y < 0.6 and air_t < 0.05:
		return false
	return not land_known or land_t - 0.02 > float(FLIPS[flick_for(flip_buf_x, flip_buf_y)].dur) / FLICK_MAX


func _clear_air() -> void:
	air_t = 0.0
	spin_v = 0.0
	spin_total = 0.0
	spin_hold = 0.0
	air_steer = 0.0
	face_v = 0.0
	stick_done = false
	auto_turn = 0.0
	auto_turn_dir = 0
	to_fakie = false
	vert_air = false
	clipped = false
	rough = false
	touch_t = 9.0
	wall_aim = false
	wall_gave = Vector3.ZERO
	turn_spin = false
	spin_wound = 0.0
	stick_kept = false
	flip_id = ""
	flip_phase = 0.0
	flip_cycles = 0
	flip_roll = 0.0
	flip_yaw = 0.0
	flip_rate = 1.0
	grab_id = ""
	grab_t = 0.0
	grab_out = 0.0
	aim_dv = Vector3.ZERO
	aim_t = 0.0
	aim_poly = -1
	aim_total = 0.0
	aim_own = false
	aim_in = -1.0
	aim_vy = 0.0
	legs_t = -1.0
	legs_T = 0.0
	legs_A = 0.0
	legs_mix = 0.0
	rest_y = 0.0
	rest_t = 0.0
	pop_most = POP_V_MAX
	knees_dv = 0.0
	knees_dy = 0.0
	turn_rel = 9.0
	off_end = false
	tricks_this_air = 0
	land_known = false
	orient_w = 0.0
	_pred_age = 0
	lifts = 0
	hold_t = 0.0
	hold_v = vel.y
	hold_y = pos.y
	hold_n = 0
	let_go_n = 0
	hung_at = -1.0


## `jump`: legs that go with it (seconds, metres, how much of it was a ramp's).
func _to_air(kind: String, jump := Vector3.ZERO) -> void:
	scrub = 0.0
	land_more = 0.0
	_tell_pump()
	var was_loading := loading
	var lt := load_t
	_clear_air()
	state = S.AIR
	if jump.y > 0.0:
		legs_t = 0.0
		legs_T = jump.x
		legs_A = jump.y
		legs_mix = jump.z
	if kind != "pop":
		pop_nose = false
	takeoff_kind = kind
	takeoff_pos = pos
	takeoff_up = up
	takeoff_vel = vel
	roll_vel = vel
	apex_y = pos.y
	grounded = false
	lock_man = kind == "roll" and (manual != 0 or man_want != 0) and (_bits & B_LOCK) != 0
	manual = 0
	man_want = 0
	man_slide = false
	_end_push()
	braking = 0.0
	if slide_dir != 0:
		# leaving the ground mid-slide: keep the turn as spin
		fwd = fwd.rotated(up, -deg_to_rad(slide_yaw))
		spin_total = 0.0
		slide_dir = 0
		slide_yaw = 0.0
		reverting = false
	loading = was_loading and (_bits & B_POP) != 0
	load_t = lt
	flick_wait = -1.0
	lock_air = (_bits & B_LOCK) != 0
	lock_first = 0.0 if lock_air else 9.0
	# (not a grab that is still held from the air before)
	grab_wait = (_bits & B_GRAB) != 0 and since_land > 0.30
	flown = []
	off_t = coyote if kind == "roll" else 0.0
	coyote = 0.0
	# Near-vertical take-off. The stick decides once, at the lip: a fresh push forward carries over the
	# top, anything else comes back down the same face. Nothing is retargeted after that.
	if up.y < 0.46 and kind != "wall" and _in != null:
		var h := Vector3(up.x, 0, up.z)
		if h.length() > 0.5:
			lip_h = h.normalized()
			# (with LOCK forward is the nose on the coping)
			# (and W held all the way up it, with no jump of its own there, is for out of here)
			# (and where there is another face behind it, forward held is for that one, jumped or rolled; the first lip he rolls up to with it held throws him back like any other,
			# and so does one that is another place's)
			var held := _in.y > 0.6
			if time - fwd_lip_at > 5.0:
				fwd_lips = 0
			var out_of_here := held and kind == "roll" and fwd_lips > 0
			fwd_lips = fwd_lips + 1 if held else 0
			fwd_lip_at = time
			if (fwd_press <= 0.28 or held) and not (_bits & B_LOCK) and _go_over(fwd_press > 0.28 and not out_of_here):
				fwd_lips = 0
			else:
				var out := vel.dot(lip_h)
				var want := clampf(0.10 + 0.05 * vel.y, 0.15, 0.45)
				vel += lip_h * (want - out)
				vert_air = true
	lip_high = false
	lip_poly = -1
	if up.y < 0.8 and kind != "wall":
		var lip := _coping_at(pos, 0.60, 0.80)
		if not lip.is_empty():
			lip_poly = lip.poly
			if (_bits & B_LOCK) and vert_air:
				# (LOCK down as he leaves: he goes up where he will come down, on it)
				_lean_to_lip(9.0)
	_predict()
	to_fakie = vert_air and _in.y < -0.5
	if vert_air and not to_fakie:
		_come_round()
	emit("air", {"kind": kind, "late": kind == "pop" and pop_late, "vert": vert_air, "group": surf_group, "from": left_pos if left_pos.distance_squared_to(pos) < 1.7 else pos})
	pop_late = false


## Off a wall that stands he comes back to it nose first, by himself, wherever on it that is. (With S held from before he leaves until the top: to fakie, on purpose. There has to be
## time for it: out of a short hop on the wall he comes down backwards, too.)
func _come_round() -> void:
	if not land_known or land_n.y > TURNS_TO or land_t < 0.45:
		return
	var lat := vel.dot(fwd.cross(up))
	var side := signf(lat) if absf(lat) > 0.35 else (signf(_in.x) if absf(_in.x) > 0.3 else (1.0 if left_foot_front() else -1.0))
	# turn toward the direction of travel along the lip: nose swings that way and down, to where he will roll
	auto_turn_dir = int(side)
	auto_turn = 180.0
	var v := vel + Vector3(0, -G * land_t, 0)
	var d := (_arc(land_n, up) * (v - land_n * v.dot(land_n))).slide(up)
	if d.length() > 1.0:
		var e := -rad_to_deg(fwd.signed_angle_to(d, up)) * side
		if e < 0.0:
			e += 360.0
		if e > 60.0 and e < 300.0:
			auto_turn = e


## Over the lip onto what is behind it, if there is anything there to ride.
## `face`: only if that is a face that goes down again.
func _go_over(face := false) -> bool:
	var t := maxf(2.0 * vel.y / G, 0.16)
	var best := 99.0
	var go := Vector3.ZERO
	# (a face that goes down again is met as it goes down: as near under its lip as it gets him there; a deck or what else there is he goes out on to)
	for far: float in [0.50, 0.65, 0.85, 1.10, 0.0]:
		var want := clampf(far / t, 0.4, 2.2) if far > 0.0 else clampf(0.85 / t, 0.9, 2.2)
		if far == 0.0 and (face or best < 90.0):
			break
		var v := vel - lip_h * (vel.dot(lip_h) + want)
		var hit := _over_there(v)
		if hit.is_empty():
			continue
		var n: Vector3 = hit.n
		if far == 0.0:
			best = 0.0
			go = v
		elif n.y < 0.9 and n.dot(lip_h) < -0.2 and pos.y - (hit.p as Vector3).y > 0.1 and float(hit.hard) < best and _over_there(v, AXLE).get("n", Vector3.UP).y < 0.94:
			best = hit.hard
			go = v
	if best > 90.0:
		return false
	vel = go
	vert_air = false
	auto_turn = 0.0
	return true


## Where that comes down behind the lip: {p, n, hard: so fast into it}, nothing if he cannot ride away there. (`back`: what is so much nearer to the lip)
func _over_there(v: Vector3, back := 0.0) -> Dictionary:
	var p := pos - lip_h * (0.03 - back) + Vector3.UP * 0.03
	var q := p
	var step := 1.0 / 60.0
	var u := v
	for i in 150:
		q = p + u * step + Vector3(0, -0.5 * G * step * step, 0)
		u.y -= G * step
		if u.y < 0.5 and wq.ray(p, q) and wq.hit_n.dot(u) < 0.0:
			# it has to be past the lip, not the wall just left
			if -u.dot(wq.hit_n) > 8.5 or wq.hit_n.y < 0.1 or back == 0.0 and (wq.hit_pos - pos).dot(lip_h) > -0.10:
				return {}
			return {"p": wq.hit_pos, "n": wq.hit_n, "hard": -u.dot(wq.hit_n)}
		p = q
	return {}


# ---- air --------------------------------------------------------------------------------

## Flies the arc forward against the level and remembers where it comes down.
func _predict() -> void:
	var p := pos + up * 0.02
	var v := body_vel()
	var step := 1.0 / 30.0
	var t := 0.0
	land_known = false
	_pred_age = 0
	for i in 96:
		var q := p + v * step + Vector3(0, -0.5 * G * step * step, 0)
		if legs_t >= 0.0:
			q.y += legs_up(legs_t + t + step, legs_T, legs_A) - legs_up(legs_t + t, legs_T, legs_A)
		if wq.ray(p, q):
			if wq.hit_n.dot(q - p) < 0.0 and (t > 0.02 or air_t > 0.10):
				var d := p.distance_to(q)
				land_t = t + step * (p.distance_to(wq.hit_pos) / maxf(d, 1e-5))
				land_pos = wq.hit_pos
				land_n = wq.hit_n
				land_known = true
				return
		p = q
		v.y -= G * step
		t += step
	land_t = t
	land_n = Vector3.UP
	land_pos = p


func _tick_air(inp: SimInput, dt: float) -> void:
	var u_was := up
	var f_was := fwd
	air_t += dt
	land_t -= dt
	_pred_age += 1
	if _pred_age >= 10:
		_predict()
	if pop_wait >= 0.0:
		pop_early += dt
		if pop_early > 0.17:
			pop_wait = -1.0     # (the touchdown it was meant for did not come)

	# --- feet
	# (there is hardly anything left of a pop, and the ground is there: it is the touchdown's)
	var soon := land_known and land_t < 0.16 and smoothstep(0.0, LATE_POP, off_t + air_t) > 0.3
	if _pressed & B_POP:
		if off_t + air_t < COYOTE and takeoff_kind == "roll" and (not soon or takeoff_up.y < 0.8):
			pop_pow = 0.35
			_launch()
			_coast(dt)
			return
		loading = true
		load_t = 0.0
		nose_arm = inp.y < 0.4
	if loading:
		load_t += dt
	if (_pressed & B_FLIP) and off_end and air_t < COYOTE and flip_id == "":
		_buffer_flick(inp)
		_pop_off_end(maxf(lerpf(2.3, 3.7, _load_power(load_t)) if loading else 0.0, 2.9), inp.x)
		_start_flip_at(flip_buf_x, flip_buf_y)
		_coast(dt)
		return
	if (_released & B_POP) and time - late_t < MEANT:
		emit("meant")
	elif loading and takeoff_kind == "roll" and takeoff_up.y > 0.8 and load_t > air_t + 0.1 * dt and (not soon or _flight_below()) and off_t + air_t >= LATE_FREE - dt and off_t + air_t < COYOTE and (_bits & B_POP) and _drop_below(HELD_OFF):
		# POP still held where there is a drop: a jump at its edge, as big as it was loaded (a press that came only just before the edge would have
		# been let go of after it: it is as big as that). Let go in a moment, it is the one he meant; held on to, it came by itself
		loading = false
		pop_pow = _load_power(maxf(load_t, 0.10))
		pop_late = true
		late_t = time
		_launch()
		_coast(dt)
		return
	if (_released & B_POP) and loading:
		loading = false
		if takeoff_kind == "roll" and off_t + air_t < COYOTE and (not soon or takeoff_up.y < 0.8):
			pop_pow = _load_power(load_t)
			_launch()
			_coast(dt)
			return
		if air_t < COYOTE and (off_end or takeoff_kind == "end" and absf(inp.x) > 0.3):
			# (an edge's end; or out of speed on it, with a side held: to that side)
			_pop_off_end(lerpf(2.3, 3.7, _load_power(load_t)), inp.x)
			_coast(dt)
			return
		if land_t < 0.12 or soon:
			pop_wait = 0.0      # popped a hair early: it happens on touchdown
			pop_early = 0.0
		elif takeoff_kind == "roll" and load_t > air_t and off_t + air_t < 0.40:
			emit("no_pop", {"why": "edge"})

	# a hair late with the push over the lip still counts
	if vert_air and air_t < 0.11 and fwd_press < 0.02 and lip_h != Vector3.ZERO and not (_bits & B_LOCK):
		if _go_over():
			_pred_age = 99

	slide_stick = slide_stick + dt if absf(inp.x) > 0.4 and absf(inp.y) > 0.4 else 0.0
	_tick_flip(inp, dt)
	_tick_grab(inp, dt)

	# --- shoulders: TURN spins. The stick spins in a big air; in a hop it only leans him towards where he wants to go
	if turn_held() == 0 or wind_t * turn_held() < 0.0:
		wind_t = move_toward(wind_t, 0.0, 2.0 * dt)
		wound = signf(wind_t) * clampf((absf(wind_t) - WIND_FROM) / WIND_T, 0.0, 1.0)
	var want := 0.0
	var more := wound_now()
	var turn_v := SPIN_RATE * (1.0 + WOUND_MORE * more)
	if _bits & B_LEFT:
		want -= turn_v
	if _bits & B_RIGHT:
		want += turn_v
	turn_rel = 0.0 if want != 0.0 else turn_rel + dt
	turn_spin = turn_spin or want != 0.0
	var by_stick := false
	if absf(inp.x) < 0.3:
		stick_kept = false
	if absf(inp.x) > 0.5 and want == 0.0 and not (_bits & B_LOCK) and not stick_kept:
		spin_hold += dt
		by_stick = spin_hold > 0.11
	else:
		spin_hold = minf(spin_hold, 0.0) if absf(inp.x) > 0.5 else 0.0
	var big := vert_air or air_t + maxf(land_t, 0.0) > BIG_AIR
	if not by_stick:
		stick_done = false
	elif big and not stick_done:
		var e := _off_heading()
		if land_known and land_t < 0.6 and absf(e) > 340.0 * maxf(land_t - 0.10, 0.0):
			stick_done = true        # time to come round
		else:
			want = signf(inp.x) * 330.0
	var lean_to := 0.0
	if not big and spin_hold > 0.05 and flip_id == "" and grab_id == "":
		lean_to = -inp.x * deg_to_rad(AIR_STEER)
	air_steer = move_toward(air_steer, lean_to, deg_to_rad(110.0) * dt)
	spin_v = move_toward(spin_v, want, dt * (3200.0 * (1.0 + 2.0 * more) if want != 0.0 else 2600.0))
	var dspin := spin_v * dt
	if absf(dspin) > 0.0:
		spin_total += dspin
		fwd = fwd.rotated(up, -deg_to_rad(dspin))
	if to_fakie and vel.y > 0.0 and inp.y > -0.3:
		# (let go of before the top: he comes round after all)
		to_fakie = false
		if auto_turn <= 0.0 and absf(spin_total) < 10.0 and vert_air:
			_come_round()
	if auto_turn > 0.0 and air_t > 0.10:
		var left_t := maxf(land_t - 0.10, 0.05)
		var r := minf(auto_turn, minf(auto_turn / left_t, 560.0) * dt * (0.55 + 0.9 * clampf(air_t / (air_t + left_t), 0.0, 1.0)))
		auto_turn -= r
		fwd = fwd.rotated(up, -deg_to_rad(r) * auto_turn_dir)

	# --- LOCK in an air off a lip: down on to its coping
	if lip_poly >= 0 and (_bits & B_LOCK) and (flip_id == "" or flip_phase > 0.5):
		_lean_to_lip(LIP_LEAN * dt)
	# --- aim at an edge while LOCK is held
	if not lock_air and (_bits & B_LOCK) != 0:
		lock_air = true
		lock_first = air_t
	touch_t += dt
	if (_bits & B_LOCK) and touch_t < WALL_LATE and _late_wall():
		return
	if (_pressed & B_LOCK) or not (_bits & B_LOCK):
		lock_man = false
	if not lock_man and ((_pressed & B_LOCK) or ((_bits & B_LOCK) and aim_poly < 0 and ticks % 3 == 0)):
		_aim()
	elif aim_poly >= 0 and aim_own and absf(inp.x) > 0.35 and aim_vy == 0.0 and air_t >= PUSH_OFF_T and ticks % 3 == 0:
		# (and now he leans to it)
		_lean_only = true
		_aim()
		_lean_only = false
	aim_in = maxf(aim_in - dt, -1.0)
	if aim_vy != 0.0:
		# legs are still giving: no step in the rise
		var dy := clampf(aim_vy, -22.0 * dt, 22.0 * dt)
		vel.y += dy
		aim_vy -= dy
	if aim_t > 0.0:
		var f := minf(1.0, dt / aim_t)
		var d := aim_dv * f
		vel += d
		if wall_aim:
			wall_gave += d
		aim_dv -= d
		aim_t -= dt
		if d.length() > LEAN_BODY * dt and air_t > PUSH_OFF_T + 0.045:
			feet_kick = d * (1.0 - LEAN_BODY * dt / d.length())

	# --- small drift by leaning
	var hv := Vector3(vel.x, 0, vel.z)
	if hv.length() > 1.0 and (aim_poly < 0 or aim_own) and not vert_air:
		var r := hv.normalized().cross(Vector3.UP)
		vel += r * inp.x * DRIFT * dt

	# --- ballistic, and legs
	var old := pos
	vel.y -= G * dt
	if legs_t >= 0.0:
		var lv := legs_v()
		legs_t += dt
		vel.y += legs_v() - lv
		if legs_t >= legs_T:
			legs_t = -1.0
	rest_t += dt
	pos += vel * dt
	_knees(dt)
	apex_y = maxf(apex_y, pos.y)
	# (what is flush with the ground he left is not flown over)
	if flown.size() < 8 and wq.ray(pos, pos - Vector3(0, FLOWN_FAR, 0)) and wq.hit_group != 0 and absf(wq.hit_pos.y - takeoff_pos.y) > FLOWN_OFF and not flown.has(wq.hit_group):
		flown = flown + [wq.hit_group]

	# --- bring the board round to the surface it will meet
	var target_up := land_n if land_known else Vector3.UP
	if vert_air and (_bits & B_LOCK) and (aim_poly >= 0 or lip_poly >= 0 and not lip_high and vel.y < 2.0):
		target_up = Vector3.UP
	elif vert_air and land_n.y < 0.75 and (land_n.y >= 0.35 or _transition(land_pos, land_n)):
		target_up = land_n
	elif land_n.y < 0.2:
		target_up = Vector3.UP
		# about to ride a wall: the feet go up to it before the wheels touch
		if (_bits & B_LOCK) and aim_poly < 0 and land_known and absf(land_n.y) < 0.35 and land_t < 0.34 and flip_id == "" and (_wall_ok(land_n) or _plant_ok(land_n)) and _wall_there(land_pos, land_n):
			target_up = _turn(Vector3.UP, land_n, 0.86)
	var ang := up.angle_to(target_up)
	if ang > 0.001:
		var rate := maxf(ang / maxf(land_t - 0.04, 0.06), 0.4)
		rate = minf(rate, deg_to_rad(420.0 if target_up.y < 0.6 else 340.0))
		orient_w = minf(rate, orient_w + deg_to_rad(4200.0) * dt)
		rate = orient_w
		var ax := up.cross(target_up)
		if ax.length() > 1e-5:
			var q := Quaternion(ax.normalized(), minf(ang, rate * dt))
			up = (q * up).normalized()
			fwd = (q * fwd).slide(up).normalized()
	else:
		orient_w = 0.0
	# whatever nobody is turning comes round to the way he is going to roll
	var come := 0.0
	var e_h := 0.0
	if absf(want) < 1.0 and auto_turn <= 0.5 and land_known and absf(spin_v) < 200.0:
		e_h = _off_heading()
		if absf(spin_total) > 30.0:
			# a spin let go of near the way on is brought round to it; what the stick has spun is stopped in time by itself
			if land_t < 0.36:
				var most := SPIN_HELP if turn_spin else 360.0
				come = clampf(e_h / maxf(land_t - 0.03, 0.03), -most, most)
		else:
			come = clampf(e_h / maxf(land_t - 0.08, 0.06), -330.0, 330.0)
	face_v = move_toward(face_v, come, 3000.0 * dt)
	if absf(face_v) > 0.5:
		var r := clampf(face_v * dt, -absf(e_h), absf(e_h)) if come != 0.0 else face_v * dt
		fwd = fwd.rotated(up, deg_to_rad(r))
		if absf(spin_total) > 30.0:
			spin_total -= r

	# --- contact: edges first, then surfaces, then body
	if lock_cool <= 0.0 or true:
		if _try_lock(old, pos, false):
			return
	if _air_surface(old, dt):
		return
	if _air_body(old, dt):
		return
	if _air_clear(u_was, f_was, dt):
		return
	if vel.length() > 0.8 and pos.distance_squared_to(old) < 2.25e-6:
		wedge_t += dt
		if wedge_t > 0.10:
			_unwedge()
			return
	else:
		wedge_t = 0.0
	# without wheels, an edge or a wall nothing holds anybody up
	hold_t += dt
	if hold_t >= 0.40:
		var drop := hold_v * hold_t - 0.5 * G * hold_t * hold_t
		if vel.y - legs_v() - hold_v > -G * hold_t * 0.34 and pos.y - legs() - hold_y > drop + 0.30:
			hold_n += 1
			if hold_n >= 2:
				_let_go()
				return
		else:
			hold_n = 0
		hold_t = 0.0
		hold_v = vel.y - legs_v()
		hold_y = pos.y - legs()
	if pos.y < -60.0:
		_bail("Fell off the world")


## Degrees (left is +) from where the board points to the way it will roll when it comes down: nose first if that is not far round.
func _off_heading() -> float:
	var n := land_n if land_known else Vector3.UP
	var v := body_vel() + Vector3(0, -G * maxf(land_t, 0.0), 0)
	var vt := v - n * v.dot(n)
	if vt.length() < 0.8:
		return 0.0
	# as it will lie when the board has been brought round to the ground
	var q := _arc(n, up)
	var d := (q * vt).slide(up)
	if d.length() < 0.3 * vt.length():
		return 0.0
	d = d.normalized().rotated(up, air_steer)
	var e := rad_to_deg(fwd.signed_angle_to(d, up))
	var most := 90.0 if absf(spin_total) > 30.0 or n.y > 0.9 else NOSE_FIRST
	if absf(e) > most:
		e -= 180.0 * signf(e)
	return e


## A low edge just ahead that the board would catch by a hand's breadth: knees up in time, for a price. What is drawn goes over it too.
func _knees(dt: float) -> void:
	_knees_lift(dt)
	if knees_dv == 0.0 and knees_dy == 0.0:
		return
	# knees lift the board under him, not him: over the edge the lift is taken back and the legs come down again
	knees_dy += knees_dv * dt
	if knees_t > 0.0:
		var to := -clampf(knees_dy * 5.0, -0.9, 0.9)
		var d := clampf(to - knees_dv, -45.0 * dt, 45.0 * dt)
		vel.y += d
		knees_dv += d
		if absf(knees_dy) < 0.004 and absf(knees_dv) < 0.03:
			vel.y -= knees_dv
			knees_dv = 0.0
			knees_dy = 0.0


func _knees_lift(dt: float) -> void:
	if up.y < 0.6 or takeoff_kind == "hop" and air_t < 0.06:
		return
	var vh := Vector3(vel.x, 0, vel.z)
	var sp := vh.length()
	if sp < 1.2:
		return
	var d := vh / sp
	var k := absf(fwd.dot(d))
	var nose := lerpf(0.12, 0.38, k)
	var truck := lerpf(0.09, AXLE, k)
	var low := pos + Vector3.UP * 0.012
	# (a slope that falls away, met from below because the wheels are a hair under it as they come down, is no edge)
	if not wq.ray(low, low + d * (nose + sp * KNEES_T)) or wq.hit_n.y > 0.5 or wq.hit_n.y < -0.3 or wq.hit_n.dot(d) > -0.25:
		return
	var face := (wq.hit_pos - low).dot(d)
	var p := wq.hit_pos + d * 0.05
	if not wq.ray(p + Vector3.UP * 0.34, p - Vector3.UP * 0.02) or wq.hit_n.y < 0.8:
		return
	var top := wq.hit_pos.y + 0.006
	# what meets it first, and how much too low: the nose, unless it is still tipped up from the pop, then the truck
	var lift := 0.0
	for reach: float in [nose, truck, 0.0]:
		# (who comes down for that very edge has his nose over it: as high as the trucks need, or he is too high for them)
		if face - reach < -0.02 or reach == nose and aim_poly >= 0 and (_bits & B_LOCK) and edges.polys[aim_poly].group == wq.hit_group:
			continue
		var t := maxf((face - reach) / sp, dt * 1.5)
		var y := pos.y + vel.y * t - 0.5 * G * t * t + _legs_arc(t)
		if reach == nose and vel.y - G * t > 0.0 and takeoff_kind == "pop":
			y += 0.15
		if y >= top:
			continue
		var need := top - y
		if need > LIFT_MAX:
			return
		# (one edge, not one after another: what they have lifted already counts, and what is still coming of it)
		if need + maxf(knees_dy, 0.0) + maxf(knees_dv, 0.0) * maxf(knees_dv, 0.0) / 90.0 > KNEES_MOST:
			return
		lift = 2.0 * need / (t * t)
		break
	if lift <= 0.2:
		return
	lift = minf(lift, 110.0)
	if wq.ray(pos + up * MID, pos + up * 1.38 + Vector3.UP * 0.06 - legs_low()):
		return
	if knees_t > 0.25:
		vel *= 0.95
		emit("clip", {"h": clampf(top - pos.y, 0.0, 0.16)})
	knees_t = 0.0
	vel.y += lift * dt
	pos.y += 0.5 * lift * dt * dt
	knees_dv += lift * dt


static func _arc(a: Vector3, b: Vector3) -> Quaternion:
	var ax := a.cross(b)
	if ax.length() < 1e-5:
		return Quaternion.IDENTITY if a.dot(b) > 0.0 else Quaternion(_any_side(a), PI)
	return Quaternion(ax.normalized(), a.angle_to(b))


static func _any_side(a: Vector3) -> Vector3:
	return (a.cross(Vector3.RIGHT) if absf(a.x) < 0.8 else a.cross(Vector3.UP)).normalized()


## Something has held him up in the air: off it, to the side where there is most room. The second time it is a fall.
func _let_go() -> void:
	hold_n = 0
	hold_t = 0.0
	if let_go_n >= 1:
		_bail("Hung up")
		return
	let_go_n += 1
	var best := Vector3.ZERO
	var most := 0.15
	for i in 8:
		var d := Vector3(sin(i * PI / 4.0), 0, cos(i * PI / 4.0))
		var f := wq.sweep(pos + Vector3.UP * 0.5, d * 0.9, 0.28) * 0.9
		var q := pos + d * f
		var low := 1.5
		if wq.ray(q + Vector3.UP * 0.4, q - Vector3.UP * 1.5):
			low = clampf(pos.y - wq.hit_pos.y, 0.0, 1.5)
		var room := f * (0.2 + low)
		if room > most:
			most = room
			best = d
	if best == Vector3.ZERO:
		_bail("Hung up")
		return
	vel = best * 1.8 + Vector3.DOWN * 0.6
	pos += best * 0.03
	_ease(-best * 0.03)
	hold_v = vel.y
	hold_y = pos.y
	emit("bump", {"speed": 1.0})


func _tick_flip(inp: SimInput, dt: float) -> void:
	flip_buf_t += dt
	if flip_id == "":
		if flip_buf:
			# the flick that went with the pop
			if flip_buf_t >= flip_keep:
				flip_buf = false
			elif _flick_fits():
				_start_flip_at(flip_buf_x, flip_buf_y)
				return
		# (whether there is time for it is for him to see; but in a hop on the way up a wall it is meant for the lip)
		if (_pressed & B_FLIP) and grab_id == "":
			if land_known and land_n.y < 0.9 and vel.y > 1.5 and land_t - 0.02 < float(FLIPS[flick_for(inp.x, inp.y)].dur) / FLICK_MAX:
				_buffer_flick(inp)
				flip_keep = FLICK_LIP
			elif not land_known or land_t > FLICK_NONE:
				_start_flip(inp)
		return
	var T: Dictionary = FLIPS[flip_id]
	var held := (_bits & B_FLIP) != 0
	if flip_held and not held:
		flip_rel_t = 0.0
	flip_held = flip_held and held
	# hurried only as much as the ground asks for
	if land_known:
		var left := (1.0 - flip_phase) * float(T.dur)
		var until := minf(land_t, aim_in) if aim_poly >= 0 and aim_in > 0.0 else land_t
		flip_rate = maxf(flip_rate, clampf(left / maxf(until - 0.015, 0.02), 1.0, FLICK_MAX))
	var step := dt / float(T.dur) * flip_rate
	var before := flip_phase
	flip_phase += step
	flip_roll += step * float(T.roll)
	flip_yaw += step * float(T.yaw)
	if flip_phase >= 1.0:
		var over := flip_phase - 1.0
		flip_cycles += 1
		if flip_held and (land_t > float(T.dur) * 0.66 or not land_known):
			flip_rate = 1.0
			flip_phase = over
			emit("flip_more", {"id": flip_id, "n": flip_cycles + 1})
		else:
			flip_roll = roundf(flip_roll)
			flip_yaw = roundf(flip_yaw)
			if int(absf(flip_yaw)) % 2 == 1:
				board_rev = not board_rev
			var clean := flip_rel_t < 0.085 and flip_cycles >= 1
			emit("catch", {"id": flip_id, "n": flip_cycles, "clean": clean, "to_land": land_t})
			flip_id = ""
			flip_phase = 0.0
			flip_caught_t = 0.0
			tricks_this_air += 1


static func flick_for(ax: float, ay: float) -> String:
	if ay < -0.4:
		return "treflip" if ax < -0.4 else ("laser" if ax > 0.4 else "shove")
	if ay > 0.4:
		return "hardflip" if ax < -0.4 else ("inward" if ax > 0.4 else "fs_shove")
	if ax > 0.4:
		return "heelflip"
	return "kickflip"


func _start_flip(inp: SimInput) -> void:
	_start_flip_at(inp.x, inp.y)


func _start_flip_at(ax: float, ay: float) -> void:
	var id := flick_for(ax, ay)
	flip_rate = 1.0
	flip_buf = false
	flip_id = id
	flip_phase = 0.0
	flip_cycles = 0
	flip_held = true
	flip_rel_t = 9.0
	flip_roll = 0.0
	flip_yaw = 0.0
	spin_hold = -0.12
	stick_kept = absf(ax) > 0.4
	emit("flip", {"id": id})


func _tick_grab(inp: SimInput, dt: float) -> void:
	if grab_id == "":
		grab_out = maxf(0.0, grab_out - dt)
		grab_wait = grab_wait and (_bits & B_GRAB) != 0
		var early: bool = grab_wait and air_t > 0.05 and land_t > 0.30
		var kept: bool = not early and not (_pressed & B_GRAB) and grab_buf_t >= 0.0 and air_t > 0.05 and land_t > 0.36
		if grab_buf_t >= 0.0:
			grab_buf_t += dt
			if grab_buf_t > GRAB_KEEP + 0.3:
				grab_buf_t = -1.0
		if ((_pressed & B_GRAB) or early or kept) and flip_id == "" and land_t > 0.18:
			grab_wait = false
			grab_buf_t = -1.0
			grab_hold = 0.30 if kept or early else 0.0
			# (the stick as it was pressed with it, if it has been let go of since)
			var by_buf: bool = kept or early and grab_buf != Vector2.ZERO and absf(inp.x) < 0.3 and absf(inp.y) < 0.3
			var gx := grab_buf.x if by_buf else inp.x
			var gy := grab_buf.y if by_buf else inp.y
			var id := "indy"
			if gy > 0.4:
				id = "mute" if gx > 0.4 else ("crail" if gx < -0.4 else "nose")
			elif gy < -0.4:
				id = "stale" if gx < -0.4 else ("method" if gx > 0.4 else "tail")
			elif gx < -0.4:
				id = "melon"
			grab_id = id
			grab_t = 0.0
			spin_hold = -0.12
			stick_kept = absf(inp.x) > 0.4
			emit("grab", {"id": id})
		return
	grab_t += dt
	if not (_bits & B_GRAB) and (grab_t >= grab_hold or land_t < 0.14):
		emit("grab_end", {"id": grab_id, "dur": grab_t, "late": false})
		grab_id = ""
		grab_out = 0.14
		tricks_this_air += 1


## The coping there is at p: no further than `beside` from it on the level and `over` over it (or 0.5 under it). {poly, c, out, tan, s, d, h}:
## d is how far out over the wall p is from it, h how far over it.
func _coping_at(p: Vector3, beside: float, over: float, only := -1) -> Dictionary:
	var best := {}
	var near := 9.0
	for id in edges.near(p):
		var P := edges.polys[edges.seg_poly[id]]
		if P.bar() or P.kind != "coping" or only >= 0 and P.id != only:
			continue
		var a := edges.seg_a[id]
		var b := edges.seg_b[id]
		var f := EdgeSet.closest_t(a, b, Vector3(p.x, lerpf(a.y, b.y, 0.5), p.z))
		var c := a.lerp(b, f)
		var q := Vector2(p.x - c.x, p.z - c.z)
		var h := p.y - c.y
		if q.length() > beside or -h > over or h > 3.0:
			continue
		if q.length() + absf(h) * 0.5 < near:
			near = q.length() + absf(h) * 0.5
			var i := edges.seg_index[id]
			var s := lerpf(P.cum[i], P.cum[i + 1], f)
			var out := P.out_at(s)
			best = {"poly": P.id, "seg": i, "f": f * a.distance_to(b), "c": c, "out": out, "tan": (b - a).normalized(), "s": s, "d": (p - c).dot(out), "h": h}
	return best


## In the air off a lip, LOCK held (he has leaned so that he comes down on it): set down on its coping. True if he was.
func _try_lip() -> bool:
	if lip_high:
		return false
	var e := _coping_at(pos, 0.40, 0.20, lip_poly)
	if e.is_empty():
		return false
	var h: float = e.h
	if vel.y > 0.4 or h > maxf(0.03, -vel.y / 120.0 * 1.2) + HANGER or h < -0.12 or absf(float(e.d)) > LIP_REACH:
		return false
	var c: Vector3 = e.c
	var tan: Vector3 = e.tan
	var side := tan.cross(Vector3.UP).normalized()
	var along := vel.dot(tan)
	var dl := (pos - c).dot(side)
	if absf(along) >= LIP_ALONG and up.y < 0.50:
		return false             # (the board still stands on its end: a moment later, if he is still over it)
	if absf(along) < LIP_ALONG:
		_start_stall(e.poly, e.seg, e.f, along, dl, h + HANGER, c, side, side.cross(tan).normalized())
	else:
		var fit := _fitting(edges.polys[e.poly], e.seg, e.f, along, dl, c, side, fwd, false, true)
		if fit == "":
			return false
		_fit = fit
		_start_grind(e.poly, e.seg, e.f, along, dl, h + HANGER, c, side, side.cross(tan).normalized(), false, true)
	return true


## `most`: how much of his speed in or out may change now.
func _lean_to_lip(most: float) -> Dictionary:
	var e := _coping_at(pos, 0.80, 0.80, lip_poly)
	if e.is_empty():
		return e
	var v := vel.y - legs_v()
	var h: float = e.h
	if h < -0.12 and v < 0.0:
		return {}
	var fall := sqrt(maxf(v * v + 2.0 * G * h, 0.0))
	lip_high = fall > LIP_FALL
	if lip_high:
		return e
	var t := maxf((v + fall) / G, 0.04)
	var out: Vector3 = e.out
	var want := clampf((0.02 - float(e.d)) / t, -1.4, 0.8)
	vel += out * clampf(want - vel.dot(out), -most, most)
	auto_turn = 0.0
	_pred_age = mini(_pred_age + 2, 99)
	return e


## A coping across his way, no further off than this, that he would roll over the edge of.
func _lip_ahead(far: float) -> bool:
	var d := vel.slide(up)
	if d.length() < 0.2:
		d = fwd
	d = d.normalized()
	var to := pos + d * far
	for id in edges.in_box(pos.min(to) - Vector3(0.1, 0, 0.1), pos.max(to) + Vector3(0.1, 0, 0.1)):
		var P := edges.polys[edges.seg_poly[id]]
		if P.kind != "coping" or P.bar():
			continue
		var a := edges.seg_a[id]
		var b := edges.seg_b[id]
		if absf(lerpf(a.y, b.y, 0.5) - pos.y) > 0.15:
			continue
		var x: Variant = Geometry2D.segment_intersects_segment(Vector2(pos.x, pos.z), Vector2(to.x, to.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		if x != null and P.out_at(P.cum[edges.seg_index[id]]).dot(d) > 0.3:
			return true
	return false


## Rolling slowly over the coping of a wall: the front wheels go over it, the board tips about it and is on the wall.
func _drop_in() -> bool:
	var d := vel.slide(up)
	if d.length() < 0.3:
		return false
	d = d.normalized()
	var front := pos + d * (AXLE + 0.02)
	var e := _coping_at(front, 0.10, 0.10)
	if e.is_empty() or absf(float(e.h)) > 0.10 or d.dot(e.out) < 0.5:
		return false
	var c: Vector3 = e.c
	# the place where his own way crosses it
	var out: Vector3 = e.out
	c += (e.tan as Vector3) * ((pos - c).dot(e.tan) + d.dot(e.tan) / maxf(d.dot(out), 0.3) * -(pos - c).dot(out))
	# what is below it: a wall to ride on
	var q := c + out * 0.9 - Vector3.UP * 0.34
	if not wq.ray(q, q - out * 1.3):
		return false
	var n := wq.hit_n
	var foot := wq.hit_pos
	if n.y > 0.75 or n.y < -0.08 or n.dot(out) < 0.4 or not _transition(foot, n):
		return false
	var down := (Vector3.DOWN - n * Vector3.DOWN.dot(n)).normalized()
	var across := (e.tan as Vector3) * d.dot(e.tan)
	var f := (down * maxf(d.dot(out), 0.5) + across).slide(n).normalized()
	# where the wheels will be: a wheelbase down it from the coping
	var at := c + f * (AXLE + 0.06)
	if not wq.ray(at + n * 0.35, at - n * 0.35) or wq.hit_n.dot(n) < 0.8:
		return false
	if wq.ray(at + n * 0.10, at + n * 1.5):
		return false             # no room for him there
	drop_t = 0.0
	drop_c = c
	drop_d = d
	drop_u = wq.hit_n
	drop_f = f.slide(wq.hit_n).normalized()
	drop_k = clampf((c - pos).dot(d), 0.05, AXLE + 0.12)
	drop_v = maxf(vel.length(), 1.2)
	_end_push()
	push_rest = 0.5
	emit("drop_in", {"poly": e.poly, "group": edges.polys[e.poly].group, "speed": vel.length()})
	return true


func _tick_drop(inp: SimInput, dt: float) -> void:
	# rolling at it he comes to it as fast as he rolled and goes away as fast as he will be on the wall, and slows a little over it
	var far := drop_k + AXLE + 0.06
	var v1 := _drop_out(drop_v, (AXLE + 0.06) * maxf(-drop_f.y, 0.0))
	var T := minf(DROP_T, 0.9 * (AXLE * 2.0 + 0.12) / maxf(drop_v, 0.5) + 0.12)
	var quick := smoothstep(3.0, 4.5, drop_v)        # (at a walk the tail is set, and he tips over it)
	T = lerpf(T, clampf(2.05 * far / (drop_v + v1), 0.10, DROP_T), quick)
	var drop_t_was := drop_t
	drop_t += dt
	var k := clampf(drop_t / T, 0.0, 1.0)
	var w := smoothstep(0.0, 1.0, k)
	var ax := drop_d.cross(drop_f)
	ax = ax.normalized() if ax.length() > 0.05 else drop_d.cross(Vector3.UP).normalized()
	var f := drop_d.rotated(ax, drop_d.angle_to(drop_f) * w)
	var u := _turn(Vector3.UP, drop_u, w)
	u = (u - f * u.dot(f)).normalized()
	var was := pos
	var k2 := k * k
	var k3 := k2 * k
	var s := (k3 - 2.0 * k2 + k) * minf(drop_v * T, far * 2.0) + (3.0 * k2 - 2.0 * k3) * far + (k3 - k2) * minf(v1 * T, far * 2.0)
	s = lerpf(far * k, s, quick)
	var deep := UNDER * sin(PI * w) * 0.9
	# (askew he is tipped little along the board, and both trucks would be deep in the corner of deck and wall: then he goes down only so far that the shallower one is not.
	#  who comes straight is never so deep: nothing is taken off, to the bit)
	var over := deep - maxf(-f.y / maxf(u.y, 0.05) * (AXLE - s + drop_k), f.dot(drop_u) / maxf(u.dot(drop_u), 0.05) * (AXLE + s - drop_k)) - ASKEW_DEEP + ASKEW_SOFT
	if over > 0.0:
		deep -= minf(deep, over * over / (4.0 * ASKEW_SOFT) if over < 2.0 * ASKEW_SOFT else over - ASKEW_SOFT)
	pos = drop_c + f * (s - drop_k) - u * deep
	fwd = f
	up = u
	vel = (pos - was) / dt if drop_t > dt * 1.5 else vel
	vel = vel.limit_length(maxf(4.5, drop_v))
	if (_pressed & B_POP) != 0:
		loading = true
		load_t = 0.0
	elif loading:
		load_t += dt
		if (_released & B_POP) != 0:
			loading = false
			pop_wait = maxf((1.0 - k) * T, 0.0) + dt
			pop_pow = _load_power(load_t)
	if k >= 1.0:
		drop_t = -1.0
		up = drop_u
		fwd = drop_f
		if wq.ray(pos + up * 0.25, pos - up * 0.25):
			pos = wq.hit_pos
			up = wq.hit_n
			fwd = fwd.slide(up).normalized()
			surf = wq.hit_surf
			surf_group = wq.hit_group
		vel = fwd * _drop_out(drop_v, drop_c.y - pos.y)
		# (what is left of this tick)
		pos += vel * clampf(drop_t_was + dt - T, 0.0, dt)
		since_land = minf(since_land, 0.2)
		_contact_prev = true
		grounded = true
		coyote = 0.0
		sep = 0.0
		sep_v = 0.0


## How fast he is on the wall, having rolled to the lip at `v`, so far below it.
static func _drop_out(v: float, below: float) -> float:
	return maxf(sqrt(v * v * lerpf(1.0, DROP_KEEP, smoothstep(2.5, 5.5, v)) + 2.0 * G * maxf(below, 0.0) * 0.7), 1.6)


## Pick the edge this arc could come down on, and go for it: a jump that is still leaving the ground goes off to the side
## (PUSH_OFF metres by the time it is there) and is as high as the edge needs; later there is a lean. Never a pull at contact.
func _aim() -> void:
	# still leaving the ground: he jumps to the side. Later there is only what a lean does
	var jump := takeoff_kind == "pop" and air_t < PUSH_OFF_T
	# (what he has been sent to a wall with is not his own way to an edge)
	var gave := wall_gave if wall_aim else Vector3.ZERO
	vel -= gave
	var best := _aim_arc(vel.y, jump, legs_T, legs_A)
	if jump and (best.is_empty() or not _arc_clear(vel.y, best, KNEES_FREE, legs_T, legs_A)):
		# the jump fits the edge: a little more or less of it, the least that does; knees help when legs cannot
		var was := best
		best = {}
		var j0 := jump_of(pop_v, legs_mix)
		for over: float in [KNEES_FREE, KNEES_OVER]:
			for k in 20:
				for sgn: float in [1.0, -1.0]:
					var vn := pop_v + 0.15 * k * sgn
					if vn > maxf(pop_most, pop_v) or vn < minf(FIT_MIN, pop_v) or k == 0 and sgn < 0.0:
						continue
					# the body's share of it, and its legs
					var j := jump_of(vn, legs_mix)
					var legs_on := legs_t >= 0.0 and j.z > 0.0
					var T := j.y if legs_on else legs_T
					var A := j.z if legs_on else legs_A
					var vy := vel.y + j.x - j0.x
					if legs_on:
						vy += legs_vel(legs_t, T, A) - legs_vel(legs_t, legs_T, legs_A)
					var b := _aim_arc(vy, true, T, A)
					if not b.is_empty() and _arc_clear(vy, b, over, T, A):
						best = b
						best["vy"] = vy - vel.y
						best["jump"] = Vector3(T, A, vn)
						break
				if not best.is_empty():
					break
			if not best.is_empty():
				break
		if best.is_empty():
			best = was
	if best.is_empty() or _lean_only and not best.leans:
		vel += gave
		if best.is_empty() and jump and not wall_aim and not vert_air:
			_aim_wall()
		return
	wall_aim = false
	wall_gave = Vector3.ZERO
	aim_poly = best.poly
	aim_dv = best.dv
	aim_t = best.t
	aim_total = absf(best.off)
	aim_own = not best.leans
	aim_in = best.at
	aim_vy = best.get("vy", 0.0)
	if best.has("jump"):
		var of: Vector3 = best.jump
		legs_T = of.x
		legs_A = of.y
		pop_v = of.z
		_pred_age = 99
	emit("aim", {"poly": aim_poly, "off": aim_total, "fit": aim_vy})


## No edge to go for, but a wall beside him: the jump goes off to it.
func _aim_wall() -> void:
	var h := Vector3(vel.x, 0, vel.z)
	var sp := h.length()
	if sp < WALL_V:
		return
	# (where there is an edge beside his way it is the edge he may mean: nobody is sent past it to a wall)
	var far := pos + h * 0.6
	for id in edges.in_box(pos.min(far) - Vector3(0.5, 0.3, 0.5), pos.max(far) + Vector3(0.5, 1.2, 0.5)):
		for k in 4:
			var at := pos.lerp(far, k / 3.0)
			var e := edges.seg_a[id].lerp(edges.seg_b[id], clampf(EdgeSet.closest_t(edges.seg_a[id], edges.seg_b[id], at), 0.0, 1.0))
			if Vector2(e.x - at.x, e.z - at.z).length() < 0.5 and e.y > pos.y - 0.3 and e.y < pos.y + 1.2:
				return
	var r := h.normalized().cross(Vector3.UP)
	for to: Vector3 in [r, -r]:
		var q := pos + Vector3.UP * 0.55
		if not wq.ray(q, q + to * WALL_BESIDE):
			continue
		var n := wq.hit_n
		var p := wq.hit_pos
		if absf(n.y) > 0.2 or n.dot(to) > -0.9 or not _wall_there(p, n):
			continue
		var on := p + h * 0.30
		if not wq.ray(on + n * 0.3, on - n * 0.2) or wq.hit_n.dot(n) < 0.9:
			continue
		var dv := minf((p - q).dot(to) / 0.30, sp * 0.9) - vel.dot(to)
		if dv > 0.1:
			aim_dv = to * minf(dv, 2.2)
			aim_t = 0.12
			wall_aim = true
			_pred_age = 99
		return


## LOCK comes a moment after he has touched the wall: the wheels still find it.
func _late_wall() -> bool:
	if clipped and touch_t > LOCK_AT_ONCE:
		return false             # that was a crash
	var n := touch_n
	var t := Vector3(vel.x, 0, vel.z)
	t -= n * t.dot(n)
	if touch_v > t.length() * WALL_STEEP:
		return false             # LOCK in time would have been no ride along it either
	if t.length() < WALL_V or flip_id != "" or vert_air or vel.dot(n) > 1.2:
		return false
	var q := pos + n * 0.15
	if not wq.ray(q, q - n * 0.60) or wq.hit_n.dot(n) < 0.95:
		return false
	var wn := wq.hit_n
	var wp := wq.hit_pos
	if not _wall_there(wp, wn):
		return false
	var gap := (pos - wp).dot(wn)
	if gap > WALL_REACH - 0.01:
		# too far for the wheels yet: his legs swing the board to it, round his middle
		var m := pos + up * 0.80
		var d := wn * minf(gap - 0.10, WALL_SWING / 120.0)
		var u := m - (pos - d)
		if wq.ray(pos, pos - d) or wq.ray(m, pos - d + u.normalized() * 1.40):
			return false
		pos -= d
		snap_off += d
		snap_hl = 0.060
		up = u.normalized()
		fwd = fwd.slide(up).normalized()
		return false
	touch_t = 9.0
	return _start_wall(wn, pos, false, WALL_REACH)


## Is there nothing in the way of the wheels until they are there (but for what knees make up for)?
func _arc_clear(vy: float, b: Dictionary, over: float, jT: float, jA: float) -> bool:
	var T: float = b.at
	var n := clampi(int(T / 0.045), 3, 12)
	var dv: Vector3 = b.dv
	var v := Vector3(vel.x, vy, vel.z)
	var nose := Vector3(vel.x, 0, vel.z).normalized() * 0.20
	var p := pos + Vector3.UP * over
	var lt := legs_t if jA > 0.0 else -1.0
	var l0 := legs_up(lt, jT, jA)
	var l1 := legs_vel(lt, jT, jA)
	# (sent to the side it comes to the edge with its side first)
	var half := dv.normalized() * 0.10 if dv.length() > 0.05 else Vector3.ZERO
	for i in n:
		var t := T * 0.97 * (i + 1) / n
		# the push to the side is spread over its first part
		var moved := dv * (t - minf(t, b.t) * 0.5) * (minf(t, b.t) / maxf(b.t, 0.001) if t < b.t else 1.0)
		var q := pos + v * t + moved + Vector3(0, over * (1.0 - t / T) - 0.5 * G * t * t, 0)
		if lt >= 0.0:
			q.y += legs_up(lt + t, jT, jA) - l0 - l1 * t
		var reach := nose if i < n - 2 else Vector3.ZERO
		if wq.ray(p, q + reach) and wq.hit_n.y < 0.5:
			return false
		if half != Vector3.ZERO and wq.ray(p + half, q + half) and wq.hit_n.y < 0.5:
			return false
		p = q
	return true


## Does he lean to that side (+1: his right)? As he jumps, the stick or the carve he is in; later in the air the stick.
func _leans(jump: bool, hand: float) -> bool:
	return absf(pop_lean) > 0.35 and signf(pop_lean) == hand if jump else absf(_in.x) > 0.35 and signf(_in.x) == hand


## `jT`, `jA`: the legs of the jump he is in, or of the one it might become.
func _aim_arc(vy: float, jump: bool, jT: float, jA: float) -> Dictionary:
	var best := {}
	var best_cost := 9.0
	var v0 := Vector3(vel.x, vy, vel.z)
	var mn := pos.min(pos + v0 * 1.2) - Vector3(1, 0, 1)
	var mx := pos.max(pos + v0 * 1.2) + Vector3(1, 0, 1)
	mn.y = minf(mn.y, pos.y - 3.0)
	var segs := edges.in_box(mn, mx)
	if segs.is_empty():
		return best
	# as if he had left with it: what the body had then, and where that was
	var lt := maxf(legs_t, 0.0) if jA > 0.0 and legs_t >= 0.0 else 0.0
	var T := jT if jA > 0.0 and legs_t >= 0.0 else 0.0
	var A := jA if T > 0.0 else 0.0
	var l0 := legs_up(lt, T, A)
	var l1 := legs_vel(lt, T, A)
	var vb := vy - l1 + G * lt
	var y0 := pos.y - (vb * lt - 0.5 * G * lt * lt + l0)
	var horizon := minf((land_t if vy <= vel.y else maxf(land_t, 2.0 * vb / G - lt)) + 0.06, 1.6)
	var hv := Vector3(vel.x, 0, vel.z)
	if hv.length() < 0.8:
		return best
	var tan_lock := tan(deg_to_rad(LOCK_ANGLE - 1.0))
	for id in segs:
		if _spent(edges.seg_poly[id], horizon):
			continue
		var a := edges.seg_a[id]
		var ab := edges.seg_b[id] - a
		var L := ab.length()
		if L < 1e-4:
			continue
		var tan := ab / L
		var ht := Vector3(tan.x, 0, tan.z)
		if ht.length() < 0.2:
			continue
		var cosang := absf(hv.normalized().dot(ht.normalized()))
		if cosang < cos(deg_to_rad(LOCK_ANGLE)):
			continue
		# when does he come down to its height, and where is he then? (an edge that slopes needs a second look)
		var y := a.y + ab.y * 0.5
		var t := -1.0
		var q := pos
		var f := 0.5
		# (one that climbs the way he goes comes up at him: he meets it as if it stood still and he rose so much slower)
		var climbs := tan.y / ht.length() * hv.dot(ht.normalized())
		if climbs > 0.3:
			var f0 := Vector2(pos.x - a.x, pos.z - a.z).dot(Vector2(ab.x, ab.z)) / maxf(Vector2(ab.x, ab.z).length_squared(), 1e-4)
			t = arc_down(vb - climbs, T, A, a.y + ab.y * f0 - climbs * lt - y0) - lt
			if t > 0.0:
				q = pos + v0 * t + Vector3(0, -0.5 * G * t * t + legs_up(lt + t, T, A) - l0 - l1 * t, 0)
				f = EdgeSet.closest_t(a, a + ab, q)
		else:
			climbs = 0.0
		for k in 4 if climbs == 0.0 else 0:
			t = arc_down(vb, T, A, y - y0) - lt
			if t < 0.0:
				t = -1.0
				break
			q = pos + v0 * t + Vector3(0, -0.5 * G * t * t + legs_up(lt + t, T, A) - l0 - l1 * t, 0)
			f = EdgeSet.closest_t(a, a + ab, q)
			if absf(a.y + ab.y * f - y) < 0.004:
				break
			y = a.y + ab.y * f
		if t < 0.03 or t > horizon or vy - climbs - G * t + legs_vel(lt + t, T, A) - l1 > 1.2 or _spent(edges.seg_poly[id], t):
			continue
		if f <= 0.0 or f >= 1.0:
			# allow only the ends that continue
			if (f <= 0.0 and (q - a).dot(tan) < -0.04 * L) or (f >= 1.0 and (q - a - ab).dot(tan) > 0.04 * L):
				continue
		var c := a + ab * f
		var side := tan.cross(Vector3.UP).normalized()
		var off := (c - q).dot(side)
		var to_edge := off
		# (where the middle of the board lies for what is asked for: past the edge, over it or in front of it)
		var P := edges.polys[edges.seg_poly[id]]
		var pout := P.out_at(P.cum[edges.seg_index[id]] + f * L)
		var rgt := ht.normalized().cross(Vector3.UP) * signf(hv.dot(ht))
		if pout != Vector3.ZERO:
			off += float(LIES[_pick_grind(P, false, Vector3.ZERO, rgt, 1 if pout.dot(rgt) < 0.0 else -1)]) * signf(pout.dot(side))
		else:
			off += float(LIES_BAR[_pick_grind(P, false, Vector3.ZERO, rgt, -1 if (takeoff_pos - c).dot(rgt) > 0.0 else 1)]) * signf((takeoff_pos - c).dot(side))
		# who leans to it as he jumps (the stick, or the carve he is in) jumps to it, and who leans to it in the air leans to it. Nobody else is moved further than a hand's breadth
		# (to the edge, that is, not to where the board would lie in front of it: from where he would come down, or from where he is)
		var here := (a - pos).dot(side)
		var rt := side.dot(hv.cross(Vector3.UP))
		var to_it := signf((to_edge if absf(to_edge) > 0.02 else off) * rt)
		var at_it := signf(here * rt) if absf(here) > 0.06 else to_it
		var sent := jump and (_leans(true, to_it) or _leans(true, at_it))
		# (the stick that comes a moment after the pop is a lean in the air)
		var leans := sent or _leans(false, to_it) or _leans(false, at_it)
		if not leans and not jump and not vert_air:
			# (with the stick another way: that is his own flight)
			off -= hv.normalized().cross(Vector3.UP).dot(side) * _in.x * 0.5 * DRIFT * t * t
		var most := (LEAN_OFF if sent else AIM_MAX_OFF) if leans else UNASKED
		if absf(off) > most + (AIM_REST if leans else 0.0) or absf(q.y - c.y) > 0.06:
			continue
		# spread over the rest of the push, or over the first 60% of the remaining flight; more, because it comes gradually
		var spread := minf(maxf(PUSH_OFF_T + 0.04 - air_t, 0.045), t * 0.6) if sent or jump and not leans else clampf(t * 0.6, 0.03, 0.30)
		if sent and pout == Vector3.ZERO and absf(off) < 0.30:
			# (up beside a bar first, and over it then)
			spread = clampf(t * 0.5, spread, 0.25)
		var over := maxf(t - spread * 0.5, 0.02)
		var dv := off / over
		# (as far to it as legs send him: something of the wood is over it, and that will do)
		var most_dv := LEAN_DV if sent else minf(AIM_MAX_DV, LEAN_MAX * spread)
		dv = clampf(dv, -minf(most_dv, most / over), minf(most_dv, most / over))
		if leans and absf(to_edge - dv * over) > AIM_REST and absf(off - dv * over) > MOVED_END:
			continue
		# (nobody is pushed to the side who does not lean: the jump is made as high as the edge needs, and that is all)
		if not leans:
			dv = 0.0
		# (nor so far that he would come to it squarer than it is taken)
		var lat := hv.dot(side)
		var steepest := absf(hv.dot(tan)) * tan_lock
		dv = clampf(dv, minf(-steepest - lat, 0.0), maxf(steepest - lat, 0.0))
		var cost := absf(off / over) + (1.0 - cosang) * 0.8 + t * 0.15
		if cost < best_cost:
			best_cost = cost
			best = {"dv": side * dv, "t": spread, "poly": edges.seg_poly[id], "off": dv * over, "at": t, "leans": leans}
	return best


## Lock onto an edge if the trucks or deck really meet it this tick.
## `touch`: a truck has come down on the top beside it, so the middle of the board may still be above it.
func _try_lock(old: Vector3, now: Vector3, from_ground: bool, touch := false) -> bool:
	if flip_id != "" and flip_phase < 0.86:
		return false
	if not from_ground and not _lock_on():
		return false             # (nobody asked for it)
	if not from_ground and lip_poly >= 0 and (_bits & B_LOCK) and _try_lip():
		return true
	var ids := edges.near(now)
	if aim_poly >= 0 and not from_ground and ids.size() > 1:
		# (of a thin wall, or a step, the edge he comes down for)
		var first := PackedInt32Array()
		var then := PackedInt32Array()
		for id in ids:
			if edges.seg_poly[id] == aim_poly:
				first.append(id)
			else:
				then.append(id)
		first.append_array(then)
		ids = first
	for id in ids:
		var poly := edges.seg_poly[id]
		if _spent(poly):
			continue
		var a := edges.seg_a[id]
		var b := edges.seg_b[id]
		var ab := b - a
		var L := ab.length()
		if L < 1e-4:
			continue
		var tan := ab / L
		var f := (now - a).dot(tan)
		if f < -0.02 or f > L + 0.02:
			continue
		var c := a + tan * clampf(f, 0.0, L)
		var side := tan.cross(Vector3.UP).normalized()
		var vup := side.cross(tan).normalized()
		var rel := now - c
		var dl := rel.dot(side)
		var dy := rel.dot(vup) + HANGER
		var P := edges.polys[poly]
		var sideways := false
		var along := body_vel().dot(tan)
		var vh := body_vel()
		vh -= vup * vh.dot(vup)
		if vh.length() < 0.5 and not from_ground:
			continue
		var head := fwd - vup * fwd.dot(vup)
		var yaw_err := rad_to_deg(head.angle_to(tan)) if head.length() > 0.1 else 0.0
		if yaw_err > 90.0:
			yaw_err = 180.0 - yaw_err
		sideways = yaw_err > 58.0
		# (straight up a wall with LOCK he is about to stand on the coping: nothing to fit)
		var stands := from_ground and not P.bar() and (_bits & B_LOCK) != 0 and absf(along) < maxf(1.1, vh.length() * cos(deg_to_rad(72.0)))
		var fit := "" if stands else _fitting(P, edges.seg_index[id], f, along, dl, c, side, head, sideways, from_ground)
		if fit == "" and not stands:
			continue
		if absf(dl) > LOCK_SIDE:
			if from_ground:
				continue
			# a deck that comes down with its side on it, or at an angle with what is further along it: over the edge, and on its way there
			if not _wood_over(P, dl, side, head, vh, fit, slide_stick):
				continue
		if from_ground:
			if dy < -0.16 or dy > 0.10:
				continue
		else:
			# the trucks have to reach it: no more than this tick's fall above it
			if dy > minf(maxf(0.008, -vel.dot(vup) / 120.0 * 1.2) + HANGER + (0.09 if touch else 0.0), LOCK_HIGH if not P.bar() else 0.12) or dy < LOCK_LOW:
				continue
			if vel.dot(vup) > 1.4:
				continue
			if absf(up.dot(vup)) < (0.50 if poly == lip_poly else 0.45):
				continue
		var ang := rad_to_deg(acos(clampf(absf(along) / vh.length(), 0.0, 1.0))) if vh.length() > 0.01 else 90.0
		if not from_ground:
			# (what the legs do beside a rail that climbs is in it, too)
			var vq := vel - vup * vel.dot(vup)
			if vq.length() > 0.5:
				ang = maxf(ang, rad_to_deg(acos(clampf(absf(vq.dot(tan)) / vq.length(), 0.0, 1.0))))
		var max_ang := 84.0 if from_ground else LOCK_ANGLE
		if from_ground and not P.bar() and (_bits & B_LOCK) and (absf(along) < 1.1 or ang > 72.0):
			# straight up it, with no more speed than legs can take up: set the board down on the coping
			if vel.length() > (STALL_V if dy < -0.04 else STALL_V_TOP) or absf(tan.y) > 0.3:
				continue
			_start_stall(poly, edges.seg_index[id], f, along, dl, dy, c, side, vup)
			return true
		if ang > max_ang or absf(along) < 0.7 or fit == "":
			continue
		_fit = fit
		_start_grind(poly, edges.seg_index[id], f, along, dl, dy, c, side, vup, sideways, from_ground)
		return true
	return false


## Is something of the board over the edge, `dl` beside its middle?
func _wood_over(P: EdgeSet.Poly, dl: float, side: Vector3, head: Vector3, vh: Vector3, fit: String, across_t: float) -> bool:
	var s := absf(head.normalized().dot(side)) if head.length() > 0.1 else 0.0
	var half := BAR_SIDE if P.bar() else DECK_SIDE
	if absf(dl) <= half:
		return true
	var ends := fit in ["noseslide", "tailslide"]
	# (straight along it there is no wood but the deck's half; what he turned in this very tick does not count)
	if s < WOOD_FROM and not ends:
		return false
	# (turned across for a slide it lies over it with its nose or its tail, and goes nowhere)
	return absf(dl) <= (WOOD if ends and across_t > TURNED_TO else minf(half * sqrt(1.0 - s * s) + WOOD * s, LOCK_SIDE + WOOD_T * -signf(dl) * vh.dot(side) + (0.24 if ends else 0.0)))


## Which grind it is, of what lies where the board is: the one that is asked for, if the board would be moved no further to the side for it than MOVED;
## else the one of the same end of the board that lies nearest; none: "".
func _fitting(P: EdgeSet.Poly, seg: int, f: float, along: float, dl: float, c: Vector3, side: Vector3, head: Vector3, sideways: bool, from_ground: bool) -> String:
	var t := (P.pts[seg + 1] - P.pts[seg]).normalized() * (1.0 if along > 0.0 else -1.0)
	var rgt := t.cross(Vector3.UP).normalized()
	var pout := P.out_at(P.cum[seg] + clampf(f, 0.0, P.cum[seg + 1] - P.cum[seg]))
	var gs := 1
	if pout != Vector3.ZERO:
		gs = 1 if pout.dot(rgt) < 0.0 else -1
	else:
		gs = -1 if ((pos if from_ground else takeoff_pos) - c).dot(rgt) > 0.0 else 1
	var asked := _pick_grind(P, sideways, t, rgt, gs)
	# (+ in front of what the edge belongs to; of a bar, on the side he came from)
	var d := dl * signf(pout.dot(side)) if pout != Vector3.ZERO else dl * (1.0 if along > 0.0 else -1.0) * -gs
	var lies: Dictionary = LIES if pout != Vector3.ZERO else LIES_BAR
	# (round a bend it lies along the bend's own way out, which is not quite across the piece he is at)
	var way := absf(pout.normalized().dot(side)) if pout != Vector3.ZERO else 1.0
	# (turned across towards it he comes down on the truck behind: there is no dipping the one in front on the outside from there)
	var inward := -head.normalized().dot(pout.normalized()) if pout != Vector3.ZERO and head.length() > 0.1 else 0.0
	var moved := MOVED + (0.002 if from_ground else 0.0)      # (the wheels that climb a kerb stand a hair nearer to it)
	if absf(d - float(lies[asked]) * way) <= (MOVED_END if asked in ["noseslide", "tailslide"] else moved) and not (asked == "smith" and inward > SMITH_IN):
		return asked
	# what was asked for would be pulled in: what lies where the board is, of the same end of it
	var nose: bool = head.length() < 0.1 or head.dot(side) * dl < 0.0
	var tries: Array = ["5050", "crook", "noseslide"] if nose else ["5050", "smith" if pout != Vector3.ZERO else "50", "tailslide"]
	match asked:
		"noseslide":
			tries = ["crook", "nose"]
		"tailslide":
			tries = ["smith" if pout != Vector3.ZERO else "50", "50"]
		"nose":
			tries[0] = "nose"
		"50":
			tries[0] = "50"
	var best := ""
	for q: String in tries:
		if q == "smith" and inward > SMITH_IN:
			q = "50"
		if absf(d - float(lies[q]) * way) <= (MOVED_END if q in ["noseslide", "tailslide"] else moved) and (best == "" or absf(d - float(lies[q]) * way) < absf(d - float(lies[best]) * way) - 0.02):
			best = q
	return best


func _start_grind(poly: int, seg: int, f: float, along: float, dl: float, dy: float, c: Vector3, side: Vector3, vup: Vector3, sideways: bool, from_ground: bool) -> void:
	var fit := _fit
	_fit = ""
	var P := edges.polys[poly]
	var tan := (P.pts[seg + 1] - P.pts[seg]).normalized()
	grind_dir = 1 if along > 0.0 else -1
	var t := tan * grind_dir
	# where is the solid: for ledges opposite to `out`, for rails the side we did not come from
	var rgt := t.cross(Vector3.UP).normalized()
	var came := ((pos if from_ground else takeoff_pos) - c).dot(rgt)
	var pout := P.out_at(P.cum[seg] + clampf(f, 0.0, P.cum[seg + 1] - P.cum[seg]))
	if pout != Vector3.ZERO:
		grind_side = 1 if pout.dot(rgt) < 0.0 else -1
	else:
		grind_side = -1 if came > 0.0 else 1
	# named by the side he came from, over the top of the ledge or down from it as well; along it, by where the ledge is
	var facing_right := left_foot_front()     # regular rider's chest faces right of travel
	# (rolled to it across the top of what it belongs to, or just off that: from that side)
	var on_top := pout != Vector3.ZERO and (from_ground and dy > HANGER - 0.02 or not from_ground and takeoff_kind == "roll" and takeoff_up.y > 0.9 and takeoff_pos.y > c.y - 0.05)
	grind_fs = ((came < 0.0) if absf(came) > CAME_FROM else (grind_side > 0) != on_top) == facing_right
	var dist := absf(dl)
	var old_vis := pos + snap_off
	grind_poly = poly
	grind_s = P.cum[seg] + clampf(f, 0.0, P.cum[seg + 1] - P.cum[seg])
	grind_v = absf(along)
	grind_t = 0.0
	grind_len = 0.0
	kink_t = 9.0
	stall = false
	# heading and stance
	var head := fwd - vup * fwd.dot(vup)
	if head.length() > 0.05 and head.normalized().dot(t) < -0.34:
		switched = not switched
		grind_fs = not grind_fs
		board_rev = not board_rev
	if fit == "":
		fit = _fitting(P, seg, f, along, dl, c, side, fwd.slide(vup), sideways, from_ground)
	grind_type = fit if fit != "" else _pick_grind(P, sideways, t, rgt)
	grind_lie = pout.normalized() * float(LIES[grind_type]) if pout != Vector3.ZERO else rgt * -grind_side * float(LIES_BAR[grind_type])
	fwd = t
	up = vup
	if up.y < 0.0:
		up = -up
	pos = c - up * (DECK_UNDER if GRINDS[grind_type].slide else HANGER)
	snap_off = old_vis - pos
	# the trucks stop the board where it meets the edge: it is eased onto it, never past it

	snap_hl = 0.060
	var lim := absf(snap_off.dot(rgt)) * 2.0 * 0.69314718 / snap_hl + 0.3
	snap_v = rgt * clampf(vel.dot(rgt), -lim, lim)
	vel = t * grind_v
	legs_t = -1.0
	if flip_id != "":
		_finish_flip_now()
	flip_buf = false
	if grab_id != "":
		emit("grab_end", {"id": grab_id, "dur": grab_t, "late": true})
		grab_id = ""
	bal = rng.randf_range(0.03, 0.09) * (1.0 if rng.randf() < 0.5 else -1.0)
	bal_v = 0.0
	bal_stick = signf(_in.x) if absf(_in.x) > 0.3 else 0.0
	state = S.GRIND
	loading = (_bits & B_POP) != 0
	load_t = 0.0
	pop_wait = -1.0
	slide_yaw = 0.0
	slide_dir = 0
	manual = 0
	surf = P.surf
	surf_group = P.group
	emit("lock", {"poly": poly, "type": grind_type, "fs": grind_fs, "dist": dist, "moved": absf((grind_lie - side * dl).dot(side)), "dy": dy, "surf": P.surf, "kind": P.kind, "speed": grind_v, "aim": aim_total, "spin": spin_total, "group": P.group, "ground": from_ground})
	aim_poly = -1
	aim_t = 0.0


## Straight up the wall onto the lip. The trucks (or the deck) are set down on the coping and stay there,
## balanced, until LOCK is let go, the board is popped, or the balance goes.
func _start_stall(poly: int, seg: int, f: float, along: float, dl: float, dy: float, c: Vector3, side: Vector3, vup: Vector3) -> void:
	var P := edges.polys[poly]
	var f_was := fwd
	var u_was := up
	var p_was := pos + snap_off
	var v_was := vel
	var tan := (P.pts[seg + 1] - P.pts[seg]).normalized()
	# turn the way the skater drifts, else the way the chest faces out of the ramp
	var chest := fwd.cross(up) * (1.0 if left_foot_front() else -1.0)
	var dirn := along if absf(along) > 0.25 else tan.dot(-chest)
	var sw := switched
	_start_grind(poly, seg, f, dirn if absf(dirn) > 0.01 else 1.0, dl, dy, c, side, vup, false, true)
	if switched != sw:
		# (what was behind is ahead now: he has not turned yet, though, only its name has)
		f_was = -f_was
	stall = true
	grind_v = 0.0
	vel = Vector3.ZERO
	grind_side = 1 if P.out_at(grind_s).dot(fwd.cross(Vector3.UP)) < 0.0 else -1
	grind_type = "5050"
	grind_lie = Vector3.ZERO
	if _in.y > 0.4 and absf(_in.x) < 0.5:
		grind_type = "noseslide"
	elif _in.y < -0.4 and absf(_in.x) < 0.5:
		grind_type = "tailslide"
	elif absf(_in.x) > 0.5:
		grind_type = "board"
	var off := DECK_UNDER if GRINDS[grind_type].slide else HANGER
	stall_q0 = Basis(f_was, u_was, f_was.cross(u_was)).orthonormalized().get_rotation_quaternion()
	stall_q1 = Basis(fwd, up, fwd.cross(up)).orthonormalized().get_rotation_quaternion()
	fwd = f_was
	up = u_was
	pos = c - up * off
	snap_off = p_was - pos
	snap_v = v_was * 0.25
	for e in events:
		if e.e == "lock" and e.t == time:
			e.stall = true
			e.type = grind_type
			e.speed = 0.0
			e.moved = absf(dl)


func _tick_stall(inp: SimInput, dt: float) -> void:
	if _pressed & B_POP:
		loading = true
		load_t = 0.0
	if loading:
		load_t += dt
	_balance(0.0 if grind_t < 0.45 else STALL_OUT + BAL_OUT_T * (grind_t - 0.45) + minf(BAL_OUT_LOAD * bal_load, BAL_OUT_MOST), grind_t, _hand(inp), dt)
	vel = Vector3.ZERO
	# the board is turned and set down, it does not snap
	var c: Vector3 = edges.at(grind_poly, grind_s)[0]
	var b := Basis(stall_q0.slerp(stall_q1, smoothstep(0.0, 0.34, grind_t)))
	fwd = b.x.normalized()
	up = b.y.normalized()
	pos = c - up * (DECK_UNDER if GRINDS[grind_type].slide else HANGER)
	if absf(bal) > 1.0:
		_bail("Fell off the coping")
		return
	if grind_t < 0.30:
		# (the board is still being set down: a pop let go of in that time comes when it is)
		if (_released & B_POP) and loading:
			loading = false
			pop_pow = _load_power(load_t)
			pop_wait = 0.0
		return
	if pop_wait >= 0.0:
		pop_wait = -1.0
		_leave_stall("pop", lerpf(1.5, 2.6, pop_pow))
		return
	if (_released & B_POP) and loading:
		loading = false
		_leave_stall("pop", lerpf(1.5, 2.6, _load_power(load_t)))
		return
	if _pressed & B_FLIP:
		_leave_stall("pop", 2.4)
		_start_flip(inp)
		return
	if not (_bits & B_LOCK) or grind_t > STALL_MAX:
		_leave_stall("drop", 1.15)


## Back into the ramp, turned down the slope on the way.
func _leave_stall(why: String, v_up: float) -> void:
	var P := edges.polys[grind_poly]
	var seg := edges.at(grind_poly, grind_s)
	var out := P.out_at(grind_s)
	out.y = 0.0
	out = out.normalized()
	emit("grind_end", {"why": why, "type": grind_type, "dur": grind_t, "len": 0.0, "poly": grind_poly, "surf": P.surf, "fs": grind_fs, "kind": P.kind, "group": P.group, "stall": true})
	last_poly = grind_poly
	last_t = time
	lock_cool = 0.45
	popped_off = false
	bal_load += 0.4
	var slide: bool = GRINDS[grind_type].slide
	stall = false
	pos += up * (0.012 + (DECK_UNDER - HANGER if slide else 0.0))
	var j := jump_of(v_up) if why == "pop" else Vector3(v_up, 0.0, 0.0)
	if why == "pop":
		pop_v = v_up
	vel = out * 1.15 + Vector3.UP * j.x
	state = S.AIR
	grind_poly = -1
	if why == "pop":
		emit("pop", {"pow": 0.35, "surf": surf, "v": v_up, "grind": true})
	_to_air("pop" if why == "pop" else "end", Vector3(j.y, j.z, 0.0))
	var a := rad_to_deg(fwd.signed_angle_to(out, Vector3.UP))
	auto_turn = absf(a)
	auto_turn_dir = -1 if a > 0.0 else 1


func _finish_flip_now() -> void:
	flip_cycles += 1
	flip_roll = roundf(flip_roll + signf(float(FLIPS[flip_id].roll)) * 0.2)
	if int(FLIPS[flip_id].yaw) * flip_cycles % 2 != 0:
		board_rev = not board_rev
	emit("catch", {"id": flip_id, "n": flip_cycles, "clean": false, "to_land": 0.0})
	flip_id = ""
	flip_phase = 0.0
	flip_caught_t = 0.0
	tricks_this_air += 1


## What the edge he is coming down on would be ridden as if nothing changed until then: {type, side, t} or nothing.
## For whoever draws him: legs bring a board across before it is down, not after. Changes nothing.
func lock_guess() -> Dictionary:
	if state != S.AIR or aim_poly < 0 or aim_in <= 0.0 or not _lock_on() or flip_id != "":
		return {}
	var q := pos + vel * aim_in + Vector3(0, -0.5 * G * aim_in * aim_in + _legs_arc(aim_in), 0)
	# (with what is left of the lean to it, or of the drift with the stick as it is)
	if aim_t > 0.0:
		q += aim_dv * maxf(aim_in - aim_t * 0.5, 0.0)
	var flat := Vector3(vel.x, 0, vel.z)
	var then := flat + aim_dv
	if aim_own and not vert_air and flat.length() > 1.0:
		var r := flat.normalized().cross(Vector3.UP)
		q += r * _in.x * 0.5 * DRIFT * aim_in * aim_in
		then += r * _in.x * DRIFT * aim_in
	var P := edges.polys[aim_poly]
	var best := 0.6
	var seg := -1
	var at := 0.0
	for id in edges.near(q):
		if edges.seg_poly[id] != aim_poly:
			continue
		var f := clampf(EdgeSet.closest_t(edges.seg_a[id], edges.seg_b[id], q), 0.0, 1.0)
		var d := q.distance_to((edges.seg_a[id] as Vector3).lerp(edges.seg_b[id], f))
		if d < best:
			best = d
			seg = edges.seg_index[id]
			at = f
	if seg < 0:
		return {}
	var tan := (P.pts[seg + 1] - P.pts[seg]).normalized()
	var t := tan * (1.0 if vel.dot(tan) > 0.0 else -1.0)
	var head := fwd.slide(Vector3.UP)
	if head.length() < 0.1 or head.normalized().dot(t) < -0.34:
		return {}
	var rgt := t.cross(Vector3.UP).normalized()
	var out := P.out_at(lerpf(P.cum[seg], P.cum[seg + 1], at))
	var side := 1
	if out != Vector3.ZERO:
		side = 1 if out.dot(rgt) < 0.0 else -1
	else:
		side = -1 if (takeoff_pos - P.pts[seg]).dot(rgt) > 0.0 else 1
	var yaw := rad_to_deg(head.angle_to(tan))
	var c := (P.pts[seg] as Vector3).lerp(P.pts[seg + 1], at)
	var type := would_be(P, lerpf(P.cum[seg], P.cum[seg + 1], at), 1.0 if t == tan else -1.0, (q - c).dot(rgt), minf(yaw, 180.0 - yaw) > 58.0, then)
	return {"type": type, "side": side, "t": aim_in, "x": (q - c).dot(rgt)} if type != "" else {}


## Which grind it would be, there on an edge, with the middle of the board `x` to the right of it (going `dirn` along it); none: "". Changes nothing.
func would_be(P: EdgeSet.Poly, at_s: float, dirn: float, x: float, sideways: bool, v_then := Vector3.INF) -> String:
	var seg := clampi(P.cum.bsearch(at_s) - 1, 0, P.pts.size() - 2)
	while seg < P.pts.size() - 2 and at_s > P.cum[seg + 1]:
		seg += 1
	var tan := (P.pts[seg + 1] - P.pts[seg]).normalized()
	var c: Vector3 = P.pts[seg] + tan * (at_s - P.cum[seg])
	var side := tan.cross(Vector3.UP).normalized()
	var head := fwd.slide(Vector3.UP)
	var fit := _fitting(P, seg, at_s - P.cum[seg], dirn, x * dirn, c, side, head, sideways, false)
	# (for who keeps the stick so it is turned across by then)
	var across_t := maxf(slide_stick, 9.0 if absf(_in.x) > 0.4 and absf(_in.y) > 0.4 else 0.0)
	return fit if fit != "" and _wood_over(P, x * dirn, side, head, v_then if v_then.is_finite() else Vector3(vel.x, 0, vel.z), fit, across_t) else ""


## What the stick asks for on this edge. (`gs` is the side the solid is on; 0 is the one of `grind_side`.)
func _pick_grind(P: EdgeSet.Poly, sideways: bool, _t := Vector3.ZERO, _rgt := Vector3.ZERO, gs := 0) -> String:
	if gs == 0:
		gs = grind_side
	var ax := _in.x
	var ay := _in.y
	var toward := ax * gs       # + = stick points at the edge body
	if sideways:
		if ay > 0.4:
			return "noseslide"
		if ay < -0.4:
			return "tailslide"
		return "board" if (spin_total * gs) >= 0.0 else "lip"
	if absf(ax) > 0.4:
		if ay > 0.4:
			return "noseslide" if toward > 0.0 else "crook"
		if ay < -0.4:
			return ("feeble" if P.kind == "rail" else "smith") if toward > 0.0 else "tailslide"
		return "board" if toward > 0.0 else "lip"
	if ay > 0.4:
		return "nose"
	if ay < -0.4:
		return "50"
	return "5050"


## Meeting a surface in the air. True if the state changed.
func _air_surface(old: Vector3, dt: float) -> bool:
	var best := 2.0
	var bp := Vector3.ZERO
	var bn := Vector3.UP
	var bs := ""
	var bg := 0
	var deep := 0.0                  # how far past the surface the wheels would be
	var rise := 0.0                  # how far below it they already were
	var thin := false
	for i in 3:
		var off := Vector3.ZERO if i == 0 else (fwd * AXLE if i == 1 else fwd * -AXLE)
		if lock_cool > 0.36 and i > 0 and off.dot(fwd) < 0.0:
			continue             # the back truck is still coming off the edge just ground
		var a: Vector3 = old + off + up * 0.16
		var b: Vector3 = pos + off - up * 0.004
		if _seam_ray(a, b):
			# wheels that have only just left a crest do not come down on the slope they left
			if wq.hit_n.dot(vel) > (-0.5 if takeoff_kind == "roll" and air_t < 0.10 else 0.0):
				continue
			var f := a.distance_to(wq.hit_pos) / maxf(a.distance_to(b), 1e-5)
			if wq.hit_n.dot(up) < 0.28 and i > 0:
				continue
			if f < best:
				best = f
				bp = wq.hit_pos - off
				bn = wq.hit_n
				bs = wq.hit_surf
				bg = wq.hit_group
				deep = (wq.hit_pos - b).dot(bn)
				rise = (wq.hit_pos - old - off).dot(bn)
				thin = false
				if bn.dot(up) >= 0.28:
					thin = _thin(wq.hit_pos, bn)
					if i == 0 and not thin:
						var fs := fwd.slide(bn).normalized() * AXLE
						thin = not _carries(bp + fs, bn) and not _carries(bp - fs, bn)
						wq.hit_n = bn
	if best > 1.0:
		# fast and steep: make sure the centre path itself crossed nothing
		if _seam_ray(old + up * 0.05, pos + up * 0.02) and wq.hit_n.dot(vel) < (-0.5 if takeoff_kind == "roll" and air_t < 0.10 else 0.0):
			bp = wq.hit_pos
			bn = wq.hit_n
			bs = wq.hit_surf
			bg = wq.hit_group
			deep = (wq.hit_pos - pos - up * 0.02).dot(bn)
			thin = bn.dot(up) >= 0.28 and _thin(wq.hit_pos, bn)
		else:
			# a bar that comes up between the wheels meets the underside of the deck
			var m := pos - old
			var d := wq.sweep_capsule(old + up * 0.105 - fwd * 0.24, old + up * 0.105 + fwd * 0.24, m, 0.04)
			if d < 1.0 and lock_cool < 0.36 and wq.hit_n.dot(up) > 0.5 and wq.hit_n.dot(vel) < 0.0 and _thin(wq.hit_pos, wq.hit_n):
				var dn := wq.hit_n
				pos = old + m * maxf(0.0, d - 0.02)
				if wq.hit_surf == BARK:
					_in_tree(pos)
					return true
				return _hang_up(dn, 0.0)
			return false
	if bn.y < 0.35 and not (vert_air and _transition(bp, bn)):
		return _meet(bn, deep, dt, true)
	if bn.dot(up) < 0.28:
		if bn.y > 0.6:
			# feet far from under the body
			pos = bp
			_bail("Landed off the board", -bn)
			return true
		return _meet(bn, deep, dt, true)
	if bs == BARK:
		_in_tree(bp)
		return true
	# a truck touching the top of an edge with LOCK held is a lock, not a landing
	if _lock_on() and _try_lock(old, bp, false, true):
		return true
	if thin:
		return _hang_up(bn, deep)
	if flip_id != "" and takeoff_kind == "pop" and air_t < 0.14 and flip_phase < 0.6 and takeoff_up.y < 0.92 and bn.dot(takeoff_up) > 0.7 and vel.y > 0.0:
		# not off the wall he popped from yet: the wheels brush along it
		pos += bn * (deep + 0.002)
		vel -= bn * minf(vel.dot(bn), 0.0)
		_pred_age = 99
		return false
	# a wheel that was already lower than what it lands on has caught its edge: it is lifted, for a price
	if rise > 0.02 and takeoff_kind != "hop":
		vel *= 1.0 - 0.5 * minf(rise, 0.16)
		emit("clip", {"h": rise})
		if rise > 0.09:
			rough = true
	var flown := old.lerp(pos, clampf(best, 0.0, 1.0))
	_land(bp, bn, bs, bg)
	if state == S.RIDE:
		_ease(flown - bp, 0.035)
		# he touched down part of the way through the tick: the rest of it is rolled
		var m := vel * dt * clampf(1.0 - best, 0.0, 1.0)
		if m.length_squared() > 1e-6 and wq.sweep(pos + fwd * 0.22 + up * MID, m, 0.11) >= 1.0 and wq.sweep_capsule(pos + up * LEG_LO, pos + up * (head - 0.08), m, LEG_R) >= 1.0:
			if _probe(pos + m) and absf((pos + m - _gp).dot(_gn)) < 0.06:
				pos += m - _gn * (pos + m - _gp).dot(_gn)
	return true


## Steep, but it turns out into something to ride lower down: a wall of a ramp, not a wall of a house.
func _transition(p: Vector3, n: Vector3) -> bool:
	if n.y < -0.15:
		return false
	var h := Vector3(n.x, 0, n.z)
	if h.length() < 0.3:
		return true
	h = h.normalized()
	for d: float in [0.5, 1.0, 1.6]:
		var q := p - Vector3.UP * d
		if wq.ray(q + h * 1.4, q - h * 0.3) and wq.hit_n.dot(h) > 0.3 and wq.hit_n.y > n.y + 0.06:
			return true
	return false


## The eye sees a sudden shift of the board eased out.
func _ease(d: Vector3, hl := 0.060) -> void:
	if d.length_squared() < 2.5e-5:
		return
	snap_off += d
	snap_hl = minf(snap_hl, hl) if snap_off.length_squared() > 1e-8 else hl


## Between things that let him neither down nor out: down onto whatever is under the wheels, or a fall.
func _unwedge() -> void:
	wedge_t = 0.0
	vel *= 0.2
	for k: float in [0.0, 0.12, -0.12]:
		var q := pos + fwd * k
		if wq.ray(q + up * 0.16, q - Vector3.UP * 0.45) and wq.hit_n.y > 0.35:
			if up.angle_to(wq.hit_n) > 1.0:
				up = wq.hit_n
				fwd = fwd.slide(up).normalized()
			_land(wq.hit_pos, wq.hit_n, wq.hit_surf, wq.hit_group)
			return
	_bail("Wedged in")


## The rest of a tick in which he left something: he flies on.
func _coast(t: float) -> void:
	if state != S.AIR or t <= 0.0:
		return
	vel.y -= G * t
	var m := vel * t
	if wq.sweep(pos + up * 0.17, m, 0.12) >= 1.0 and wq.sweep_capsule(pos + up * LEG_LO, pos + up * 1.25, m, LEG_R) >= 1.0:
		pos += m


## A wheel ray that runs exactly along the seam of two triangles can miss both.
func _seam_ray(a: Vector3, b: Vector3) -> bool:
	if wq.ray(a, b):
		return true
	var r := fwd.cross(up) * 0.004
	return wq.ray(a + r, b + r) or wq.ray(a - r, b - r)


## Too narrow for trucks: in some direction nothing carries on at p (normal n) on either side of it.
## Keeps the hit of the last ray.
func _thin(p: Vector3, n: Vector3) -> bool:
	var kp := wq.hit_pos
	var kn := wq.hit_n
	var ks := wq.hit_surf
	var kg := wq.hit_group
	var out := false
	var f := fwd.slide(n)
	if f.length_squared() < 0.04:
		f = up.slide(n)
	f = f.normalized()
	var r := f.cross(n)
	for ax: Vector3 in [r, f, (r + f) * 0.7071, (r - f) * 0.7071]:
		if not _carries(p + ax * 0.08, n) and not _carries(p - ax * 0.08, n):
			out = true
			break
	wq.hit_pos = kp
	wq.hit_n = kn
	wq.hit_surf = ks
	wq.hit_group = kg
	return out


func _carries(q: Vector3, n: Vector3) -> bool:
	return wq.ray(q + n * 0.12, q - n * 0.05) and wq.hit_n.dot(n) > 0.8


## The deck or the trucks have come down on a bar: no wheels on anything.
func _hang_up(n: Vector3, deep: float) -> bool:
	if _lock_on() and _try_lock(pos, pos + n * deep, false):
		return true
	var g := wq.hit_group
	# (by what his body comes down with: HUNG_V is a stone's, his is the share of it that his jump left him)
	var share := jump_of(maxf(pop_v, 0.5), legs_mix).x / maxf(pop_v, 0.5) if legs_t >= 0.0 else 1.0
	_legs_off(true)
	var into := -vel.dot(n)
	if not _lock_on() and not edges.near(pos).is_empty():
		emit("missed", {"why": "unlocked", "kind": "rail", "off": 0.0})
	var first := hung_at < 0.0
	if first:
		hung_at = time
	if vel.length() > BAIL_V or into > HUNG_V * share or time - hung_at > HUNG:
		pos += n * (deep + 0.002)
		_bail("Hung up" if not kinds.has(g) else "Hung up on %s" % _word(g, true), -n)
		return true
	pos += n * (deep + 0.004)
	if deep > 0.015:
		_ease(-n * deep)
	vel += n * maxf(into, 0.0) * 1.25
	# tipped off it: across it, to the side he leaned and went to when he came
	if first:
		var h := Vector3(vel.x, 0, vel.z)
		hung_side = h.normalized() if h.length() > 0.3 else fwd.cross(Vector3.UP).normalized()
		for id in edges.near(pos):
			var t := edges.seg_b[id] - edges.seg_a[id]
			var c := edges.seg_a[id] + t * clampf((pos - edges.seg_a[id]).dot(t) / maxf(t.length_squared(), 1e-6), 0.0, 1.0)
			if c.distance_to(pos) < 0.30 and absf(t.y) < 0.8 * t.length():
				var across := t.cross(Vector3.UP).normalized()
				hung_side = across if (pos + up * MID - c).dot(across) + vel.dot(across) * 0.3 >= 0.0 else -across
				break
	var side := hung_side
	vel += side * maxf(0.0, 0.7 - vel.dot(side))
	if into > 0.5 and bump_t > 0.3:
		emit("bump", {"speed": into})
		bump_t = 0.0
	if into > STUMBLE_V:
		clipped = true
		clip_why = "Came down on %s" % _word(g, true)
	else:
		rough = true
	_pred_age = 99
	return false


## Trunk and head are where his body is: what legs have brought the board up by in the air they are nearer to it.
func legs_low() -> Vector3:
	return Vector3.UP * legs_seen() if state == S.AIR else Vector3.ZERO


## Body and board against everything that is not ground, in the air. True if the state changed.
func _air_body(old: Vector3, dt: float) -> bool:
	var p := old
	var m := pos - old
	var n1 := Vector3.ZERO
	var free := false
	var low := legs_low()
	for pass_i in 4:
		if m.length_squared() < 1e-12:
			free = true
			break
		var f := 1.0
		var n := Vector3.ZERO
		var board := false
		for i in 4:
			var g := 1.0
			match i:
				0:
					g = wq.sweep(p + up * 0.17, m, 0.12)
				1:
					g = wq.sweep_capsule(p + up * LEG_LO, p + up * 1.25 - low, m, LEG_R)
				2:
					g = wq.sweep(p + up * 0.80 - low, m, 0.22)
				3:
					g = wq.sweep(p + up * 1.25 - low, m, 0.18)
			if g >= f:
				continue
			if wq.hit_n.dot(m) >= 0.0:
				continue
			if wq.hit_n.dot(up) > WALL_N and i == 0:
				continue             # the board will land on it
			f = g
			n = wq.hit_n
			board = i == 0
		if f >= 1.0:
			p += m
			free = true
			break
		p += m * maxf(f - 0.01, 0.0)
		pos = p
		var y0 := pos.y
		if _meet(n, 0.0, dt, board):
			return true
		p = pos
		# what is left of the way, along what was met
		m *= 1.0 - f
		m -= n * minf(m.dot(n), 0.0)
		if n1 != Vector3.ZERO and n1.dot(n) < 0.98:
			var c := n1.cross(n).normalized()
			m = c * m.dot(c)
		n1 = n
	pos = p
	return false


## Nose, tail and head in the air: they do not reach through anything either. True if the state changed.
## u0, f0: how he was turned before this tick.
func _air_clear(u0: Vector3, f0: Vector3, dt: float) -> bool:
	var low := legs_low()
	# the body may turn only where there is room for it
	if (u0 != up or f0 != fwd) and wq.ray(pos + up * MID, pos + up * 1.38 - low) and not wq.ray(pos + u0 * MID, pos + u0 * 1.38 - low):
		up = u0
		fwd = f0
	# legs and back are clear of everything, so that the next sweep starts clear
	for k in 2:
		var lo := pos + up * LEG_LO
		var hi := pos + up * 1.25 - low
		if not wq.touch_capsule(lo, hi, LEG_R - 0.01):
			break
		var n := wq.hit_n
		var d := LEG_R - 0.01 - wq._nearest(lo, hi, wq.hit_pos).distance_to(wq.hit_pos)
		if d <= 0.0005 or n.dot(up) > WALL_N:
			break
		if wq.ray(pos + up * MID, hi) and wq.hit_n.dot(n) < 0.2:
			break             # he lies through it: nothing pushes him on to its far side (his head is what comes back, below)
		if wq.ray(pos + up * MID, pos + up * MID + n * (d + 0.02)):
			break             # nor his board into what stands on the other side of him
		pos += n * d
		if d > 0.015:
			_ease(-n * d)
		var into := -(body_vel() if n.y < -0.3 else vel).dot(n)
		if into > 0.0:
			vel += n * into
	for i in 3:
		var mid := pos + up * MID
		var off := Vector3.ZERO
		match i:
			0:
				# a rising nose is tipped up; it clears what the board clears. Coming down it is where the deck is
				off = fwd * NOSE + up * ((0.26 if vel.y > 0.0 else 0.10) - MID)
			1:
				off = fwd * -NOSE + up * (0.0 if vel.y > 0.0 else 0.10 - MID)
			2:
				off = up * (1.38 - MID) - low
		if not wq.ray(mid, mid + off):
			continue
		var n := wq.hit_n
		if i < 2 and (n.dot(up) > 0.28 or n.y > 0.6):
			continue             # ground: the trucks land on it
		var d := (wq.hit_pos - mid - off).dot(n)
		if d <= 0.0:
			continue
		# an end that has come to lie across something is pushed off it, quickly but not at once
		var into := -vel.dot(n)
		if i < 2 and d > 0.05 and into < 0.8:
			pos += n * 0.045
			vel += n * maxf(0.0, 0.6 - vel.dot(n))
			_ease(-n * 0.045)
		elif _meet(n, d, dt, i < 2):
			return true
	return false


## A wall worth the name: it goes on above and below where he meets it.
func _wall_there(p: Vector3, n: Vector3) -> bool:
	for k: float in [0.35, -0.30]:
		var q := p + Vector3.UP * k
		if not wq.ray(q + n * 0.25, q - n * 0.15) or wq.hit_n.dot(n) < 0.9 or wq.hit_surf == BARK:
			return false
	return true


## Glancing enough and fast enough along the wall to ride it?
func _wall_ok(n: Vector3) -> bool:
	var into := -vel.dot(n)
	var tv := vel - n * vel.dot(n)
	var th := Vector3(tv.x, 0, tv.z)
	return th.length() > WALL_V and into < th.length() * WALL_STEEP


## Steeper than that: up it and back, if it is not too hard for legs.
func _plant_ok(n: Vector3) -> bool:
	var into := -vel.dot(n)
	return into > 0.9 and into < PLANT_MAX and body_vel().y > -3.2


const WALL_HOP := 2.5            # m/s up
const WALL_POP := 2.9            # m/s up, off a wall
const WALL_POP_T := 0.12         # s on it for all of that
const WALL_HOP_T := 0.4          # s: on a slope not another one sooner (nor one at all as long as LOCK has been down since: the slope takes what he rises with, and a hop as soon as he is down gives it back, again and again)

## LOCK held on the way along a wall: a hop up onto it, in time for the wheels to get there.
func _wall_hop() -> bool:
	if vel.y >= WALL_HOP or up.y < 0.5 or up.y < 0.94 and (wall_hopped or wall_hop_t < WALL_HOP_T) or wq.sweep(pos + up * 0.60, vel * 0.20, 0.14) >= 1.0:
		return false
	var n := wq.hit_n
	if absf(n.y) > 0.30:
		return false
	n = Vector3(n.x, 0, n.z).normalized()
	if -vel.dot(n) < 0.5 or not _wall_ok(n):
		return false
	# a wall, not a ledge or a post: it goes on above where he will be, and along
	var p := wq.hit_pos
	var t := vel.slide(n)
	for q: Vector3 in [p + Vector3.UP * 0.5, p + Vector3.UP * 0.5 + t * 0.15, p + t * 0.15]:
		if not wq.ray(q + n * 0.25, q - n * 0.15) or wq.hit_n.dot(n) < 0.9 or wq.hit_surf == BARK:
			return false
	if manual != 0:
		_end_manual("pop")
	# (no more than the hop is: who is rising already has it, and is not given it on top, tick by tick, for as long as LOCK is held up a bank beside a wall; nor does he leave the bank for it)
	vel.y = WALL_HOP
	wall_hopped = true
	wall_hop_t = 0.0
	emit("hop", {"h": 0.3, "wall": true})
	_to_air("hop")
	return true


## Something that is not ground is met in the air: ridden, lifted over, bounced off or fallen off.
## `deep` is how far past it he already is. True if the state changed.
func _meet(n: Vector3, deep: float, dt: float, board: bool) -> bool:
	var into := -(body_vel() if n.y < -0.3 else vel).dot(n)      # (under something: what his body comes with, not what legs do with the board)
	var g := wq.hit_group
	if _lock_on() and absf(n.y) < 0.35 and not vert_air and flip_id == "":
		if _wall_ok(n):
			if _start_wall(n, pos + n * deep):
				return true
		elif _plant_ok(n) and wq.ray(pos + n * 0.40, pos - n * 0.50) and wq.hit_n.dot(n) > 0.9 and _wall_there(wq.hit_pos, n) and _start_wall(n, pos + n * deep, true):
			return true
	var nh := Vector3(n.x, 0, n.z)
	if absf(n.y) < 0.35:
		# (touches that follow one another are one, as hard as the hardest)
		touch_v = maxf(into, touch_v if touch_t < 0.1 else 0.0)
		touch_n = nh.normalized()
		touch_t = 0.0
	if board and n.y < 0.5 and into > 0.0 and lifts < 3 and -Vector3(vel.x, 0, vel.z).dot(nh) > 0.25 * nh.length():
		# clipped the face of something low he is going over: lift over it if the top is close
		var ahead := pos + n * (deep - 0.10)
		if wq.ray(ahead + Vector3.UP * 0.22, ahead - Vector3.UP * 0.05) and wq.hit_n.y > 0.8:
			var lift := wq.hit_pos.y - pos.y
			if lift > 0.0 and lift < 0.14 and up.y > 0.5 and not wq.ray(pos + up * MID, pos + up * MID + Vector3.UP * (lift + 0.06)):
				pos.y += lift + 0.004
				snap_off.y -= lift + 0.004
				_legs_off(true)
				vel.y = maxf(vel.y, 0.0)
				vel *= 0.94
				lifts += 1
				emit("clip", {"h": lift})
				return false
	var total := vel.length()
	var hard := into > BAIL_V
	var mid := into > STUMBLE_V
	if into < GLANCE * total:
		mid = hard
		hard = into > BAIL_V * 1.5
	# (what has no top within reach of a hand is a wall, whatever of him met it)
	var edge := board and _has_top(nh)
	pos += n * (deep + 0.001)
	# (what he went in since the last tick is where he is stopped, not a shift: it is not shown sooner or later)
	if deep > 0.015 and (into < 1.0 or deep > into * dt + 0.006):
		_ease(-n * deep)
	if hard:
		_bail(("Clipped %s" if edge else "Hit %s") % _word(g, edge), -n)
		return true
	if mid:
		if not clipped:
			emit("knock", {"n": n, "dv": into, "board": board, "right": n.dot(fwd.cross(up)) < 0.0, "front": n.dot(fwd) < -0.5})
		clipped = true
		clip_why = ("Clipped %s" if edge else "Knocked %s") % _word(g, edge)
	elif into > BRUSH:
		_brush(n, into, edge, _word(g, edge))
	if into > 0.0:
		vel += n * into * 1.12
	if into > 0.5 and bump_t > 0.3:
		emit("bump", {"speed": into})
		bump_t = 0.0
	_pred_age = 99
	return false


## Is there a top to what he has met, no higher than a man's hip over his wheels?
func _has_top(nh: Vector3) -> bool:
	if nh.length() < 0.2:
		return true
	var kg := wq.hit_group
	var kp := wq.hit_pos
	var kn := wq.hit_n
	var q := kp - nh.normalized() * 0.10
	var top := wq.ray(Vector3(q.x, pos.y + 1.0, q.z), Vector3(q.x, minf(pos.y, kp.y) - 0.05, q.z)) and wq.hit_n.y > 0.7
	wq.hit_group = kg
	wq.hit_pos = kp
	wq.hit_n = kn
	return top


## Nothing under the board stops it from going down by `gap`.
func _free_below(gap: float) -> bool:
	for k: float in [0.0, AXLE, -AXLE]:
		var q := pos + fwd * k
		if wq.ray(q + up * 0.10, q - up * (gap - 0.02)) and wq.hit_n.dot(up) > 0.4:
			return false
	return true


## Down on a bough: he falls where he touches it (nobody skates a tree).
func _in_tree(p: Vector3) -> void:
	pos = p
	surf = BARK
	surf_group = 0
	_bail(IN_TREE)


func _land(p: Vector3, n: Vector3, sf: String, sg := 0) -> void:
	if sf == BARK:
		_in_tree(p)
		return
	grab_buf_t = -1.0
	_legs_off()
	if n.dot(up) < 0.985 and n.dot(up) > 0.3:
		var br := _bridge(p, n, up, fwd)
		if br[1] != n and wq.hit_surf == BARK:
			# (one truck on the ground, the other end of the deck on a root: he has come down on the tree)
			_in_tree(p)
			return
		p = br[0]
		n = br[1]
	var vt := vel - n * vel.dot(n)
	var impact := maxf(-vel.dot(n), 0.0)
	var err_up := rad_to_deg(up.angle_to(n))
	var f := fwd.slide(n)
	if f.length() < 0.05:
		f = vt
	f = f.normalized()
	var head := 0.0
	if vt.length() > 0.9:
		head = rad_to_deg(f.angle_to(vt.normalized()))
	var fakie := head > 90.0
	var err := 180.0 - head if fakie else head
	pos = p
	if sf != "":
		surf = sf
		surf_group = sg
	# --- is the board under the feet?
	var hurried := false
	if flip_id != "":
		if flip_phase > 0.80:
			hurried = flip_phase <= 0.90
			_finish_flip_now()
		elif flip_phase < 0.10 and air_t < 0.16 and tricks_this_air == 0:
			# touched down again as the foot was only starting out: the board has not turned yet
			flip_id = ""
			flip_phase = 0.0
			flip_roll = 0.0
			flip_yaw = 0.0
			emit("flip_off")
		else:
			var why := "Landed before the catch" if flip_phase > 0.5 else "Board still turning"
			up = n
			_bail(why)
			return
	# (who has not turned his shoulders and has nothing in hand saves it, with a foot down)
	var saved := err_up > 64.0 and err_up < 105.0 and not turn_spin and flip_id == "" and grab_id == "" and impact < IMPACT_BAIL * 0.8
	if err_up > 64.0 and not saved:
		_bail("Came down crooked")
		return
	if impact > IMPACT_BAIL:
		_bail("Too far to flat")
		return
	if grab_id != "" and impact > HOLD_MAX:
		up = n
		_bail("Still holding the board")
		return
	# across the way: a fall for whoever spun there. A slide for whoever was only turned by the flight, or holds TURN (or let go of
	# it in the last moment) and is turning into a slide, not still spinning fast, or a little short of coming round: that is slid
	var turning := (_bits & (B_LEFT | B_RIGHT)) != 0 or turn_rel < SPIN_OUT and absf(spin_v) > 40.0
	var short := 180.0
	if turning and vt.length() > 0.9:
		short = fposmod(-rad_to_deg(f.signed_angle_to(vt.normalized(), n)) * signf(spin_v), 180.0)
	# (nobody falls sideways who has not turned his shoulders: what the stick has turned is slid, and comes round)
	var sliding := absf(spin_total) < 30.0 or not turn_spin or turning and (absf(spin_v) < SPIN_FAST or absf(spin_total) < SPIN_YOUNG or short < SPIN_SHORT)
	if err > 52.0 and vt.length() > 2.6 and not sliding:
		_bail("Landed sideways")
		return
	# --- ride away
	var q := 2
	var off := maxf(0.0, err - rad_to_deg(absf(air_steer)))
	if off > 10.0 or impact > 8.5 or flip_caught_t < 0.06 or grab_out > 0.10 or absf(spin_v) > SPIN_FAST:
		q = 1
	if off > 28.0 or impact > 10.2 or err_up > 40.0 or hurried or rough or grab_id != "" or err > 52.0 and absf(spin_v) > SPIN_FAST:
		q = 0
	if err > 1.0 and err <= 52.0 and vt.length() > 0.9:
		# wheels do not roll sideways: what the landing presses them into the ground with turns him to where the board points
		var fd := -f if fakie else f
		var sv := vt - fd * vt.dot(fd)
		vt -= sv.normalized() * minf(sv.length(), impact * 0.6)
	up = n
	if vt.length() > 0.9:
		fwd = vt.normalized()
		if fakie:
			switched = not switched
			board_rev = not board_rev
	else:
		fwd = f
	if err > 52.0 and vt.length() > 0.9:
		# the board stays exactly as it came down; the slide starts from there
		slide_yaw = -rad_to_deg(fwd.signed_angle_to((-f if fakie else f).slide(up).normalized(), up))
		slide_dir = 1 if slide_yaw > 0.0 else -1
		slide_t = 0.25
	# both trucks settle on the ground they find, not on the one facet that was hit first
	var sf0 := surf
	var sg0 := surf_group
	if _probe(pos) and _hit_front and _hit_back and _gn.dot(n) > 0.94:
		var t_in := vt.length()
		up = _gn
		fwd = fwd.slide(up).normalized()
		vt = vt.slide(up)
		if vt.length() > 0.01:
			vt = vt.normalized() * t_in
	surf = sf0
	surf_group = sg0
	if _hit_front or _hit_back:
		# the board slaps down flat, if there is nothing under it on the way
		var gap := (pos - _gp).dot(_gn)
		if absf(gap) < 0.20 and _gn.dot(n) > 0.90 and (gap < 0.03 or _free_below(gap)):
			pos -= _gn * gap
			_ease(_gn * gap, 0.035)
	# (back into the wall he has left, on both feet and the right way round)
	land_more = (vel.length() - vt.length()) * LAND_KEEP if vert_air and q == 2 and n.y > 0.15 and n.y < 0.97 and n.dot(lip_h) > 0.1 and vt.y < -0.5 else 0.0
	vel = vt
	scrub = 0.0
	_scrub(vt.length() * (0.0 if q == 2 else (0.03 if q == 1 else 0.22)))
	state = S.RIDE
	grounded = true
	_contact_prev = true
	coyote = 0.0
	since_land = 0.0
	head = minf(head, 1.02)
	var v_in := vel.length()
	_stand_clear()
	land_quality = q
	land_impact = impact
	if stood_into > (BAIL_V if stood_into > GLANCE * v_in else BAIL_V * 1.5):
		_bail("Hit the wall", -stood_n)
		return
	var tread := n.y > 0.985 and vel.length() > 0.5 and _treads()
	if tread and impact > STEPS_HARD:
		emit("step", {"n": steps + 3, "impact": impact})
		_bail("Came down on the stairs")
		return
	push_t = -1.0
	push_rest = 0.25
	manual = 0
	if err <= 52.0 or vt.length() <= 0.9:
		slide_dir = 0
		slide_yaw = 0.0
	reverting = false
	var late := grab_id != ""
	if late:
		emit("grab_end", {"id": grab_id, "dur": grab_t, "late": true})
		grab_id = ""
	emit("land", {"quality": q, "impact": impact, "err": err, "fakie": fakie, "surf": surf, "air": air_t, "spin": spin_total, "kind": takeoff_kind, "height": apex_y - takeoff_pos.y, "dist": takeoff_pos.distance_to(pos), "vert": vert_air, "drop": takeoff_pos.y - pos.y, "group": surf_group, "up": n, "over": flown, "to_fakie": to_fakie and fakie})
	if _bits & B_POP:
		loading = true
		load_t = maxf(0.0, minf(load_t, 0.12))
	else:
		loading = false
	pop_nose = false
	nose_arm = _in == null or _in.y < 0.4
	if pop_wait == 0.0:
		pop_wait = maxf(POP_DELAY + 0.05, _pop_delay())
		pop_pow = 0.25
	if flip_keep <= FLICK_KEEP or vel.y < 1.0:
		flip_buf = false
	var missed := _tell_missed()
	if saved:
		_stumble("Came down crooked")
		clipped = false
		return
	if clipped or stood_into > STUMBLE_V:
		_knocked(clip_why if clipped else "Knocked the wall", stood_n if not clipped else Vector3.ZERO, stood_into)
		clipped = false
		return
	if tread:
		_step(impact)
		if state != S.RIDE or stumble_t > 0.0:
			return
	# (LOCK was for an edge that he did not meet: it is told, and no manual is made of it)
	if (_bits & B_LOCK) and up.y > 0.9 and vel.length() > 1.6 and not missed:
		if slide_dir == 0:
			_start_manual(_in)
		else:
			# brought round first, then balanced
			man_want = -1 if _in.y > 0.35 else 1
			man_slide = true


## LOCK was down in this air, an edge was close by, and nothing was met: what was wrong with it.
func _tell_missed() -> bool:
	if lock_air and lip_poly >= 0:
		var lip := _coping_at(takeoff_pos, 0.6, 0.5, lip_poly)
		if not lip.is_empty() and (land_quality >= 0):
			emit("missed", {"why": "fast" if lip_high or apex_y - (lip.c as Vector3).y > 0.9 else ("late" if lock_first > 0.12 and lock_first < 8.0 else "wide"), "kind": "coping", "off": absf(float(lip.d))})
		return false
	if not lock_air or takeoff_kind != "pop" or vert_air:
		return false
	var a := Vector3(takeoff_pos.x, 0, takeoff_pos.z)
	var b := Vector3(pos.x, 0, pos.z)
	var go := b - a
	if go.length() < 0.6:
		return false
	var best := MISS_FAR if lock_first < MISS_LATE_T else MISS_LATE
	var why := ""
	var kind := ""
	var of := 0
	var mn := takeoff_pos.min(pos) - Vector3(MISS_FAR, 0.3, MISS_FAR)
	var mx := takeoff_pos.max(pos) + Vector3(MISS_FAR, 0.3, MISS_FAR)
	mx.y = maxf(mx.y, apex_y + 0.8)
	for id in edges.in_box(mn, mx):
		var P := edges.polys[edges.seg_poly[id]]
		if edges.seg_poly[id] == last_poly and time - last_t < 1.0:
			return false               # (the one he has just left: he knows)
		var c := edges.seg_a[id]
		var ab := edges.seg_b[id] - c
		var tan := Vector3(ab.x, 0, ab.z)
		if tan.length() < 0.2:
			continue
		var ang := rad_to_deg(go.angle_to(tan))
		ang = minf(ang, 180.0 - ang)
		if ang > 72.0:
			continue
		# the last half of the way is where he comes down to it
		for k: float in [0.45, 0.6, 0.75, 0.9, 1.0]:
			var q := a + go * k
			var f := clampf((q - Vector3(c.x, 0, c.z)).dot(tan) / tan.length_squared(), 0.0, 1.0)
			var e := c + ab * f
			var d := Vector2(q.x - e.x, q.z - e.z).length()
			if d >= best or e.y < pos.y - 0.05 or e.y > apex_y + 0.8:
				continue
			if e.y < pos.y + 0.10 and P.bar():
				continue
			# does his way lead on to it, or beside it?
			var gap := (Vector3(e.x, 0, e.z) - q).slide(tan.normalized())
			var on := gap.dot(go.normalized())
			var soon := on > 0.02 and ang > 8.0 and gap.length() / sin(deg_to_rad(ang)) - go.length() * (1.0 - k) < MISS_SOON
			if d > MISS_BESIDE and not soon and not (pop_lean * signf(go.normalized().cross(Vector3.UP).dot(gap)) > 0.35):
				continue
			best = d
			kind = P.kind
			of = P.group
			if apex_y < e.y - 0.01:
				why = "low"
			elif ang > LOCK_ANGLE:
				why = "angle"
			elif soon and d > AIM_TOUCH:
				why = "early"
			elif d > AIM_MAX_OFF * 0.7:
				why = "wide"
			else:
				why = "late"
	if why != "":
		emit("missed", {"why": why, "kind": kind, "off": best})
	# (who is on top of it may well have wanted a manual on it)
	return why != "" and not (of != 0 and of == surf_group)


## Standing on a step of a flight: lower ahead and higher behind, or the front wheels already over the edge and lower again beyond
## (or a moment after the step before).
func _treads() -> bool:
	var d := Vector3(vel.x, 0, vel.z).normalized()
	var at := func(x: float) -> float:
		var p := pos + d * x
		if wq.ray(p + Vector3.UP * 0.55, p - Vector3.UP * 0.75) and wq.hit_n.y > 0.985:
			return wq.hit_pos.y - pos.y
		return 9.0
	var a1: float = minf(at.call(0.24), at.call(0.42))
	if a1 > -0.07 or a1 < -0.42:
		return false
	var b1: float = maxf(at.call(-0.24), at.call(-0.42))
	if b1 > 0.07 and b1 < 0.42:
		return true
	var a0: float = at.call(AXLE)
	var a2: float = at.call(0.80)
	return a0 < -0.07 and (a2 < a1 - 0.07 or time - step_t < 0.6)


## Down a flight on the wheels: every step knocks and costs, a few of them, felt or dropped past, and he is off balance. (A real drop
## on to them is a slam: _land.)
func _step(impact: float) -> void:
	var first := time - step_t > 2.5
	var past := maxi(1, int(round(((takeoff_pos.y if first else step_y) - pos.y) / STEP_RISE)))
	steps = (0 if first else steps) + (past if impact < 3.0 else maxi(past, 3))
	step_t = time
	step_y = pos.y
	land_quality = mini(land_quality, 1)
	_scrub(0.10 + 0.12 * vel.length())
	emit("step", {"n": steps, "impact": impact})
	if steps >= STEPS_FALL:
		_bail("Fell down the stairs")
	elif steps >= STEPS_OFF:
		_stumble("Rattled on the stairs")


# ---- grinding ---------------------------------------------------------------------------

func _tick_grind(inp: SimInput, dt: float) -> void:
	grind_t += dt
	if stall:
		_tick_stall(inp, dt)
		return
	var P := edges.polys[grind_poly]
	if _pressed & B_POP:
		loading = true
		load_t = 0.0
	if loading:
		load_t += dt
	var info := edges.at(grind_poly, grind_s)
	var tan: Vector3 = info[1] * grind_dir
	# speed along the edge
	var fr: float = GRIND_FRICTION.get(P.surf, 0.9)
	if GRINDS[grind_type].slide:
		fr *= 1.2
	grind_v += Vector3(0, -G, 0).dot(tan) * dt
	grind_v -= (fr + 0.004 * grind_v * grind_v) * dt
	if grind_v < 0.45:
		_leave_grind("slow", 0.9, 0.0)
		_coast(dt)
		return
	grind_v = minf(grind_v, SPEED_CAP)
	var step := grind_v * dt
	grind_len += step
	var ns := grind_s + step * grind_dir
	var left := P.length - grind_s if grind_dir > 0 else grind_s
	if not P.closed and not loading and left <= step + 0.03 and _runs_out():
		# to its last hand's breadth: there the ground has come up to it, and he comes up off it on to his wheels (with POP held he is about to jump)
		grind_len += maxf(left - step, 0.0)
		var rest := fwd * minf(left, step)
		if _grind_met(rest, fwd):
			return
		pos += rest
		grind_s = P.length if grind_dir > 0 else 0.0
		var level := vel.slide(Vector3.UP)
		var v_was := grind_v
		# (who has a quarter of a metre of board out to one side hops a hand's height, or he is down before it is under him)
		_leave_grind("end", maxf(OUT_VY + (0.35 if grind_type in ["noseslide", "tailslide"] else 0.0) - fwd.y * grind_v, 0.0), 0.0)
		# (down a slope and on along the flat, with the speed he has)
		if level.length() > 0.5:
			vel = level.normalized() * v_was + Vector3.UP * vel.y
		_coast(dt * clampf(1.0 - left / maxf(step, 1e-6), 0.0, 1.0))
		return
	# ends and corners
	if P.closed:
		ns = fposmod(ns, P.length)
	elif ns < 0.0 or ns > P.length:
		var gone := clampf(ns, 0.0, P.length)
		var past := absf(ns - gone)
		if _carry_on(gone, past):
			P = edges.polys[grind_poly]
			ns = grind_s
		else:
			var last := fwd * absf(gone - grind_s)
			if _grind_met(last, fwd):
				return
			pos += last
			grind_s = gone
			_leave_grind("end", 0.0, 0.0)
			_coast(dt * clampf(past / maxf(step, 1e-6), 0.0, 1.0))
			return
	var ni := edges.at(grind_poly, ns)
	var nt: Vector3 = ni[1] * grind_dir
	if nt.angle_to(tan) > deg_to_rad(38.0):
		_leave_grind("end", 0.0, 0.0)
		_coast(dt)
		return
	grind_s = ns
	# round a kink the board tips over the corner; it does not jump from one line to the next
	var kt := 1.0 - exp(-dt / 0.035)
	var f2 := _turn(fwd, nt, kt) if fwd.angle_to(nt) < 2.0 else nt
	var side := f2.cross(Vector3.UP)
	if side.length() > 0.05:
		up = side.normalized().cross(f2).normalized()
	fwd = f2.normalized()
	var slide: bool = GRINDS[grind_type].slide
	var np: Vector3 = ni[0] - up * (DECK_UNDER if slide else HANGER)
	var lead: Vector3 = (ni[0] as Vector3) + nt * (AXLE + 0.03)
	# (where the edge itself bends up ahead, that is the edge, not a slope it runs into)
	var ahead := ns + grind_dir * (AXLE + 0.03)
	var goes_on := P.closed or ahead > 0.0 and ahead < P.length
	if (loading or not _runs_out()) and wq.ray(lead + up * 0.24, lead + up * 0.004) and wq.hit_n.dot(up) > 0.6 and wq.hit_n.dot(nt) < -0.12 and not (goes_on and (wq.hit_pos - (edges.at(grind_poly, ahead)[0] as Vector3)).dot(up) < 0.03):
		# the edge runs into a slope: the wheels go up it
		var on := wq.hit_pos
		var sn := wq.hit_n
		var ss := wq.hit_surf
		var sg := wq.hit_group
		_leave_grind("end", 0.0, 0.0)
		var eye := pos + snap_off
		# the back wheels are still on the edge, the front ones on the slope: the board lies on both
		_land((ni[0] + on) * 0.5 + up * 0.004, (up + sn).normalized(), ss, sg)
		if state == S.RIDE:
			snap_off = eye - pos
		return
	if _grind_met(np - pos, nt):
		return
	pos = np
	vel = nt * grind_v
	surf = P.surf
	# change of grind: lean to another one
	# balance
	var bend := nt.angle_to(tan)
	kink_t += dt
	if bend > 0.10 and kink_t > KINK_T:
		# (over a kink whatever he leans he leans more; round a corner of many of them once in a while, as fast as hands can answer)
		kink_t = 0.0
		bal += bal * minf(BAL_KINK * bend, 0.8)
	var hard := float(BAL_HARD.get(grind_type, 1.0)) * (BAL_OUT + BAL_OUT_T * (grind_t - BAL_T) + minf(BAL_OUT_LOAD * bal_load, BAL_OUT_MOST))
	_balance(0.0 if grind_t < BAL_T else hard, grind_t, _hand(inp), dt)
	if absf(bal) > 1.0:
		_bail("Fell off the %s" % ("rail" if P.kind == "rail" else "ledge"))
		return
	if (_released & B_POP) and loading:
		loading = false
		var with_flick := flick_wait >= 0.0
		_leave_grind("pop", maxf(lerpf(2.3, 3.7, _load_power(load_t)), 2.9 if with_flick else 0.0), inp.x)
		if with_flick:
			_start_flip_at(flip_buf_x, flip_buf_y)
		return
	if _pressed & B_FLIP:
		_buffer_flick(inp)
		if loading and (_bits & B_POP):
			flick_wait = 0.0
			emit("flick_ready")
		else:
			_leave_grind("pop", 2.9, inp.x)
			_start_flip_at(flip_buf_x, flip_buf_y)
			return
	if flick_wait >= 0.0:
		flick_wait += dt
		if flick_wait >= FLICK_WAIT:
			loading = false
			_leave_grind("pop", maxf(lerpf(2.3, 3.7, _load_power(load_t)), 2.9), inp.x)
			_start_flip_at(flip_buf_x, flip_buf_y)


## The stick as a hand on the balance: not the one that chose the grind, until it has been let go of (or has been held for half a second).
func _hand(inp: SimInput) -> float:
	if bal_stick != 0.0:
		if absf(inp.x) > 0.3 and inp.x * bal_stick > 0.0 and grind_t < 0.5:
			return 0.0
		bal_stick = 0.0
	return inp.x


## The same in a manual: W or S that chose which one.
func _hand_y(inp: SimInput) -> float:
	if bal_stick != 0.0:
		if absf(inp.y) > 0.3 and inp.y * bal_stick > 0.0 and manual_t < 0.5:
			return 0.0
		bal_stick = 0.0
	return inp.y


## Anything in the way of the board or the body? True if that was the end of the grind.
func _grind_met(motion: Vector3, t: Vector3) -> bool:
	if motion.length_squared() < 1e-12:
		return false
	# the front of the board rides just above the edge it is on
	var nose := (DECK_UNDER if GRINDS[grind_type].slide else HANGER) + 0.085
	for i in 4:
		var f := 1.0
		match i:
			0:
				f = wq.sweep(pos + up * nose + t * 0.24, motion, 0.065)
			1:
				f = wq.sweep_capsule(pos + up * LEG_LO, pos + up * 1.25, motion, LEG_R)
			2:
				f = wq.sweep(pos + up * 0.80, motion, 0.17)
			3:
				f = wq.sweep(pos + up * 1.3, motion, 0.17)
		if f < 1.0 and wq.hit_n.dot(motion) < 0.0 and wq.hit_n.y < 0.5 and wq.hit_n.dot(t) < -0.3:
			var wn := wq.hit_n
			var g := wq.hit_group
			if grind_v > BAIL_V:
				var what := _word(g, i < 2)
				_bail(("Ran into %s" if i >= 2 else "Caught %s") % ("a ledge" if what == "the edge" else what), -wn)
			else:
				_leave_grind("blocked", 1.2, 0.0)
				var into := -vel.dot(wn)
				if into > 0.0:
					vel += wn * (into + 0.8)
				clipped = true
				clip_why = "Ran into %s" % _word(g, i < 2)
				_pred_age = 99
			return true
	return false


## The end of one piece is the beginning of the next where they meet and go on the same way: which one and which way along it; -1: none.
func _next_edge(end_s: float) -> Array:
	var e := edges.at(grind_poly, end_s)
	var at: Vector3 = e[0]
	var t: Vector3 = e[1] * grind_dir
	var best := -1
	var best_dir := 1
	var best_ang := deg_to_rad(38.0)
	for id in edges.near(at):
		var qi := edges.seg_poly[id]
		if qi == grind_poly or qi == best:
			continue
		var Q := edges.polys[qi]
		if Q.closed:
			continue
		for k in 2:
			var end: Vector3 = Q.pts[0] if k == 0 else Q.pts[-1]
			if end.distance_squared_to(at) > 0.0036:
				continue
			var t2 := (Q.pts[1] - Q.pts[0]) if k == 0 else (Q.pts[-2] - Q.pts[-1])
			var a := t2.angle_to(t)
			if a < best_ang:
				best = qi
				best_dir = 1 if k == 0 else -1
				best_ang = a
	return [best, best_dir, t]


func _carry_on(end_s: float, past: float) -> bool:
	var q := _next_edge(end_s)
	var best: int = q[0]
	if best < 0:
		return false
	var N := edges.polys[best]
	grind_poly = best
	grind_dir = q[1]
	grind_s = minf(past, N.length) if grind_dir > 0 else maxf(N.length - past, 0.0)
	var out := N.out_at(grind_s)
	if out != Vector3.ZERO:
		grind_side = 1 if out.dot((q[2] as Vector3).cross(Vector3.UP)) < 0.0 else -1
	surf = N.surf
	surf_group = N.group
	emit("grind_on", {"poly": best, "surf": N.surf, "kind": N.kind, "group": N.group})
	return true


## The edge he is on runs out level with the ground where he is going: at its end, or a board's half beyond it on the line it has, the ground on both sides is no
## further down than wheels hang, and does not rise towards him.
func _runs_out() -> bool:
	var P := edges.polys[grind_poly]
	if P.closed:
		return false
	var key := grind_poly * 2 + (1 if grind_dir > 0 else 0)
	if _outs.has(key):
		return _outs[key]
	var end_s := P.length if grind_dir > 0 else 0.0
	var e := edges.at(grind_poly, end_s)
	var t: Vector3 = (e[1] as Vector3).normalized() * grind_dir
	var r := t.cross(Vector3.UP)
	var is_out := false
	if r.length() > 0.5 and int(_next_edge(end_s)[0]) < 0:
		r = r.normalized()
		for i in 11:
			var x := -0.10 + 0.04 * i
			var level := 0
			for side: float in [-0.09, 0.09]:
				var p: Vector3 = (e[0] as Vector3) + t * x + r * side
				if wq.ray(p + Vector3.UP * 0.3, p - Vector3.UP * 0.3) and wq.hit_n.y > 0.5 and wq.hit_n.dot(t.slide(Vector3.UP).normalized()) > -0.12 and wq.hit_pos.y - p.y > -ON_WHEELS and wq.hit_pos.y - p.y < 0.05:
					level += 1
			if level == 2:
				is_out = true
				break
	_outs[key] = is_out
	return is_out


func _leave_grind(why: String, v_up: float, sidev: float) -> void:
	var flick := false
	if why == "end" and (loading and (_released & B_POP) or (_pressed & B_FLIP) or flick_wait >= 0.0):
		# let go on the very tick it ends
		why = "pop"
		flick = (_pressed & B_FLIP) != 0 or flick_wait >= 0.0
		if _pressed & B_FLIP:
			_buffer_flick(_in)
		v_up = maxf(lerpf(2.3, 3.7, _load_power(load_t)) if loading else 0.0, 2.9 if flick else 0.0)
		sidev = _in.x
		loading = false
	var P := edges.polys[grind_poly]
	var t := fwd
	var rgt := t.cross(Vector3.UP).normalized()
	var out := P.out_at(grind_s)
	emit("grind_end", {"why": why, "type": grind_type, "dur": grind_t, "len": grind_len, "poly": grind_poly, "surf": P.surf, "fs": grind_fs, "kind": P.kind, "group": P.group})
	last_poly = grind_poly
	last_t = time
	lock_cool = 0.45
	popped_off = why == "pop"
	# (LOCK still down: he means this edge, and goes up from it along it; the stick only says how he comes down)
	var again := popped_off and (_bits & B_LOCK) != 0
	bal_load += 0.5
	var slide: bool = GRINDS[grind_type].slide
	# wheels clear of the edge they were hanging beside, so the back truck does not "land" on it; the eye sees it eased
	var clear := up * ((DECK_UNDER if slide else HANGER) + 0.006)
	pos += clear
	snap_off -= clear
	var j := jump_of(v_up) if why == "pop" else Vector3(v_up, 0.0, 0.0)
	if why == "pop":
		pop_v = v_up
		pop_lean = 0.0
	vel = t * grind_v + Vector3.UP * j.x
	if again:
		pass
	elif absf(sidev) > 0.3:
		vel += rgt * sidev * 1.5
	elif why == "pop" or why == "slow":
		# off the side the skater is free to leave by
		var away := out if out != Vector3.ZERO else rgt * -grind_side
		vel += away * (0.55 if why == "pop" else 0.9)
	var keep_spin := 0.0
	state = S.AIR
	grind_poly = -1
	if why == "pop":
		emit("pop", {"pow": 0.5, "surf": surf, "v": v_up, "grind": true})
	_to_air("pop" if why == "pop" else "end", Vector3(j.y, j.z, 0.0))
	off_end = why == "end"
	out_up = v_up if why == "end" else 0.0
	if flick:
		_start_flip_at(flip_buf_x, flip_buf_y)


## Its end has only just gone by: the pop that was meant for it.
func _pop_off_end(v_up: float, sidev: float) -> void:
	var late := smoothstep(LATE_FREE, LATE_POP, air_t)
	v_up *= 1.0 - LATE_LOSS * late
	var j := jump_of(v_up)
	pop_v = v_up
	pop_lean = _lean_now()
	vel.y += j.x + G * air_t * (1.0 - late) - out_up      # (it is instead of the hop)
	out_up = 0.0
	if absf(sidev) > 0.3:
		vel += fwd.cross(Vector3.UP).normalized() * sidev * 1.5
	loading = false
	emit("pop", {"pow": 0.5 * (1.0 - late), "surf": surf, "v": v_up, "grind": true})
	_to_air("pop", Vector3(j.y, j.z, 0.0))
	pop_most = POP_V_MAX * (1.0 - LATE_LOSS * late)


# ---- wallride -----------------------------------------------------------------------------

func _start_wall(n: Vector3, at: Vector3, plant := false, reach := 0.14) -> bool:
	var wn := n.normalized()
	var v0 := body_vel()
	if legs_t >= 0.0 and legs_t < legs_T * 0.5 and v0.y > 0.0:
		# the wall takes the jump as it is: as high as the board would have come
		v0.y = sqrt(v0.y * v0.y + 2.0 * G * maxf(legs_A - legs(), 0.0))
	var into := maxf(-v0.dot(wn), 0.0)
	var tv := v0 - wn * v0.dot(wn)
	if plant:
		# what came in goes up, as much of it as legs turn; a fall is slowed by as much, not turned round
		tv.y = clampf(tv.y + (clampf(into * 0.35, 0.9, 2.1) if wall_rides == 0 else 0.0), -1.4, maxf(tv.y, 2.1))
	# there has to be a ride in it: wall ahead, nothing in the way, room above the ground
	var on := at + tv * (0.10 if plant else 0.16)
	if not wq.ray(on + wn * 0.4, on - wn * (0.5 if plant else maxf(0.3, reach + 0.05))) or wq.hit_n.angle_to(wn) > 0.45:
		return false
	if wq.ray(at + wn * 0.15, at + wn * 0.15 + Vector3.DOWN * 0.16):
		return false
	# the wheels have to be able to reach it: the side of the board, or its nose when he comes straight
	if not wq.ray(at + wn * 0.5, at - wn * (0.5 if plant else maxf(0.32, reach + 0.05))) or wq.hit_n.angle_to(wn) > 0.30:
		return false
	var foot := wq.hit_pos + wn * 0.002
	var fsurf := wq.hit_surf
	var fgroup := wq.hit_group
	if fsurf == BARK:
		return false
	if (at - foot).dot(wn) > (0.46 if plant else reach):
		return false
	var mid := pos + up * MID
	if wq.ray(mid, foot + wn * 0.05):
		return false
	# the face has to be as flat as the board where he is put: nothing of it, or of the next one, may stand in front of it (the facets of an arch lean in over one another)
	var along := (fwd if plant else tv).slide(wn)
	along = along.normalized() if along.length() > 0.2 else Vector3.ZERO
	var rise := Vector3.UP.slide(wn).normalized()
	for off: Vector3 in [rise * 0.26, rise * 0.13, rise * -0.10, along * AXLE, along * -AXLE]:
		var q := foot + off
		if wq.ray(q + wn * 0.30, q + wn * 0.03) and wq.hit_n.dot(wn) > -0.2:
			return false
	# ... and the way to it has to be free
	if wq.sweep(pos + up * 0.10, foot + wn * 0.10 - pos - up * 0.10, 0.05) < 1.0 and wq.hit_n.dot(wn) < 0.9:
		return false
	# a wall has an outside, and on it he lies across from it: there has to be room for him
	if wq.inner(foot + wn * 0.05, foot - wn * 0.05) or not _room_across(foot, wn):
		return false
	# ... and while he turns on to it
	for w: float in [0.15, 0.45, 0.75]:
		var u := _turn(up, wn, w)
		if wq.ray(foot + u * MID, foot + u * 1.40):
			return false
	for ball: Array in [[0.10, 0.07], [0.60, 0.20], [1.10, 0.16]]:
		if wq.sweep(foot + wn * float(ball[0]), tv * 0.20, ball[1]) < 1.0 and wq.hit_n.dot(wn) < 0.5 and wq.hit_n.dot(tv) < 0.0:
			return false
	var eye := pos + snap_off
	var vin := v0.dot(wn)
	wall_n = wn
	legs_t = -1.0
	wall_rides += 1
	vel = tv + Vector3.UP * (0.0 if plant or wall_rides > 1 else 0.6)
	wall_t = 0.0
	pop_wait = -1.0
	wall_plant = clampf(into * 0.45, 1.3, 2.6) if plant else 0.0
	state = S.WALL
	wall_hopped = false
	grab_id = ""
	flip_buf = false
	# a ride goes along the wall; in a plant the nose stays where it points
	if not plant and tv.slide(up).length() > 0.2:
		fwd = tv.slide(up).normalized()
	# wheels on the wall (as far off it as the board needs that still leans to it: its middle is a hand over them)
	pos = foot + wn * maxf(-up.dot(wn), 0.0) * 0.12
	surf = fsurf
	surf_group = fgroup
	snap_off = eye - pos
	snap_hl = 0.060
	# it goes on towards the wall as it came, but not into it
	snap_v = wn * clampf(vin, -maxf(0.0, snap_off.dot(wn)) * 2.0 * 0.69314718 / snap_hl, 0.0)
	loading = (_bits & B_POP) != 0
	load_t = 0.0
	emit("wall", {"speed": tv.length(), "group": surf_group, "spin": spin_total, "plant": plant})
	return true


## Room for a man across from a wall, his wheels at foot: nothing stands opposite that he would lie in.
func _room_across(foot: Vector3, wn: Vector3) -> bool:
	if wq.ray(foot + wn * MID, foot + wn * ACROSS):
		return false
	return wq.sweep(foot + wn * 0.40, wn * (ACROSS - 0.14 - 0.40), 0.14) >= 1.0 or wq.hit_n.dot(wn) > -0.35


func _tick_wall(inp: SimInput, dt: float) -> void:
	wall_t += dt
	var across := _turn(up, wall_n, 1.0 - exp(-dt / 0.05))
	if wq.ray(pos + across * MID, pos + across * 1.40):
		# it gets too narrow for him
		_leave_wall("blocked", 0.9, 0.3)
		_coast(dt)
		return
	up = across
	# (at speed the wall carries some of him)
	# (but he goes no higher up it than his jump has)
	vel.y -= G * (WALL_HEAVY if vel.y > 0.0 else lerpf(WALL_HEAVY, WALL_LIGHT, clampf((Vector2(vel.x, vel.z).length() - 2.5) / 2.5, 0.0, 1.0))) * dt
	vel -= vel.normalized() * 0.5 * dt
	var vt := vel - wall_n * vel.dot(wall_n)
	vel = vt
	if wall_plant > 0.0:
		fwd = fwd.slide(up).normalized()
		if wall_t > 0.09 and (vel.y < 0.15 and not loading or vel.y < -0.8):
			# as high as it goes: off it, backwards
			_leave_wall("plant", wall_plant, 0.5)
			return
	elif vt.length() > 0.3:
		fwd = vt.normalized().slide(up).normalized()
	var np := pos + vel * dt
	# still wall under the wheels?
	if not wq.ray(np + wall_n * 0.3, np - wall_n * 0.12):
		_leave_wall("end", 0.4, 0.2)
		_coast(dt)
		return
	if wq.hit_n.angle_to(wall_n) > 0.45 or wq.hit_surf == BARK:
		_leave_wall("end", 0.6, 0.2)
		_coast(dt)
		return
	var step := (wq.hit_pos - np).dot(wall_n)
	if absf(step) > 0.03:
		# a pilaster or a recess: the wheels do not jump to it
		_leave_wall("blocked" if step > 0.0 else "end", 1.2 if step > 0.0 else 0.6, 0.2)
		_coast(dt)
		return
	var on := wq.hit_pos
	var nn := wq.hit_n
	# a pier coming: off the wall and round it while there is time
	for ball: Array in [[0.10, 0.07, 0.16], [0.60, 0.20, 0.0], [1.10, 0.16, 0.0]]:
		var f := wq.sweep(pos + wall_n * float(ball[0]), vel * maxf(dt, float(ball[2])), ball[1])
		if f < 1.0 and wq.hit_n.dot(wall_n) < 0.5 and wq.hit_n.dot(vel) < 0.0:
			# (the ground his wheels come down to is none; but whatever lies under his body is)
			if wq.hit_n.y >= 0.8 and float(ball[2]) > 0.0:
				continue
			_leave_wall("ground" if wq.hit_n.y >= 0.8 else "blocked", 0.8 if wq.hit_n.y >= 0.8 else 1.4, 0.4 if wq.hit_n.y >= 0.8 else 0.3)
			_coast(dt)
			return
	wall_n = nn
	pos = on + nn * 0.002
	if _pressed & B_POP:
		loading = true
		load_t = 0.0
	if loading:
		load_t += dt
	if (_released & B_POP) and loading:
		loading = false
		_leave_wall("pop", 2.2, _wall_pop())
		return
	if _pressed & B_FLIP:
		_leave_wall("pop", 2.2, _wall_pop())
		_start_flip(inp)
		return
	if wall_t > 1.1 or vel.y < -3.4 or not (_bits & B_LOCK) and wall_t > 0.25:
		_leave_wall("end", 1.0, 0.3)
		return
	# ground coming
	if wq.ray(pos + wall_n * 0.15, pos + wall_n * 0.15 + Vector3.DOWN * 0.18):
		_leave_wall("ground", 0.8, 0.4)


## What a pop off a wall gives up: as much as legs give that have had the wall under them for a while, once until he has been down again. (In a corner he has the next wall at once: each pop on top
## of the one before, and over the border in the end.)
func _wall_pop() -> float:
	if wall_popped:
		return 0.0
	wall_popped = true
	return WALL_POP * minf(wall_t / WALL_POP_T, 1.0)


func _leave_wall(why: String, out: float, v_up: float) -> void:
	if why != "pop" and wall_rides > 1:
		v_up = 0.0
	emit("wall_end", {"why": why, "dur": wall_t})
	vel += wall_n * out + Vector3.UP * v_up
	var h := Vector3(vel.x, 0, vel.z)
	pos += wall_n * 0.05
	_ease(-wall_n * 0.05)
	var was := up
	var to := _turn(up, Vector3.UP, 0.3)
	if not wq.ray(pos + to * MID, pos + to * 1.46) or wq.ray(pos + up * MID, pos + up * 1.46):
		up = to
	if wall_plant > 0.0:
		# the way he came up: the nose stays where it is, he rolls away backwards
		fwd = (_arc(was, up) * fwd).slide(up).normalized()
	else:
		fwd = (h.normalized() if h.length() > 0.2 else fwd).slide(up).normalized()
	wall_plant = 0.0
	if why == "pop":
		emit("pop", {"pow": 0.5, "surf": surf, "v": v_up, "wall": true})
	_to_air("wall")


# ---- bail -------------------------------------------------------------------------------

func _bail(why: String, into := Vector3.ZERO) -> void:
	if state == S.BAIL:
		return
	if grind_poly >= 0:
		emit("grind_end", {"why": "bail", "type": grind_type, "dur": grind_t, "len": grind_len, "poly": grind_poly})
		grind_poly = -1
	_legs_off()
	state = S.BAIL
	hurried = -1.0
	tapped = 0
	lies_still = false
	bail_t = 0.0
	bail_why = why
	bail_vel = vel
	respawn_ready = false
	grounded = false
	_clear_ground()
	push_t = -1.0
	flip_id = ""
	flip_buf = false
	grab_id = ""
	pop_wait = -1.0
	bal_load = 0.0
	steps = 0
	step_t = -9.0
	if into != Vector3.ZERO:
		var h := -into
		h.y = maxf(h.y, 0.0)
		vel = vel - into * vel.dot(into) * 1.15
	fell_again = pos.distance_to(fell_at) < 4.0 and time - fell_t < 14.0
	fell_at = pos
	fell_t = time
	_nears.clear()
	_behind_him = {}
	var from := _fall_from()
	bail_off = from - pos
	emit("bail", {"why": why, "vel": bail_vel, "into": into})


func _tick_bail(inp: SimInput, dt: float) -> void:
	bail_t += dt
	# the body is a ragdoll on screen; the simulation keeps a simple sliding point for the camera
	vel.y -= G * dt
	if not water.is_empty() and not in_water(pos).is_empty():
		vel *= exp(-dt * 4.0)
		vel.y += (G + 1.5) * dt
	var left := vel * dt
	var c := pos + bail_off
	var drag := false
	for i in 4:
		var f := wq.sweep(c, left, bail_r)
		if f >= 1.0:
			c += left
			break
		# up to it (a hair short of it: a ball that touches sees nothing), and what is left of the way goes along it
		var n := wq.hit_n
		c += left * maxf(0.0, f - 0.01) + n * 0.002
		var vn := vel.dot(n)
		if vn < 0.0:
			vel -= n * vn * 1.1
		drag = drag or n.y > 0.5
		left *= 1.0 - f
		left -= n * minf(left.dot(n), 0.0)
		if left.length_squared() < 1e-10:
			break
	if drag:
		_drag_down(dt)
	c = _out_of(c, 0.025, true)
	var floor_y := -INF
	if not _under_him(c) and _under_him(pos + bail_off):
		# (there the place ends: over the back of its highest walls there is nothing to come down on, and he does not go there)
		c = pos + bail_off
		vel.x = 0.0
		vel.z = 0.0
	if wq.ray(c, c - Vector3.UP * (FALL_UP + 0.01)) and wq.hit_n.y > 0.5:
		# on the floor: the ball is held a little over it, so that it meets only what stands in its way
		floor_y = wq.hit_pos.y
		var lift := floor_y + FALL_UP - c.y
		c.y += lift
		bail_off.y += lift
		vel.y = maxf(vel.y, 0.0)
		_drag_down(dt)
	# (the place that is told comes under the ball by and by: it never jumps, and is never under the floor)
	bail_off = bail_off.move_toward(Vector3.UP * FALL_UP, 1.2 * dt)
	pos = c - bail_off
	if pos.y < floor_y:
		pos.y = floor_y
		bail_off.y = FALL_UP
	if bail_t > 0.55:
		respawn_ready = true
	var over := (is_up or bail_t > WAIT_T) if waits else bail_t > DOWN_T
	var tap := (_pressed & B_POP) != 0
	var asked := respawn_ready and tap
	if waits:
		# (a tap counts from the first moment: "the first of my taps was not counted when I pressed early", the player of round 3. Two, and he is on his board as
		# soon as anybody can be)
		if tap and not taped and bail_t >= TAP_FROM:
			tapped += 1
		asked = false
		if not stay_down and tapped > 0 and hurried < 0.0 and (water.is_empty() or in_water(pos).is_empty()):
			hurried = bail_t
		elif respawn_ready and not taped:
			asked = tapped >= 2 or tapped == 1 and hurried < 0.0
	if stay_down:
		return
	if asked or over:
		respawn()


## Is there anything under `p` to come down on, as far down as the place goes?
func _under_him(p: Vector3) -> bool:
	return wq.ray(p, p - Vector3.UP * 80.0)


## Where the ball of a fall begins: a body's thickness off what he was on, and clear of what there is around it. (From the wheels straight
## up it began IN anything steep, and a ball whose middle lies on a face can come out on either side of it: he fell through.)
func _fall_from() -> Vector3:
	var u := up if up.length_squared() > 0.5 else Vector3.UP
	var from := pos + u * 0.04
	var c := pos + u * FALL_UP
	if wq.ray(from, c):
		var hit := wq.hit_pos
		if (hit - pos).dot(u) < 0.15 and not wq.ray(hit + u * 0.02, hit + u * FALL_UP):
			# (the ground itself: his wheels were a little under it; or a wall his wheels have gone into in the tick he meets it in: the fall
			# begins before it)
			c = hit + u * FALL_UP
			pos = hit
		else:
			c = from.lerp(hit, 0.9)
	var out := c
	for r: float in [FALL_R, 0.18, 0.12]:
		bail_r = r
		out = _out_of(c, 0.6, false)
		if not wq.touch(out, r - 0.01):
			break
	return out


## `c` moved out of whatever the ball there is in, by no more than `most`; `stop` takes off the speed that went into it.
func _out_of(c: Vector3, most: float, stop: bool) -> Vector3:
	var left := most
	for i in 4:
		if left <= 0.0 or not wq.touch(c, bail_r):
			break
		var n := wq.hit_n
		var push := minf(bail_r - (c - wq.hit_pos).length(), left)
		if push < 0.002:
			break
		if stop and vel.dot(n) < 0.0:
			vel -= n * vel.dot(n)
		var to := c + n * push
		if wq.ray(c, to + n * 0.02):
			# (nothing is gone through to get out of something else)
			break
		c = to
		left -= push
	return c


func _drag_down(dt: float) -> void:
	var sp := vel.length()
	if sp > 0.0:
		vel -= vel / sp * minf(sp, 7.5 * dt)


func in_water(p: Vector3) -> Dictionary:
	for w: Dictionary in water:
		if p.y < float(w.level) - 0.05 and p.x > w.min[0] and p.x < w.max[0] and p.z > w.min[1] and p.z < w.max[1]:
			return w
	return {}


## How far he could roll from `p` along `d` before meeting a wall, a ledge, a drop or water (m, up to `far`).
func _room(p: Vector3, d: Vector3, far: float) -> float:
	const STEP := 0.5
	var q := p
	var got := 0.0
	var down := 0
	while got < far:
		var n := q + d * STEP
		# (a kerb is in the way too, for somebody who has just got up)
		if wq.ray(q + Vector3.UP * 0.04, n + Vector3.UP * 0.04) and wq.hit_n.y < WALL_N:
			return got
		if wq.sweep(q + Vector3.UP * 0.52, d * STEP, 0.30) < 1.0 and wq.hit_n.y < WALL_N:
			return got
		if not wq.ray(n + Vector3.UP * 0.75, n - Vector3.UP * 1.1) or wq.hit_n.y < 0.5:
			return got
		n.y = wq.hit_pos.y
		if n.y - q.y > 0.20 or not in_water(n).is_empty():
			return got
		# down and down again, from level to level: a flight of stairs
		down = down + 1 if q.y - n.y > 0.07 and wq.hit_n.y > 0.985 else 0
		if down >= 2:
			return maxf(0.0, got - STEP)
		q = n
		got += STEP
	return far


## Where he goes on after a fall, and which way: the last place he rolled safely, with room in front of him.
## The second fall in one place: more room, and an older place if need be. (Worked out a piece at a time, as _near_spot() is.)
func _get_back(most := 1 << 40) -> Dictionary:
	var key := [fell_t, fell_again, time - bail_t]
	if _behind_him.is_empty() or _behind_him.key != key:
		_behind_him = {"key": key, "i": _safe.size() - 1, "a": 0, "best": {}, "room": -1.0, "tried": 0, "done": false}
	var m := _behind_him
	var until := wq.queries + most
	var want := 3.2 if fell_again else 1.6        # seconds of clear run
	const WAYS: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]
	while not m.done:
		var i: int = m.i
		if i < 0:
			m.done = true
			break
		var q: Dictionary = _safe[i]
		if int(m.a) == 0:
			if time - bail_t - float(q.t) < 0.9 and i > 0:
				m.i = i - 1
				continue
			m.tried = int(m.tried) + 1
			if int(m.tried) > 8:
				m.done = true
				break
		if wq.queries >= until:
			break
		var a: float = WAYS[int(m.a)]
		m.a = int(m.a) + 1
		if int(m.a) >= WAYS.size() or absf(WAYS[int(m.a)]) > 1.1 and int(m.tried) < 3 and not fell_again:
			m.a = 0
			m.i = i - 1
		var v := clampf(q.speed, 3.5, 6.0)
		var d: Vector3 = (q.fwd as Vector3).rotated(q.up, a)
		var room := _room(q.pos, d, v * want + 1.0)
		if room >= v * want:
			m.best = {"pos": q.pos, "up": q.up, "fwd": d, "speed": v, "switched": q.switched}
			m.done = true
		elif room > float(m.room):
			m.room = room
			m.best = {"pos": q.pos, "up": q.up, "fwd": d, "speed": clampf(room / want, 2.0, v), "switched": q.switched}
	return m.best


## As near to where he lies as there is room to stand and ride, the way he was going if that is free. That looks at a thousand places (14 ms in one
## tick at a cluttered spot): what has been worked out for the same place and the same look is remembered, and who is soon up has it worked out ahead,
## `most` more questions at a time (it is the same whether it was or not).
func _near_spot(most := 1 << 40) -> Dictionary:
	var key := [pos, lies_dir, bail_vel, fwd, fell_again, switched, fell_t, lies_still]
	_near = {}
	for m: Dictionary in _nears:
		if m.key == key:
			_near = m
	if _near.is_empty():
		_near = {"key": key, "k": 0, "best": {}, "cost": 99.0, "done": false}
		_nears.append(_near)
		if _nears.size() > 24:
			_nears.pop_front()
	var m := _near
	if m.done:
		return m.best
	if not in_water(pos).is_empty():
		m.done = true
		return {}
	var go := Vector3(bail_vel.x, 0, bail_vel.z)
	go = go.normalized() if go.length() > 0.6 else Vector3(fwd.x, 0, fwd.z).normalized()
	# (he is up and looks that way)
	var faces := lies_dir != Vector3.ZERO
	if faces:
		# (on a board his chest looks across it, some way to the front: so he looks the same way before and after)
		go = lies_dir.rotated(Vector3.UP, CHEST_OFF if left_foot_front() else -CHEST_OFF)
	if go.length() < 0.5:
		m.done = true
		return {}
	var want := BACK_V * (2.2 if fell_again else 1.3) + 0.6
	var until := wq.queries + most
	const ROUND: Array[float] = [0.0, 0.6, 1.2, 1.9, 2.7, 3.6]
	# (the first where he lies, then eight round it at each distance)
	while not m.done and wq.queries < until:
		var k: int = m.k
		var ri := 0 if k == 0 else (k - 1) / 8 + 1
		if ri >= ROUND.size():
			m.done = true
			break
		var r := ROUND[ri]
		var i := 0 if k == 0 else (k - 1) % 8
		m.k = k + 1
		var q := pos + go.rotated(Vector3.UP, TAU * i / 8.0) * r
		if _stand_at(q):
			var p := wq.hit_pos
			# (who is put there must have been able to come there: "no way there", the prover's run 116 of round 3)
			if lies_still and r > 0.0 and not _head_way(pos, p):
				continue
			for a: float in ([0.0, 0.22, -0.22, 0.45, -0.45, 0.9, -0.9, 1.5, -1.5, 2.2, -2.2, PI] if faces else [0.0, 0.45, -0.45, 0.9, -0.9, 1.5, -1.5, 2.2, -2.2, PI]):
				var c := r * 0.7 + absf(a) * 0.8
				if c >= float(m.cost):
					continue
				var d := go.rotated(Vector3.UP, a)
				if _room(p, d, want) < want:
					continue
				if faces or lies_still:
					# (nor at steps or a wall a little further on, if there is another way; who stands there looks along open ground, as far as he need not be turned
					# round for it: his chest by 45 degrees)
					c += (0.6 if not lies_still else 1.2 if faces and absf(a) < 0.79 else 1.8) * (1.0 - _room(p, d, BACK_FAR) / BACK_FAR)
					if c >= float(m.cost):
						continue
				m.cost = c
				m.best = {"pos": p, "up": Vector3.UP, "fwd": d, "speed": BACK_V, "switched": switched}
		# (further out it only costs more)
		if (k == 0 or i == 7) and float(m.cost) < r * 0.7 + 0.5:
			m.done = true
	return m.best if m.done else {}


## Can somebody get from a to b, both on the ground: is there room for a head at the height of his knees, his hips or his shoulders? (Who lies nearer to something than
## a head is thick begins beside it.)
func _head_way(a: Vector3, b: Vector3) -> bool:
	for h: float in [0.5, 0.95, 1.4]:
		var c := a + Vector3.UP * h
		for k in 4:
			if not wq.touch(c, 0.14):
				break
			var off := c - wq.hit_pos
			if off.length() < 0.0001:
				break
			var to := c + off.normalized() * (0.142 - off.length())
			if wq.ray(a + Vector3.UP * h, to):
				break
			c = to
		if not wq.touch(c, 0.14) and wq.sweep(c, b + Vector3.UP * h - c, 0.14) > 0.995:
			return true
	return false


## He is soon up: where he will roll on is worked out ahead, if he stays where he says he is (at most so many questions now).
func back_ahead(most: int) -> void:
	if state != S.BAIL:
		return
	var was := pos
	if waits and lies_at.is_finite():
		pos = lies_at
	var had := wq.queries
	var s := _near_spot(most)
	if _near.done and s.is_empty() and wq.queries - had < most:
		_get_back(most - (wq.queries - had))
	pos = was


## Where he would roll on, and which way, if he lay at `at` and looked like that (tells, changes nothing).
func spot_if(at: Vector3, faces: Vector3) -> Dictionary:
	var was := [pos, lies_dir]
	pos = at
	lies_dir = faces
	var s := _near_spot()
	pos = was[0]
	lies_dir = was[1]
	return s


## Level ground for a board and room for a body at q, with nothing between it and where he lies. Leaves the ground in wq.hit_pos.
func _stand_at(q: Vector3) -> bool:
	if not wq.ray(q + Vector3.UP * 0.9, q - Vector3.UP * 0.9) or wq.hit_n.y < 0.985:
		return false
	var p := wq.hit_pos
	if not in_water(p).is_empty() or absf(p.y - pos.y) > 0.75:
		return false
	for k in 4:
		var e := p + Vector3(0.34, 0, 0).rotated(Vector3.UP, k * PI * 0.5 + 0.4)
		if not wq.ray(e + Vector3.UP * 0.5, e - Vector3.UP * 0.3) or absf(wq.hit_pos.y - p.y) > 0.03:
			return false
	if wq.touch_capsule(p + Vector3.UP * 0.34, p + Vector3.UP * 1.45, 0.26):
		return false
	var m := pos + Vector3.UP * 0.40
	for h: float in [0.40, 1.0]:
		if q != pos and (wq.ray(m, p + Vector3.UP * h) or wq.ray(p + Vector3.UP * h, m)):
			return false
	wq.hit_pos = p
	wq.hit_n = Vector3.UP
	return true


var _near := {}                  # what _near_spot() is at, and the last few it was asked for
var _nears: Array[Dictionary] = []
var _behind_him := {}            # ... and _get_back()


func respawn() -> void:
	hurried = -1.0
	if waits and lies_at.is_finite():
		pos = lies_at
	lies_at = Vector3.INF
	is_up = false
	tapped = 0
	var still_ := waits and lies_still
	var s := _near_spot()
	lies_still = false
	var looks := lies_dir.rotated(Vector3.UP, CHEST_OFF if left_foot_front() else -CHEST_OFF)
	lies_dir = Vector3.ZERO
	var far := s.is_empty()
	if far:
		s = _get_back()
		if s.is_empty() and not in_water(pos).is_empty() and in_water(_began.get("pos", pos)).is_empty():
			s = _began                # (in the river before he has ridden anywhere: where he began, not into the river again)
	var t := time
	var sw := switched
	if s.is_empty():
		vel = Vector3.ZERO
		up = Vector3.UP
		if wq.ray(pos + Vector3.UP * 0.30, pos - Vector3.UP * 4.0) and wq.hit_n.y > 0.5:
			pos = wq.hit_pos
			up = wq.hit_n
		# (the way he looks, if he stands)
		fwd = (looks if looks != Vector3.ZERO else fwd).slide(up)
		fwd = fwd.normalized() if fwd.length() > 0.1 else up.cross(Vector3.RIGHT).normalized()
	else:
		pos = s.pos
		up = s.up
		fwd = s.fwd
		vel = fwd * float(s.speed)
		sw = s.switched
	_clear_ground()
	_clear_air()
	_blocked_t = 0.0
	stumble_t = 0.0
	state = S.RIDE
	switched = sw
	board_rev = false
	grounded = true
	_contact_prev = true
	coyote = 0.0
	since_land = 0.5
	snap_off = Vector3.ZERO
	snap_v = Vector3.ZERO
	lock_cool = 0.0
	last_poly = -1
	popped_off = false
	bal_load = 0.0
	time = t
	if still_:
		# he stands, and nothing moves him until he pushes ("put back rolling at walls", the player of round 3), and looks along the ground that is open
		vel = Vector3.ZERO
		if far and up.y > 0.9:
			var f0 := fwd
			var most := _room(pos, f0, BACK_FAR)
			for k in ([1, 11, 2, 10, 3, 9, 4, 8, 5, 7, 6] if most < 3.6 else []):
				var d := f0.rotated(up, TAU * k / 12.0)
				var room := _room(pos, d, BACK_FAR)
				if room > most + 0.6:
					most = room
					fwd = d
		stand_keep = up.y <= STAND_UP
		stands = not stand_keep
		stand_t = 0.0
		stand_p = pos
		stand_q = Vector3.INF
		stand_stop = 0
		if stands:
			emit("stand")
	while _safe.size() > 0 and float(_safe[-1].t) > time - bail_t - 0.9 and _safe.size() > 1:
		_safe.pop_back()
	emit("respawn", {"far": far})


func _remember_safe() -> void:
	if state != S.RIDE or time < _safe_next or not grounded or up.y < 0.97 or vel.length() < 2.0 or manual != 0 or slide_dir != 0:
		return
	_safe_next = time + 0.25
	# clear run ahead
	if wq.sweep(pos + up * 0.5, fwd * 3.0, 0.3) < 1.0:
		return
	_safe.append({"t": time, "pos": pos, "up": up, "fwd": fwd, "speed": vel.length(), "switched": switched})
	if _safe.size() > 24:
		_safe.pop_front()


# ---- snapshots (line search, replays) -----------------------------------------------------

const SNAP := ["state", "time", "ticks", "pos", "vel", "up", "fwd", "switched", "surf", "surf_group", "grounded", "loading", "load_t", "pop_wait", "pop_early", "pop_pow", "pop_late", "late_t", "pop_nose", "coyote", "off_t", "legs_t", "legs_T", "legs_A", "legs_mix", "rest_y", "rest_t", "since_land", "land_quality", "land_impact", "push_t", "push_down", "push_on", "push_hard", "push_len", "push_rest", "foot_t", "man_want", "braking", "steer", "lat_acc", "curve_acc", "pump_left", "pump_y", "pump_gain", "sep", "sep_v", "manual", "manual_t", "bal", "bal_v", "bal_stick", "bal_load", "slide_dir", "slide_t", "slide_yaw", "slide_over", "reverting", "deck_turns", "air_t", "takeoff_pos", "takeoff_up", "takeoff_vel", "roll_vel", "takeoff_kind", "apex_y", "spin_v", "spin_total", "spin_hold", "air_steer", "face_v", "stick_done", "auto_turn", "auto_turn_dir", "to_fakie", "land_t", "land_pos", "land_n", "land_known", "_pred_age", "vert_air", "orient_w", "flip_id", "flip_phase", "flip_cycles", "flip_held", "flip_rel_t", "flip_caught_t", "flip_roll", "flip_yaw", "board_rev", "grab_id", "grab_t", "grab_out", "grab_wait", "grab_buf_t", "grab_buf", "grab_hold", "flown", "tricks_this_air", "grind_poly", "grind_s", "grind_dir", "grind_v", "grind_type", "grind_side", "grind_fs", "grind_t", "grind_len", "grind_lie", "slide_stick", "kink_t", "out_up", "stall", "stall_q0", "stall_q1", "flip_rate", "flip_buf", "flip_buf_t", "flip_keep", "flip_buf_x", "flip_buf_y", "off_end", "flick_wait", "lock_rel_t", "lock_air", "lock_first", "lock_man", "left_pos", "man_slide", "nose_arm", "held_off", "snap_off", "snap_v", "lock_cool", "last_poly", "last_t", "popped_off", "pop_lean", "aim_dv", "aim_t", "aim_poly", "aim_own", "aim_total", "aim_in", "aim_vy", "pop_v", "pop_most", "turn_rel", "wall_n", "wall_t", "wall_plant", "touch_n", "touch_t", "touch_v", "wall_aim", "wall_gave", "stumble_t", "steps", "step_t", "step_y", "shoved", "shove_v", "shove_dv", "brush_t", "shoved_flat", "clipped", "clip_why", "rough", "stick_kept", "turn_spin", "wind_t", "wound", "spin_wound", "fwd_press", "fwd_lips", "fwd_lip_at", "_fwd_was", "lip_h", "lip_poly", "lip_high", "drop_t", "drop_c", "drop_d", "drop_u", "drop_f", "drop_v", "drop_k", "bail_t", "bail_why", "bail_vel", "bail_off", "bail_r", "respawn_ready", "tapped", "lies_still", "fell_at", "fell_t", "fell_again", "_prev_bits", "_safe_next", "_contact_prev", "_blocked_t", "blocked_turn", "side_n", "side_t", "bump_t", "head", "wedge_t", "lifts", "knees_t", "knees_dv", "knees_dy", "hold_t", "hold_v", "hold_y", "hold_n", "let_go_n", "hung_at", "hung_side", "_taken", "snap_hl", "scrub", "land_more", "scrub_v", "stands", "stand_t", "stand_turn", "stand_keep", "stand_p", "stand_q", "stand_f", "stand_left", "stand_stop", "wall_hopped", "wall_hop_t", "wall_rides", "wall_popped"]


func save() -> Array:
	var out: Array = [rng.state, _safe.duplicate()]
	for k in SNAP:
		out.append(get(k))
	return out


func restore(s: Array) -> void:
	_nears.clear()
	_behind_him = {}
	rng.state = s[0]
	_safe = s[1].duplicate()
	for i in SNAP.size():
		set(SNAP[i], s[i + 2])
	events.clear()
