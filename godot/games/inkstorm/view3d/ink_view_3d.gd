class_name InkView3D
extends Node3D
## Inkstorm in 3D: a cartographer's table by lamplight. A map lies in its frame of walnut and brass under black ink; the line is hot
## gold drawn by a dip pen, and what it fences off rises out of the ink as a map in relief (ink_land.gd): first the engraving, then
## the colours, then small carved pieces set down on it. The sparks run on its gilt rim. The storm is ink drawn up into quills,
## lightning about it. A gentle camera leans to the pen and punches in on claims; when enough is claimed the storm goes out, the
## rest of the map comes up and the camera goes down among its hills.
## Cell (x, y) is centred at world ((x + 0.5) * 0.1 - 6.4, 0, (y + 0.5) * 0.1 - 4.8).

const E = preload("res://games/inkstorm/engine/ink_engine.gd")
const M := "res://games/inkstorm/art/models/"
const CELL := 0.1
const BOARD := Vector2(12.8, 9.6)
## the maps: their paper and washes
const LANDS := [
	{"name": "Spring Meadows", "sea": 0.43, "paper_col": Color(0.90, 0.80, 0.60), "sea_col": Color(0.30, 0.56, 0.62), "low_col": Color(0.52, 0.68, 0.30), "high_col": Color(0.80, 0.58, 0.30), "peak_col": Color(0.97, 0.93, 0.84),
		"woods": ["tree", "tree", "pine"]},
	{"name": "Autumn Vale", "sea": 0.40, "paper_col": Color(0.90, 0.78, 0.57), "sea_col": Color(0.34, 0.48, 0.54), "low_col": Color(0.90, 0.68, 0.34), "high_col": Color(0.78, 0.42, 0.24), "peak_col": Color(0.95, 0.88, 0.76),
		"woods": ["tree", "pine"]},
	{"name": "Sun Dunes", "sea": 0.45, "paper_col": Color(0.93, 0.83, 0.62), "sea_col": Color(0.20, 0.60, 0.62), "low_col": Color(0.98, 0.84, 0.52), "high_col": Color(0.90, 0.58, 0.34), "peak_col": Color(0.86, 0.50, 0.36),
		"woods": ["tree"]},
	{"name": "Winter March", "sea": 0.42, "paper_col": Color(0.90, 0.85, 0.74), "sea_col": Color(0.34, 0.50, 0.68), "low_col": Color(0.86, 0.90, 0.88), "high_col": Color(0.66, 0.72, 0.78), "peak_col": Color(1.0, 0.99, 0.97),
		"woods": ["pine"]},
	{"name": "Ember Isles", "sea": 0.48, "paper_col": Color(0.88, 0.74, 0.54), "sea_col": Color(0.24, 0.40, 0.50), "low_col": Color(0.72, 0.62, 0.46), "high_col": Color(0.70, 0.38, 0.26), "peak_col": Color(0.92, 0.50, 0.28),
		"woods": ["pine", "tree"]},
]
const VIOLET := Color(0.70, 0.36, 1.0)
const FINALE := 6.2                    ## seconds the finished map is shown

const GLOW := preload("res://games/inkstorm/shaders/ink_glow.gdshader")
const TUBE_R := 0.045
const GOLD := Color(1.0, 0.74, 0.35)
const SILVER := Color(0.5, 0.78, 1.0)
const INTERIOR := (E.W - 2) * (E.H - 2)

@export var game: InkGame

var camera: Camera3D
var _env: Environment
var _map: InkLand
var _ink: ShaderMaterial
var _sun: DirectionalLight3D
var _lights: Array[OmniLight3D] = []     ## the pen's, the line's, the fuse's or a spark's, the storms' two
var _lens: CameraAttributesPractical
var _warming := 0
var _stage_node: Node3D
# the line
var _trail_mesh: ImmediateMesh
var _trail_mat: ShaderMaterial
var _under_mat: ShaderMaterial
var _trail_len := -1
var _trail_slow := true
var _trail_s := PackedFloat32Array()  ## distance along the line at each trail cell
var _trail_pts: Array[Vector3] = []
var _last_trail: Array[Vector2i] = []
var _break := {}                      ## a line shattering: {c, r, order: [[dist, pos]], next}
# the fuse
var _fuse: Node3D
var _fuse_sparks: CPUParticles3D
# the storms and sparks
var _bolts: ImmediateMesh
var _storm_mat: ShaderMaterial
var _bodies: Array[MeshInstance3D] = []
var _storm_glows: Array[MeshInstance3D] = []
var _storm_power := 1.0
var _sparks: Array[Node3D] = []
# the pen
var _marker: Node3D
var _halo: MeshInstance3D
var _halo_mat: ShaderMaterial
var _pen_sparks: CPUParticles3D
var _fx: InkFx
var _time := 0.0
var _shake := 0.0
var _land: Dictionary
# the camera
var _lean := Vector3.ZERO
var _punch := 0.0
var _punch_at := Vector3.ZERO
var _punch_tilt := 0.0
var _done := -1.0                     ## seconds since the map was finished (-1: it is not)


static func world(c: Vector2, y := 0.0) -> Vector3:
	return Vector3(c.x * CELL - BOARD.x * 0.5, y, c.y * CELL - BOARD.y * 0.5)


## The land's rise: a damped spring overshooting by about 15% (as in the board shader).
static func spring(s: float) -> float:
	return 0.0 if s <= 0.0 else 1.0 - exp(-6.0 * s) * cos(10.0 * s)


func _ready() -> void:
	_env = Photo.environment(InkPhoto.T + "workshop_env.hdr", 1.7 if Look.compat() else 0.85, 0.55 if Look.compat() else 0.30)      # the browser's renderer has deeper blacks
	_env.glow_enabled = true
	_env.glow_intensity = 0.5
	_env.glow_bloom = 0.02
	_env.glow_hdr_threshold = 1.0
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	camera = Camera3D.new()
	camera.fov = 36
	camera.current = true
	add_child(camera)
	_lens = CameraAttributesPractical.new()
	_lens.dof_blur_amount = 0.08
	camera.attributes = _lens
	_fx = InkFx.new()
	add_child(_fx)
	_build_table()
	_build_board()
	_warm()
	game.stage_started.connect(_on_stage)
	if game.engine:
		_on_stage(game.engine)


func _scene(name: String) -> Node3D:
	var n := (load(M + name + ".glb") as PackedScene).instantiate() as Node3D
	InkPhoto.dress(n, name)
	return n


## Shows everything that only comes later once, tiny, while the loading screen is still up: no stop when it does come.
func _warm() -> void:
	var at := Node3D.new()
	at.scale = Vector3.ONE * 0.001
	add_child(at)
	for m in ["spark", "spark_super", "pen"]:
		at.add_child(_scene(m))
	for b in _bodies:
		b.visible = true
	_fx.burst(Vector3(0, -3, 0), GOLD, 4, 0.1, 0.2, 0.01, 1.0, 0.0, 1.0, "glow")
	_fx.star(Vector3(0, -3, 0), 0.01, 0.01, GOLD, 0.2, 1.0)
	_fx.shard(Vector3(0, -3, 0), Vector3.ZERO, GOLD)
	_lens.dof_blur_far_enabled = true                      # the ending's blur too: its first use costs a fifth of a second
	_lens.dof_blur_near_enabled = true
	_warming = 12
	get_tree().create_timer(0.3).timeout.connect(at.queue_free)


func _show(mesh: Mesh, m: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _glow_quad(size: float, col: Color, energy: float, mode: int, billboard: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	if not billboard:
		q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = GLOW
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("billboard", billboard)
	mi.material_override = m
	return mi


func _particles(kind: String, col: Color, amount: int, life: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	p.mesh = q
	p.material_override = Fx.material(kind, col)
	p.scale_amount_curve = Fx.size_curve(kind == "smoke")
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	return p


func _build_table() -> void:
	for m in ["table", "frame", "things"]:
		add_child(_scene(m))
	_sun = DirectionalLight3D.new()                       # the lamp over the desk, low on the left: the hills throw long shadows
	_sun.rotation_degrees = Vector3(-42, -52, 0)
	_sun.light_color = Color(1.0, 0.84, 0.62)
	_sun.light_energy = 1.35
	_sun.light_angular_distance = 1.4
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.03
	_sun.shadow_normal_bias = 0.8
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 26.0
	add_child(_sun)
	var pool := SpotLight3D.new()                         # its pool of light, that dies away towards the ends of the table
	pool.look_at_from_position(Vector3(-2.5, 11.0, 3.0), Vector3(0.0, 0.0, 0.2))
	pool.light_color = Color(1.0, 0.80, 0.56)
	pool.light_energy = 3.2
	pool.spot_range = 24.0
	pool.spot_angle = 40.0
	pool.spot_angle_attenuation = 0.8
	pool.light_specular = 0.25
	add_child(pool)
	for i in 5:
		var l := OmniLight3D.new()
		l.omni_attenuation = 1.3
		l.light_specular = 0.35
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
		_lights.append(l)


func _build_board() -> void:
	_map = InkLand.new()
	add_child(_map)
	var plane := PlaneMesh.new()
	plane.size = BOARD
	_ink = InkPhoto.shader("ink")
	_map.tell(_ink)
	_ink.set_shader_parameter("lift", 3.0 if Look.compat() else 1.0)
	_show(plane, _ink)
	# the line: a gold tube and a soft glow laid under it
	_trail_mesh = ImmediateMesh.new()
	var tm := MeshInstance3D.new()
	tm.mesh = _trail_mesh
	tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_mat = ShaderMaterial.new()
	_trail_mat.shader = load(InkPhoto.SH + "ink_trail.gdshader")
	_under_mat = ShaderMaterial.new()
	_under_mat.shader = GLOW
	_under_mat.set_shader_parameter("mode", 0)
	_under_mat.set_shader_parameter("energy", 0.4)
	add_child(tm)
	# the fuse: a white-hot spark, shedding sparks and smoke
	_fuse = Node3D.new()
	var fh := _glow_quad(0.9, Color(1.0, 0.75, 0.4), 3.0, 1, true)
	var fm_ := fh.material_override as ShaderMaterial
	fm_.set_shader_parameter("rays", 1.2)
	fm_.set_shader_parameter("spin", 3.0)
	_fuse.add_child(fh)
	_fuse.visible = false
	add_child(_fuse)
	_fuse_sparks = _particles("glow", Color(1.0, 0.6, 0.2), 50, 0.5, 0.06)
	_fuse_sparks.direction = Vector3.UP
	_fuse_sparks.spread = 80.0
	_fuse_sparks.initial_velocity_min = 0.6
	_fuse_sparks.initial_velocity_max = 1.8
	_fuse_sparks.gravity = Vector3(0, -4.0, 0)
	add_child(_fuse_sparks)
	# the pen's sparks
	_pen_sparks = _particles("glow", GOLD, 70, 0.7, 0.05)
	_pen_sparks.direction = Vector3.UP
	_pen_sparks.spread = 70.0
	_pen_sparks.initial_velocity_min = 0.2
	_pen_sparks.initial_velocity_max = 0.9
	_pen_sparks.gravity = Vector3(0, -2.5, 0)
	_pen_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_pen_sparks.emission_sphere_radius = 0.04
	add_child(_pen_sparks)
	# the storms: a ball of quills each, lightning round them
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 96
	ball.rings = 56
	_storm_mat = InkPhoto.shader("storm")
	for k in 2:
		var b := _show(ball, _storm_mat, Vector3(0, 0.22, 0))
		b.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
		b.visible = false
		_bodies.append(b)
		var g := _glow_quad(3.0, Color(0.6, 0.3, 1.0), 0.3, 1, true)
		g.visible = false
		add_child(g)
		_storm_glows.append(g)
	_bolts = ImmediateMesh.new()
	var m := ShaderMaterial.new()
	m.shader = GLOW
	m.set_shader_parameter("mode", 0)
	m.set_shader_parameter("energy", 1.6)
	_show(_bolts, m)


func _on_stage(e: InkEngine) -> void:
	e.event.connect(_on_event)
	if _stage_node:
		_stage_node.queue_free()
	_stage_node = Node3D.new()
	add_child(_stage_node)
	_sparks.clear()
	_break = {}
	_trail_mat.set_shader_parameter("break_r", -1.0)
	_last_trail.clear()
	_fx.clear()
	_done = -1.0
	_storm_power = 1.0
	_land = LANDS[e.stage % LANDS.size()]
	_map.plan(_seed(e.stage), _land)
	_map.show_now(e)
	_bolts_mat().set_shader_parameter("color", VIOLET.lerp(Color.WHITE, 0.25))
	for i in 2:
		_bodies[i].visible = i < e.storms.size()
		_storm_glows[i].visible = i < e.storms.size()
		(_storm_glows[i].material_override as ShaderMaterial).set_shader_parameter("color", VIOLET)
	_marker = _scene("pen")
	_marker.scale = Vector3.ONE * 0.85
	_stage_node.add_child(_marker)
	_halo = _glow_quad(1.0, GOLD, 1.0, 1, true)
	_halo_mat = _halo.material_override as ShaderMaterial
	_halo_mat.set_shader_parameter("spin", 0.8)
	_stage_node.add_child(_halo)
	_trail_len = -1
	_place_camera(0.0)


func _bolts_mat() -> ShaderMaterial:
	for n in get_children():
		if n is MeshInstance3D and (n as MeshInstance3D).mesh == _bolts:
			return (n as MeshInstance3D).material_override
	return null


## Height of the land at a cell (as the shaders have it).
func land_y(c: Vector2i, e: InkEngine) -> float:
	return _map.height(c, e.time) if e.at(c) == E.CLAIMED else 0.0


func _on_event(kind: String, d: Dictionary) -> void:
	var e := game.engine
	match kind:
		"claim":
			_map.grow(e, _last_trail, d["slow"], func(delays): _celebrate(e, d, delays))
		"die":
			var at := world(Vector2(d["cell"]) + Vector2(0.5, 0.5), 0.2)
			if e.drawing() and e.trail.size() > 1:
				_shatter(e, d["how"])
				_fx.later(0.3, _death_burst.bind(at))
			else:
				_death_burst(at)
			_shake = 0.35
		"spark_spawn":
			var at := world(Vector2(d["cell"]) + Vector2(0.5, 0.5), 0.3)
			_fx.burst(at, Color(1.0, 0.6, 0.2), 20, 2.0, 0.5, 0.12, 1.0, 0.0, 1.0, "glow")
			_fx.star(at, 0.2, 0.9, Color(1.0, 0.6, 0.25), 0.5, 2.0)
		"cleared":
			_finish(e)
			_shake = 0.25
			_punch = 1.0
			_punch_at = Vector3.ZERO
			for i in 8:
				var p := Vector3(randf_range(-5.0, 5.0), randf_range(1.2, 2.4), randf_range(-3.5, 3.5))
				_fx.later(0.15 + i * 0.22, func():
					_fx.burst(p, [GOLD, Color(1.0, 0.95, 0.8), Color(1.0, 0.55, 0.3)][i % 3], 30, 2.2, 1.1, 0.05, 1.0, -2.5, 0.0, "glow"))
			_fx.ring(Vector3(0, 0.5, 0), 0.5, 9.0, GOLD, 1.6, 0.6, 0.12)


func _death_burst(at: Vector3) -> void:
	_fx.burst(at, Color(0.35, 0.15, 0.6), 40, 3.0, 0.9, 0.2, 1.0, -2.0, 1.0, "glow")
	_fx.star(at, 0.3, 1.8, Color(0.75, 0.4, 1.0), 0.6, 2.5)
	_shake = maxf(_shake, 0.5)


## Light, rings and sparkles as the wave passes; a camera punch towards the new land; much more for a big claim.
func _celebrate(e: InkEngine, d: Dictionary, delays: PackedFloat32Array) -> void:
	var region: Array = d["region"]
	var pct := float(d["cells"]) / INTERIOR * 100.0
	var big := pct > 10.0
	var col := SILVER if d["slow"] else GOLD
	var cells: Array = region if not region.is_empty() else [e.pos]
	var sum := Vector2.ZERO
	var some := maxi(1, cells.size() / 400)                 # a few hundred of them tell where it lies and how far it reaches
	for i in range(0, cells.size(), some):
		sum += Vector2(cells[i])
	var mid: Vector2 = sum / ceilf(float(cells.size()) / some) + Vector2(0.5, 0.5)
	var reach := 0.0
	for i in range(0, cells.size(), some):
		reach = maxf(reach, (Vector2(cells[i]) - mid).length())
	var centre := world(mid, 0.35)
	var rw := reach * CELL
	# a flash where the line closed, a ring of light spreading over the land
	_fx.ring(centre, 0.2, maxf(0.8, rw * 1.1), col, 1.1, 0.45, 0.06)
	_fx.star(world(Vector2(e.pos) + Vector2(0.5, 0.5), 0.35), 0.2, 0.9, col, 0.4, 1.4)
	# sparkles as the wave passes
	var rng := RandomNumberGenerator.new()
	rng.seed = cells.size() * 31 + e.stage
	var n := clampi(cells.size() / 150, 3, 14 if big else 7)
	for i in n:
		var c: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
		var p := world(Vector2(c) + Vector2(0.5, 0.5), 0.35)
		_fx.later(maxf(0.0, delays[c.y * E.W + c.x]) + 0.05, func():
			_fx.burst(p, col, 8, 1.4, 0.8, 0.045, 1.0, -1.5, 1.0, "glow"))
	if big:
		# a grand claim: a second ring, a column of flares rising, fireworks over the land, a harder punch
		_fx.later(0.35, func(): _fx.ring(centre, 0.3, rw * 1.2 + 0.6, Color(1.0, 0.85, 0.55), 1.3, 0.5, 0.08))
		_fx.star(centre + Vector3(0, 0.4, 0), 0.3, 1.5, col, 0.7, 1.2, 1.5)
		for i in 5:
			var p := centre + Vector3(rng.randf_range(-rw, rw) * 0.6, rng.randf_range(1.2, 2.2), rng.randf_range(-rw, rw) * 0.5)
			_fx.later(0.25 + i * 0.18, func():
				_fx.burst(p, [col, Color(1.0, 0.85, 0.6), Color(1.0, 0.6, 0.35)][i % 3], 26, 2.0, 1.0, 0.045, 1.0, -2.5, 0.0, "glow"))
	_punch = 1.0 if big else clampf(0.35 + pct * 0.06, 0.35, 0.8)
	_punch_at = world(mid)
	_punch_tilt = (0.025 if mid.x < E.W * 0.5 else -0.025) * _punch
	_shake = maxf(_shake, 0.2 if big else 0.07)


func _process(delta: float) -> void:
	_time += delta
	var e := game.engine
	if e == null or _marker == null:
		return
	var drawing := e.drawing()
	if drawing:
		_last_trail = e.trail.duplicate()
	# the pen: brighter when down, pulsing, shedding sparks as it draws
	var mp := world(Vector2(e.pos) + Vector2(0.5, 0.5), land_y(e.pos, e) + 0.02)
	_marker.position = _marker.position.lerp(mp, minf(1.0, delta * 30.0))
	_marker.visible = not (e.phase == E.Phase.DYING and fmod(_time, 0.2) < 0.1) and _done < 0.0
	_marker.rotation = Vector3(0, sin(_time * 1.7) * 0.12, sin(_time * 11.0) * 0.05 if drawing else 0.0)       # the hand that writes
	var pen_down := drawing or game.pen or e.draw_fast or e.draw_slow
	var slow := (drawing and e.trail_slow) or (not drawing and e.draw_slow and not e.draw_fast)
	var pc := SILVER if slow else GOLD
	var pulse := 0.5 + 0.5 * sin(_time * (9.0 if drawing else 5.0))
	_halo.visible = _marker.visible
	_halo.position = _marker.position + Vector3(0, 0.12, 0)
	_halo.scale = Vector3.ONE * ((0.75 + pulse * 0.15) if drawing else (0.55 + pulse * 0.08) if pen_down else 0.45)
	_halo_mat.set_shader_parameter("color", pc)
	_halo_mat.set_shader_parameter("energy", (1.5 + pulse * 0.9) if drawing else (1.0 + pulse * 0.4) if pen_down else 0.55)
	_halo_mat.set_shader_parameter("rays", 1.0 if drawing else 0.0)
	_pen_sparks.emitting = drawing and e.phase == E.Phase.PLAY
	_pen_sparks.position = _marker.position + Vector3(0, 0.05, 0)
	_pen_sparks.material_override = Fx.material("glow", pc)
	# sparks
	while _sparks.size() < e.sparks.size():
		var sp := _scene("spark_super" if e.sparks[_sparks.size()]["super"] else "spark")
		var g := _glow_quad(0.9, Color(1.0, 0.45, 0.15), 1.1, 1, true)
		sp.add_child(g)
		_stage_node.add_child(sp)
		_sparks.append(sp)
	for i in _sparks.size():
		var on := i < e.sparks.size()
		_sparks[i].visible = on and _done < 0.0
		(_sparks[i].find_child("spin", true, false) as Node3D).rotation.y += delta * 16.0
		if on:
			var c: Vector2i = e.sparks[i]["cell"]
			var tp := world(Vector2(c) + Vector2(0.5, 0.5), land_y(c, e) + 0.10)
			_sparks[i].position = _sparks[i].position.lerp(tp, minf(1.0, delta * 25.0)) if _sparks[i].position.distance_to(tp) < 1.0 else tp
	# the line, breaking or drawn
	if not _break.is_empty():
		_run_break(delta)
	elif e.trail.size() != _trail_len or e.trail_slow != _trail_slow:
		_trail_len = e.trail.size()
		_trail_slow = e.trail_slow
		_draw_trail(e)
	_update_fuse(e, delta)
	_draw_storms(e)
	_shake = maxf(0.0, _shake - delta * 1.5)
	_punch = maxf(0.0, _punch - delta * 0.9)
	if _done >= 0.0:
		_done += delta
		_storm_power = 1.0 - smoothstep(0.0, 0.45, _done)
	_place_camera(delta)
	_light(e)


## Tells the map and the ink the time, and puts the lights where something burns.
func _light(e: InkEngine) -> void:
	_map.tick(e.time, _time)
	_map.material.set_shader_parameter("now", e.time)
	_ink.set_shader_parameter("now", _time)
	_storm_mat.set_shader_parameter("now", _time)
	var warm := GOLD if not (e.drawing() and e.trail_slow) else SILVER
	_lamp(0, _marker.position + Vector3(0, 0.30, 0.05), warm, (1.8 if e.drawing() else 0.8) if _marker.visible else 0.0, 2.0)
	var mid := _trail_pts.size() / 2
	_lamp(1, _trail_pts[mid] + Vector3(0, 0.3, 0) if _trail_pts.size() > 6 else Vector3.ZERO, warm, 1.2 if _trail_pts.size() > 6 and e.drawing() else 0.0, 2.0)
	if _fuse.visible:
		_lamp(2, _fuse.position + Vector3(0, 0.2, 0), Color(1.0, 0.45, 0.12), 1.6 + randf(), 1.8)
	else:
		var on := not _sparks.is_empty() and _sparks[0].visible
		_lamp(2, _sparks[0].position + Vector3(0, 0.15, 0) if on else Vector3.ZERO, Color(1.0, 0.40, 0.12), 0.8 if on else 0.0, 1.2)
	var st := PackedVector4Array()
	for i in 2:
		var there := i < e.storms.size() and _storm_power > 0.01
		var p := world(e.storms[i]["pos"], 0.55) if there else Vector3.ZERO
		_lamp(3 + i, p, VIOLET, (2.6 + 0.5 * sin(_time * 9.0 + i)) * _storm_power if there else 0.0, 3.4)
		st.append(Vector4(p.x, p.z, _storm_power if there else 0.0, 0))
	_ink.set_shader_parameter("storms", st)


func _lamp(i: int, at: Vector3, col: Color, energy: float, reach: float) -> void:
	var l := _lights[i]
	l.visible = energy > 0.0
	l.position = at
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach


func _polyline(e: InkEngine) -> void:
	_trail_pts.clear()
	_trail_s.resize(e.trail.size())
	var s := 0.0
	var prev := Vector3.ZERO
	for i in e.trail.size():
		var c: Vector2i = e.trail[i]
		var p := world(Vector2(c) + Vector2(0.5, 0.5), TUBE_R * 0.8 + land_y(c, e))
		if i > 0:
			s += p.distance_to(prev)
		_trail_s[i] = s
		_trail_pts.append(p)
		prev = p


func _draw_trail(e: InkEngine) -> void:
	_trail_mesh.clear_surfaces()
	if e.trail.size() < 2:
		return
	_polyline(e)
	_build_tube(_trail_pts, _trail_s, e.trail_slow)


## The tube: straight runs between the corners, eight sides round, UV.x the distance along the line.
func _build_tube(pts: Array[Vector3], ss: PackedFloat32Array, slow_: bool) -> void:
	var keep: Array[int] = [0]
	for i in range(1, pts.size() - 1):
		var a := (pts[i] - pts[i - 1]).normalized()
		var b := (pts[i + 1] - pts[i]).normalized()
		if a.dot(b) < 0.999:
			keep.append(i)
	keep.append(pts.size() - 1)
	var total: float = ss[ss.size() - 1]
	_trail_mat.set_shader_parameter("slow", 1.0 if slow_ else 0.0)
	_trail_mat.set_shader_parameter("length_", total)
	_under_mat.set_shader_parameter("color", SILVER if slow_ else GOLD)
	_under_mat.set_shader_parameter("energy", 0.25 if slow_ else 0.4)
	var sides := 8
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _trail_mat)
	for k in keep.size() - 1:
		var ia := keep[k]
		var ib := keep[k + 1]
		var a: Vector3 = pts[ia]
		var b: Vector3 = pts[ib]
		var t := (b - a).normalized()
		var side := t.cross(Vector3.UP).normalized()
		if side.length() < 0.5:
			side = Vector3.RIGHT
		var up := side.cross(t).normalized()
		# run on past the corners so the joins close
		var a2 := a - t * (TUBE_R if k > 0 else 0.0)
		var b2 := b + t * TUBE_R
		var sa: float = ss[ia] - (TUBE_R if k > 0 else 0.0)
		var sb: float = ss[ib] + TUBE_R
		for j in sides:
			var f0 := float(j) / sides
			var f1 := float(j + 1) / sides
			var n0 := up * cos(f0 * TAU) + side * sin(f0 * TAU)
			var n1 := up * cos(f1 * TAU) + side * sin(f1 * TAU)
			var quad := [[a2, n0, sa, f0], [b2, n0, sb, f0], [b2, n1, sb, f1], [a2, n0, sa, f0], [b2, n1, sb, f1], [a2, n1, sa, f1]]
			for v in quad:
				_trail_mesh.surface_set_normal(v[1])
				_trail_mesh.surface_set_uv(Vector2(v[2], v[3]))
				_trail_mesh.surface_add_vertex(v[0] + v[1] * TUBE_R)
	# a rounded cap at the start
	var t0 := (pts[1] - pts[0]).normalized()
	var cs := t0.cross(Vector3.UP).normalized()
	var cu := cs.cross(t0).normalized()
	for j in sides:
		var f0 := float(j) / sides
		var f1 := float(j + 1) / sides
		var n0 := cu * cos(f0 * TAU) + cs * sin(f0 * TAU)
		var n1 := cu * cos(f1 * TAU) + cs * sin(f1 * TAU)
		for v in [[pts[0], -t0], [pts[0] + n1 * TUBE_R, n1], [pts[0] + n0 * TUBE_R, n0]]:
			_trail_mesh.surface_set_normal(v[1])
			_trail_mesh.surface_set_uv(Vector2(0.0, f0))
			_trail_mesh.surface_add_vertex(v[0])
	_trail_mesh.surface_end()
	# the glow on the board under it
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _under_mat)
	var w := 0.2
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		a.y = maxf(a.y - TUBE_R * 0.8, 0.0) + 0.012
		b.y = maxf(b.y - TUBE_R * 0.8, 0.0) + 0.012
		var t := (b - a).normalized()
		var sd := t.cross(Vector3.UP).normalized() * w
		var ext := t * w * 0.5
		a -= ext
		b += ext
		var sa: float = ss[i]
		var sb: float = ss[i + 1]
		for v in [[a - sd, sa, 0.0], [b - sd, sb, 0.0], [b + sd, sb, 1.0], [a - sd, sa, 0.0], [b + sd, sb, 1.0], [a + sd, sa, 1.0]]:
			_trail_mesh.surface_set_uv(Vector2(v[1], v[2]))
			_trail_mesh.surface_add_vertex(v[0])
	_trail_mesh.surface_end()


func _update_fuse(e: InkEngine, delta: float) -> void:
	var lit := e.fuse >= 0.0 and e.drawing() and _break.is_empty() and e.trail.size() >= 2 and _trail_s.size() == e.trail.size()
	_fuse.visible = lit
	_fuse_sparks.emitting = lit
	if not lit:
		_trail_mat.set_shader_parameter("burnt", -1.0)
		return
	var i := clampi(int(e.fuse), 0, e.trail.size() - 2)
	var f := clampf(e.fuse - i, 0.0, 1.0)
	var p := _trail_pts[i].lerp(_trail_pts[i + 1], f)
	_fuse.position = p + Vector3(0, 0.05, 0)
	_fuse.scale = Vector3.ONE * (0.8 + 0.3 * randf())
	_fuse_sparks.position = p
	_trail_mat.set_shader_parameter("burnt", lerpf(_trail_s[i], _trail_s[i + 1], f))


## The storm (or a spark, or the fuse) broke the line: it shatters from where it was hit, shards of gold flying.
func _shatter(e: InkEngine, how: String) -> void:
	if _trail_s.size() != e.trail.size():
		_polyline(e)
		_trail_mesh.clear_surfaces()
		_build_tube(_trail_pts, _trail_s, e.trail_slow)
	var hit := _trail_pts.size() - 1
	if how == "storm" and not e.storms.is_empty():
		var best := INF
		for st in e.storms:
			var sp := world(st["pos"])
			for j in _trail_pts.size():
				var dd := Vector2(_trail_pts[j].x - sp.x, _trail_pts[j].z - sp.z).length_squared()
				if dd < best:
					best = dd
					hit = j
	var c: float = _trail_s[hit]
	var order: Array = []
	for j in _trail_pts.size():
		order.append([absf(_trail_s[j] - c), j])
	order.sort_custom(func(a, b): return a[0] < b[0])
	_break = {"c": c, "r": 0.0, "order": order, "next": 0, "col": SILVER if e.trail_slow else GOLD,
		"from": _trail_pts[hit], "end": _trail_s[_trail_s.size() - 1]}
	_trail_mat.set_shader_parameter("break_c", c)
	_trail_mat.set_shader_parameter("break_r", 0.0)
	_trail_mat.set_shader_parameter("burnt", -1.0)
	var hp := _trail_pts[hit] + Vector3(0, 0.1, 0)
	_fx.star(hp, 0.2, 1.3, Color(1.0, 0.85, 0.5), 0.35, 2.2, 1.2)
	_fx.burst(hp, Color(1.0, 0.85, 0.5), 30, 2.5, 0.6, 0.08, 1.0, -3.0, 1.0, "glow")


func _run_break(delta: float) -> void:
	var b := _break
	b["r"] += delta * 9.0
	_trail_mat.set_shader_parameter("break_r", b["r"])
	var order: Array = b["order"]
	var col: Color = b["col"]
	var from: Vector3 = b["from"]
	while b["next"] < order.size() and order[b["next"]][0] <= b["r"]:
		var j: int = order[b["next"]][1]
		b["next"] += 1
		var p := _trail_pts[j]
		var out := p - from
		out.y = 0.0
		out = out.normalized() if out.length() > 0.01 else Vector3(randf() - 0.5, 0, randf() - 0.5).normalized()
		for k in 3:
			var v := out * randf_range(0.6, 2.2) + Vector3(randf_range(-0.8, 0.8), randf_range(1.2, 3.0), randf_range(-0.8, 0.8))
			_fx.shard(p + Vector3(randf_range(-0.03, 0.03), 0, randf_range(-0.03, 0.03)), v, col.lerp(Color.WHITE, randf() * 0.3))
		if b["next"] % 6 == 0:
			_fx.burst(p, col, 6, 1.2, 0.4, 0.05, 1.0, -2.0, 1.0, "glow")
	if b["next"] >= order.size():
		_break = {}
		_trail_mat.set_shader_parameter("break_r", -1.0)
		_trail_mesh.clear_surfaces()
		_trail_pts.clear()
		_trail_s.resize(0)
		_trail_len = -1


## The storms: where their bodies stand, and lightning that leaps from each to the ink and the land about it.
func _draw_storms(e: InkEngine) -> void:
	_bolts.clear_surfaces()
	if _storm_power <= 0.01:
		for b in _bodies + _storm_glows:
			b.visible = false
		return
	_bolts.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for si in e.storms.size():
		var centre := world(e.storms[si]["pos"], 0.22)
		_bodies[si].position = centre
		_bodies[si].scale = Vector3.ONE * (_storm_power * 1.25 * (1.0 + 1.6 * maxf(0.0, _done)))
		_storm_glows[si].position = centre + Vector3(0, 0.25, 0)
		(_storm_glows[si].material_override as ShaderMaterial).set_shader_parameter("energy", (0.20 + 0.05 * sin(_time * 7.3 + si * 2.0)) * _storm_power)
		for k in 6:
			var beat := floorf(_time * 9.0 + k * 0.37)               # each holds for a ninth of a second
			var h := func(q: float) -> float: return fposmod(sin(beat * 12.9898 + k * 78.233 + q * 37.719 + si * 5.1) * 43758.5453, 1.0)
			if h.call(9.0) < 0.35:
				continue
			var a: float = h.call(1.0) * TAU
			var far: float = lerpf(0.55, E.STORM_R * CELL * 1.35, h.call(2.0))
			var from := centre + Vector3(cos(a) * 0.3, 0.12, sin(a) * 0.3)
			var to := world(e.storms[si]["pos"], 0.03) + Vector3(cos(a + 0.4 * (h.call(3.0) - 0.5)) * far, 0, sin(a + 0.4 * (h.call(3.0) - 0.5)) * far)
			var prev := from
			for j in range(1, 8):
				var t := j / 7.0
				var p := from.lerp(to, t) + Vector3(0, sin(t * PI) * 0.22, 0)
				if j < 7:
					p += Vector3(h.call(j + 10.0) - 0.5, h.call(j + 20.0) - 0.5, h.call(j + 30.0) - 0.5) * 0.18
				var side := (p - prev).cross(camera.position - p).normalized() * lerpf(0.055, 0.03, t) * _storm_power
				for v in [[prev - side, 0.0], [p - side, 0.0], [p + side, 1.0], [prev - side, 0.0], [p + side, 1.0], [prev + side, 1.0]]:
					_bolts.surface_set_uv(Vector2(t, v[1]))
					_bolts.surface_add_vertex(v[0])
				prev = p
	_bolts.surface_set_uv(Vector2.ZERO)                                # never empty
	for i in 3:
		_bolts.surface_add_vertex(Vector3(0, -5, 0))
	_bolts.surface_end()


## Enough is claimed: the storm goes out and what is left of the ink gives up the rest of the map.
func _finish(e: InkEngine) -> void:
	_done = 0.0
	_map.prepare(_seed(e.stage + 1), LANDS[(e.stage + 1) % LANDS.size()])
	var from := Vector2(e.pos)
	for st in e.storms:
		from = st["pos"]
	_map.grow(e, [] as Array[Vector2i], false, Callable(), true, from)
	for st in e.storms:
		var p := world(st["pos"], 0.3)
		var col := VIOLET
		_fx.star(p, 0.4, 2.6, col, 0.7, 1.8, 1.5)
		_fx.ring(p, 0.3, 4.0, col, 1.2, 0.8, 0.12)
		_fx.burst(p, col, 60, 5.0, 1.1, 0.06, 1.0, -2.0, 1.0, "glow")


## A gentle camera: the whole board in view, leaning a little towards the pen, swaying slowly, punching in and
## tilting towards new land for a moment.
func _place_camera(delta: float) -> void:
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var need := maxf(BOARD.y * 0.5 + 1.0, (BOARD.x * 0.5 + 1.2) / aspect)
	var dist := need / tan(deg_to_rad(camera.fov * 0.5))
	var goal := Vector3.ZERO
	if _marker:
		goal = Vector3(_marker.position.x * 0.07, 0, _marker.position.z * 0.06)
	_lean = _lean.lerp(goal, minf(1.0, delta * 1.2)) if delta > 0.0 else goal
	var p := _punch * _punch * (3.0 - 2.0 * _punch)  # eased
	var target := Vector3(0, 0, 0.35) + _lean + (_punch_at - _lean) * 0.04 * p
	dist *= 1.0 - 0.025 * p
	var yaw := sin(_time * 0.11) * 0.03 + _lean.x * 0.012 + _punch_tilt * p
	var dir := Vector3(0, 0.86, 0.5).normalized().rotated(Vector3.UP, yaw)
	dir = dir.rotated(dir.cross(Vector3.UP).normalized(), sin(_time * 0.07) * 0.015 - 0.03 * p)
	var j := Vector3(sin(_time * 50.0), 0, cos(_time * 43.0)) * _shake * _shake * (0.3 if Settings.camera_shake else 0.0)
	var eye := target + dir * dist + j
	var look := target + j
	if _done >= 0.0:                                                   # down among the hills, round the middle of the map
		var k := smoothstep(0.7, 3.4, _done)
		var a := 0.95 - _done * 0.16
		var low := Vector3(sin(a) * 4.9, lerpf(2.3, 0.95, smoothstep(2.0, 6.0, _done)), cos(a) * 4.4)
		eye = eye.lerp(low, k)
		look = look.lerp(Vector3(0, 0.25, -0.3), k)
	_warming = maxi(0, _warming - 1)
	var sharp := (_done > 1.2 or _warming > 0) and not Look.compat()
	_lens.dof_blur_far_enabled = sharp
	_lens.dof_blur_near_enabled = sharp
	if sharp:
		var d := eye.distance_to(look)
		_lens.dof_blur_far_distance = d + 1.5
		_lens.dof_blur_far_transition = 6.0
		_lens.dof_blur_near_distance = d - 2.2
		_lens.dof_blur_near_transition = 2.0
	camera.fov = lerpf(36.0, 46.0, smoothstep(0.7, 3.4, _done))
	camera.position = eye
	camera.look_at(look, Vector3.UP)


static func _seed(stage: int) -> int:
	return 7 + stage * 13
