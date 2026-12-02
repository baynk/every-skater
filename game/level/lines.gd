extends RefCounted
## The lines of design/level.md, step by step, for smoke.gd. Plan coordinates: x east, y north, z up.
##
## start: [x, y, dx, dy, (height the search for ground starts from)], speed
## go:     roll to a point                  {to, v (7.4 = push hard), z (height there), slack}
## grind:  ollie and lock on                {to: where the edge begins, on: obstacle, min: metres, v}
## manual: ollie onto a pad and balance     {to, on, len}
## ollie:  ollie at a point                 {to, land: obstacle or "ground"}
## drop:   roll off without popping         {to, land, glue: true if it may stay on the ground; then nothing has to be landed}
## vert:   up a wall at a point and back    {to, land}
## over:   up and over the lip              {to, rise}
## out:    up a bank and an ollie out at the top  {to, rise, try: [{at: share of the rise}]}
## wall:   pop at a wall and ride it        {to, wall: obstacle, on: the ledge to come down on with LOCK, try: [{early, load, off: seconds on it before a push}]}
## hold:   nothing but forward              {secs, fly}
## fly: a flight there must have been       {air, height, dist, drop: at least; impact: at most; vert, off}
## early: how far before the point to pop (m), load: how long the button is held (s); every mixture is tried in turn

const C := 0.4          # channel floor

static func all() -> Array:
	return [
		{"name": "Headworks: planter, weighbridge, planter, basin", "start": [-34.0, 36.46, 1, 0], "speed": 5.5, "steps": [
			{"do": "grind", "name": "Planter One", "to": [-28.5, 36.46], "on": "Planter One", "min": 2.0},
			{"do": "go", "to": [-19.5, 37.0], "v": 7.4},
			{"do": "manual", "name": "Weighbridge", "to": [-14.5, 36.6], "on": "The Weighbridge", "len": 3.2, "min": 2.0},
			{"do": "go", "to": [-6.0, 35.1], "v": 7.4},
			{"do": "grind", "name": "Planter Two", "to": [-2.5, 35.1], "on": "Planter Two", "min": 2.0, "v": 7.4},
			{"do": "go", "to": [8.0, 35.9], "v": 6.0},
			{"do": "go", "name": "into the basin", "to": [17.0, 35.9], "z": 2.4},
		]},
		{"name": "Water: sill, forward only from the first start", "start": [-33.9863, 36.9593, 1, 0], "speed": 4.6, "steps": [
			{"do": "hold", "name": "an air out of the sill", "secs": 13.0, "fly": {"off": "Basin East Wall", "vert": true, "air": 1.3, "height": 1.6, "impact": 8.5}},
		]},
		{"name": "Water: the first minute, forward only", "start": [-33.9863, 36.9593, 1, 0], "speed": 4.6, "steps": [
			{"do": "hold", "name": "sixty seconds and no button", "secs": 60.0, "whole": true, "fly": {"off": "Screens Quarter", "vert": true, "air": 0.8, "impact": 8.5}},
		]},
		{"name": "Basin: the slip, rolled", "start": [-1.0, 36.4, 1, 0], "speed": 6.5, "steps": [
			{"do": "go", "to": [6.5, 36.4], "v": 7.4, "z": 5.0},
			{"do": "go", "name": "down it", "to": [16.4, 36.4], "z": 2.4, "min_v": 9.3, "no_air": true},
			{"do": "go", "name": "over the floor", "to": [30.0, 36.4], "z": 2.4, "min_v": 8.5},
		]},
		{"name": "Basin: rim ollie off the slip", "start": [-3.0, 36.4, 1, 0], "speed": 6.8, "steps": [
			{"do": "ollie", "name": "off the rim", "to": [7.6, 36.4], "land": "ground|The Slip", "v": 7.4, "early": [0.1, 0.3, 0.0], "load": [0.42], "fly": {"air": 0.95, "dist": 6.5, "drop": 2.3, "impact": 9.5}},
			{"do": "go", "name": "over the floor", "to": [28.0, 36.4], "z": 2.4, "slack": 2.0},
		]},
		{"name": "Plaza: guide wall", "start": [-15.5, 37.85, 1, 0], "speed": 6.5, "steps": [
			{"do": "grind", "name": "Guide Wall and the stairs' wall", "to": [-7.6, 37.85], "on": "Guide Wall|Basin Hubba South", "min": 8.0, "min_t": 3.0, "v": 6.5, "early": [0.4, 0.8, 1.3, 0.1, -0.4, -0.9], "load": [0.25, 0.42, 0.12]},
			{"do": "go", "name": "over the floor", "to": [24.0, 37.4], "z": 2.4, "slack": 3.0},
		]},
		{"name": "Plaza: rack wall, rake kerb", "start": [-34.0, 36.95, 0.951, 0.309], "speed": 6.0, "steps": [
			{"do": "wall", "name": "on the wall, off it and on to the kerb", "to": [-26.0, 39.55], "wall": "Rack Wall", "on": "Rake Kerb", "v": 7.4, "min": 2.0, "try": [
				{"early": 1.6, "load": 0.3, "off": 0.40}, {"early": 1.6, "load": 0.3, "off": 0.50}, {"early": 1.6, "load": 0.3, "off": 0.30}, {"early": 1.2, "load": 0.3, "off": 0.40}, {"early": 1.2, "load": 0.3, "off": 0.50},
				{"early": 2.0, "load": 0.3, "off": 0.40}, {"early": 2.0, "load": 0.3, "off": 0.50}, {"early": 2.4, "load": 0.3, "off": 0.40}, {"early": 0.8, "load": 0.3, "off": 0.40}, {"early": 0.8, "load": 0.3, "off": 0.50}]},
		]},
		{"name": "Water: basin, penstock, pit, portal, terrace, draft bank, channel", "start": [17.0, 42.5, 0, -1], "speed": 5.0, "steps": [
			{"do": "go", "name": "west mouth", "to": [17.0, 29.0], "v": 7.4, "z": 2.4},
			{"do": "go", "name": "through the penstock", "to": [17.0, 19.0], "v": 7.4, "z": 2.6},
			{"do": "go", "name": "down the race into Pit One", "to": [17.0, 12.4], "z": 1.05, "min_v": 8.0},
			{"do": "drop", "name": "out by the spout, rolling or flying", "to": [17.0, 3.6], "land": "ground|Pit One Spout|Hall South Wall", "glue": true, "min_v": 4.7},   # 6.3 m/s up a 38 degree lip leaves 4.9 along the floor
			{"do": "go", "name": "portal", "to": [17.0, -4.5], "z": 2.6},
			{"do": "go", "name": "over the terrace", "to": [17.0, -9.6], "z": 2.6, "min_v": 4.5},   # enough for the draft bank, which adds 2
			{"do": "go", "name": "draft bank", "to": [17.0, -16.5], "z": C},
			{"do": "go", "name": "channel", "to": [17.0, -22.0], "z": C, "min_v": 7.0},
		]},
		{"name": "Water: ollie out of the spout", "start": [17.0, 25.0, 0, -1, 3.5], "speed": 7.0, "steps": [
			{"do": "go", "name": "down the race into Pit One", "to": [17.0, 10.5], "v": 7.4, "z": 1.05},
			{"do": "ollie", "name": "off the spout", "to": [17.0, 4.3], "land": "ground", "early": [0.1, 0.3, 0.5], "load": [0.25, 0.42, 0.12]},
			{"do": "go", "name": "portal", "to": [17.0, -4.5], "z": 2.6},
		]},
		{"name": "Water under: basin, east penstock, deep pit, draft trench, undercroft, channel", "start": [29.0, 36.5, 0, -1], "speed": 6.0, "steps": [
			{"do": "go", "name": "east mouth", "to": [29.0, 28.5], "v": 7.4, "z": 2.4},
			{"do": "go", "name": "through the penstock", "to": [29.0, 19.0], "v": 7.4, "z": 2.6},
			{"do": "go", "name": "to the pit", "to": [29.0, 14.6], "v": 7.4},
			{"do": "drop", "name": "into Pit Two", "to": [29.0, 11.0], "land": "Pit Two"},
			{"do": "go", "name": "down the trench", "to": [29.0, 0.0], "z": -0.6},
			{"do": "go", "name": "undercroft", "to": [28.4, -6.2], "z": -0.6, "v": 6.0},
			{"do": "go", "name": "out through the arch", "to": [23.0, -9.8], "z": -0.6, "v": 6.0, "slack": 3.0},
			{"do": "go", "name": "channel", "to": [22.4, -16.5], "z": C, "v": 7.4, "slack": 3.0},
		]},
		{"name": "Double set: handrail, landing, eight, mosaic, bank, channel", "start": [-19.3, 33.0, 0, -1], "speed": 5.0, "steps": [
			{"do": "grind", "name": "Upper Handrail", "to": [-19.28, 24.5], "on": "Upper Handrail", "min": 2.0, "v": 6.0, "early": [2.4, 2.8, 3.2, 2.0, 3.6], "load": [0.12, 0.25, 0.42]},
			{"do": "go", "name": "landing", "to": [-18.5, 16.6], "z": 3.8, "slack": 2.0},
			{"do": "ollie", "name": "the second eight", "a": [-18.2, 17.0], "to": [-17.9, 13.7], "land": "ground", "v": 7.4},
			{"do": "go", "a": [-17.2, 8.0], "to": [-17.2, 4.4], "v": 7.4, "z": 2.6},
			{"do": "grind", "name": "The Mosaic", "a": [-17.2, 6.0], "to": [-17.2, 1.1], "on": "The Mosaic", "min": 1.2, "v": 7.4},
			{"do": "go", "name": "top of the bank", "to": [-16.8, -7.4], "v": 6.0},
			{"do": "go", "name": "down to the channel", "to": [-16.8, -15.0], "z": C},
		]},
		{"name": "Double set: west hubba to the second hubba", "start": [-23.2, 32.8, 0, -1], "speed": 5.0, "steps": [
			{"do": "grind", "name": "West Hubba", "to": [-23.2, 25.0], "on": "West Hubba", "min": 3.0, "v": 6.0},
		]},
		{"name": "Hall: west door, marble, Number Three, marble, east door, fan", "start": [-15.0, 0.1, 1, 0], "speed": 5.0, "steps": [
			{"do": "go", "name": "west door", "to": [-3.0, 0.1], "v": 7.4, "z": 2.6},
			{"do": "grind", "name": "Marble One", "to": [3.5, 0.1], "on": "Marble One", "min": 3.0, "v": 7.4},
			{"do": "go", "to": [17.0, 0.3], "v": 7.4},
			{"do": "grind", "name": "Number Three", "to": [22.4, 0.25], "on": "Number Three", "min": 0.3, "v": 7.4, "early": [2.9, 2.5, 3.3, 2.1, 3.7, 1.7], "load": [0.12, 0.25, 0.42], "len": 0.5, "off": 0.7},
			{"do": "go", "to": [30.5, 0.1], "v": 7.4, "slack": 2.0},
			{"do": "grind", "name": "Marble Two", "a": [29.0, 0.1], "to": [34.5, 0.1], "on": "Marble Two", "min": 2.5, "v": 7.4},
			{"do": "go", "name": "east door", "to": [45.5, 1.0], "v": 6.0, "z": 2.6, "slack": 2.0},
			# (he brakes for it, "v" is new: pushes go to 8.4 m/s now (CRUISE_HARD 8.45, it was 7.4: rounds/02/handoff/play.md, "Speed", step 2), so he leaves the door with 6.4 m/s (6.1 in the simulation
			# of 4649814f, Nov 27) and flies off the Fan's lip 0.18 m higher: at x 50.6 he is at 0.78 m, at most 0.75 is asked (0.4 and 0.35). Braked to 4.5 m/s he lands on the Fan before it. The x was 51.8 from Nov 27.)
			{"do": "go", "name": "down the fan", "to": [50.6, 1.0], "z": C, "slack": 2.0, "v": 4.5},
		]},
		{"name": "Hall: crane rail", "start": [4.0, -1.75, 1, 0], "speed": 6.0, "steps": [
			{"do": "grind", "name": "Crane Rail", "to": [18.5, -1.75], "on": "Crane Rail", "min": 3.0, "v": 7.4},
			{"do": "go", "to": [36.0, -1.6], "v": 6.0, "slack": 2.5},
		]},
		{"name": "Hall: manual across Number Three", "start": [10.0, 2.6, 1, 0], "speed": 6.0, "steps": [
			{"do": "manual", "name": "Number Three", "to": [20.8, 2.6], "on": "Number Three", "len": 3.0, "min": 1.5, "v": 7.4},
			{"do": "go", "to": [30.0, 2.6], "v": 6.0},
		]},
		{"name": "Hall: Pit One across and back", "start": [8.0, 9.0, 1, 0], "speed": 6.0, "steps": [
			{"do": "drop", "name": "in from the west", "to": [15.0, 9.0], "land": "Pit One"},
			{"do": "vert", "name": "east wall", "to": [22.5, 9.0], "land": "Pit One", "rise": 1.55},
		]},
		{"name": "Hall: pit to pit over the floor", "start": [10.0, 10.0, 1, 0], "speed": 6.0, "steps": [
			{"do": "drop", "name": "into Pit One", "to": [15.5, 9.8], "land": "Pit One"},
			{"do": "over", "name": "over the lip to the floor", "to": [22.4, 9.4], "rise": 1.55, "land": "ground"},
			{"do": "drop", "name": "into Pit Two", "to": [27.5, 9.0], "land": "Pit Two"},
		]},
		{"name": "Hall: bus gallery manual", "start": [13.0, 17.9, 1, 0], "speed": 5.0, "steps": [
			{"do": "go", "name": "up the bank", "to": [22.0, 18.2], "v": 6.0, "z": 3.3},
			{"do": "go", "name": "down the other", "to": [29.0, 18.2], "v": 6.0, "z": 2.6},
		]},
		{"name": "Hall: balcony roll-in", "start": [-1.2, 18.6, 0, -1], "speed": 4.5, "steps": [
			{"do": "go", "name": "down the roll-in", "to": [-1.2, 7.0], "z": 2.6},
			{"do": "go", "name": "out through a portal", "to": [5.0, -5.0], "z": 2.6, "v": 6.0},
		]},
		{"name": "Hall: balcony sixteen, handrail", "start": [-2.6, 15.05, 1, 0], "speed": 4.5, "steps": [
			{"do": "grind", "name": "Balcony Handrail", "to": [3.5, 15.03], "on": "Balcony Handrail", "min": 2.5, "v": 6.0},
			{"do": "go", "to": [14.0, 15.0], "z": 2.6, "slack": 3.0},
		]},
		{"name": "Spillway: crest, chute, flip bucket, landing, outfall, channel west", "start": [56.0, 51.0, 0, -1], "speed": 5.5, "steps": [
			{"do": "go", "name": "crest", "to": [56.0, 47.0], "v": 7.4, "z": 5.0},
			{"do": "go", "name": "down the chute", "to": [56.0, 29.0], "z": C, "min_v": 9.0},
			{"do": "go", "name": "to the bucket", "to": [56.0, 9.0], "z": C, "min_v": 8.0},
			{"do": "drop", "name": "over the flip gap", "to": [56.0, 0.0], "land": "Flip Landing"},
			{"do": "go", "name": "down to the channel", "to": [56.0, -11.0], "z": C},
			{"do": "go", "name": "towards the outfall", "to": [57.0, -20.0], "z": C, "min_v": 6.0},
			{"do": "vert", "name": "outfall wall", "to": [56.0, -32.5], "rise": 2.8, "land": "Outfall Corner|Outfall South Wall|Outfall East Wall", "short": true},
			{"do": "go", "name": "west along the channel", "to": [42.0, -23.0], "v": 7.4, "z": C, "slack": 4.0},
		]},
		{"name": "Spillway: short of the landing, out by the gap", "start": [56.0, 9.4, 0, -1], "speed": 5.8, "steps": [
			{"do": "drop", "name": "off the bucket into the gap", "to": [56.0, 1.4], "land": "ground|Flip Landing"},
			{"do": "go", "name": "turn in the gap", "to": [54.6, 2.4], "slack": 2.5, "within": 8.0},
			{"do": "go", "name": "out into the lane", "to": [51.2, 2.4], "z": C, "slack": 1.5, "within": 8.0},
		]},
		{"name": "Spillway: the lane beside the bucket", "start": [49.0, 46.0, 0, -1], "speed": 5.0, "steps": [
			{"do": "go", "name": "chute", "to": [49.6, 29.0], "z": C},
			{"do": "go", "name": "lane", "to": [51.2, 10.0], "z": C, "min_v": 6.0},
			{"do": "go", "name": "past the fan", "to": [51.2, -1.0], "z": C},
			{"do": "go", "name": "out to the channel", "to": [50.0, -13.0], "z": C},
		]},
		{"name": "Spillway: lane ledge", "start": [51.75, 22.0, 0, -1], "speed": 6.0, "steps": [
			{"do": "grind", "name": "Lane Ledge", "to": [51.72, 12.0], "on": "Lane Ledge", "min": 3.0, "v": 6.0},
		]},
		{"name": "Spillway: crest sill, ollie", "start": [56.0, 51.4, 0, -1], "speed": 5.5, "steps": [
			{"do": "ollie", "name": "off the sill", "to": [56.0, 43.2], "land": "Spillway Chute|ground", "v": 7.4, "early": [0.1, 0.3, 0.6], "load": [0.42], "fly": {"off": "Crest Sill", "air": 0.85, "drop": 2.4, "impact": 8.5}},
			{"do": "go", "name": "down the chute", "to": [56.0, 24.0], "z": C, "min_v": 7.0},
		]},
		{"name": "Spillway: crest sill, rolled, and the flip gap", "start": [57.5, 51.0, 0, -1], "speed": 5.5, "steps": [
			{"do": "drop", "name": "off the sill", "to": [57.5, 42.0], "land": "Spillway Chute"},
			{"do": "go", "name": "to the bucket", "to": [57.0, 9.0], "z": C, "min_v": 8.0},
			{"do": "drop", "name": "over the flip gap", "to": [57.0, 0.0], "land": "Flip Landing"},
		]},
		{"name": "Spillway: training wall, whole", "start": [52.75, 50.2, 0, -1], "speed": 6.0, "steps": [
			{"do": "grind", "name": "Training Wall", "to": [52.65, 44.5], "on": "Training Wall", "min": 15.0, "v": 6.2, "early": [0.5, 1.0, 1.5, 0.1, 2.0, -0.4], "load": [0.25, 0.42, 0.12], "off": 0.0},
			{"do": "go", "name": "out by the lane", "to": [52.6, 10.0], "slack": 4.0, "z": C},
		]},
		{"name": "Spillway: training wall down the chute", "start": [51.75, 49.0, 0, -1], "speed": 5.0, "steps": [
			{"do": "grind", "name": "Training Wall", "to": [51.72, 41.0], "on": "Training Wall", "min": 4.0, "v": 5.0, "early": [0.5, 1.0, 0.2, 1.6]},
		]},
		{"name": "Channel: baffle, weir, pier skirt", "start": [43.2, -17.05, -1, 0], "speed": 6.0, "steps": [
			{"do": "grind", "name": "Baffle 1", "to": [37.65, -17.05], "on": "Baffle 1", "min": 0.4, "v": 6.0, "early": [0.5, 1.0, 1.5, 2.0, 2.4]},
			{"do": "go", "to": [28.0, -24.6], "v": 7.4, "slack": 3.0},
			{"do": "go", "to": [19.5, -24.4], "v": 7.4, "slack": 2.0},
			{"do": "ollie", "name": "over the weir", "a": [19.5, -24.4], "to": [11.3, -22.4], "land": "ground", "v": 7.4, "early": [0.8, 1.2, 1.6, 0.4, 2.0], "clean": true},
			{"do": "go", "to": [3.5, -21.2], "v": 7.4, "slack": 3.0},
			{"do": "vert", "name": "pier skirt", "to": [-1.0, -20.5], "rise": 1.5, "v": 6.0, "land": "Viaduct Pier Two", "short": true},
		]},
		{"name": "Channel: over a baffle", "start": [46.0, -23.6, -1, 0.1], "speed": 6.0, "steps": [
			{"do": "ollie", "name": "Baffle 3", "to": [37.9, -24.3], "land": "ground", "v": 7.4, "early": [1.0, 1.5, 0.6, 2.0], "load": [0.42, 0.25]},
		]},
		{"name": "Channel: weir along it", "start": [11.55, -12.6, 0, -1], "speed": 6.0, "steps": [
			{"do": "grind", "name": "The Weir", "to": [11.52, -17.2], "on": "The Weir", "min": 3.0, "v": 6.0, "early": [0.5, 1.0, 1.5]},
		]},
		{"name": "Channel: west to the elbow and over onto its deck", "start": [-10.0, -15.0, -1, 0], "speed": 6.5, "steps": [
			{"do": "go", "to": [-29.0, -15.4], "v": 7.4, "z": C},
			{"do": "over", "name": "up the elbow onto the deck", "to": [-36.4, -15.6], "rise": 2.2, "v": 7.4, "land": "Elbow Deck|ground"},
		]},
		{"name": "Channel: elbow, carve round to the forecourt", "start": [-14.0, -14.6, -1, 0], "speed": 7.0, "steps": [
			{"do": "go", "to": [-29.0, -13.6], "v": 7.4, "z": C, "slack": 2.0},
			{"do": "vert", "name": "the bend of the elbow", "to": [-34.6, -9.6], "rise": 2.2, "land": "The Elbow", "short": true},
		]},
		{"name": "Channel: up the forecourt bank", "start": [-17.0, -20.0, 0, 1], "speed": 6.5, "steps": [
			{"do": "go", "name": "up the bank", "to": [-17.0, -6.0], "v": 7.4, "z": 2.6},
		]},
		{"name": "Channel: draft bank, levee bank and back", "start": [17.0, -4.6, 0, -1], "speed": 6.5, "steps": [
			{"do": "go", "name": "draft bank", "to": [17.0, -17.0], "z": C},
			{"do": "go", "name": "up to the levee path", "to": [17.0, -34.0], "z": 3.2},
			{"do": "go", "name": "along it", "to": [22.0, -35.0], "v": 4.0, "z": 3.2, "slack": 2.5},
			{"do": "go", "name": "down again to the channel", "to": [27.0, -24.0], "z": C, "slack": 4.0},
		]},
		{"name": "Channel: pipe bridge", "start": [-13.7, -12.0, 0, -1], "speed": 5.5, "steps": [
			{"do": "grind", "name": "Pipe Bridge", "to": [-13.72, -17.0], "on": "Pipe Bridge", "min": 3.0, "v": 6.0},
		]},
		{"name": "Eel: plaza west, eel rail, fish steps, channel", "start": [-39.8, 46.0, 0, -1], "speed": 5.0, "steps": [
			{"do": "grind", "name": "Eel Rail", "to": [-39.78, 35.4], "on": "Eel Rail", "min": 8.0, "v": 6.0, "early": [1.0, 1.6, 2.2, 0.5, 2.8], "load": [0.12, 0.25, 0.42]},
		]},
		{"name": "Fish steps: down the sets", "start": [-38.2, 40.0, 0, -1], "speed": 5.5, "steps": [
			{"do": "ollie", "name": "set one", "to": [-38.2, 33.0], "land": "ground|Fish Steps One"},
			{"do": "ollie", "name": "set two", "to": [-38.2, 24.2], "land": "ground|Fish Steps Two"},
			{"do": "ollie", "name": "set three", "to": [-38.2, 15.4], "land": "ground|Fish Steps Three"},
			{"do": "ollie", "name": "set four", "to": [-38.2, 6.6], "land": "ground|Fish Steps Four"},
			{"do": "ollie", "name": "set five", "to": [-38.2, -2.2], "land": "ground|Fish Steps Five"},
			{"do": "ollie", "name": "set six", "to": [-38.2, -11.0], "land": "ground|Fish Steps Six"},
			{"do": "go", "name": "channel", "to": [-38.2, -21.0], "z": C},
		]},
		{"name": "Fish pools: down the notches", "start": [-45.7, 39.4, 0, -1], "speed": 5.0, "steps": [
			{"do": "go", "name": "pool one", "to": [-45.7, 33.2], "v": 5.0},
			{"do": "drop", "name": "first notch", "to": [-45.7, 31.0], "land": "ground"},
			{"do": "go", "name": "across to the second", "to": [-43.3, 27.0], "v": 4.5, "slack": 1.2},
		]},
		{"name": "Basin: round the walls", "start": [28.5, 43.4, 0, 1], "speed": 7.0, "steps": [
			{"do": "vert", "name": "north wall", "to": [28.8, 51.5], "rise": 2.6, "land": "Basin North Wall", "short": true},
			{"do": "go", "to": [36.6, 40.0], "slack": 4.0},
			{"do": "vert", "name": "south-east corner", "to": [34.6, 28.5], "rise": 2.6, "land": "Basin South-east Corner|East Mouth", "short": true},
		]},
		{"name": "Basin: gate pier skirt", "start": [33.0, 32.0, 0, 1], "speed": 5.0, "steps": [
			{"do": "vert", "name": "pier", "to": [29.0, 39.0], "rise": 1.7, "v": 6.0, "land": "Gate Pier", "short": true, "within": 8.0},
		]},
		{"name": "Basin: stairs", "start": [0.5, 39.5, 1, 0], "speed": 6.0, "steps": [
			{"do": "ollie", "name": "the seventeen", "to": [10.0, 39.5], "land": "ground|Basin Stairs", "v": 7.4, "early": [0.1, 0.3, 0.6]},
		]},
		{"name": "Basin: hubba", "start": [1.0, 37.0, 1, 0], "speed": 6.0, "steps": [
			{"do": "grind", "name": "Basin Hubba South", "to": [9.0, 37.2], "on": "Guide Wall|Basin Hubba South", "min": 2.5, "v": 6.0},
		]},
		{"name": "Gauge rail, valve cap, gauge pool", "start": [-34.0, 43.75, 1, 0], "speed": 5.5, "steps": [
			{"do": "grind", "name": "Gauge Rail", "to": [-25.0, 43.75], "on": "Gauge Rail", "min": 3.0, "v": 6.0},
			{"do": "go", "name": "over the valve cap", "to": [-7.5, 42.0], "v": 7.4, "z": 5.75, "slack": 1.5},
			{"do": "go", "to": [-2.2, 43.1], "v": 6.0, "slack": 2.0},
		]},
		{"name": "Plaza: over the pool", "start": [-17.0, 45.4, 1, 0], "speed": 6.0, "steps": [
			{"do": "ollie", "name": "over the pool", "to": [0.1, 45.4], "land": "Pool Ramp East|Gauge Pool|ground", "v": 7.0, "early": [0.1, 0.25, 0.0, 0.4], "load": [0.42], "fly": {"air": 0.9, "dist": 5.8, "impact": 8.5}},
			{"do": "go", "name": "on to the basin's rim", "to": [8.6, 46.0], "slack": 2.0, "z": 5.0},
		]},
		{"name": "Plaza: over the cap and over the pool", "start": [-16.0, 43.5, 1, 0], "speed": 7.3, "steps": [
			# (The speed at the start is 7.3 and the driver does not push before the cap, so that he takes it at 7.0 m/s as the line was planned. It was 7.0 and "v" 7.4: then he pushes once, and a push
			# goes to 8.4 now (CRUISE_HARD 8.45, it was 7.4: rounds/02/handoff/play.md, "Speed", step 2): 7.8 m/s, he flies over the cap (4.6 m, 0.72 s) and comes down at x -4.2, and the step "over the
			# pool" begins in that air. The jump itself is the same: 6.4 m and 1.12 s off the ramp in the simulation of 4649814f (Nov 27) and in this one. Started with 7.2 to 7.4 he makes it with the
			# first of the four take-offs, with 7.1 he does not (smoke, work/world2/set16/fan3_lines.gd).)
			{"do": "go", "name": "over the valve cap", "to": [-4.4, 43.5], "v": 7.0, "slack": 1.0},
			{"do": "ollie", "name": "over the pool", "to": [-0.16, 43.5], "land": "Pool Ramp East|Gauge Pool|ground", "v": 7.4, "early": [0.1, 0.25, 0.0, 0.4], "load": [0.42], "fly": {"air": 0.9, "dist": 6.2, "impact": 8.5}},
		]},
		{"name": "Plaza: gauge pool kerb", "start": [-8.0, 47.25, 1, 0], "speed": 5.5, "steps": [
			{"do": "grind", "name": "Gauge Pool", "to": [2.2, 47.3], "on": "Gauge Pool", "min": 0.8, "v": 6.0, "len": 1.5, "off": -0.6},
		]},
		{"name": "The Wave: along it", "start": [-34.0, 47.6, 1, 0], "speed": 6.0, "steps": [
			{"do": "go", "name": "along the Wave", "to": [-5.0, 47.6], "v": 7.4},
		]},
		{"name": "The Wave: wallride on the plinth", "start": [-16.9, 42.6, 0.7, 0.7], "speed": 7.2, "steps": [
			{"do": "wall", "name": "plinth", "a": [-16.9, 42.6], "to": [-10.3, 49.2], "v": 7.4, "try": [{"early": 0.6, "load": 0.3}, {"early": 0.3, "load": 0.3}, {"early": 0.9, "load": 0.42}, {"early": 0.1, "load": 0.2}, {"early": 1.2, "load": 0.3}, {"early": 0.6, "load": 0.12}]},
		]},
		{"name": "Walk Ledge North: whole, from the crest", "start": [46.2, 51.4, 0, -1], "speed": 5.0, "steps": [
			{"do": "grind", "name": "forty metres of steel", "to": [46.35, 47.0], "on": "Walk Ledge North", "min": 40.0, "min_t": 6.0, "v": 6.2, "early": [0.4, 0.8, 0.1, 1.2, -0.4], "load": [0.25, 0.42, 0.12]},
		]},
		{"name": "Screens Quarter: turned round by it", "start": [-24.0, 36.9, -1, 0], "speed": 6.4, "steps": [
			{"do": "vert", "name": "up it and back", "to": [-43.4, 36.9], "rise": 1.5, "v": 7.4, "land": "Screens Quarter", "fly": {"off": "Screens Quarter", "vert": true, "air": 0.8, "impact": 6.0}},
			{"do": "go", "name": "east again", "to": [-20.0, 36.95], "v": 7.4, "z": 5.0, "slack": 2.0},
		]},
		{"name": "Ways up: haul road", "start": [64.0, -12.0, 0, 1], "speed": 4.5, "steps": [
			{"do": "go", "name": "to the top", "to": [64.0, 47.6], "v": 7.4, "z": 5.0, "within": 20.0},
			{"do": "go", "name": "crest bridge to the rim", "to": [44.0, 50.0], "v": 6.0, "z": 5.0},
		]},
		{"name": "Ways up: towpath", "start": [-49.0, -23.5, 0, 1], "speed": 4.5, "steps": [
			{"do": "go", "name": "to the top", "to": [-49.0, 33.0], "v": 7.4, "z": 5.0, "within": 20.0},
			{"do": "go", "name": "before the screens", "to": [-43.6, 34.5], "v": 4.6, "z": 5.0, "slack": 1.0},
			{"do": "go", "name": "past the rail's head", "to": [-40.3, 36.9], "v": 4.6, "z": 5.0, "slack": 0.8},
			{"do": "go", "name": "to the plaza", "to": [-34.5, 39.5], "v": 6.0, "z": 5.0, "slack": 2.5},
		]},
		{"name": "Ways up: west brick bank at the double set", "start": [-29.0, 4.0, 0, 1], "speed": 6.5, "steps": [
			{"do": "go", "name": "to the plaza", "to": [-29.0, 27.0], "v": 7.4, "z": 5.0},
		]},
		{"name": "Ways up: east brick bank at the double set", "start": [-10.5, 3.0, 0, 1], "speed": 6.5, "steps": [
			{"do": "go", "name": "to the plaza", "to": [-9.3, 25.0], "v": 7.4, "z": 5.0},
		]},
		{"name": "Ways up: draft bank", "start": [17.0, -25.0, 0, 1], "speed": 6.0, "steps": [
			{"do": "go", "name": "to the terrace", "to": [17.0, -6.0], "v": 7.4, "z": 2.6},
		]},
		{"name": "Ways up: the slip, rolled", "start": [35.0, 36.2, -1, 0], "speed": 6.0, "steps": [
			{"do": "go", "name": "up it and over its rim", "to": [5.6, 36.4], "v": 7.4, "z": 5.0, "no_air": true},
		]},
		{"name": "Ways up: the fan", "start": [50.8, 15.0, 0, -1], "speed": 6.0, "steps": [
			{"do": "go", "to": [50.6, 5.6], "v": 7.4, "z": C},
			{"do": "go", "name": "up to the walk", "to": [46.0, 1.6], "v": 7.4, "slack": 2.0, "z": 2.6},
		]},
		{"name": "Ways up: walk ramp", "start": [45.4, 2.0, 0, 1], "speed": 5.0, "steps": [
			{"do": "go", "name": "to the rim", "to": [45.4, 25.5], "v": 7.4, "z": 5.0},
		]},
		{"name": "Ways up: undercroft to the lane by the passage", "start": [38.6, -7.2, 1, 0, 1.5], "speed": 5.0, "steps": [
			{"do": "go", "name": "passage", "to": [43.4, -7.0], "v": 6.0, "z": -0.6},
			{"do": "go", "name": "lane", "to": [48.6, -7.0], "z": C, "v": 6.0},
		]},
		{"name": "Ways up: undercroft to the channel by an arch", "start": [11.0, -5.6, 0, -1, 1.5], "speed": 4.6, "steps": [
			{"do": "go", "name": "arch", "to": [11.0, -10.0], "v": 6.0, "z": -0.6},
			{"do": "go", "name": "channel", "to": [11.6, -15.8], "v": 6.0, "z": C, "min_v": 3.5},
		]},
		{"name": "Trench: from the undercroft into Pit Two and back", "start": [29.0, -4.0, 0, 1, 1.5], "speed": 6.5, "steps": [
			{"do": "go", "name": "up the trench", "to": [29.0, 6.0], "v": 7.4, "z": 0.4},
			{"do": "vert", "name": "Pit Two's north wall", "to": [29.0, 14.2], "rise": 2.2, "land": "Pit Two", "short": true, "v": 7.4},
			{"do": "go", "name": "and down the trench again", "to": [29.0, -1.0], "z": -0.6, "within": 8.0},
		]},
		{"name": "Gable quarter", "start": [-16.0, 8.6, 1, 0], "speed": 6.0, "steps": [
			{"do": "vert", "name": "and back", "to": [-4.4, 8.8], "rise": 1.8, "land": "Gable Quarter", "v": 6.0, "short": true},
		]},
		{"name": "Retaining bank: up and back", "start": [-25.0, 9.0, -0.8, -0.6], "speed": 6.0, "steps": [
			{"do": "vert", "name": "and back", "to": [-36.3, 1.0], "rise": 1.6, "land": "Retaining Bank|ground", "v": 6.0, "short": true},
		]},
		{"name": "Terrace: parapet ledge, off into the channel", "start": [-6.5, -9.3, 1, 0], "speed": 5.0, "steps": [
			{"do": "grind", "name": "Terrace Ledge One", "to": [-4.0, -9.35], "on": "Terrace Ledge One", "min": 2.0, "v": 6.0},
		]},
		{"name": "Levee: river parapet", "start": [20.0, -36.3, -1, 0], "speed": 5.5, "steps": [
			{"do": "grind", "name": "River Parapet", "to": [13.0, -36.3], "on": "River Parapet 3|River Parapet 4", "min": 3.0, "v": 6.0},
		]},
		{"name": "Haul road: kerb down", "start": [66.28, 44.6, 0, -1], "speed": 5.0, "steps": [
			{"do": "grind", "name": "Haul Kerb", "to": [66.28, 42.2], "on": "Haul Kerb", "min": 5.0, "v": 5.0},
		]},
		{"name": "Haul road: from parapet to parapet", "start": [61.22, 30.0, 0, -1], "speed": 5.6, "steps": [
			{"do": "grind", "name": "Haul Parapet Middle", "to": [61.2, 26.0], "on": "Haul Parapet Middle", "min": 6.0, "v": 5.6},
			{"do": "grind", "name": "over the gap on to the next", "a": [61.0, 20.0], "to": [61.0, 13.8], "on": "Haul Parapet Bottom", "min": 4.0, "early": [3.3, 3.6, 4.0, 4.5]},
		]},
		{"name": "Towpath: kerb down", "start": [-50.7, 36.2, 0, -1], "speed": 5.0, "steps": [
			{"do": "grind", "name": "Towpath Kerb", "to": [-50.7, 33.0], "on": "Towpath Kerb", "min": 5.0, "v": 5.0},
		]},
		{"name": "Undercroft: ledge", "start": [24.8, -7.95, -1, 0, 1.5], "speed": 5.0, "steps": [
			{"do": "grind", "name": "Undercroft Ledge East", "to": [20.6, -7.95], "on": "Undercroft Ledge East", "min": 2.0, "v": 6.0},
		]},
		{"name": "Headwall: up its wing, along it and down again", "start": [2.0, 26.0, 1, 0], "speed": 5.5, "steps": [
			{"do": "grind", "name": "West Headwall", "to": [12.4, 26.4], "on": "West Headwall", "min": 5.0, "v": 7.4},
			{"do": "go", "name": "between the pipes", "to": [22.6, 26.0], "v": 6.0, "slack": 1.5},
			{"do": "grind", "name": "East Headwall", "to": [25.8, 26.4], "on": "East Headwall", "min": 3.0, "v": 7.4},
		]},
		{"name": "Landing Stage: up and back", "start": [-44.5, -20.0, 0, -1], "speed": 6.5, "steps": [
			{"do": "vert", "to": [-44.5, -28.9], "land": "Landing Stage"},
			{"do": "go", "name": "away over the channel", "to": [-44.5, -22.0], "slack": 3.0},
		]},
		{"name": "Landing Stage: over its lip on to the deck, up the bank behind", "start": [-44.5, -20.0, 0, -1], "speed": 7.0, "steps": [
			{"do": "over", "to": [-44.5, -28.95], "rise": 1.3},
		]},
		{"name": "Landing Stage: along its coping", "start": [-49.2, -29.4, 1, 0, 3.0], "speed": 4.5, "steps": [
			{"do": "grind", "to": [-47.0, -28.95], "on": "Landing Stage", "min": 3.0},
		]},
		{"name": "Gauge House: manual", "start": [63.6, -19.6, 0, -1], "speed": 5.0, "steps": [
			{"do": "manual", "to": [63.6, -26.5], "on": "Gauge House", "len": 4.0, "min": 2.0},
			{"do": "go", "name": "on to the levee", "to": [60.0, -33.6], "slack": 2.0},
		]},
		{"name": "Hoist Plinth: manual, then down the haul road", "start": [52.0, 49.0, 1, 0], "speed": 5.0, "steps": [
			{"do": "manual", "to": [60.8, 49.0], "on": "Hoist Plinth", "len": 3.2, "min": 1.5},
		]},
		{"name": "Stoplog Slab West: manual", "start": [4.5, -3.7, 1, 0, 1.5], "speed": 5.0, "steps": [
			{"do": "manual", "to": [9.2, -3.7], "on": "Stoplog Slab West", "len": 3.0, "min": 1.5},
			{"do": "go", "to": [16.0, -4.2], "slack": 2.0},
		]},
		{"name": "Stoplog Slab East: out of the trench on to it", "start": [29.0, 1.2, 0, -1, 1.5], "speed": 5.5, "steps": [
			{"do": "manual", "to": [29.0, -3.1], "on": "Stoplog Slab East", "len": 2.6, "min": 0.7},
		]},
	]
