extends SceneTree
## The logo of Every (design/every/every-logo.svg, Ryan's order of Nov 29) as the game draws it: game/src/ui/every.res, white with its own shape, and game/src/ui/every_stroke.res, which says of every point of the
## script E how far along its stroke it lies (1 to 255; 0: none of it), so that it can be drawn as it was written. Nothing of its shape is changed.
##   godot --headless --path game -s ABS/tools/ui/logo.gd -- ABS/design/every/every-logo.svg [PICTURE.png]

const WIDE := 2000.0             # points across (the original is 1000)
const NEAR := 24.0               # of the original's: so far from the middle of the stroke
## The middle of the stroke, as a hand writes it, in points of a picture of it 3000 wide, from (990, 0)
const FROM := Vector2(990, 0)
const STROKE := [[765, 92], [752, 62], [728, 38], [690, 19], [640, 11], [590, 17], [535, 34], [480, 62], [428, 104], [388, 150], [366, 195], [358, 238], [366, 272], [388, 303], [420, 329], [465, 343], [515, 346],
	[560, 338], [598, 316], [617, 290], [612, 270], [590, 259], [550, 258], [500, 268], [445, 285], [390, 305], [330, 332], [265, 370], [205, 417], [150, 474], [105, 545], [78, 615], [72, 665], [84, 722], [114, 765],
	[160, 797], [215, 814], [275, 819], [345, 809], [420, 788], [495, 758], [565, 718], [625, 668], [675, 612], [710, 555], [727, 510]]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var img := Image.new()
	if img.load_svg_from_string(FileAccess.get_file_as_string(a[0]), WIDE / 1000.0) != OK:
		print("no logo at ", a[0])
		quit(1)
		return
	img.convert(Image.FORMAT_RGBA8)
	var k := WIDE / 3000.0
	var pts: Array = []
	var cum := [0.0]
	for i in STROKE.size():
		pts.append((Vector2(STROKE[i][0], STROKE[i][1]) + FROM) * k)
		if i > 0:
			cum.append(cum[-1] + pts[i].distance_to(pts[i - 1]))
	var far := NEAR * WIDE / 1000.0
	var order := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_L8)
	var box := Rect2i(Vector2i((FROM + Vector2(20, 0)) * k), Vector2i(Vector2(800, 835) * k)).grow(8)
	var most := 0.0
	var left := 0
	for y in range(maxi(0, box.position.y), mini(img.get_height(), box.end.y)):
		for x in range(maxi(0, box.position.x), mini(img.get_width(), box.end.x)):
			var p := Vector2(x + 0.5, y + 0.5)
			var best := 1.0e9
			var at := -1.0
			for i in pts.size() - 1:
				var ab: Vector2 = pts[i + 1] - pts[i]
				var t := clampf((p - pts[i]).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var d := p.distance_to(pts[i] + ab * t)
				# (where it crosses itself: what was written first)
				if d < best - 3.0:
					best = d
					at = (cum[i] + ab.length() * t) / cum[-1]
			if best <= far:
				order.set_pixel(x, y, Color8(1 + int(at * 254.0), 0, 0))
				if img.get_pixel(x, y).a > 0.5:
					most = maxf(most, best)
	# (what is written of it that the stroke does not reach)
	for y in range(0, img.get_height()):
		for x in range(box.position.x, box.end.x):
			if x < img.get_width() and img.get_pixel(x, y).a > 0.5 and order.get_pixel(x, y).r8 == 0:
				left += 1
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(1, 1, 1, c.a))
	img.generate_mipmaps()
	print("logo: %d x %d; the widest half of the stroke %.1f px of %.0f; points of it and of its neighbours in its box that the stroke does not reach: %d" % [img.get_width(), img.get_height(), most, far, left])
	ResourceSaver.save(ImageTexture.create_from_image(img), "res://src/ui/every.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(ImageTexture.create_from_image(order), "res://src/ui/every_stroke.res", ResourceSaver.FLAG_COMPRESS)
	# the engine's own boot image: the letters without the one that is written, where the splash has them, on its first colour
	var boot := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	boot.fill(Color(0.070, 0.062, 0.054))
	var small := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			small.set_pixel(x, y, Color(1.0, 0.99608, 0.98431, img.get_pixel(x, y).a if order.get_pixel(x, y).r8 == 0 else 0.0))
	small.resize(755, 210, Image.INTERPOLATE_LANCZOS)
	small.convert(Image.FORMAT_RGBA8)
	boot.convert(Image.FORMAT_RGBA8)
	boot.blend_rect(small, Rect2i(0, 0, 755, 210), Vector2i((1920 - 755) / 2, (1080 - 210) / 2))
	boot.convert(Image.FORMAT_RGB8)
	boot.save_png(ProjectSettings.globalize_path("res://icon/boot.png"))
	if a.size() > 1:
		var p := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
		for y in p.get_height():
			for x in p.get_width():
				var o := order.get_pixel(x, y).r8
				var al := img.get_pixel(x, y).a
				p.set_pixel(x, y, Color.from_hsv(o / 300.0, 1.0 if o > 0 else 0.0, 1.0).lerp(Color.BLACK, 1.0 - al) if al > 0.0 else Color.BLACK)
		p.save_png(a[1])
	quit()
