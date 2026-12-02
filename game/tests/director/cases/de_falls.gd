extends TestCase
## A fall as the game keeps it (fall_file.gd): pressed up to the fall, nothing until he is up, then a push; kept with when and where he was up,
## and played again it is the same, from the file too. (the runner wants --fixed-fps 60: a body falls in the game's own physics)

const D6 := preload("res://tests/director/cases/d6_search.gd")
const DRig := preload("res://tests/director/lib/drig.gd")
const FallFile := preload("res://tests/director/lib/fall_file.gd")
const Played := preload("res://tests/prove/lib/played.gd")


func test_a_fall_is_kept_and_is_the_same_again() -> void:
	var t := D6.new()
	t.tree = tree
	t.begin()
	var w = await t._world()
	# straight into the end of a ledge, pushing
	var at := {"pos": [-13.4, 0.0, -30.0], "dir": [0.0, 0.0, 1.0], "speed": 6.0}
	var tape := PackedByteArray()
	for k in 720:
		tape.append_array(PackedByteArray([128, 128, 64 if k % 60 < 40 else 0]))
	var r := DRig.new()
	r.setup(w)
	r.hands = Callable()
	r.begin(at, 120.0)
	var fell := -1
	for k in 720:
		r.inp.set_bits(tape[k * 3 + 2])
		r.step()
		if r.bails > 0:
			fell = k + 1
			break
	check(fell > 0, "he falls")
	if fell < 0:
		t.finish()
		return
	var stage := Played.Place.new()
	stage.take(w)
	t.holder.add_child(stage)
	var ff := FallFile.new()
	ff.setup(tree, stage, t.holder)
	var d := {"at": at, "bytes": tape, "fell_at": fell / 120.0, "fell": "FELL: ledge"}
	var out: Dictionary = await ff.keep(d, 9.0, 4.0)
	check(out.downs.size() == 1, "he was up once: %s" % [out.downs])
	check(float(out.up_at) > fell / 120.0 + 0.5 and float(out.up_at) < fell / 120.0 + 8.0, "fell at %.2f s, up at %.2f s" % [fell / 120.0, out.up_at])
	check(out.same_again, "played again it is the same: %s" % [out])
	check(Vector3(out.end[0], out.end[1], out.end[2]).distance_to(Vector3(-13.4, 0.0, -12.0)) > 0.5, "he rolls on: %s" % [out.end])
	info["fell_at"] = fell / 120.0
	info["up_at"] = out.up_at
	# from what a file would hold
	var f: Dictionary = JSON.parse_string(JSON.stringify(out))
	var again: Dictionary = await ff.again(f, int(f.ticks))
	check(Vector3(again.end).distance_to(Vector3(out.end[0], out.end[1], out.end[2])) < 0.001 and int(again.total) == int(out.total), "... from the file as well: %s" % [again.end])
	check(int(again.falls) == 1, "one fall: %d" % again.falls)
	ff.leave()
	t.finish()
