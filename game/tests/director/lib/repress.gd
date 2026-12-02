extends RefCounted
## What was pressed, pressed once more: through the help this game has (which may be another one than when the run was found), and what the game would keep of it.

const DRig := preload("res://tests/director/lib/drig.gd")


## The rig after it: .tape is what is kept, .pressed what was pressed.
static func play(w, at: Dictionary, secs: float, pressed: PackedByteArray, keyed: bool, places = null) -> DRig:
	var help := DRig.AIDED
	var keys := DRig.KEYS
	DRig.AIDED = true
	DRig.KEYS = keyed
	var r := DRig.new()
	r.setup(w)
	DRig.AIDED = help
	DRig.KEYS = keys
	if places != null:
		r.zone_of = places.district
	r.begin(at, secs)
	var k := [0]
	r.hands = func() -> void:
		var i: int = k[0]
		k[0] += 3
		r.inp.x = (pressed[i] - 128) / 100.0
		r.inp.y = (pressed[i + 1] - 128) / 100.0
		r.inp.set_bits(pressed[i + 2])
		r.pressed.append_array(pressed.slice(i, i + 3))
		r.aim.hands(r.inp, keyed and pressed[i] != 128)
	for n in pressed.size() / 3:
		r.step()
	return r


## In how many ticks two tapes are not the same.
static func other_ticks(a: PackedByteArray, b: PackedByteArray) -> int:
	var n := absi(a.size() - b.size()) / 3
	for i in mini(a.size(), b.size()) / 3:
		n += int(a.slice(i * 3, i * 3 + 3) != b.slice(i * 3, i * 3 + 3))
	return n
