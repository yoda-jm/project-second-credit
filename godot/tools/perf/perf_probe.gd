extends Node
## Where a game's frame time goes: runs its demo, then turns one costly feature off at a time and prints the frame time.
##   godot --path godot --disable-vsync --resolution 1920x1080 res://tools/perf/perf_probe.tscn -- --demo --locked --scene=res://x.tscn
## Real numbers need the GPU and nothing else running.

const SETTLE := 25
const SPAN := 70

var _frame := -200  # let the demo get going, then hold it still
var _step := 0
var _t0 := 0
var _undo := Callable()
var _steps: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			path = a.trim_prefix("--scene=")
	var game := (load(path) as PackedScene).instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	_steps = [["as it is", _nothing], ["no ssao", _ssao], ["no glow", _glow], ["no shadows", _shadows], ["hard sun shadow", _soft],
		["no local lights", _lights], ["no antialiasing", _aa], ["no transparents", _glass], ["half resolution", _half], ["as it is", _nothing]]


func _process(_d: float) -> void:
	Engine.max_fps = 0
	_frame += 1
	if _frame == -10:
		get_tree().paused = true
	if _frame == 0:
		_undo = _steps[_step][1].call()
	elif _frame == SETTLE:
		_t0 = Time.get_ticks_usec()
	elif _frame == SETTLE + SPAN:
		print("perf: %-18s %5.1f ms  %5d draws %8d triangles" % [_steps[_step][0], (Time.get_ticks_usec() - _t0) / 1000.0 / SPAN,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		if _undo.is_valid():
			_undo.call()
		_step += 1
		_frame = -1
		if _step == _steps.size():
			get_tree().quit()


func _all(type: String) -> Array:
	return get_tree().root.find_children("*", type, true, false)


func _nothing() -> Callable:
	return Callable()


func _env(prop: String) -> Callable:
	var e := (_all("WorldEnvironment")[0] as WorldEnvironment).environment
	var was = e.get(prop)
	e.set(prop, false)
	return func(): e.set(prop, was)


func _ssao() -> Callable:
	return _env("ssao_enabled")


func _glow() -> Callable:
	return _env("glow_enabled")


func _set_all(nodes: Array, prop: String, v: Variant) -> Callable:
	var was := []
	for n in nodes:
		was.append([n, n.get(prop)])
		n.set(prop, v)
	return func():
		for w in was:
			if is_instance_valid(w[0]):
				w[0].set(prop, w[1])


func _shadows() -> Callable:
	return _set_all(_all("Light3D"), "shadow_enabled", false)


func _soft() -> Callable:
	return _set_all(_all("DirectionalLight3D"), "light_angular_distance", 0.0)


func _lights() -> Callable:
	return _set_all(_all("OmniLight3D") + _all("SpotLight3D"), "visible", false)


func _aa() -> Callable:
	var v := get_viewport()
	var was := [v.use_taa, v.msaa_3d, v.screen_space_aa]
	v.use_taa = false
	v.msaa_3d = Viewport.MSAA_DISABLED
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	return func():
		v.use_taa = was[0]
		v.msaa_3d = was[1]
		v.screen_space_aa = was[2]


func _glass() -> Callable:
	return _set_all(_all("MeshInstance3D").filter(func(m): return String(m.name).contains("glass")), "visible", false)


func _half() -> Callable:
	var v := get_viewport()
	v.scaling_3d_scale = 0.5
	return func(): v.scaling_3d_scale = 1.0
