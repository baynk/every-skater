extends TestCase
## The same fall is the same fall, whatever was before it (m32, Nov 28: another camera, another fall before it, and the falls of every place after that
## were others: two reds in 52 places that had nothing to do with the change). What a fall begins with is how he is drawn at that moment, and the drawing
## had in it all he had done since the game began: how his arms swung, what he looked at, when he would do so next.

const Lab := preload("res://tests/t26_lab.gd")


func test_the_same_fall_is_the_same_fall() -> void:
	var lab: Dictionary = await Lab.open(holder)
	# (one thing does ask who films him, and has to: whether a board may be rolled back to him from where it is not seen. Without that)
	(lab.session as Session).fall.filmer = null
	var of := {}
	for c: Dictionary in Lab.cases():
		of[String(c.name)] = c
	# (the first of a process has a tick more or less before its first picture: it is not one of them)
	await Lab.stage(lab, of["flat 6 manual"], tree, 2.0)
	var was := {}
	var said := {}
	for name_: String in ["flat 6 nose", "ledge 7.0", "flat 8 flip", "ledge 7.0", "wall 5.6", "flat 6 nose", "flat 8 flip"]:
		var rec: Dictionary = await Lab.stage(lab, of[name_], tree, 4.0)
		var fr: Array = rec.frames
		check(fr.size() > 60, "%s: %d pictures" % [name_, fr.size()])
		if not was.has(name_):
			was[name_] = fr
			continue
		var a: Array = was[name_]
		var most := 0.0
		var first := -1
		for i in mini(a.size(), fr.size()):
			var d := ((a[i].board as Transform3D).origin).distance_to((fr[i].board as Transform3D).origin)
			for b: int in [RiderRig.HIPS, RiderRig.UCHEST, RiderRig.HEAD, RiderRig.LH, RiderRig.RH, RiderRig.LF, RiderRig.RF]:
				d = maxf(d, Lab._pt(a[i], b).distance_to(Lab._pt(fr[i], b)))
			if d > 0.0001 and first < 0:
				first = i
			most = maxf(most, d)
		said[name_] = [first, snappedf(most, 0.0001)]
		check(first < 0, "%s again, after others: another fall from picture %d on, %.2f m at most" % [name_, first, most])
		check(absi(a.size() - fr.size()) <= 1, "%s: %d pictures, %d again" % [name_, a.size(), fr.size()])
	info["first_most"] = said
