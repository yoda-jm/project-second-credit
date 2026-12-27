class_name CratesView3D
extends Node3D
## Crate Keeper in 3D: the puzzle as a lamp-lit corner of a harbour warehouse at dusk, seen from above at an angle.
## Photographed surfaces throughout (crates_photo.gd): brick walls under coping stones (warehouse_mesh.gd), worn boards,
## wet cobbles, crates that light up when they sit on a goal, the keeper leaning into the pushes, harbour goods around.
## Cell (x, y) is centred at world (x, 0, y).

const M := "res://games/crates/art/models/"
const MOVE_TIME := 0.14
const FOV := 30.0
const QUAY_Z := -2.75        ## the edge of the quay, the harbour beyond
const WATER := preload("res://games/crates/shaders/harbour_water.gdshader")

@export var game: CratesGame

var camera: Camera3D
var _board: Node3D
var _fx: CratesEffects
var _crates: Array[Node3D] = []    ## by crate index
var _crate_lit: Array[bool] = []
var _keeper: Node3D
var _anim: AnimationPlayer
var _anim_last := ""
var _slides: Array[Dictionary] = []  ## {node, from, to, t}
var _keeper_slide := {}
var _pushing_t := 0.0
var _time := 0.0
var _cam_target := Vector3.ZERO
var _smooth: Array = []
var _low := 0.0              ## 0 the board from above, 1 down among the crates (solved)
var _low_a := 0.0
var _low_at := Vector3.ZERO
var _lens_blur := CameraAttributesPractical.new()

static var _lenses: Array[StandardMaterial3D] = []


func _ready() -> void:
	game.view = self
	var env := Photo.environment(CratesPhoto.T + "harbour_dusk.hdr", 0.5, 0.7, 83.0)
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_hdr_threshold = 2.0
	env.ambient_light_color = Color(0.5, 0.66, 1.0)  # the clear sky overhead fills the shadows with blue
	env.ambient_light_sky_contribution = 0.45
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()  # the last of the sun, low over the quay
	sun.rotation_degrees = Vector3(-33, 58, 0)
	sun.light_color = Color(1.0, 0.85, 0.69)
	sun.light_energy = 4.4
	sun.light_angular_distance = 0.6
	sun.shadow_enabled = true
	sun.shadow_blur = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 26.0
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = FOV
	_lens_blur.dof_blur_far_distance = 3.2
	_lens_blur.dof_blur_far_transition = 5.0
	camera.attributes = _lens_blur
	camera.current = true
	add_child(camera)
	_fx = CratesEffects.new()
	add_child(_fx)
	game.puzzle_started.connect(_on_puzzle)
	if game.engine:
		_on_puzzle(game.engine)


func _enter_tree() -> void:
	_smooth = Photo.smooth_view(get_viewport())


func _exit_tree() -> void:
	Photo.restore_view(get_viewport(), _smooth)


func _scene(name: String) -> Node3D:
	var path := M + name + ".glb"
	if ResourceLoader.exists(path):
		var m := (load(path) as PackedScene).instantiate() as Node3D
		CratesPhoto.photo().dress(m, name)
		return m
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.8, 0.8, 0.8)
	mi.mesh = b
	mi.position.y = 0.4
	n.add_child(mi)
	return n


func screen_to_cell(screen: Vector2):
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	if absf(dir.y) < 0.001:
		return null
	var t := -from.y / dir.y
	var hit := from + dir * t
	var c := Vector2i(roundi(hit.x), roundi(hit.z))
	return c if game.engine.level.inside(c) or game.engine.crate_at(c) >= 0 else null


func _on_puzzle(e: CratesEngine) -> void:
	if _board:
		_board.queue_free()
	_board = Node3D.new()
	add_child(_board)
	_crates.clear()
	_crate_lit.clear()
	_slides.clear()
	e.event.connect(_on_event)
	var lv := e.level
	_build_warehouse(lv)
	for g in lv.goals:
		var n := _scene("goal")
		n.position = Vector3(g.x, 0.01, g.y)
		_board.add_child(n)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.5, 0.18)
		l.light_energy = 0.22
		l.omni_range = 1.1
		l.position = Vector3(g.x, 0.3, g.y)
		_board.add_child(l)
	for i in e.crates.size():
		var n := _scene("crate_%d" % (i % 3))
		n.position = Vector3(e.crates[i].x, 0, e.crates[i].y)
		n.rotation.y = float(i % 4) * PI * 0.5
		_board.add_child(n)
		Photo.seed_of(n, 0.0)
		_crates.append(n)
		_crate_lit.append(false)
		_light_crate(i, false)
		_set_lit(i, e.goals.has(e.crates[i]))
	_keeper = _scene("keeper")
	_keeper.scale = Vector3.ONE * 1.3
	_keeper.position = Vector3(e.keeper.x, 0, e.keeper.y)
	_board.add_child(_keeper)
	_anim = _keeper.find_child("AnimationPlayer", true, false)
	if _anim:
		for a in _anim.get_animation_list():
			_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR if a in ["idle", "walk", "push", "cheer"] else Animation.LOOP_NONE
	_anim_last = ""
	_dress_quay(lv)
	_cam_target = Vector3(lv.w * 0.5 - 0.5, 0, lv.h * 0.5 - 0.5)
	_place_camera(e)


## The brickwork, the coping stones, the boards of the room and the wet cobbles round it.
func _build_warehouse(lv: CratesLevel) -> void:
	var wm := WarehouseMesh.new(lv)
	var ph := CratesPhoto.photo()
	var boards := ph.material("floor").duplicate() as ShaderMaterial
	boards.set_shader_parameter("has_marks", true)
	boards.set_shader_parameter("t_marks", wm.floor_marks())
	boards.set_shader_parameter("marks_box", Vector4(-0.5, -0.5, lv.w, lv.h))
	for part in [[wm.bricks(), ph.material("brick")], [wm.coping(), ph.material("cope")], [wm.footing(), ph.material("footing")], [wm.floor_mesh(), boards]]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.material_override = part[1]
		_board.add_child(mi)
	var at := wm.nails()
	var stud := CylinderMesh.new()
	stud.top_radius = 0.0075
	stud.bottom_radius = 0.0085
	stud.height = 0.0016
	stud.radial_segments = 8
	stud.rings = 1
	stud.material = ph.material("iron")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = stud
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(at[i].x, 0.0006, at[i].y)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	_board.add_child(mmi)
	var kerb := MeshInstance3D.new()
	kerb.mesh = wm.kerb(-22.0, lv.w + 22.0, QUAY_Z)
	kerb.material_override = ph.material("cope")
	_board.add_child(kerb)
	var water := MeshInstance3D.new()
	var wp := PlaneMesh.new()
	wp.size = Vector2(160, 90)
	water.mesh = wp
	water.position = Vector3(lv.w * 0.5, -0.75, QUAY_Z - 45.0)
	var wmat := ShaderMaterial.new()
	wmat.shader = WATER
	wmat.set_shader_parameter("quay_z", QUAY_Z - 0.3)
	water.material_override = wmat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_board.add_child(water)


## The cobbles, stained where the walls and the goods stand (x, z, radius).
func _lay_ground(lv: CratesLevel, stood: Array[Vector3]) -> void:
	var area := Rect2(-5, QUAY_Z, lv.w + 9, lv.h + 4 - QUAY_Z)
	var m := CratesPhoto.photo().material("cobble").duplicate() as ShaderMaterial
	m.set_shader_parameter("has_marks", true)
	m.set_shader_parameter("t_marks", WarehouseMesh.new(lv).ground_marks(area, stood))
	m.set_shader_parameter("marks_box", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	m.set_shader_parameter("marks_pale", Color(0.3, 0.28, 0.25))
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(lv.w + 44, lv.h + 24)
	ground.mesh = pm
	ground.material_override = m
	ground.position = Vector3(lv.w * 0.5, -0.1, QUAY_Z + 0.24 + pm.size.y * 0.5)
	_board.add_child(ground)


## Harbour goods stacked round the walls, and the street lamps.
func _dress_quay(lv: CratesLevel) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = lv.w * 131 + lv.h
	# goods stand together as they were unloaded, with bare quay between the groups
	var groups := [["barrel", "barrel", "sack_pile", "barrel_down"], ["tarp_stack", "rope_coil"], ["crate_stack", "pallet", "sack_pile"],
			["bollard", "rope_coil"], ["pallet", "barrel", "crate_stack"], ["anchor", "rope_coil"], ["tarp_stack", "barrel", "barrel"], ["bollard"]]
	var sizes := {"barrel": 0.31, "barrel_down": 0.42, "rope_coil": 0.42, "sack_pile": 0.5, "pallet": 0.62, "crate_stack": 0.6, "tarp_stack": 0.78, "bollard": 0.4, "anchor": 0.55}
	var taken: Array[Vector3] = []   # x, z, radius
	var lamps := [Vector3(-1.05, 0, -0.9), Vector3(lv.w + 0.05, 0, -0.9), Vector3(-1.05, 0, lv.h - 0.1), Vector3(lv.w + 0.05, 0, lv.h - 0.1)]
	for p in lamps:
		taken.append(Vector3(p.x, p.z, 0.2))
	for gi in groups.size():
		var side := [2, 3, 1, 0, 3, 1, 2, 0][gi] as int
		var t := rng.randf_range(0.05, 0.4) if gi < 4 else rng.randf_range(0.6, 0.95)
		var hub := [Vector2(-0.5 + t * lv.w, -1.7), Vector2(-0.5 + t * lv.w, lv.h + 0.75), Vector2(-2.0, t * lv.h), Vector2(lv.w + 1.0, t * lv.h)][side] as Vector2
		for kind: String in groups[gi]:
			var r: float = sizes[kind]
			var p := Vector2.INF
			for tries in 40:                     # as near the group's middle as there is room
				var q := hub + Vector2.from_angle(rng.randf() * TAU) * (0.05 * tries)
				var hall := Rect2(-0.5, -0.5, lv.w, lv.h).grow(r + 0.05)
				var free := q.y - r > QUAY_Z + 0.3 and not hall.has_point(q)
				for o in taken:
					free = free and q.distance_to(Vector2(o.x, o.y)) > r + o.z
				if free:
					p = q
					break
			if p == Vector2.INF:
				continue
			taken.append(Vector3(p.x, p.y, r))
			var n := _scene(kind.trim_suffix("_down"))
			n.position = Vector3(p.x, -0.1, p.y)
			n.rotation.y = rng.randf() * TAU
			if kind == "barrel_down":            # rolled on its side
				n.rotation.x = PI * 0.5
				n.position += Vector3(sin(n.rotation.y), 0, cos(n.rotation.y)) * -0.37 + Vector3(0, 0.258, 0)
			elif kind == "barrel":
				n.scale = Vector3.ONE * rng.randf_range(0.82, 1.06)
			_board.add_child(n)
			Photo.seed_of(n, rng.randf() * 6.0)
	var stood: Array[Vector3] = []
	for q in taken:
		stood.append(Vector3(q.x, q.y, q.z * 0.62))
	_lay_ground(lv, stood)
	for corner: Vector3 in lamps:
		var lp := _scene("lamp_post")
		lp.position = corner + Vector3(0, -0.1, 0)
		_board.add_child(lp)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.68, 0.36)
		l.light_energy = 1.8
		l.light_size = 0.06
		l.light_specular = 0.15
		l.omni_range = 5.5
		l.omni_attenuation = 1.4
		l.position = corner + Vector3(0, 1.72, 0)
		_board.add_child(l)


## A crate on its goal: the lamps light up and the straps turn green.
func _set_lit(i: int, on: bool) -> void:
	if _crate_lit[i] == on:
		return
	_crate_lit[i] = on
	_light_crate(i, on)


func _light_crate(i: int, on: bool) -> void:
	for c in _crates[i].find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for k in mi.mesh.get_surface_count():
			match mi.mesh.surface_get_material(k).resource_name:
				"strap_band": mi.set_surface_override_material(k, CratesPhoto.photo().material("band_green" if on else "band_red", "crate_%d" % (i % 3)))
				"lamp_lens": mi.set_surface_override_material(k, _lens(on))


static func _lens(on: bool) -> StandardMaterial3D:
	if _lenses.is_empty():
		for lit in 2:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.03, 0.09, 0.045) if lit == 0 else Color(0.2, 0.8, 0.35)
			m.roughness = 0.14
			m.emission_enabled = lit == 1
			m.emission = Color(0.25, 1.0, 0.42)
			m.emission_energy_multiplier = 3.0
			_lenses.append(m)
	return _lenses[int(on)]


func _on_event(kind: String, d: Dictionary) -> void:
	var e := game.engine
	match kind:
		"move", "undo":
			_keeper_slide = {"from": Vector3(d["from"].x, 0, d["from"].y), "to": Vector3(d["to"].x, 0, d["to"].y), "t": 0.0}
			var ci: int = d["pushed"]
			if ci >= 0:
				var n: Node3D = _crates[ci]
				_slides.append({"node": n, "from": n.position, "to": Vector3(e.crates[ci].x, 0, e.crates[ci].y), "t": 0.0, "i": ci})
				_pushing_t = 0.35
				_fx.scuff(n.position + Vector3(0, 0.05, 0))
		"redo":
			pass
		"on_goal":
			var ci: int = d["crate"]
			get_tree().create_timer(MOVE_TIME).timeout.connect(func():
				if ci < _crates.size():
					_set_lit(ci, true)
					_fx.glow(_crates[ci].position + Vector3(0, 0.5, 0)))
		"off_goal":
			var ci2: int = d["crate"]
			_set_lit(ci2, false)
		"restart":
			_on_puzzle(e)
		"solved":
			for c in _crates:
				_fx.glow(c.position + Vector3(0, 0.6, 0))


func _process(delta: float) -> void:
	_time += delta
	var e := game.engine
	if e == null or _keeper == null:
		return
	# the keeper glides to his cell and faces the way he walks
	if not _keeper_slide.is_empty():
		_keeper_slide["t"] += delta / MOVE_TIME
		var k := clampf(_keeper_slide["t"], 0.0, 1.0)
		_keeper.position = (_keeper_slide["from"] as Vector3).lerp(_keeper_slide["to"], k)
		if k >= 1.0:
			_keeper_slide = {}
	else:
		_keeper.position = Vector3(e.keeper.x, 0, e.keeper.y)
	var f := e.face
	_keeper.rotation.y = lerp_angle(_keeper.rotation.y, atan2(float(f.x), float(f.y)), minf(1.0, delta * 16.0))
	var keep: Array[Dictionary] = []
	for s in _slides:
		s["t"] += delta / MOVE_TIME
		var k := clampf(s["t"], 0.0, 1.0)
		var n: Node3D = _crates[s["i"]] if s["i"] < _crates.size() else s["node"]
		if not is_instance_valid(n):
			continue
		n.position = (s["from"] as Vector3).lerp(s["to"], k)
		var sq := sin(k * PI) * 0.06
		n.scale = Vector3(1.0 + sq, 1.0 - sq, 1.0 + sq)
		if k < 1.0:
			keep.append(s)
		else:
			n.scale = Vector3.ONE
	_slides = keep
	# snap anything the slides don't own (undo, restart) to the engine's cells
	if _slides.is_empty():
		for i in _crates.size():
			_crates[i].position = Vector3(e.crates[i].x, 0, e.crates[i].y)
			_set_lit(i, e.goals.has(e.crates[i]))
	_pushing_t = maxf(0.0, _pushing_t - delta)
	var want := "idle"
	if e.solved:
		want = "cheer"
	elif _pushing_t > 0.0:
		want = "push"
	elif not _keeper_slide.is_empty():
		want = "walk"
	if _anim and want != _anim_last and _anim.has_animation(want):
		_anim_last = want
		_anim.play(want, 0.1)
		_anim.speed_scale = {"walk": 1.36, "push": 2.2}.get(want, 1.0)
	_place_camera(e)


func _place_camera(e: CratesEngine) -> void:
	var lv := e.level
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var need := maxf(lv.h * 0.5 + 1.0, (lv.w * 0.56 + 0.8) / aspect)
	var dist := need / tan(deg_to_rad(FOV * 0.5))
	var high := _cam_target + Vector3(0, 0.83, 0.56).normalized() * dist
	var look := _cam_target + Vector3(0, 0, -0.12)
	# solved: the camera comes down among the crates and drifts round the keeper
	var t := game.solved_time() - 0.7
	var k := smoothstep(0.0, 2.6, t) if t > 0.0 else 0.0
	_low = move_toward(_low, k, 1.0 if k > _low else get_process_delta_time() * 1.6)
	var eye := high
	if _low > 0.0:
		if t > 0.0:
			_low_at = _keeper.position
			for c in _crates:
				if c.position.distance_to(_keeper.position) < 1.2:
					_low_at = c.position
			# from the open side of the room, a little round from the keeper's back
			var mid := _cam_target - _low_at
			_low_a = atan2(mid.x, mid.z + 0.4) + 0.55 + 0.1 * t
		var near := _low_at + Vector3(0, 0.45, 0)
		var low := near + Vector3(sin(_low_a) * 2.5, 1.15, cos(_low_a) * 2.5)
		eye = high.lerp(low, _low)
		look = look.lerp(near, minf(1.0, _low * 1.4))
	camera.fov = lerpf(FOV, 38.0, _low)
	camera.position = eye
	camera.look_at(look, Vector3.UP)
	_lens_blur.dof_blur_far_enabled = _low > 0.3 and not Look.compat()
	_lens_blur.dof_blur_amount = 0.09 * _low
