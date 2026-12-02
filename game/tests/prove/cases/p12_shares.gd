extends TestCase
## A program that runs in shares can be stopped at any time and gone on with in any number of shares: what one share of however many has
## done is not done again, a line cut off in the middle spoils nothing, and time that was used up before is counted.

const Shares := preload("res://tests/prove/lib/shares.gd")

var dir := ""


func _fresh() -> String:
	dir = OS.get_temp_dir().path_join("tailrace_p12_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	return dir


func equal(a, b, msg: String) -> void:
	check(a == b, "%s: %s and not %s" % [msg, a, b])


func _put(name: String, text: String) -> void:
	var f := FileAccess.open(dir.path_join(name), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _gone() -> void:
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func test_what_any_share_has_done_is_done() -> void:
	_fresh()
	_put("surf_aa_bb_v12_0of1.jsonl", "{\"chunk\":0}\n{\"chunk\":5}\n")
	_put("surf_aa_bb_v12_1of3.jsonl", "{\"chunk\":1}\n{\"chunk\":7")                      # (stopped in the middle of a line)
	_put("surf_aa_bb_v13_0of1.jsonl", "{\"chunk\":2}\n")                                    # another program
	_put("surf_aa_bc_v12_0of1.jsonl", "{\"chunk\":3}\n")                                    # another simulation
	_put("edges_aa_bb_v12_0of1.jsonl", "{\"id\":4}\n")                                      # another part
	var done := Shares.done(dir, "surf_aa_bb_v12", "chunk")
	var got: Array = done.keys()
	got.sort()
	equal(got, [0, 1, 5], "whatever number of shares there was, and nothing of anything else")
	equal(Shares.done(dir, "walls_aa_bb_v12", "chunk").size(), 0, "nothing done yet")
	_gone()


func test_a_line_cut_off_spoils_no_other() -> void:
	_fresh()
	var path := dir.path_join("surf_aa_bb_v12_0of1.jsonl")
	_put(path.get_file(), "{\"chunk\":0}\n{\"chunk\":7, \"re")
	var f := Shares.open(path)
	f.store_line("{\"chunk\":8}")
	f.close()
	var got: Array = Shares.done(dir, "surf_aa_bb_v12", "chunk").keys()
	got.sort()
	equal(got, [0, 8], "the next one has a line of its own")
	var g := Shares.open(dir.path_join("new_0of1.jsonl"))
	g.store_line("{\"chunk\":1}")
	g.close()
	equal(FileAccess.get_file_as_string(dir.path_join("new_0of1.jsonl")), "{\"chunk\":1}\n", "a new file begins at its beginning")
	_gone()


## Time for all shares together: what is left for this one.
func test_time_used_before_is_counted() -> void:
	_fresh()
	equal(Shares.left(dir, "finds_aa_v1", 0, 2, 1000.0, "secs"), 500.0, "nothing used: half of it each")
	_put("finds_aa_v1_0of2.jsonl", "{\"secs\":300}\n{\"secs\":100}\n")
	equal(Shares.left(dir, "finds_aa_v1", 0, 2, 1000.0, "secs"), 100.0, "its own time is gone")
	equal(Shares.left(dir, "finds_aa_v1", 1, 2, 1000.0, "secs"), 500.0, "the other's is not")
	equal(Shares.left(dir, "finds_aa_v1", 0, 1, 1000.0, "secs"), 600.0, "gone on with by one: what all have used is gone")
	equal(Shares.left(dir, "finds_aa_v1", 1, 3, 1000.0, "secs"), 200.0, "... by three: a third of it each")
	_put("finds_aa_v1_0of1.jsonl", "{\"secs\":900}\n")
	equal(Shares.left(dir, "finds_aa_v1", 1, 2, 1000.0, "secs"), 50.0, "half of what the one had used is this share's")
	equal(Shares.left(dir, "finds_aa_v1", 0, 2, 1000.0, "secs"), 0.0, "never less than nothing")
	_put("bots_aa_v1_0of1.jsonl", "{\"ms\":2500}\n")
	equal(Shares.left(dir, "bots_aa_v1", 0, 1, 10.0, "ms", 0.001), 7.5, "in thousandths")
	_gone()


## A turn at the gate lasts ten minutes: whoever has begun a piece ends it, whoever would begin one that does not fit in any more leaves it. (From when
## the engine was started.)
func test_a_turn_is_over_when_its_time_is() -> void:
	check(not Shares.over("0", 0.0, 1000000000), "no turn, no end")
	check(not Shares.over("600", 0.0, 599000), "within it")
	check(Shares.over("600", 0.0, 600000), "over")
	check(Shares.over("600", 300.0, 400000), "a piece of 300 s does not fit into what is left")
	check(not Shares.over("600", 300.0, 250000), "... and here it does")


## Every so many-th piece of work is an even sample of it, done by the shares in turns whatever the two numbers have in common; with 1 all of it is.
func test_every_so_many_th_is_shared_out_evenly() -> void:
	for q: Array in [[239, 10, 2], [239, 8, 3], [239, 1, 2], [20, 7, 1]]:
		var all_ := {}
		var per := []
		for me in int(q[2]):
			var n := 0
			for c in int(q[0]):
				if Shares.mine(c, me, q[2], q[1]):
					n += 1
					check(not all_.has(c), "%s: %d is done once" % [q, c])
					all_[c] = true
			per.append(n)
		var want := []
		for c in range(0, int(q[0]), int(q[1])):
			want.append(c)
		var got := all_.keys()
		got.sort()
		equal(got, want, "%s: which" % [q])
		check(per.max() - per.min() <= 1, "%s: shared out evenly: %s" % [q, per])
