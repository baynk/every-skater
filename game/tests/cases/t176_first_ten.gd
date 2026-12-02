extends TestCase
## Within ten seconds of pressing start somebody who has never played has landed something, if he reads what stands there and does it; and also if he only reads and presses nothing but what comes next. (PROMPT.md: "Within ten seconds of
## pressing start I should have landed something"; tests/first_ten.gd is the same with a page of output. Until Nov 30 that program's hand did nothing for "Hold W or Shift: push", and the name of a place took the two seconds after it.)

const Reader := preload("res://tests/reader.gd")


## 0.5 s is who has read it, 1.5 s who reads slowly; "wait" presses nothing for the first lesson (he rolls by himself).
func test_something_is_landed_in_ten_seconds() -> void:
	for k: Array in [[0.5, ""], [1.5, ""], [0.5, "wait"], [1.5, "wait"]]:
		var main: Node = (load("res://src/main.tscn") as PackedScene).instantiate()
		main.set("save_scores", false)
		holder.add_child(main)
		for i in 6000:
			if main.mode == "title":
				break
			await tree.process_frame
		main.scores.runs = 0
		main.coach.forget()
		var r: RefCounted = Reader.new()
		r.setup(tree, main, tree.root.get_node_or_null("Drive"))
		r.read = k[0]
		r.only = k[1]
		await r.f(30)
		await r.begin()
		check(main.mode == "run", "a run has begun: %s" % main.mode)
		var out: Dictionary = await r.one(11.0)
		info["read %.1f%s" % [k[0], " and presses nothing for push" if k[1] == "wait" else ""]] = [out.first, out["at ten seconds"]]
		check(not out["at ten seconds"].is_empty() and (int(out["at ten seconds"].paid) > 0 or int(out["at ten seconds"]["open line"]) > 0), "reads %.1f s%s: in ten seconds %s; what it did: %s" % [k[0], ", waits" if k[1] == "wait" else "", str(out["at ten seconds"]), str(r.seen)])
		main.queue_free()
		await tree.process_frame
