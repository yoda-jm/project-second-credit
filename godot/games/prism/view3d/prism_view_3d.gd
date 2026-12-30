class_name PrismView3D
extends Node3D
## Prism Breaker as a table game: a walnut tray lined with brass on a workbench, a slab of polished stone in it, and on the stone
## bricks of cast glass with a low sun behind them, so that the wall lies a second time on the floor as coloured light. A steel ball
## knocks them to splinters; the drones are spinning tops, the capsules enamelled barrels that roll down to the paddle.
## All that is glass, stone or steel is worked out from one map of the bricks (shaders/bench.gdshaderinc), kept up to date here.
## Field (x, y down) is world (x - 6.5, 0, y - 8.5); y up. A cleared wall ends close to its last brick, in slow motion.

const E = preload("res://games/prism/engine/prism_engine.gd")
const M := "res://games/prism/art/models/"
const BALL := 0.18             ## a little larger than the rules' ball, to be seen
const MAP := 64
const MAP_AT := Vector2i(24, 24)     ## the field's first column, and its first row (y = 0.0 of the field is row 20)
const CAPSULES := {"wide": ["W", Color(0.25, 0.55, 1.0)], "laser": ["L", Color(1.0, 0.25, 0.25)],
	"catch": ["C", Color(0.25, 1.0, 0.45)], "slow": ["S", Color(1.0, 0.6, 0.15)], "multi": ["M", Color(0.3, 0.95, 1.0)],
	"life": ["+", Color(0.6, 0.6, 0.7)], "break": ["B", Color(1.0, 0.35, 0.9)]}
## the wall in turn: the stone, where the sun stands (degrees round from the far side, and up), its colour, the sky's
const HOURS := [
	["carrara", -34.0, 33.0, Vector3(4.6, 3.95, 3.05), Vector3(0.24, 0.28, 0.35), Vector2(3.4, 1.2)],
	["travertine", 30.0, 30.0, Vector3(4.6, 3.6, 2.5), Vector3(0.24, 0.26, 0.31), Vector2(-3.2, 2.4)],
	["rose", -44.0, 27.0, Vector3(5.0, 3.6, 2.3), Vector3(0.22, 0.25, 0.32), Vector2(2.0, -0.8)],
	["carrara", 22.0, 25.0, Vector3(5.2, 3.3, 1.7), Vector3(0.20, 0.23, 0.32), Vector2(-2.6, 3.0)],
]
const CLEAR_TIME := 5.5       ## PrismGame waits as long

@export var game: PrismGame

var camera: Camera3D
var _lens: CameraAttributesPractical
var _env: Environment
var _was := []
var _sun: DirectionalLight3D
var _sun_flat: DirectionalLight3D
var _bars: Node3D
var _spares: Node3D
var _board: Node3D
var _chips: PrismChips
var _shared: Array[ShaderMaterial] = []      ## all that know the map and the sun
var _stone: ShaderMaterial
var _steel: ShaderMaterial
var _glass := {}           ## kind -> material
var _glass_mesh: Mesh
var _map: Image
var _map_tex: ImageTexture
var _bricks := {}          ## cell -> node
var _down := {}            ## cells whose brick stands on the stone
var _bumps := {}           ## cell -> seconds of a knock left
var _paddle: Node3D
var _mid: Node3D
var _ends: Array[Node3D] = []
var _pw := 2.0
var _recoil := 0.0
var _balls: Array[Node3D] = []
var _roll: Array[Vector3] = []
var _bolts: Array[Node3D] = []
var _capsules: Array[Node3D] = []
var _drones := {}          ## id -> node
var _doors: Array[Node3D] = []
var _gate_open := [0.0, 0.0]
var _exit: Node3D
var _exit_lamp: OmniLight3D
var _hour := []
var _to_sun := Vector3.UP
var _last := Vector3.ZERO   ## where the last brick stood
var _loose := Vector3.ZERO  ## the ball's way once the wall is down
var _time := 0.0
var _stage_t := 0.0
var _shake := 0.0
var _clear_t := -1.0
var _dist := 30.0
var _fit_aspect := 0.0


static func W(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x - 6.5, y, p.y - 8.5)


func _ready() -> void:
	_env = Photo.environment(PrismPhoto.T + "room.hdr", 1.0, 1.0)
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.03, 0.025, 0.02)
	_env.tonemap_exposure = 0.88
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.16
	_env.adjustment_contrast = 1.08
	_env.glow_enabled = true
	_env.glow_intensity = 0.25
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.6
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = _daylight(1)
	_sun_flat = _daylight(2)                          # the stone and the bench work out the window's bars themselves
	_sun_flat.shadow_blur = 2.0
	_sun_flat.shadow_caster_mask = 0xFFFFFFFF & ~4
	camera = Camera3D.new()
	camera.fov = 30
	camera.near = 0.2
	camera.far = 120.0
	camera.current = true
	add_child(camera)
	_lens = CameraAttributesPractical.new()
	_lens.dof_blur_amount = 0.09
	camera.attributes = _lens
	var under := CanvasLayer.new()
	under.layer = -1
	add_child(under)
	var film := ColorRect.new()
	film.set_anchors_preset(Control.PRESET_FULL_RECT)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film.material = ShaderMaterial.new()
	(film.material as ShaderMaterial).shader = load(PrismPhoto.SH + "film.gdshader")
	under.add_child(film)
	_was = Photo.smooth_view(get_viewport())
	_map = Image.create(MAP, MAP, false, Image.FORMAT_RGBA8)
	_map_tex = ImageTexture.create_from_image(_map)
	_chips = PrismChips.new()
	_shared.append_array(_chips.glass)
	_shared.append_array(_chips.light)
	add_child(_chips)
	for k in PrismPhoto.GLASS:
		if k in "SG":
			continue
		_glass[k] = _surface("glass")
		_glass[k].set_shader_parameter("tint", PrismPhoto.GLASS[k])
		_glass[k].set_shader_parameter("wired", 1.0 if k == "H" else 0.0)
	_steel = _surface("steel")
	_glass_mesh = _mesh_of("brick")
	_build_table()
	game.stage_started.connect(_on_stage)
	if game.engine:
		_on_stage(game.engine)


func _daylight(layer: int) -> DirectionalLight3D:
	var s := DirectionalLight3D.new()
	s.shadow_enabled = true
	s.light_angular_distance = 0.6
	s.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	s.directional_shadow_fade_start = 1.0
	s.shadow_bias = 0.05
	s.shadow_normal_bias = 1.5
	s.light_cull_mask = layer
	add_child(s)
	return s



func _exit_tree() -> void:
	Photo.restore_view(get_viewport(), _was)


func _surface(name: String) -> ShaderMaterial:
	var m := PrismPhoto.shader(name)
	_shared.append(m)
	return m


func _scene(name: String, mask := "") -> Node3D:
	var n: Node3D = (load(M + name + ".glb") as PackedScene).instantiate()
	PrismPhoto.dress(n, mask)
	return n


func _mesh_of(name: String) -> Mesh:
	var n: Node3D = (load(M + name + ".glb") as PackedScene).instantiate()
	var mesh: Mesh = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	n.free()
	return mesh


func _put(mesh: Mesh, mat: Material, at := Vector3.ZERO, to: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	to.add_child(mi)
	return mi


func _build_table() -> void:
	var slab := PlaneMesh.new()
	slab.size = Vector2(E.W + 0.02, E.H + 0.14)
	_stone = _surface("stone")
	_put(slab, _stone, Vector3(0, 0, 0.06)).layers = 2
	var top := PlaneMesh.new()
	top.size = Vector2(90, 60)
	var bench := _surface("bench")
	bench.set_shader_parameter("t_wood_nrm", PrismPhoto.tex("bench_nrm.jpg"))
	bench.set_shader_parameter("t_wood_rgh", PrismPhoto.tex("bench_rgh.jpg"))
	_put(top, bench, Vector3(0, -0.6, 0)).layers = 2
	var tray := _scene("frame", "frame")
	add_child(tray)
	var brass := _surface("brass")
	for n in tray.find_children("*", "MeshInstance3D", true, false):
		for i in (n as MeshInstance3D).mesh.get_surface_count():
			if (n as MeshInstance3D).mesh.surface_get_material(i).resource_name == "brass_strip":
				(n as MeshInstance3D).set_surface_override_material(i, brass)
	for i in 2:
		_doors.append(tray.find_child("gate_%d" % i, true, false))
	_exit = tray.find_child("exit", true, false)
	_exit_lamp = OmniLight3D.new()
	_exit_lamp.position = Vector3(6.75, 0.25, 7.5)
	_exit_lamp.light_color = Color(1.0, 0.75, 0.4)
	_exit_lamp.omni_range = 3.5
	_exit_lamp.visible = false
	add_child(_exit_lamp)
	PrismBench.build(self)
	_spares = Node3D.new()
	add_child(_spares)


func _put_brick(c: Vector2i, kind: String, there := true) -> void:
	var g: Vector3 = PrismPhoto.GLASS[kind]
	_map.set_pixelv(c, Color(g.x, g.y, g.z, 0.5 if kind in "SG" else 1.0) if there else Color(0, 0, 0, 0))


func _on_stage(e: PrismEngine) -> void:
	if _board:
		_board.queue_free()
	_board = Node3D.new()
	add_child(_board)
	_bricks.clear()
	_down.clear()
	_drones.clear()
	_balls.clear()
	_roll.clear()
	_bolts.clear()
	_capsules.clear()
	_bumps.clear()
	_chips.clear()
	_chips.rate = 1.0
	_clear_t = -1.0
	_stage_t = 0.0
	_loose = Vector3.ZERO
	e.event.connect(_on_event)
	_light(e.stage)
	_map.fill(Color(0, 0, 0, 0))
	for n in _spares.get_children():
		n.queue_free()
	for s in PrismBench.SPARES:                       # what is left of the glass, on the bench
		var c := MAP_AT + Vector2i(s[0], s[1])
		_put_brick(c, s[2])
		var mi := _put(_glass_mesh, _glass[s[2]], _cell_pos(Vector2i(s[0], s[1])) + Vector3(0, -0.6, 0), _spares)
		mi.rotation.y = sin(s[0] * 7.0 + s[1] * 3.0) * 0.05
		mi.set_instance_shader_parameter("seed", fmod(s[0] * 0.37 + s[1] * 0.71, 1.0) + 1.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in e.bricks:
		var kind: String = e.bricks[c]["kind"]
		var n: Node3D
		if kind in "SG":
			var id := "brick_steel" if kind == "S" else "brick_gold"
			n = _scene(id, id)
		else:
			var mi := MeshInstance3D.new()
			mi.mesh = _glass_mesh
			mi.material_override = _glass[kind]
			mi.set_instance_shader_parameter("seed", fmod(c.x * 0.618 + c.y * 0.271, 1.0) + 0.05)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n = mi
		n.rotation.y = sin(c.x * 12.9 + c.y * 78.2) * 0.014           # set down by hand
		_board.add_child(n)
		_bricks[c] = n
	_paddle = _scene("paddle", "paddle")
	_board.add_child(_paddle)
	_mid = _paddle.find_child("mid", true, false)
	_ends = [_paddle.find_child("end_l", true, false), _paddle.find_child("end_r", true, false)]
	_pw = e.paddle_w
	_fit_aspect = 0.0
	_update_bricks(0.0, e)
	_place_camera()


## Another wall, another hour of the day: the stone, the sun, and the window's shadow.
func _light(stage: int) -> void:
	_hour = HOURS[stage % HOURS.size()]
	var az := deg_to_rad(_hour[1])
	var el := deg_to_rad(_hour[2])
	_to_sun = Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	var c: Vector3 = _hour[3]
	var top := maxf(c.x, maxf(c.y, c.z))
	for s: DirectionalLight3D in [_sun, _sun_flat]:
		s.look_at_from_position(_to_sun * 20.0, Vector3.ZERO, Vector3.UP)
		s.light_energy = top
		s.light_color = Color(c.x / top, c.y / top, c.z / top).linear_to_srgb()
	var sky: Vector3 = _hour[4]
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(sky.x, sky.y, sky.z).linear_to_srgb()
	_env.ambient_light_energy = 1.0
	_chips.sun = _to_sun
	var bars := Vector4(_hour[5].x, _hour[5].y, 10.5, 0.30)
	for s in _shared:
		s.set_shader_parameter("sun_dir", _to_sun)
		s.set_shader_parameter("sun_col", c)
		s.set_shader_parameter("sky_col", sky)
		s.set_shader_parameter("bars", bars)
		s.set_shader_parameter("t_map", _map_tex)
		s.set_shader_parameter("env_energy", 1.0)
		s.set_shader_parameter("t_stone", PrismPhoto.tex(_hour[0] + "_col.jpg"))
		s.set_shader_parameter("stone_scale", 0.06)
	if _bars:
		_bars.queue_free()
	_bars = Node3D.new()                              # the window: only its shadow is ever seen
	add_child(_bars)
	var up := 16.0
	var away := Vector3(_to_sun.x, 0, _to_sun.z) / _to_sun.y * up
	for i in range(-3, 4):
		for flat in [false, true]:
			var b := BoxMesh.new()
			b.size = Vector3(bars.w * 2.0, 0.05, 90.0) if not flat else Vector3(90.0, 0.05, bars.w * 2.0)
			var at := Vector3(bars.x + i * bars.z, 0, 0) if not flat else Vector3(0, 0, bars.y + i * bars.z)
			var mi := _put(b, null, at + away + Vector3(0, up, 0), _bars)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			mi.layers = 4


func _cell_pos(c: Vector2i) -> Vector3:
	return W(Vector2(c.x + 0.5, E.TOP + c.y * 0.5 + 0.25))


func _tint(kind: String) -> Vector3:
	return PrismPhoto.GLASS[kind]


func _on_event(kind: String, d: Dictionary) -> void:
	var e := game.engine
	match kind:
		"brick":
			var c := Vector2i(d["col"], d["row"])
			if not _bricks.has(c):
				return
			if d["broken"]:
				_break(c, d["kind"])
				_shake = maxf(_shake, 0.10)
			else:
				_bumps[c] = 0.16
				if d["kind"] == "H" and e.bricks.has(c):
					var whole := 2 + mini(e.stage / 2, 3)
					var taken := whole - int(e.bricks[c]["hits"])
					(_bricks[c] as MeshInstance3D).set_instance_shader_parameter("crack", clampf(float(taken) / (whole - 1), 0.34, 1.0))
					_chips.shatter(_cell_pos(c), _tint("H"), _push(), 4, 0.6)
		"paddle":
			_recoil = 1.0
		"drone":
			_gate_open[E.GATES.find(d["x"])] = 1.4
		"drone_pop":
			_chips.shatter(W(d["pos"]), Vector3(0.9, 0.6, 0.3), _push(), 8, 0.8)
		"lose_ball":
			_shake = 0.35
		"cleared", "warp":
			_clear_t = 0.0
			if kind == "warp":
				_last = Vector3(6.0, 0, 7.5)


func _push() -> Vector3:
	var e := game.engine
	if e.balls.is_empty():
		return Vector3.ZERO
	var v: Vector2 = e.balls[0]["vel"]
	return Vector3(v.x, 0, v.y)


func _break(c: Vector2i, kind: String) -> void:
	_last = _cell_pos(c)
	# the ball has already turned back: the splinters go on the way it came
	_chips.shatter(_last, _tint(kind), Vector3(_push().x, 0, -_push().z), 64 if kind != "H" else 72)
	_bricks[c].queue_free()
	_bricks.erase(c)
	_down.erase(c)
	_bumps.erase(c)
	_put_brick(MAP_AT + c, "a", false)
	_map_tex.update(_map)


func _pool(arr: Array[Node3D], count: int, make: Callable) -> void:
	while arr.size() < count:
		var n: Node3D = make.call()
		_board.add_child(n)
		arr.append(n)
	for i in arr.size():
		arr[i].visible = i < count


func _process(delta: float) -> void:
	_time += delta
	_stage_t += delta
	var e := game.engine
	if e == null or _paddle == null:
		return
	var rate := 1.0
	if game.slow_for > 0.0 and _clear_t < 0.0:
		rate = 0.09
		_last = _cell_pos(game.last_brick())
	if _clear_t >= 0.0:
		_clear_t += delta
		rate = lerpf(0.09, 1.0, smoothstep(2.0, 3.8, _clear_t))
	_chips.rate = rate
	_update_bricks(delta, e)
	_update_paddle(delta, e)
	_update_balls(delta * rate, e)
	_update_bolts(e)
	_update_capsules(delta * rate, e)
	_update_drones(delta * rate, e)
	for i in 2:
		_gate_open[i] = maxf(0.0, _gate_open[i] - delta)
		_doors[i].position.y = move_toward(_doors[i].position.y, -0.47 if _gate_open[i] > 0.0 else 0.0, delta * 2.2)
	var discs := PackedVector4Array()
	for n: Node3D in _drones.values() + _capsules:
		if discs.size() < 8:
			discs.append(Vector4(n.position.x, n.position.z, 0.27, 0.42 if n.has_node("turning") else 0.46))
	while discs.size() < 8:
		discs.append(Vector4.ZERO)
	_stone.set_shader_parameter("discs", discs)
	_stone.set_shader_parameter("rail", Vector4(_paddle.position.x, _paddle.position.z, _pw * 0.5, 1.0 if _paddle.visible else 0.0))
	_exit.position.y = move_toward(_exit.position.y, -0.47 if e.warp_open else 0.0, delta * 1.4)
	_exit_lamp.visible = e.warp_open
	_exit_lamp.light_energy = 5.0 + 1.5 * sin(_time * 5.0)
	_shake = maxf(0.0, _shake - delta * 1.5)
	_place_camera()


## Bricks are set down from above, row by row; a knocked one rocks.
func _update_bricks(delta: float, e: PrismEngine) -> void:
	var changed := delta == 0.0
	for c in _bricks:
		var n: Node3D = _bricks[c]
		if not _down.has(c):
			var t := clampf((_stage_t - 0.1 - c.y * 0.07 - absf(c.x - 6) * 0.03) / 0.5, 0.0, 1.0)
			n.position = _cell_pos(c) + Vector3(0, 9.0 * (1.0 - t) * (1.0 - t * t), 0)
			n.visible = t > 0.0
			if t >= 1.0:
				_down[c] = true
				_put_brick(MAP_AT + c, e.bricks[c]["kind"])
				changed = true
		elif _bumps.has(c):
			_bumps[c] -= delta
			var k := maxf(_bumps[c], 0.0) / 0.16
			n.position = _cell_pos(c) + Vector3(0, 0, -0.035 * sin(k * PI))
			if k <= 0.0:
				_bumps.erase(c)
	if changed:
		_map_tex.update(_map)


func _update_paddle(delta: float, e: PrismEngine) -> void:
	_pw = move_toward(_pw, e.paddle_w, delta * 6.0)
	_recoil = maxf(0.0, _recoil - delta * 6.0)
	_paddle.position = W(Vector2(e.paddle_x, E.PADDLE_Y + 0.02 + 0.07 * sin(_recoil * PI)))
	_mid.scale.x = _pw - 0.94
	_ends[0].position.x = -(_pw - 0.94) * 0.5
	_ends[1].position.x = (_pw - 0.94) * 0.5
	_paddle.visible = e.phase != E.Phase.LOST and e.phase != E.Phase.OVER
	_paddle.rotation.y = lerp_angle(_paddle.rotation.y, clampf((e.paddle_x - e.target_x) * 0.05, -0.06, 0.06), minf(1.0, delta * 10.0))


func _update_balls(delta: float, e: PrismEngine) -> void:
	_pool(_balls, e.balls.size(), func():
		var n := _scene("ball")
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).set_surface_override_material(0, _steel)
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # the stone draws it
		n.scale = Vector3.ONE * (BALL / 0.15)
		_roll.append(Vector3.INF)
		return n)
	var beads := PackedVector4Array()
	var there: Array[Vector3] = []
	for i in e.balls.size():
		var b: Dictionary = e.balls[i]
		var p := W(b["pos"], BALL)
		if _clear_t >= 0.0:                                 # the rules have stopped; the ball rolls on
			_loose += Vector3(b["vel"].x, 0, b["vel"].y) * delta if b["held"] < -90.0 else Vector3.ZERO
			p += _loose if i == 0 else Vector3.ZERO
			p.x = clampf(p.x, -6.35, 6.35)
			p.z = maxf(p.z, -8.35)
		if p.z > 8.6:                                      # over the edge, into the gutter
			p.y = maxf(-0.1, BALL - (p.z - 8.6) * 1.4)
		var n := _balls[i]
		if _roll[i] != Vector3.INF:
			var step := p - _roll[i]
			step.y = 0.0
			if step.length() > 0.0001 and step.length() < 1.5:
				n.quaternion = (Quaternion(Vector3.UP.cross(step).normalized(), step.length() / E.BALL_R) * n.quaternion).normalized()
				n.scale = Vector3.ONE * (BALL / 0.15)
		_roll[i] = p
		n.position = p
		there.append(p)
		beads.append(Vector4(p.x, p.y, p.z, 1.0 if p.z < 8.6 else 0.0))
	while beads.size() < 6:
		beads.append(Vector4.ZERO)
	_chips.beads = there
	_stone.set_shader_parameter("beads", beads.slice(0, 6))


func _update_bolts(e: PrismEngine) -> void:
	_pool(_bolts, e.bolts.size(), func():
		var n := Node3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.028, 0.028, 0.8)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(9.0, 0.5, 0.25)
		_put(b, m, Vector3.ZERO, n).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return n)
	var beams := PackedVector4Array()
	for i in e.bolts.size():
		var p := W(e.bolts[i]["pos"], 0.27)
		_bolts[i].position = p
		if beams.size() < 8:
			beams.append(Vector4(p.x, p.z, 1.0, 0.0))
	while beams.size() < 8:
		beams.append(Vector4.ZERO)
	_stone.set_shader_parameter("beams", beams)


func _update_capsules(delta: float, e: PrismEngine) -> void:
	var kinds: Array = e.capsules.map(func(c): return c["kind"])
	while _capsules.size() > kinds.size():
		_capsules.pop_back().queue_free()
	for i in kinds.size():
		if i < _capsules.size() and _capsules[i].get_meta("kind") != kinds[i]:
			_capsules[i].queue_free()
			_capsules.remove_at(i)
		if i >= _capsules.size() or _capsules[i].get_meta("kind") != kinds[i]:
			var id := "capsule_" + {"life": "p"}.get(kinds[i], (CAPSULES[kinds[i]][0] as String).to_lower()) as String
			var n := _scene(id, id)
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				for s in (mi as MeshInstance3D).mesh.get_surface_count():
					if (mi as MeshInstance3D).mesh.surface_get_material(s).resource_name == "enamel_band":
						var m := PrismPhoto.photo().material("enamel_band", id).duplicate() as ShaderMaterial
						m.set_shader_parameter("tint", PrismPhoto.BANDS[kinds[i]])
						(mi as MeshInstance3D).set_surface_override_material(s, m)
			n.set_meta("kind", kinds[i])
			_board.add_child(n)
			_capsules.insert(i, n)
		_capsules[i].position = W(e.capsules[i]["pos"], 0.276)
		_capsules[i].rotation.x += 3.0 * delta / 0.276 if _clear_t < 0.0 else 0.0


func _update_drones(delta: float, e: PrismEngine) -> void:
	var alive := {}
	for dr in e.drones:
		var id: int = dr["id"]
		alive[id] = true
		if not _drones.has(id):
			var name := "top_%d" % dr["kind"]
			var n := Node3D.new()
			var s := _scene(name, name)
			s.name = "turning"
			n.add_child(s)
			_board.add_child(n)
			_drones[id] = n
		var n: Node3D = _drones[id]
		n.position = W(dr["pos"])
		var a := _time * 3.1 + id * 2.0
		n.rotation = Vector3(sin(a) * 0.12, 0, cos(a) * 0.12)
		(n.get_node("turning") as Node3D).rotation.y += delta * 31.0
	for id in _drones.keys():
		if not alive.has(id):
			_drones[id].queue_free()
			_drones.erase(id)


func _fit(aspect: float) -> void:
	# the distance at which the tray fills the screen, bisected
	var pts: Array[Vector3] = []
	for x in [-7.3, 7.3]:
		for z in [-9.3, 10.1]:
			for y in [0.6, -0.5]:
				pts.append(Vector3(x, y, z))
	var lo := 10.0
	var hi := 110.0
	var vp := get_viewport().get_visible_rect().size
	var margin := Vector2(vp.x * 0.02, vp.y * 0.012)
	for i in 22:
		var mid := (lo + hi) * 0.5
		_aim(mid, 0.0, 0.0, Vector3.ZERO)
		var ok := true
		for p in pts:
			if camera.is_position_behind(p):
				ok = false
				break
			var s := camera.unproject_position(p)
			if s.x < margin.x or s.y < margin.y or s.x > vp.x - margin.x or s.y > vp.y - margin.y:
				ok = false
				break
		if ok:
			hi = mid
		else:
			lo = mid
	_dist = hi
	_fit_aspect = aspect


func _aim(dist: float, yaw: float, pitch: float, jitter: Vector3) -> void:
	var target := Vector3(0, 0, 0.35)
	var dir := Vector3(0, 1.0, 0.46 + pitch).normalized().rotated(Vector3.UP, yaw)
	camera.position = target + dir * dist + jitter
	camera.look_at(target + jitter * 0.5, Vector3.UP)


func _place_camera() -> void:
	var aspect := get_viewport().get_visible_rect().size.aspect()
	if absf(aspect - _fit_aspect) > 0.001:
		_fit(aspect)
	var e := game.engine
	# a slow drift, a little lean towards the paddle, and a low way in while the bricks are set down
	var lean := ((e.paddle_x - 6.5) * 0.004) if e else 0.0
	var yaw := sin(_time * 0.21) * 0.02 + lean
	var pitch := sin(_time * 0.17) * 0.015
	var dist := _dist
	var intro := clampf(1.0 - _stage_t / 1.8, 0.0, 1.0)
	intro = intro * intro * (3.0 - 2.0 * intro)
	yaw += intro * 0.35
	pitch += intro * 0.55
	dist *= 1.0 - intro * 0.25
	var j := Vector3(sin(_time * 50.0), 0, cos(_time * 43.0)) * _shake * _shake * (0.5 if Settings.camera_shake else 0.0)
	_aim(dist, yaw, pitch, j)
	var near := 0.0
	var look_t := maxf(_clear_t, 0.0) + game.slow_for
	if look_t > 0.0:                                  # down to the last brick, before it is hit and after
		near = smoothstep(0.0, 1.3, look_t)
		near = 1.0 - pow(1.0 - near, 2.0)
		var side := -1.0 if _last.x > 0.0 else 1.0
		var turn := side * (0.35 + look_t * 0.06)
		var look := _last + Vector3(0, 0.25, 0.35)
		var eye := look + Vector3(sin(turn) * 4.6, 2.5 + look_t * 0.06, cos(turn) * 4.6)
		var from := camera.global_transform
		var to := Transform3D(Basis(), eye).looking_at(look, Vector3.UP)
		camera.global_transform = from.interpolate_with(to, near)
	var sharp := near > 0.5 and not Look.compat()
	_sun.directional_shadow_max_distance = lerpf(_dist + 14.0, 16.0, smoothstep(0.7, 1.0, near))
	_sun_flat.directional_shadow_max_distance = _sun.directional_shadow_max_distance
	_lens.dof_blur_far_enabled = sharp
	_lens.dof_blur_near_enabled = sharp
	if sharp:
		var d := camera.position.distance_to(_last)
		_lens.dof_blur_far_distance = d + 1.0
		_lens.dof_blur_far_transition = 4.0
		_lens.dof_blur_near_distance = d - 1.2
		_lens.dof_blur_near_transition = 1.5


## The field x under a screen position (for the mouse).
func field_x_at(screen: Vector2) -> float:
	var o := camera.project_ray_origin(screen)
	var d := camera.project_ray_normal(screen)
	if absf(d.y) < 0.0001:
		return game.engine.paddle_x if game.engine else 6.5
	return (o - d * (o.y / d.y)).x + 6.5
