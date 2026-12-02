extends TestCase
## The music of a run: under the skating, held back until the first thing lands, and then the song opens up on that landing (a skate video cuts its first trick on
## the drop). Written before game/src/audio/radio.gd did it.

const FRAME := 1.0 / 60.0


class Sess extends Node:
	signal happened(e: Dictionary)
	var score := {"over": false}


class Stand extends Node:
	var mode := "title"
	var session := Sess.new()


func _radio(with_drop := true) -> Array:
	var m := Stand.new()
	holder.add_child(m)
	m.add_child(m.session)
	var r := Radio.new()
	m.add_child(r)
	await tree.process_frame
	var run: Array = r.tracks.filter(func(t): return t.get("role", "run") == "run")
	for t: Dictionary in run:
		if with_drop:
			t.drop = 20.0
			t.intro = 12.0
		else:
			t.erase("drop")
			t.erase("intro")
	return [m, r]


func _level(r: Radio) -> float:
	return r.player.volume_db - float(r.now.get("gain_db", 0.0))


func _hz() -> float:
	return (AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0) as AudioEffectLowPassFilter).cutoff_hz


func _go(r: Radio, secs: float) -> void:
	for i in int(secs / FRAME):
		r._process(FRAME)


## Onto a run: the song begins a few bars before it opens up, dull and a little softer; the first landing (or the trucks on an edge) opens it: that frame it is at
## its first beat, and within a tenth of a second all of it is there.
func test_the_first_landing_opens_the_song() -> void:
	for first: Dictionary in [{"e": "land", "quality": 2, "kind": "pop"}, {"e": "lock", "type": "5050"}]:
		var a := await _radio()
		var m: Stand = a[0]
		var r: Radio = a[1]
		if r.tracks.is_empty():
			info.skipped = "no music"
			return
		r.play("title")
		_go(r, 2.0)
		m.mode = "run"
		r.play("run")
		_go(r, 2.5)
		check(r.held, "the song is not held back")
		between(r.where(), 12.0, 15.0, "it begins before it opens up, s")
		check(_hz() < 3000.0, "held back, and all of it is heard: %.0f Hz" % _hz())
		var soft := _level(r)
		# falls, pushes, a pop, and what was only rolled off do not open it
		for e: Dictionary in [{"e": "pop"}, {"e": "push"}, {"e": "land", "quality": 2, "kind": "roll"}, {"e": "bail"}]:
			m.session.happened.emit(e)
		_go(r, 0.05)
		check(r.held, "opened by what is no landing")
		m.session.happened.emit(first)
		r._process(FRAME)
		check(not r.held, "a landing does not open it")
		between(r.where(), 20.0, 20.05, "it is on its first beat, s")
		# (it was a tenth: three judges saw a switch, 20 dB over 4 kHz in one picture; it is open in a third of a second)
		check(_hz() < 9000.0, "it opens in one picture: %.0f Hz" % _hz())
		_go(r, 0.36)
		check(_hz() > 14000.0, "a third of a second later it is still dull: %.0f Hz" % _hz())
		between(_level(r), Radio.UNDER - 0.2, Radio.UNDER + 3.0, "and as loud as it is in a run, dB")
		check(_level(r) > soft + 2.0, "it was as loud before: %.1f, %.1f" % [soft, _level(r)])
		_go(r, 4.0)
		near(_level(r), Radio.UNDER, 0.2, "four seconds later, dB")
		m.queue_free()


## Nothing lands: the bars before go round, beat on beat, and after a while the song goes on by itself.
func test_until_something_lands_it_goes_round() -> void:
	var a := await _radio()
	var m: Stand = a[0]
	var r: Radio = a[1]
	if r.tracks.is_empty():
		info.skipped = "no music"
		return
	r.play("title")
	_go(r, 1.0)
	m.mode = "run"
	r.play("run")
	_go(r, 1.5)
	var was := r.where()
	var turns := 0
	var most := 0.0
	for i in int(9.5 / FRAME):
		r._process(FRAME)
		if r.where() < was - 1.0:
			turns += 1
			near(was - r.where(), 8.0, 0.06, "it goes round over whole bars, s")
		was = r.where()
		most = maxf(most, was)
	check(turns == 1 and r.held and most < 20.05, "held %s, %d turns, up to %.2f s" % [r.held, turns, most])
	_go(r, 16.0)
	check(not r.held and r.where() > 20.0, "it never opens by itself: at %.1f s" % r.where())
	m.queue_free()


## A song that has no such place is held back all the same, and goes on from where it is.
func test_a_song_without_a_drop_opens_where_it_is() -> void:
	var a := await _radio(false)
	var m: Stand = a[0]
	var r: Radio = a[1]
	if r.tracks.is_empty():
		info.skipped = "no music"
		return
	r.play("title")
	_go(r, 1.0)
	m.mode = "run"
	r.play("run")
	_go(r, 2.0)
	var was := r.where()
	check(r.held and _hz() < 3000.0, "not held back")
	m.session.happened.emit({"e": "land", "quality": 1, "kind": "pop"})
	r._process(FRAME)
	near(r.where(), was + FRAME, 0.03, "it jumps, s")
	_go(r, 0.36)
	check(not r.held and _hz() > 14000.0, "it does not open")
	m.queue_free()


## A run that is begun again goes on with its song; practice, what is watched and a film are never held back.
func test_only_the_beginning_of_a_run_is_held_back() -> void:
	var a := await _radio()
	var m: Stand = a[0]
	var r: Radio = a[1]
	if r.tracks.is_empty():
		info.skipped = "no music"
		return
	r.play("title")
	_go(r, 1.0)
	m.mode = "run"
	r.play("run")
	_go(r, 1.5)
	m.session.happened.emit({"e": "land", "quality": 2, "kind": "pop"})
	_go(r, 3.0)
	var was := r.where()
	m.mode = "pause"
	r.play()
	_go(r, 0.5)
	m.mode = "run"
	r.play("run")
	_go(r, 0.5)
	check(not r.held and r.where() > was, "held back again after a pause")
	# the next run, after the result, is
	m.session.score.over = true
	_go(r, 1.2)
	m.mode = "result"
	r.play("run")
	_go(r, 4.0)
	check(not r.held, "held back over the result")
	m.session.score.over = false
	m.mode = "run"
	r.play("run")
	_go(r, 0.3)
	check(r.held, "the second run is not held back")
	between(r.where(), 12.0, 13.0, "it begins before its drop, s")
	m.queue_free()
	for how: String in ["practice", "watch"]:
		var b := await _radio()
		b[1].play("title")
		_go(b[1], 1.0)
		b[0].mode = how
		b[1].play("run")
		_go(b[1], 2.0)
		check(not b[1].held, "%s is held back" % how)
		b[0].queue_free()
	var c := await _radio()
	c[1].only = "write-it-down@12"
	c[1]._shuffle()
	c[0].mode = "run"
	c[1].play("run")
	_go(c[1], 2.0)
	check(not c[1].held, "a film is held back")
	near(_level(c[1]), Radio.UNDER, 0.1, "... or softer, dB")
	c[0].queue_free()


## (Until Dec 1 the songs that drive came first and the sparse ones last. Ryan, playing: "there's like a lot of like angry rock music": it is a plain shuffle now, each once; t179 has it. The songs still say how full they are: Calm first
## and Loud first go by it.)
func test_what_comes_is_a_plain_shuffle() -> void:
	var a := await _radio()
	var r: Radio = a[1]
	if r.tracks.is_empty():
		info.skipped = "no music"
		return
	var run: Array = r.tracks.filter(func(t): return t.get("role", "run") == "run")
	check(run.all(func(t): return t.get("full") != null), "the songs do not say how full they are: %s" % [run.map(func(t): return t.get("full"))])
	var first := {}
	for k in 60:
		r.role = "run"
		r._shuffle()
		first[r.order[0]] = true
		check(r.order.size() == run.size(), "%d of %d songs" % [r.order.size(), run.size()])
	check(first.size() == run.size(), "any of them may be first: %d of %d" % [first.size(), run.size()])
	a[0].queue_free()


## What was found in the songs (tools/audio/music_cues.py): most of those for runs open up somewhere, some bars after where they begin.
func test_the_songs_have_their_places() -> void:
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://audio/music_manifest.json"))
	var n := 0
	var with := 0
	for t: Dictionary in m.tracks:
		if t.get("role", "run") != "run":
			continue
		n += 1
		if t.get("drop") != null:
			with += 1
			between(float(t.drop) - float(t.intro), 2.0, 12.0, "%s: before it opens up, s" % t.title)
	check(with >= n - 2, "only %d of %d songs open up anywhere" % [with, n])


## A song is read before the picture it begins in (it took 10 to 15 ms of it: the one late picture after the page of the end, and one in the middle of a run where a song ends).
## Written before it. Real pictures pass here: it is read on a thread.
func test_a_song_is_read_before_it_comes() -> void:
	var a := await _radio()
	var m: Stand = a[0]
	var r: Radio = a[1]
	if r.tracks.is_empty():
		info.skipped = "no music"
		return
	# the first one, while the game is loading
	await _real(0.5)
	r.play("title")
	check(r.on and r.blocked == 0, "the title's first song was there: %d had to be read in their picture" % r.blocked)
	# title to run
	m.mode = "run"
	r.play("run")
	await _until_role(r, "run")
	check(r.role == "run" and r.on and r.blocked == 0, "the run's: %s, %d" % [r.role, r.blocked])
	var first: String = r.now.file
	# the end of the run, and the one that comes with the page
	m.session.score.over = true
	for i in 240:
		await _picture()
		if r.now.file != first:
			break
	check(r.now.file != first and r.blocked == 0, "the one that comes with the result: %d" % r.blocked)
	# a song that is over
	m.mode = "result"
	var was: String = r.now.file
	r.left = 1.0
	r.player.seek(maxf(0.0, r.player.stream.get_length() - 1.0))
	for i in 400:
		await _picture()
		if r.now.file != was:
			break
	check(r.now.file != was and r.blocked == 0, "and the next when one is over: %d" % r.blocked)
	# and what is played is what was chosen: every song of a run once, none twice running
	var heard: Array = []
	for k in 30:
		heard.append(r.now.file)
		await _real(0.15)
		r.next()
	for k in range(1, heard.size()):
		check(heard[k] != heard[k - 1], "never twice running: %d %s" % [k, heard[k].get_file()])
	m.queue_free()


## The threads are busy (a first start: they make what the graphics card has never seen): the song that has been asked for is waited for in silence, and not in the picture; and not for ever.
func test_a_song_that_is_not_there_yet() -> void:
	var a := await _radio()
	var m: Stand = a[0]
	var r: Radio = a[1]
	if r.tracks.is_empty():
		info.skipped = "no music"
		return
	await _real(0.4)
	r.play("title")
	await _real(0.3)
	r.unread = true                  # (as if the threads had not come to it)
	var was: String = r.now.file
	m.mode = "run"
	r.play("run")
	for i in int((Radio.FADE + 0.2) * 60.0):
		await _picture()
	check(r.now.file == was and r.vol == 0.0, "it waits, and nothing is heard meanwhile: %.2f" % r.vol)
	r.unread = false
	await _real(0.2)
	check(r.role == "run" and r.now.file != was and r.blocked == 0, "and comes when it is there: %s" % r.role)
	# it does not wait for ever
	r.unread = true
	var runs: String = r.now.file
	m.mode = "title"
	r.play("title")
	_go(r, Radio.FADE + Radio.SILENT + 0.3)
	check(r.role == "title" and r.now.file != runs, "after half a second of it, it is read there and then: %s" % r.role)
	m.queue_free()


## Wanted back before it has gone: the song that was there goes on, and no other is begun.
func test_back_before_it_has_gone() -> void:
	var a := await _radio()
	var r: Radio = a[1]
	if r.tracks.is_empty():
		info.skipped = "no music"
		return
	r.play("title")
	await _real(0.3)
	var was: String = r.now.file
	r.play("run")
	await _real(0.2)
	r.play("title")
	await _real(0.5)
	check(r.role == "title" and r.now.file == was and r.to_role == "", "the same song: %s" % r.now.file.get_file())
	a[0].queue_free()


## Pictures as slow as on a screen. (Nothing is drawn here, and a hundred pictures of a sixtieth of a second each pass in a hundredth of one: a thread that reads a file for
## 13 ms would be seven seconds late by the game's clock, which it is not.)
func _picture() -> void:
	OS.delay_msec(16)
	await tree.process_frame


func _real(secs: float) -> void:
	for i in int(ceil(secs * 60.0)):
		await _picture()


func _until_role(r: Radio, role: String) -> void:
	for i in 240:
		if r.role == role:
			return
		await _picture()
