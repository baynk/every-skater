extends Node
## Step, press and replay the real game. Lives in the game itself so it drives the shipped app.
##
##   Tailrace -- --drive=7777          wait for commands on 127.0.0.1:7777, frozen between steps
##   Tailrace -- --replay=run.json     play recorded key (and gamepad) events back, by frame number
##   Tailrace -- --record=run.json     save every key event of a live session by frame number
##   Tailrace -- --fpslog=fps.json     log every frame time of a live session
##   add --state to let the "state" command answer (tests only; critics play without it)
## A game whose port is taken leaves at once (nobody could ever close it), one nobody has been connected to for 45 minutes as well
## (--drive_idle=SECONDS): tools/tests/test_drive.py.
## Use with --fixed-fps 60 so a frame is a frame.

const NAMES := {
	"space": KEY_SPACE, "enter": KEY_ENTER, "esc": KEY_ESCAPE, "shift": KEY_SHIFT, "tab": KEY_TAB, "backspace": KEY_BACKSPACE,
	"up": KEY_UP, "down": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT,
}
## A gamepad's parts, by what the game uses them for (Controls): sticks are -1..1 (down and right are plus), a button is 1 or 0.
const PAD_AXES := {"lx": JOY_AXIS_LEFT_X, "ly": JOY_AXIS_LEFT_Y, "push": JOY_AXIS_TRIGGER_RIGHT}
const PAD_BUTTONS := {"pop": JOY_BUTTON_A, "flip": JOY_BUTTON_X, "grab": JOY_BUTTON_B, "lock": JOY_BUTTON_Y, "turn_l": JOY_BUTTON_LEFT_SHOULDER, "turn_r": JOY_BUTTON_RIGHT_SHOULDER}
const PAD_DEVICE := 7            # none that is plugged in

var frame := 0
var opts := {}
var driving := false
var server: TCPServer
var peer: StreamPeerTCP
var buf := ""
var frames_left := 0
var dark := false                # stepping a long way on without drawing it
var held := {}
var rec: Array = []
var replay: Array = []
var replay_i := 0
var replay_end := -1
var fps_log: PackedFloat32Array = []
var last_us := 0
var marks: Array = []            # [what, pictures logged until then]: title, run, result ...
var written := false
var unseen := 0                  # frames of the log in which the window could not be seen: such a log proves nothing
var strip := {}
var film_keys: Array = []
var strip_imgs: Array[Image] = []
var errors := 0
var quitting := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	process_physics_priority = -1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Controls.install()
	if opts.has("drive"):
		driving = true
		server = TCPServer.new()
		var err := server.listen(int(opts.drive), "127.0.0.1")
		print("DRIVE listening on ", opts.drive, " err ", err)
		if err != OK:
			driving = false
			Buses.leave.call_deferred(get_tree(), 3)
	if opts.has("replay"):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(opts.replay))
		replay = d.events
		replay_end = int(d.get("frames", 0))
		print("REPLAY ", replay.size(), " events, ", replay_end, " frames")
	if opts.has("fpslog"):
		RenderingServer.frame_post_draw.connect(_on_drawn)
	if driving:
		RenderingServer.frame_post_draw.connect(_strip_drawn)
	if DisplayServer.get_name() != "headless" and (driving or OS.has_feature("movie")):
		add_child(Painter.new())


## The system stops drawing a window nobody can see: covered by another, or the display asleep. A film or a player
## stepping through the game would then get the same old picture again and again. So it is drawn anyway.
class Painter extends Node:
	var drawn := 0            # pictures drawn this way

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = 1 << 20

	func _process(dt: float) -> void:
		if not DisplayServer.window_can_draw() and RenderingServer.render_loop_enabled:
			# after everything that was put off to the end of this frame (skeletons, canvas items) and after moved nodes
			# have been handed to the renderer: timers run after both, still in this frame. A deferred call runs before the
			# second, and shows this frame's bones in the last frame's place.
			get_tree().create_timer(0.0, true, false, true).timeout.connect(_paint.bind(dt), CONNECT_ONE_SHOT)

	func _paint(dt: float) -> void:
		drawn += 1
		RenderingServer.force_draw(false, dt)


func opt(k: String, d := "") -> String:
	return opts.get(k, d)


static func keycode(n: String) -> int:
	n = n.to_lower()
	if NAMES.has(n):
		return NAMES[n]
	if n.length() == 1:
		return n.to_upper().unicode_at(0)
	return OS.find_keycode_from_string(n)


func send_key(name: String, down: bool) -> void:
	if held.get(name, false) == down:
		return
	held[name] = down
	var e := InputEventKey.new()
	e.physical_keycode = keycode(name)
	e.keycode = e.physical_keycode
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	rec.append([frame, name, down])


## Parts of a gamepad as if somebody moved them: [[part, value], ...].
func send_pad(parts: Array) -> void:
	for p: Array in parts:
		var e: InputEvent
		if PAD_AXES.has(p[0]):
			e = InputEventJoypadMotion.new()
			e.axis = PAD_AXES[p[0]]
			e.axis_value = float(p[1])
		elif PAD_BUTTONS.has(p[0]):
			e = InputEventJoypadButton.new()
			e.button_index = PAD_BUTTONS[p[0]]
			e.pressed = float(p[1]) > 0.5
			e.pressure = float(p[1])
		else:
			push_error("no such part of a gamepad: %s" % p[0])
			continue
		e.device = PAD_DEVICE
		Input.parse_input_event(e)
		rec.append([frame, "pad:" + String(p[0]), float(p[1])])
	Input.flush_buffered_events()


## What was kept of it: a key (down or up), or a part of a gamepad ("pad:lx", 0.4).
func send(what: String, v: Variant) -> void:
	if what.begins_with("pad:"):
		send_pad([[what.substr(4), float(v)]])
	else:
		send_key(what, bool(v))


func _input(event: InputEvent) -> void:
	Controls.note(event)
	if event is InputEventJoypadButton or event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		Controls.last_device_pad = true
	elif event is InputEventKey:
		Controls.last_device_pad = false
		if opts.has("record") and not event.echo and not driving:
			rec.append([frame, OS.get_keycode_string(event.physical_keycode).to_lower(), event.pressed])


func _process(_dt: float) -> void:
	frame += 1
	if not replay.is_empty() or replay_end > 0:
		while replay_i < replay.size() and int(replay[replay_i][0]) <= frame:
			send(replay[replay_i][1], replay[replay_i][2])
			replay_i += 1
		if replay_end > 0 and frame >= replay_end and not quitting:
			quitting = true
			_finish()
	if driving:
		if frames_left > 0:
			frames_left -= 1
			if dark and frames_left <= 10:
				dark = false
				RenderingServer.render_loop_enabled = true
			if frames_left > 0:
				return
			if not strip.is_empty():
				return           # answered after the last frame is drawn
			_reply({"ok": true, "frame": frame})
		if not quitting:
			_serve()


func _strip_drawn() -> void:
	if strip.is_empty():
		return
	strip.k += 1
	while not film_keys.is_empty() and int(film_keys[0][0]) <= int(strip.k):
		send_key(film_keys[0][1], film_keys[0][2])
		film_keys.remove_at(0)
	if strip.k % int(strip.every) == 0 or strip.k >= int(strip.n):
		var im := get_viewport().get_texture().get_image()
		var w := int(strip.w)
		im.resize(w, int(round(im.get_height() * float(w) / im.get_width())), Image.INTERPOLATE_LANCZOS)
		im.convert(Image.FORMAT_RGB8)
		strip_imgs.append(im)
	if strip.k >= int(strip.n):
		_save_strip()


func _save_strip() -> void:
	var cols := int(strip.cols)
	var w := strip_imgs[0].get_width()
	var h := strip_imgs[0].get_height()
	var rows := int(ceil(strip_imgs.size() / float(cols)))
	var sheet := Image.create(w * cols + 2 * (cols - 1), h * rows + 2 * (rows - 1), false, Image.FORMAT_RGB8)
	for i in strip_imgs.size():
		sheet.blit_rect(strip_imgs[i], Rect2i(0, 0, w, h), Vector2i((i % cols) * (w + 2), (i / cols) * (h + 2)))
	var path: String = strip.path
	if path.ends_with(".jpg"):
		sheet.save_jpg(path, 0.85)
	else:
		sheet.save_png(path)
	strip = {}
	film_keys = []
	strip_imgs.clear()
	frames_left = 0
	_reply({"ok": true, "frame": frame, "path": path})


## Blocks the game until a step command arrives.
func _serve() -> void:
	var alone := Time.get_ticks_msec()
	var most := 1000.0 * float(opts.get("drive_idle", "2700"))
	while true:
		if peer != null:
			peer.poll()
		if peer == null or peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			peer = null
			if server.is_connection_available():
				peer = server.take_connection()
				peer.set_no_delay(true)
				buf = ""
			elif Time.get_ticks_msec() - alone > most:
				print("DRIVE nobody there for ", opts.get("drive_idle", "2700"), " s")
				quitting = true
				_finish()
				return
			else:
				OS.delay_msec(2)
				DisplayServer.process_events()
				continue
		var n := peer.get_available_bytes()
		if n > 0:
			buf += peer.get_utf8_string(n)
		var nl := buf.find("\n")
		if nl < 0:
			OS.delay_msec(1)
			continue
		var line := buf.substr(0, nl)
		buf = buf.substr(nl + 1)
		var c = JSON.parse_string(line)
		if c == null:
			_reply({"ok": false, "error": "bad json"})
			continue
		if _command(c):
			return


## True when the game should run on.
func _command(c: Dictionary) -> bool:
	match c.get("cmd", ""):
		"key":
			send_key(c.k, c.down)
			_reply({"ok": true, "frame": frame})
		"pad":
			send_pad(c.set)
			_reply({"ok": true, "frame": frame})
		"step":
			frames_left = maxi(1, int(c.get("n", 1)))
			# a long way on: only the last few pictures are drawn
			dark = bool(c.get("dark", false)) and frames_left > 12
			RenderingServer.render_loop_enabled = not dark
			return true
		"filmkeys":
			film_keys = c.keys
			_reply({"ok": true})
		"strip":
			strip = {"n": maxi(1, int(c.get("n", 30))), "every": maxi(1, int(c.get("every", 5))), "cols": maxi(1, int(c.get("cols", 3))), "w": int(c.get("w", 640)), "path": c.path, "k": 0}
			frames_left = 1000000
			return true
		"shot":
			var im := get_viewport().get_texture().get_image()
			var w := int(c.get("w", 0))
			if w > 0:
				im.resize(w, int(round(im.get_height() * float(w) / im.get_width())), Image.INTERPOLATE_LANCZOS)
			if String(c.path).ends_with(".jpg"):
				im.convert(Image.FORMAT_RGB8)
				im.save_jpg(c.path, 0.9)
			else:
				im.save_png(c.path)
			_reply({"ok": true, "frame": frame, "path": c.path})
		"state":
			if opts.has("state"):
				var m := get_tree().current_scene
				_reply({"ok": true, "frame": frame, "state": m.call("drive_state") if m and m.has_method("drive_state") else {}})
			else:
				_reply({"ok": false, "error": "state is off"})
		"call":
			if opts.has("state"):
				var m := get_tree().current_scene
				_reply({"ok": true, "result": m.callv(c.method, c.get("args", []))})
			else:
				_reply({"ok": false, "error": "state is off"})
		"save":
			var fa := FileAccess.open(c.path, FileAccess.WRITE)
			fa.store_string(JSON.stringify({"frames": frame, "events": rec}))
			fa.close()
			_reply({"ok": true, "frames": frame, "events": rec.size()})
		"quit":
			_reply({"ok": true})
			quitting = true
			_finish()
			return true
		_:
			_reply({"ok": false, "error": "unknown command"})
	return false


func _reply(d: Dictionary) -> void:
	if peer != null and peer.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		peer.put_data((JSON.stringify(d) + "\n").to_utf8_buffer())


func _on_drawn() -> void:
	var now := Time.get_ticks_usec()
	if last_us > 0:
		fps_log.append((now - last_us) / 1000.0)
	last_us = now
	if not DisplayServer.window_can_draw():
		unseen += 1


func _finish() -> void:
	if opts.has("record"):
		var fa := FileAccess.open(opts.record, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"frames": frame, "events": rec}))
		fa.close()
	_write_fps()
	Buses.leave(get_tree())


func mark(what: String) -> void:
	marks.append([what, fps_log.size()])


func _write_fps() -> void:
	if not opts.has("fpslog") or written:
		return
	written = true
	var fa := FileAccess.open(opts.fpslog, FileAccess.WRITE)
	fa.store_string(JSON.stringify({"frame_ms": Array(fps_log), "unseen": unseen, "process_frames": frame, "marks": marks, "screen": [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y],
		"window": [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y], "window_mode": DisplayServer.window_get_mode(), "refresh": DisplayServer.screen_get_refresh_rate(),
		"scale": get_viewport().scaling_3d_scale, "scaling": get_viewport().scaling_3d_mode, "gpu": RenderingServer.get_video_adapter_name(), "vsync": DisplayServer.window_get_vsync_mode()}))
	fa.close()


# (a tape that is over leaves by itself)
func _exit_tree() -> void:
	_write_fps()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_finish()
