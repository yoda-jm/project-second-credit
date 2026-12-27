extends Node
## Runs a scene and saves selected frames as PNG, then quits. Driven by tools/capture.sh:
##   godot --path godot --fixed-fps 60 res://tools/capture/capture.tscn -- --scene=res://x.tscn --frames=60 --every=60 --out=/abs/dir
## Frames are counted from the end: frame N (the last) is always saved, then N-every, N-2*every, ...
## --warp=W fast-forwards: the first W frames run at 10x time scale (so they cover 10*W frames of game time),
## which gets a slow software capture to a late moment quickly. --nohud=1 hides every CanvasLayer (clean card shots).
## --from=N saves nothing before frame N (a clip from the middle of a demo); --jpg=1 writes JPEG,
## many times faster than PNG.
## --cam=x,y,z,tx,ty,tz,fov looks from a fixed camera (close-ups of assets), keeping the scene's own depth of field off.
## The mean frame time over the second half of the run is printed ("capture: 8.1 ms/frame"): real with --gpu and no --every.

var _frames: int = 60
var _every: int = 60
var _from: int = 0
var _jpg := false
var _out: String = ""
var _frame: int = 0
var _warp: int = 0
var _nohud := false
var _cam := PackedFloat64Array()
var _cam_node: Camera3D
var _t0 := 0


func _ready() -> void:
	var scene_path: String = ProjectSettings.get_setting("application/run/main_scene")
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() != 2:
			continue
		match kv[0]:
			"scene": scene_path = kv[1]
			"frames": _frames = maxi(1, kv[1].to_int())
			"every": _every = maxi(1, kv[1].to_int())
			"jpg": _jpg = kv[1] == "1"
			"from": _from = kv[1].to_int()
			"out": _out = kv[1]
			"warp": _warp = maxi(0, kv[1].to_int())
			"nohud": _nohud = kv[1] == "1"
			"cam": _cam = kv[1].split_floats(",")
	if _out.is_empty():
		push_error("capture: --out=<dir> is required")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	var settings := get_node_or_null("/root/Settings")
	if settings:
		settings.show_fps = false  # the player's fps counter stays out of captures (not saved)
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("capture: cannot load %s" % scene_path)
		get_tree().quit(2)
		return
	# Make the captured scene the current scene, as if it had been run directly.
	var scene := packed.instantiate()
	get_tree().root.add_child.call_deferred(scene)
	(func() -> void: get_tree().current_scene = scene).call_deferred()


func _process(_delta: float) -> void:
	_frame += 1
	Engine.max_fps = 0  # Settings caps at the display rate: not for a measure
	if _frame <= _warp:
		Engine.time_scale = 10.0
	elif _frame == _warp + 1:  # after that the game may slow time itself
		Engine.time_scale = 1.0
	if _cam.size() == 7:
		_look()
	if _frame == _frames / 2:
		_t0 = Time.get_ticks_usec()
	elif _frame == _frames - 1 and _t0 > 0:
		print("capture: %.1f ms/frame" % ((Time.get_ticks_usec() - _t0) / 1000.0 / maxi(1, _frame - _frames / 2)))
	if _frame >= _from and (_frames - _frame) % _every == 0:
		if _nohud:
			for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
				(layer as CanvasLayer).visible = false
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		if _jpg:
			image.save_jpg(_out.path_join("frame%05d.jpg" % _frame), 0.96)
		else:
			image.save_png(_out.path_join("frame%05d.png" % _frame))
	if _frame >= _frames:
		get_tree().quit()


func _look() -> void:
	if _cam_node == null:
		_cam_node = Camera3D.new()
		_cam_node.near = 0.02
		_cam_node.fov = _cam[6]
		get_tree().root.add_child(_cam_node)
	_cam_node.look_at_from_position(Vector3(_cam[0], _cam[1], _cam[2]), Vector3(_cam[3], _cam[4], _cam[5]))
	_cam_node.make_current()
