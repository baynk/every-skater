extends TestCase
## How the picture is made for a window of every size, and the sharpener over it.

const A := preload("res://src/art/art_director.gd")


func test_every_size_has_its_way() -> void:
	for q: Array in [[1280, 720], [1920, 1080], [2560, 1440], [2560, 1600], [3024, 1964], [3456, 2234], [3840, 2160], [5120, 2880]]:
		var size := Vector2(q[0], q[1])
		for fx: bool in [true, false]:
			var w := A.way(size, fx, fx)
			check(w.scale >= 0.34 and w.scale <= 1.0, "%s: scale %.2f" % [size, w.scale])
			check(size.y * w.scale <= 1296.5, "%s: %.0f lines inside" % [size, size.y * w.scale])
			check(w.mip <= -0.7 and w.mip > -2.4, "%s: textures read %.2f finer" % [size, w.mip])
			check(w.taa != (w.mode == Viewport.SCALING_3D_MODE_METALFX_TEMPORAL), "%s: pictures are added up in time once" % size)
			check(fx or w.mode != Viewport.SCALING_3D_MODE_METALFX_TEMPORAL, "%s: a scaler that is not there" % size)


func test_a_notebooks_whole_screen_gets_the_good_one() -> void:
	var w := A.way(Vector2(3024, 1964), true, true)
	check(w.mode == Viewport.SCALING_3D_MODE_METALFX_TEMPORAL, "mode %s" % w.mode)
	near(1964 * w.scale, A.BIG_LINES, 1.0, "lines inside")
	between(A.BIG_LINES, 900.0, 960.0, "lines inside")
	check(w.sharp > 0.5 and w.sharp < 0.8, "sharpened by %.2f" % w.sharp)
	var h := A.way(Vector2(1920, 1080), true, true)
	check(h.mode == Viewport.SCALING_3D_MODE_METALFX_TEMPORAL and h.scale == 1.0, "1080: %s" % h)
	var k := A.way(Vector2(5120, 2880), true, true)
	check(k.taa and k.sharp == 0.0, "5K: %s" % k)


func test_fewer_lines_when_asked() -> void:
	near(1080 * float(A.way(Vector2(1920, 1080), true, true, 720.0).scale), 720.0, 1.0, "lines inside")
	near(1964 * float(A.way(Vector2(3024, 1964), true, true, 800.0).scale), 800.0, 1.0, "lines inside")


func test_one_sharpener() -> void:
	var vp := SubViewport.new()
	holder.add_child(vp)
	A.sharpen(vp, 0.0)
	await holder.get_tree().process_frame
	check(vp.get_node_or_null(^"Sharp") == null, "one that does nothing")
	A.sharpen(vp, 0.5)
	await holder.get_tree().process_frame
	A.sharpen(vp, 0.6)
	await holder.get_tree().process_frame
	check(vp.get_child_count() == 1, "%d sharpeners" % vp.get_child_count())
	var l := vp.get_node(^"Sharp") as CanvasLayer
	check(l.layer < 0 and l.visible, "under what is written")
	near(float(((l.get_child(0) as ColorRect).material as ShaderMaterial).get_shader_parameter("amount")), 0.6, 1e-4, "amount")
	A.sharpen(vp, 0.0)
	check(not l.visible, "gone")


## Where every dot of the window is drawn few pictures are added up: the soft edges of shadows need more askings there, or they are hatched.
func test_soft_edges_are_asked_for_more_where_fewer_pictures_are_added_up() -> void:
	for q: Array in [[Vector2(1280, 720), true], [Vector2(1920, 1080), true], [Vector2(3024, 1964), false]]:
		var w := A.way(q[0], true, true)
		check((w.soft == RenderingServer.SHADOW_QUALITY_SOFT_HIGH) == q[1], "%s: %s" % [q[0], w])
