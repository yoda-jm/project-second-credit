class_name PrismView3D
extends Node3D
## Prism Breaker as an arena of black glass hung high over a city by night. The bricks are crystal with a bar of light in them; the
## ball is a bead of plasma, and its light is followed through the bricks, so that their colours swing over the floor as it goes.
## All that is glass, metal or floor is worked out from one map of the bricks (shaders/arena.gdshaderinc), kept up to date here.
## Field (x, y down) is world (x - 6.5, 0, y - 8.5); y up. A cleared wall ends close to its last brick, in slow motion.

const E = preload("res://games/prism/engine/prism_engine.gd")
const M := "res://games/prism/art/models/"
const BALL := 0.18             ## a little larger than the rules' ball, to be seen
const GLOW := Vector2i(68, 84)       ## the map of the light the bricks shed: 17 x 21, a quarter a texel
const BEAT := 60.0 / 128.0          ## the theme's
const CAPSULES := {"wide": ["W", Color(0.25, 0.55, 1.0)], "laser": ["L", Color(1.0, 0.25, 0.25)],
	"catch": ["C", Color(0.25, 1.0, 0.45)], "slow": ["S", Color(1.0, 0.6, 0.15)], "multi": ["M", Color(0.3, 0.95, 1.0)],
	"life": ["+", Color(0.6, 0.6, 0.7)], "break": ["B", Color(1.0, 0.35, 0.9)]}
## the wall in turn: its two colours, the ball's, how bright the city
const NIGHTS := [
	[Vector3(0.03, 0.50, 1.0), Vector3(1.0, 0.06, 0.50), Vector3(0.62, 0.88, 1.0), 1.0],
	[Vector3(1.0, 0.24, 0.03), Vector3(0.05, 0.55, 1.0), Vector3(1.0, 0.82, 0.60), 0.9],
	[Vector3(0.04, 0.95, 0.50), Vector3(0.45, 0.10, 1.0), Vector3(0.70, 1.0, 0.90), 1.0],
	[Vector3(0.62, 0.08, 1.0), Vector3(1.0, 0.42, 0.04), Vector3(0.95, 0.78, 1.0), 0.95],
]
const CLEAR_TIME := 5.5       ## PrismGame waits as long

@export var game: PrismGame

var camera: Camera3D
var _lens: CameraAttributesPractical
var _env: Environment
var _was := []
var _city: PrismCity
var _sky: ShaderMaterial
var _board: Node3D
var _chips: PrismChips
var _shared: Array[ShaderMaterial] = []      ## all that know the map and the balls
var _floor: ShaderMaterial
var _glass_mesh: Mesh
var _map: Image
var _map_tex: ImageTexture
var _glow: Image
var _glow_tex: ImageTexture
var _shed := {}            ## cell -> the colour it adds to that map
var _flash := {}           ## cell -> how bright it still is from a blow
var _wave: Array[Array] = []       ## rings on the floor: [middle, age, strength]
var _frame: Array[MeshInstance3D] = []
var _rail_hit := 0.0
var _danger := 0.0
var _halos: Array[MeshInstance3D] = []
var _trail: ImmediateMesh
var _path: Array = []      ## where each ball has been
var _bricks := {}          ## cell -> node
var _down := {}            ## cells whose brick stands on the stone
var _bumps := {}           ## cell -> seconds of a knock left
var _paddle: Node3D
var _mid: Node3D
var _ends: Array[Node3D] = []
var _pw := 2.0
var _recoil := 0.0
var _balls: Array[Node3D] = []
var _bolts: Array[Node3D] = []
var _capsules: Array[Node3D] = []
var _drones := {}          ## id -> node
var _doors: Array[Node3D] = []
var _gate_open := [0.0, 0.0]
var _exit: Node3D
var _last := Vector3.ZERO   ## where the last brick stood
var _loose := Vector3.ZERO  ## the ball's way once the wall is down
var _tone := Vector3.ONE     ## the ball's light
var _time := 0.0
var _stage_t := 0.0
var _shake := 0.0
var _clear_t := -1.0
var _dist := 30.0
var _fit_aspect := 0.0


static func W(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x - 6.5, y, p.y - 8.5)


func _ready() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = Sky.new()
	_env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	_sky = ShaderMaterial.new()
	_sky.shader = load(PrismLook.SH + "sky.gdshader")
	_env.sky.sky_material = _sky
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.2, 0.25, 0.35)
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.95
	_env.tonemap_white = 7.0
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.08
	_env.adjustment_contrast = 1.05
	_env.glow_enabled = true
	_env.glow_intensity = 0.55
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.0
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	camera = Camera3D.new()
	camera.fov = 30
	camera.near = 0.2
	camera.far = 1900.0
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
	(film.material as ShaderMaterial).shader = load(PrismLook.SH + "film.gdshader")
	(film.material as ShaderMaterial).set_shader_parameter("strength", 0.7)
	under.add_child(film)
	_was = Photo.smooth_view(get_viewport())
	_map = Image.create(13, 32, false, Image.FORMAT_RGBA8)
	_map_tex = ImageTexture.create_from_image(_map)
	_glow = Image.create(GLOW.x, GLOW.y, false, Image.FORMAT_RGBAH)
	_glow_tex = ImageTexture.create_from_image(_glow)
	_chips = PrismChips.new()
	add_child(_chips)
	_glass_mesh = _mesh_of("brick")
	_build_arena()
	for k in PrismLook.TINTS:
		if k in "SG":
			PrismLook.metal("hull", _metal_tint(k))
			PrismLook.metal("hull_plate", _metal_tint(k))
		else:
			PrismLook.crystal(k)
	for k in PrismLook.METALS:
		PrismLook.metal(k)
	_shared.append_array(PrismLook.shared())
	_shared.append(_floor)
	_shared.append_array(_chips.glass)
	for m in _shared:
		m.set_shader_parameter("t_map", _map_tex)
		m.set_shader_parameter("t_glow", _glow_tex)
	_warm()
	game.stage_started.connect(_on_stage)
	if game.engine:
		_on_stage(game.engine)


static func _metal_tint(kind: String) -> Vector3:
	return Vector3(1.25, 0.72, 0.20) if kind == "G" else Vector3(0.80, 0.90, 1.05)


func _exit_tree() -> void:
	Photo.restore_view(get_viewport(), _was)


func _scene(name: String) -> Node3D:
	var n: Node3D = (load(M + name + ".glb") as PackedScene).instantiate()
	PrismLook.dress(n, name, Color(0, 0, 0, 0), false)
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


func _build_arena() -> void:
	_city = PrismCity.new()
	add_child(_city)
	var slab := PlaneMesh.new()
	slab.size = Vector2(E.W + 0.06, E.H + 0.30)
	_floor = PrismLook.shader("floor")
	_put(slab, _floor, Vector3(0, 0, 0.12))
	var arena := _scene("frame")
	add_child(arena)
	for n in arena.find_children("*", "MeshInstance3D", true, false):
		_frame.append(n as MeshInstance3D)
	for i in 2:
		_doors.append(arena.find_child("gate_%d" % i, true, false))
	_exit = arena.find_child("exit", true, false)
	_trail = ImmediateMesh.new()
	var t := _put(_trail, PrismLook.shader("halo"))
	(t.material_override as ShaderMaterial).set_shader_parameter("by_way", 1.0)
	t.custom_aabb = AABB(Vector3(-10, -2, -12), Vector3(20, 4, 24))


## Writes a brick on the map, and the light it sheds round it.
func _put_brick(c: Vector2i, kind: String, there := true) -> void:
	var g: Vector3 = PrismLook.TINTS[kind]
	_map.set_pixelv(c, Color(g.x, g.y, g.z, 0.5 if kind in "SG" else 1.0) if there else Color(0, 0, 0, 0))
	if _shed.has(c) == there:
		return
	var add := (Color(g.x, g.y, g.z) if not kind in "SG" else Color(0, 0, 0)) if there else Color(0, 0, 0) - (_shed[c] as Color)
	if there:
		_shed[c] = add
	else:
		_shed.erase(c)
	var p := _cell_pos(c)
	var m := Vector2(p.x + 8.5, p.z + 10.5) * 4.0
	for y in range(maxi(0, int(m.y) - 9), mini(GLOW.y, int(m.y) + 10)):
		for x in range(maxi(0, int(m.x) - 10), mini(GLOW.x, int(m.x) + 11)):
			var q := Vector2(maxf(absf(x + 0.5 - m.x) - 1.6, 0.0), absf(y + 0.5 - m.y)) / 4.0
			var k := 0.55 * exp(-q.length_squared() * 2.6) - 0.004
			if k > 0.0:
				var was := _glow.get_pixel(x, y)
				_glow.set_pixel(x, y, Color(maxf(was.r + add.r * k, 0.0), maxf(was.g + add.g * k, 0.0), maxf(was.b + add.b * k, 0.0), 1.0))


func _maps_changed() -> void:
	_map_tex.update(_map)
	_glow_tex.update(_glow)


func _on_stage(e: PrismEngine) -> void:
	if _board:
		_board.queue_free()
	_board = Node3D.new()
	add_child(_board)
	for d: Dictionary in [_bricks, _down, _drones, _bumps, _shed, _flash]:
		d.clear()
	_balls.clear()
	_halos.clear()
	_path.clear()
	_bolts.clear()
	_capsules.clear()
	_wave.clear()
	_chips.clear()
	_chips.rate = 1.0
	_clear_t = -1.0
	_stage_t = 0.0
	_loose = Vector3.ZERO
	e.event.connect(_on_event)
	_light(e.stage)
	_map.fill(Color(0, 0, 0, 0))
	_glow.fill(Color(0, 0, 0, 1))
	for c in e.bricks:
		var kind: String = e.bricks[c]["kind"]
		var n: Node3D
		if kind in "SG":
			n = _scene("metal")
			var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
			for i in mi.mesh.get_surface_count():
				var id: String = mi.mesh.surface_get_material(i).resource_name
				if id != "glow_seam":
					mi.set_surface_override_material(i, PrismLook.metal(id, _metal_tint(kind)))
				elif kind == "G":
					mi.set_surface_override_material(i, PrismLook.light("glow_o"))
			n.set_meta("mesh", mi)
		else:
			var mi := MeshInstance3D.new()
			mi.mesh = _glass_mesh
			mi.material_override = PrismLook.crystal(kind)
			mi.set_instance_shader_parameter("seed", fmod(c.x * 0.618 + c.y * 0.271, 1.0) + 0.05)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n = mi
			n.set_meta("mesh", mi)
		_board.add_child(n)
		_bricks[c] = n
	_paddle = _scene("paddle")
	_board.add_child(_paddle)
	_mid = _paddle.find_child("mid", true, false)
	_ends = [_paddle.find_child("end_l", true, false), _paddle.find_child("end_r", true, false)]
	for n: Node3D in [_mid] + _ends:                  # a little stouter than life
		n.scale = Vector3(1.0, 1.2, 1.3)
	_pw = e.paddle_w
	_fit_aspect = 0.0
	_update_bricks(0.0, e)
	_place_camera()


## Another wall, another part of the night: the colours of all that is a light.
func _light(stage: int) -> void:
	var h: Array = NIGHTS[stage % NIGHTS.size()]
	for m in _shared:
		m.set_shader_parameter("neon_a", h[0])
		m.set_shader_parameter("neon_b", h[1])
		m.set_shader_parameter("orb_col", h[2])
	PrismLook.light("glow_a").set_shader_parameter("col", h[0])
	PrismLook.light("glow_b").set_shader_parameter("col", h[1])
	PrismLook.plasma().set_shader_parameter("tone", (h[2] as Vector3) * (h[2] as Vector3) * 0.9)
	_tone = h[2]
	_sky.set_shader_parameter("neon_a", h[0])
	_sky.set_shader_parameter("neon_b", h[1])
	_city.set_colours(h[0], h[1], h[3])


func _cell_pos(c: Vector2i) -> Vector3:
	return W(Vector2(c.x + 0.5, E.TOP + c.y * 0.5 + 0.25))


func _tint(kind: String) -> Vector3:
	return PrismLook.TINTS[kind]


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
				for q in _bricks:                             # the blow runs on through its neighbours
					var far := Vector2((q.x - c.x) * 1.0, (q.y - c.y) * 0.5).length()
					if far < 2.3:
						_flash[q] = maxf(_flash.get(q, 0.0), 0.75 * (1.0 - far / 2.3))
				_ring(_cell_pos(c), 1.0)
			else:
				_bumps[c] = 0.16
				_flash[c] = 1.0
				_ring(_cell_pos(c), 0.5)
				if d["kind"] == "H" and e.bricks.has(c):
					var whole := 2 + mini(e.stage / 2, 3)
					var taken := whole - int(e.bricks[c]["hits"])
					(_bricks[c] as MeshInstance3D).set_instance_shader_parameter("crack", clampf(float(taken) / (whole - 1), 0.34, 1.0))
					_chips.shatter(_cell_pos(c), _tint("H"), _push(), 4, 0.6)
		"paddle":
			_recoil = 1.0
			_ring(_paddle.position, 0.7)
		"wall":
			_rail_hit = 1.0
			if not e.balls.is_empty():
				_ring(W(e.balls[0]["pos"]), 0.55)
		"drone":
			_gate_open[E.GATES.find(d["x"])] = 1.4
		"drone_pop":
			_chips.shatter(W(d["pos"]), PrismLook.LIGHTS["glow_r"], _push(), 26, 0.8)
		"lose_ball":
			_shake = 0.35
			_danger = 1.0
		"cleared", "warp":
			_clear_t = 0.0
			_ring(_last, 1.6)
			if kind == "warp":
				_last = Vector3(6.0, 0, 7.5)


func _ring(at: Vector3, strength: float) -> void:
	_wave.append([Vector2(at.x, at.z), 0.0, strength])
	if _wave.size() > 6:
		_wave.pop_front()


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
	_flash.erase(c)
	_put_brick(c, "a", false)
	_maps_changed()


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
	_update_lights(delta, rate)
	_exit.position.y = move_toward(_exit.position.y, -0.47 if e.warp_open else 0.0, delta * 1.4)
	_shake = maxf(0.0, _shake - delta * 1.5)
	_place_camera()


## Bricks are set down from above, row by row; a knocked one rocks.
func _update_bricks(delta: float, e: PrismEngine) -> void:
	var changed := delta == 0.0
	for c in _bricks:
		var n: Node3D = _bricks[c]
		if not _down.has(c):
			var t := clampf((_stage_t - 0.1 - c.y * 0.07 - absf(c.x - 6) * 0.03) / 0.5, 0.0, 1.0)
			n.position = _cell_pos(c) + Vector3(0, 7.0 * (1.0 - t) * (1.0 - t * t), 0)
			n.visible = t > 0.0
			if t >= 1.0:
				_down[c] = true
				_put_brick(c, e.bricks[c]["kind"])
				changed = true
		elif _bumps.has(c):
			_bumps[c] -= delta
			var k := maxf(_bumps[c], 0.0) / 0.16
			n.position = _cell_pos(c) + Vector3(0, 0, -0.035 * sin(k * PI))
			if k <= 0.0:
				_bumps.erase(c)
	for c in _flash.keys():
		_flash[c] = maxf(0.0, _flash[c] - delta * 3.2)
		if _bricks.has(c):
			(_bricks[c].get_meta("mesh") as MeshInstance3D).set_instance_shader_parameter("hit" if e.bricks.get(c, {}).get("kind", "a") in "SG" else "flash", _flash[c] * _flash[c])
		if _flash[c] <= 0.0:
			_flash.erase(c)
	if changed:
		_maps_changed()


func _update_paddle(delta: float, e: PrismEngine) -> void:
	_pw = move_toward(_pw, e.paddle_w, delta * 6.0)
	_recoil = maxf(0.0, _recoil - delta * 6.0)
	_paddle.position = W(Vector2(game.seen("paddle", Vector2(e.paddle_x, 0)).x, E.PADDLE_Y + 0.02 + 0.07 * sin(_recoil * PI)), 0.03 + 0.015 * sin(_time * 2.3))
	_mid.scale.x = _pw - 0.94
	_ends[0].position.x = -(_pw - 0.94) * 0.5
	_ends[1].position.x = (_pw - 0.94) * 0.5
	_paddle.visible = e.phase != E.Phase.LOST and e.phase != E.Phase.OVER
	_paddle.rotation.y = lerp_angle(_paddle.rotation.y, clampf((e.paddle_x - e.target_x) * 0.05, -0.06, 0.06), minf(1.0, delta * 10.0))


func _update_balls(delta: float, e: PrismEngine) -> void:
	_pool(_balls, e.balls.size(), func():
		var n := _scene("ball")
		n.scale = Vector3.ONE * (BALL / 0.15)
		var q := QuadMesh.new()
		q.size = Vector2(2.6, 2.6)
		var h := _put(q, PrismLook.shader("halo"), Vector3.ZERO, n)
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(h.material_override as ShaderMaterial).set_shader_parameter("power", 0.55)
		_halos.append(h)
		_path.append([])
		return n)
	var there: Array[Vector3] = []
	var orbs := PackedVector4Array()
	for i in e.balls.size():
		var b: Dictionary = e.balls[i]
		var p := W(game.seen("b%d" % i, b["pos"]), BALL)
		if _clear_t >= 0.0:                                 # the rules have stopped; the ball flies on
			_loose += Vector3(b["vel"].x, 0, b["vel"].y) * delta if b["held"] < -90.0 else Vector3.ZERO
			p += _loose if i == 0 else Vector3.ZERO
			p.x = clampf(p.x, -6.35, 6.35)
			p.z = maxf(p.z, -8.35)
		if p.z > 8.7:                                      # over the edge, and down towards the city
			p.y = BALL - (p.z - 8.7) * 1.8
		_balls[i].position = p
		(_halos[i].material_override as ShaderMaterial).set_shader_parameter("col", _tone * _tone)
		there.append(p)
		if orbs.size() < 3:
			orbs.append(Vector4(p.x, p.y, p.z, (1.0 + 0.06 * sin(_time * 31.0)) * smoothstep(10.5, 8.8, p.z) * (1.0 if i == 0 else 0.7)))
		var path: Array = _path[i]
		if path.is_empty() or (path[0] as Vector3).distance_to(p) > 1.5:
			path.clear()
		path.push_front(p)
		var long := 0.0
		for k in range(1, path.size()):
			long += (path[k] as Vector3).distance_to(path[k - 1])
			if long > 2.6 or k > 150:
				path.resize(k)
				break
	while orbs.size() < 3:
		orbs.append(Vector4.ZERO)
	_chips.beads = there
	for m in _shared:
		m.set_shader_parameter("orbs", orbs)
	_draw_trails(e.balls.size())


## A ribbon behind each ball, wide where it is and thin where it was.
func _draw_trails(count: int) -> void:
	_trail.clear_surfaces()
	for i in count:
		var path: Array = _path[i]
		if path.size() < 3:
			continue
		var whole := 0.0
		for k in range(1, path.size()):
			whole += (path[k] as Vector3).distance_to(path[k - 1])
		if whole < 0.05:
			continue
		_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var gone := 0.0
		for k in path.size():
			var p: Vector3 = path[k]
			if k > 0:
				gone += p.distance_to(path[k - 1])
			var way: Vector3 = (path[maxi(k - 1, 0)] as Vector3) - (path[mini(k + 1, path.size() - 1)] as Vector3)
			var side := way.cross(Vector3.UP).normalized() if way.length() > 0.0001 else Vector3.RIGHT
			var t := gone / whole
			for q in 2:
				_trail.surface_set_color(Color(1, 1, 1, pow(1.0 - t, 1.6) * minf(whole / 1.2, 1.0)))
				_trail.surface_set_uv(Vector2(q, t))
				_trail.surface_add_vertex(p + side * (0.17 * (1.0 - t * 0.8)) * (1.0 if q == 0 else -1.0))
		_trail.surface_end()


## The beat, the waves on the floor, the light that runs round the rails.
func _update_lights(delta: float, rate: float) -> void:
	var beat := pow(1.0 - fmod(_time, BEAT) / BEAT, 2.5)
	var rings := PackedVector4Array()
	for w in _wave:
		w[1] += delta * maxf(rate, 0.35)
		rings.append(Vector4(w[0].x, w[0].y, w[1] * 9.0, w[2] * maxf(0.0, 1.0 - w[1] / 0.9)))
	_wave = _wave.filter(func(w): return w[1] < 0.9)
	while rings.size() < 6:
		rings.append(Vector4.ZERO)
	for m in _shared:
		m.set_shader_parameter("rings", rings)
		m.set_shader_parameter("pulse", beat)
	_rail_hit = maxf(0.0, _rail_hit - delta * 3.0)
	_danger = maxf(0.0, _danger - delta * 0.8)
	_floor.set_shader_parameter("danger", _danger)
	_floor.set_shader_parameter("rail", Vector4(_paddle.position.x, _paddle.position.z, _pw * 0.5, 1.0 if _paddle.visible else 0.0))
	PrismLook.light("glow_a").set_shader_parameter("power", 2.0 + 0.5 * beat + 2.5 * _rail_hit + (3.0 * exp(-_clear_t) if _clear_t >= 0.0 else 0.0))


func _update_bolts(e: PrismEngine) -> void:
	_pool(_bolts, e.bolts.size(), func():
		var n := Node3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.05, 0.05, 0.8)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(9.0, 0.5, 0.25)
		_put(b, m, Vector3.ZERO, n).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return n)
	var beams := PackedVector4Array()
	for i in e.bolts.size():
		var p := W(game.seen("l%d" % i, e.bolts[i]["pos"]), 0.27)
		_bolts[i].position = p
		if beams.size() < 8:
			beams.append(Vector4(p.x, p.z, 1.0, 0.0))
	while beams.size() < 8:
		beams.append(Vector4.ZERO)
	_floor.set_shader_parameter("beams", beams)


func _make_capsule(kind: String) -> Node3D:
	var n := Node3D.new()
	var cell := _scene("capsule")
	cell.name = "turning"
	n.add_child(cell)
	var col: Color = CAPSULES[kind][1]
	var tint := Vector3(col.srgb_to_linear().r, col.srgb_to_linear().g, col.srgb_to_linear().b)
	for mi in cell.find_children("*", "MeshInstance3D", true, false):
		for s in (mi as MeshInstance3D).mesh.get_surface_count():
			var part: String = (mi as MeshInstance3D).mesh.surface_get_material(s).resource_name
			if part in ["cell", "glow_a"]:
				var m := PrismLook.shader("light")
				m.set_shader_parameter("col", tint)
				m.set_shader_parameter("power", 0.9 if part == "cell" else 2.6)
				(mi as MeshInstance3D).set_surface_override_material(s, m)
	var letter := Label3D.new()                       # what it brings, in light over it
	letter.text = CAPSULES[kind][0]
	letter.font = load("res://core/fonts/kenney_future.ttf")
	letter.font_size = 96
	letter.outline_size = 26
	letter.outline_modulate = Color(0.0, 0.01, 0.03, 0.9)
	letter.pixel_size = 0.0062
	letter.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	letter.no_depth_test = true
	letter.position = Vector3(0, 0.45, -0.42)
	n.add_child(letter)
	var q := QuadMesh.new()
	q.size = Vector2(1.7, 1.7)
	var h := _put(q, PrismLook.shader("halo"), Vector3.ZERO, n)
	(h.material_override as ShaderMaterial).set_shader_parameter("col", tint)
	(h.material_override as ShaderMaterial).set_shader_parameter("power", 0.4)
	return n


func _make_drone(kind: int) -> Node3D:
	var n := _scene("drone_%d" % kind)
	n.scale = Vector3.ONE * 1.3
	var q := QuadMesh.new()
	q.size = Vector2(1.7, 1.7)
	var h := _put(q, PrismLook.shader("halo"), Vector3(0, 0.33, 0), n)
	(h.material_override as ShaderMaterial).set_shader_parameter("col", PrismLook.LIGHTS[["glow_r", "glow_o", "glow_v"][kind]])
	(h.material_override as ShaderMaterial).set_shader_parameter("power", 0.55)
	return n


## Everything that only turns up later is made once and drawn while the loading screen is up, too small to be seen, so that the
## game does not stop when the first of it comes.
func _warm() -> void:
	var all := Node3D.new()
	all.scale = Vector3.ONE * 0.001
	add_child(all)
	for kind in CAPSULES:
		all.add_child(_make_capsule(kind))
	for k in 3:
		all.add_child(_make_drone(k))
	get_tree().create_timer(0.5).timeout.connect(func(): all.visible = false)


func _update_capsules(delta: float, e: PrismEngine) -> void:
	var kinds: Array = e.capsules.map(func(c): return c["kind"])
	while _capsules.size() > kinds.size():
		_capsules.pop_back().queue_free()
	for i in kinds.size():
		if i < _capsules.size() and _capsules[i].get_meta("kind") != kinds[i]:
			_capsules[i].queue_free()
			_capsules.remove_at(i)
		if i >= _capsules.size() or _capsules[i].get_meta("kind") != kinds[i]:
			var n := _make_capsule(kinds[i])
			n.set_meta("kind", kinds[i])
			_board.add_child(n)
			_capsules.insert(i, n)
		_capsules[i].position = W(game.seen("c%d" % i, e.capsules[i]["pos"]), 0.30)
		(_capsules[i].get_node("turning") as Node3D).rotation.x += 4.0 * delta


func _update_drones(delta: float, e: PrismEngine) -> void:
	var alive := {}
	for dr in e.drones:
		var id: int = dr["id"]
		alive[id] = true
		if not _drones.has(id):
			var n := _make_drone(dr["kind"])
			_board.add_child(n)
			_drones[id] = n
		var n: Node3D = _drones[id]
		n.position = W(game.seen("d%d" % id, dr["pos"]), 0.05 + 0.04 * sin(_time * 3.0 + id))
		var a := _time * 3.1 + id * 2.0
		n.rotation = Vector3(sin(a) * 0.10, 0, cos(a) * 0.10)
		(n.find_child("spin", true, false) as Node3D).rotation.y += delta * 9.0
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
	var dir := Vector3(0, 1.0, 0.50 + pitch).normalized().rotated(Vector3.UP, yaw)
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
	for m in _shared + _chips.light:
		m.set_shader_parameter("close", near)
	_env.glow_intensity = lerpf(0.55, 0.28, near)
	_env.tonemap_exposure = lerpf(0.95, 0.80, near)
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
