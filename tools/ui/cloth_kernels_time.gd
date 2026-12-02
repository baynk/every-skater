extends SceneTree
## How long the cloth's kernels take to be made: from GLSL to SPIR-V, from SPIR-V to what the card takes, the pipeline. Needs a graphics card:
##   .venv/bin/python tools/gpu.py run -- godot --embedded -d --ignore-error-breaks --audio-driver Dummy --path work/snap/screens -s $PWD/tools/ui/cloth_kernels_time.gd < /dev/null

func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	for i in 10:
		await process_frame
	var rd := RenderingServer.get_rendering_device()
	if rd == null:
		print("KERNELS no graphics card")
		quit(1)
		return
	var all := FileAccess.get_file_as_bytes(ClothSim.DATA)
	var n := all.decode_u32(0)
	var c := ClothSim.new()
	c.head = JSON.parse_string(all.slice(4, 4 + n).get_string_from_utf8())
	var t0 := Time.get_ticks_usec()
	c._bunch(all, 4 + n)
	var bunch := Time.get_ticks_usec() - t0
	var sum := {"source": 0, "spirv": 0, "spirv bytes": 0, "shader": 0, "pipeline": 0, "binary": 0, "binary bytes": 0, "from binary": 0}
	for k: String in ["skin", "lay", "normals", "gap", "predict", "solve", "final", "mend", "cover", "out"]:
		var t := Time.get_ticks_usec()
		var src := RDShaderSource.new()
		src.source_compute = ClothKernels.source(k, c.head)
		var a := Time.get_ticks_usec()
		var spv := rd.shader_compile_spirv_from_source(src)
		var b := Time.get_ticks_usec()
		var sh := rd.shader_create_from_spirv(spv, "cloth_" + k)
		var d := Time.get_ticks_usec()
		var p := rd.compute_pipeline_create(sh)
		var e := Time.get_ticks_usec()
		var bin := rd.shader_compile_binary_from_spirv(spv, "cloth_" + k)
		var f := Time.get_ticks_usec()
		var sh2 := rd.shader_create_from_bytecode(bin)
		var g := Time.get_ticks_usec()
		sum.source += a - t
		sum.spirv += b - a
		sum.shader += d - b
		sum.pipeline += e - d
		sum.binary += f - e
		sum["from binary"] += g - f
		sum["spirv bytes"] += spv.bytecode_compute.size()
		sum["binary bytes"] += bin.size()
		print("KERNEL %-8s glsl to spirv %6.1f ms, shader %6.1f ms, pipeline %6.1f ms, binary %6.1f ms, from binary %6.1f ms; %d bytes" % [k, (b - a) / 1000.0, (d - b) / 1000.0, (e - d) / 1000.0, (f - e) / 1000.0, (g - f) / 1000.0, spv.bytecode_compute.size()])
		rd.free_rid(p)
		rd.free_rid(sh)
		if sh2.is_valid():
			rd.free_rid(sh2)
	print("KERNELS ", JSON.stringify(sum), " bunch %.1f ms" % (bunch / 1000.0))
	quit()
