class_name NovaView3D
extends Node3D
## Nova Wardens in 3D: a tray of black glass high over a city by night (nova_arena.gd), the fleet hovering over it (nova_fleet.gd),
## shields of solid light and the cannon on the near rail. Metal and light come from nova_look.gd, what flies apart from
## nova_sparks.gd. The colours of the night change with the wave; the net and the city turn red as the fleet comes down; the last
## machine of a wave is shot from close by, in slow motion. World = arcade pixels x 0.05, y up the field, z towards us.

const N = preload("res://games/novawardens/engine/nova_engine.gd")
const M := "res://games/novawardens/art/models/"
const PX := 0.05
const COLORS := {"squid": Color(1.0, 0.45, 0.85), "crab": Color(0.45, 0.88, 1.0), "octopus": Color(0.65, 1.0, 0.40)}
const BOMBS := {"rolling": Vector3(1.0, 0.36, 0.04), "plunger": Vector3(1.0, 0.05, 0.05), "squiggly": Vector3(1.0, 0.80, 0.12)}
const GREEN := Vector3(0.10, 1.0, 0.55)
const WHITE := Vector3(0.70, 0.92, 1.0)
## the two neon colours of the city, wave after wave (linear)
const NIGHTS := [[Vector3(0.03, 0.42, 1.0), Vector3(1.0, 0.06, 0.50)], [Vector3(0.45, 0.08, 1.0), Vector3(1.0, 0.36, 0.04)], [Vector3(0.0, 0.70, 0.60), Vector3(0.42, 0.10, 1.0)],
	[Vector3(1.0, 0.25, 0.03), Vector3(0.03, 0.38, 1.0)]]

@export var game: NovaGame

var camera: Camera3D
var _env: Environment
var _arena: NovaArena
var _mirror: Node3D          ## what hovers over the glass, once more behind it
var _twins: Array = []       ## [node, its image]
var _waves: Array[Dictionary] = []
var _fleet: NovaFleet
var _sparks: NovaSparks
var _cannon: Node3D
var _gun: Node3D
var _shot: Node3D
var _bombs: Array[Node3D] = []
var _ufo: Node3D
var _shields: Array[MultiMesh] = []
var _wounds: Array[PackedFloat32Array] = []
var _field: Image
var _field_tex: ImageTexture
var _time := 0.0
var _shake := 0.0
var _recoil := 0.0
var _alarm := 0.0
var _arrive := 0.0           ## 1: the fleet is still to be set down
var _near := 0.0             ## 1: the camera is beside the last machine
var _spot := Vector3.ZERO    ## where it will be hit
var _side := 1.0
var _dist := 30.0
var _fit_aspect := 0.0
var _lean := 0.0


static func world(p: Vector2, z := 0.0) -> Vector3:
	return Vector3(p.x * PX, (N.H - p.y) * PX, z)


func _ready() -> void:
	_arena = NovaArena.new()
	add_child(_arena)
	_mirror = Node3D.new()
	_mirror.scale = Vector3(1, 1, -1)
	_mirror.position.z = NovaArena.PANE * 2.0
	add_child(_mirror)
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = Sky.new()
	_env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	_env.sky.sky_material = _arena.sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.0
	_env.tonemap_white = 5.0
	_env.glow_enabled = true
	_env.glow_intensity = 0.55
	_env.glow_bloom = 0.02
	_env.glow_hdr_threshold = 0.95
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	camera = Camera3D.new()
	camera.fov = 30
	camera.near = 0.1
	camera.far = 1900.0
	camera.current = true
	add_child(camera)
	_fleet = NovaFleet.new(_mirror)
	add_child(_fleet)
	_sparks = NovaSparks.new()
	add_child(_sparks)
	_cannon = _model("cannon")
	_twin(_cannon)
	_gun = _cannon.find_child("gun", true, false)
	_halo(_cannon, WHITE, 0.9, 0.30)
	_shot = _model("shot")
	_twin(_shot)
	_halo(_shot, WHITE, 0.6, 0.9)
	_shot.visible = false
	for s in 4:
		var stand := _model("projector")
		stand.position = world(Vector2(N.shield_x(s) + N.SHIELD_W * 0.5, N.SHIELD_Y + N.SHIELD_H)) + Vector3(0, -0.02, 0)
		_shields.append(_shield())
		var w := PackedFloat32Array()
		w.resize(N.SHIELD_W * N.SHIELD_H)
		_wounds.append(w)
	_field = Image.create(56, 64, false, Image.FORMAT_RGB8)
	_field_tex = ImageTexture.create_from_image(_field)
	_arena.pane.set_shader_parameter("field", _field_tex)
	_warm()
	game.game_started.connect(_on_game)
	if game.engine:
		_on_game(game.engine)


func _model(name: String) -> Node3D:
	var n := (load(M + name + ".glb") as PackedScene).instantiate() as Node3D
	NovaLook.dress(n, name)
	add_child(n)
	return n


## Its image in the glass.
func _twin(n: Node3D) -> void:
	var t := n.duplicate() as Node3D
	_mirror.add_child(t)
	_twins.append([n, t])


## A glow in the air round a thing.
func _halo(n: Node3D, col: Vector3, size: float, power: float) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var h := MeshInstance3D.new()
	h.mesh = q
	h.material_override = NovaLook.glow(0, col, power)
	h.position.z = 0.06
	n.add_child(h)


func _shield() -> MultiMesh:
	var cube := BoxMesh.new()
	cube.size = Vector3(PX, PX, PX * 3.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = cube
	mm.instance_count = N.SHIELD_W * N.SHIELD_H
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = _shield_mat()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(0, 0, -1), Vector3(12, 5, 2))
	add_child(n)
	_mirror.add_child(n.duplicate())
	return mm


var _shield_m: ShaderMaterial
func _shield_mat() -> ShaderMaterial:
	if _shield_m == null:
		_shield_m = NovaLook.shader("shield")
	return _shield_m


func _on_game(e: NovaEngine) -> void:
	e.event.connect(_on_event)
	_begin(e)


func _begin(e: NovaEngine) -> void:
	_fleet.settle()
	_arrive = 1.0
	_near = 0.0
	_waves.clear()
	for s in 4:
		_wounds[s].fill(0.0)
		_draw_shield(e, s)
	var night: Array = NIGHTS[e.wave % NIGHTS.size()]
	_arena.sky.set_shader_parameter("neon_a", night[0])
	_arena.sky.set_shader_parameter("neon_b", night[1])
	for m in _all():
		m.set_shader_parameter("neon_a", night[0])
		m.set_shader_parameter("neon_b", night[1])


func _all() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = _arena.materials().duplicate()
	for m in NovaLook.all():
		if m is ShaderMaterial:
			out.append(m)
	out.append_array(NovaLook.glows)
	out.append(_shield_m)
	return out


## Lays out a shield's cells from its bitmap; those that lie open are brighter, those beside a fresh wound glow.
func _draw_shield(e: NovaEngine, s: int) -> void:
	var mm := _shields[s]
	var bmp: PackedByteArray = e.shields[s]
	var sx := N.shield_x(s)
	for y in N.SHIELD_H:
		for x in N.SHIELD_W:
			var k := y * N.SHIELD_W + x
			if bmp[k] == 0:
				mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
				continue
			var open := 0
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + d
				if q.x < 0 or q.y < 0 or q.x >= N.SHIELD_W or q.y >= N.SHIELD_H or bmp[q.y * N.SHIELD_W + q.x] == 0:
					open += 1
			mm.set_instance_transform(k, Transform3D(Basis(), world(Vector2(sx + x + 0.5, N.SHIELD_Y + y + 0.5))))
			mm.set_instance_custom_data(k, Color(minf(open * 0.6, 1.0), _wounds[s][k], fmod(k * 0.618, 1.0), 0))


func _wound(s: int, p: Vector2) -> void:
	for y in N.SHIELD_H:
		for x in N.SHIELD_W:
			var d := Vector2(N.shield_x(s) + x + 0.5, N.SHIELD_Y + y + 0.5).distance_to(p)
			var k := y * N.SHIELD_W + x
			_wounds[s][k] = maxf(_wounds[s][k], 1.6 - d * 0.28)


func _on_event(kind: String, d: Dictionary) -> void:
	var e := game.engine
	match kind:
		"hit":
			var col: Vector3 = NovaLook.ROWS[d["index"] / N.COLS]
			var p := world(d["pos"], 0.0)
			_wave(p, 0.8)
			_sparks.plates(p, col, 34 if _near > 0.1 else 11, 3.0, 0.48 if _near > 0.1 else 0.9)
			_sparks.sparks(p, col, 34, 7.0, 0.55, 1.0)
			_sparks.sparks(p, Vector3(1.0, 0.75, 0.45), 14, 4.0, 0.9, 0.7, Vector3(0, 0.4, 0))
			_sparks.ring(p + Vector3(0, 0, 0.1), col, 1.0, 0.42, 1.4)
			_sparks.flash(p, col.lerp(Vector3.ONE, 0.4), 1.7)
			_fleet.scorch(p)
			_shake = maxf(_shake, 0.16)
		"ufo_hit":
			var p := world(d["pos"], 0.0)
			_wave(p, 1.6)
			_sparks.plates(p, Vector3(1.0, 0.2, 0.06), 34, 4.5, 1.5)
			_sparks.sparks(p, Vector3(1.0, 0.25, 0.08), 90, 9.0, 0.9, 1.4)
			_sparks.sparks(p, Vector3(1.0, 0.8, 0.5), 40, 5.0, 1.3, 1.0)
			_sparks.ring(p, Vector3(1.0, 0.5, 0.2), 3.0, 0.7, 1.8)
			_sparks.ring(p, Vector3(1.0, 0.15, 0.08), 1.7, 0.5, 1.6)
			_sparks.flash(p, Vector3(1.0, 0.6, 0.35), 7.0, 0.7)
			_shake = 0.45
		"shield":
			_wound(d["index"], d["pos"])
			_draw_shield(e, d["index"])
			_sparks.sparks(world(d["pos"], 0.1), GREEN, 16, 3.4, 0.45, 0.8)
			_sparks.flash(world(d["pos"], 0.1), GREEN, 0.6, 0.2)
		"bomb_hit":
			var p := world(d["pos"], 0.0)
			_sparks.sparks(p, Vector3(0.5, 0.8, 1.0), 44, 7.0, 0.5, 1.0)
			_sparks.ring(p, Vector3(0.5, 0.8, 1.0), 0.9, 0.3, 1.8)
			_sparks.flash(p, Vector3(0.6, 0.85, 1.0), 1.6, 0.25)
			_shake = maxf(_shake, 0.15)
		"bomb_ground":
			var p := world(d["pos"], 0.15)
			p.y = 1.78
			_wave(p, 0.35)
			_sparks.sparks(p, Vector3(1.0, 0.55, 0.2), 14, 3.2, 0.5, 0.8, Vector3(0, 0.8, 0))
			_sparks.flash(p, Vector3(1.0, 0.5, 0.2), 0.8, 0.2)
		"miss":
			_sparks.sparks(world(d["pos"]), WHITE, 6, 1.5, 0.3, 0.6)
		"shot":
			_recoil = 1.0
			_sparks.flash(world(Vector2(e.cannon_x + N.CANNON_W * 0.5, N.CANNON_Y - 4)), WHITE, 0.9, 0.16)
		"die":
			var p := world(d["pos"], 0.0)
			_wave(p, 1.8)
			_sparks.plates(p, GREEN, 40, 5.0, 1.4, Vector3(0, 1.6, 0.4))
			_sparks.sparks(p, Vector3(1.0, 0.5, 0.15), 120, 9.0, 1.0, 1.4, Vector3(0, 0.5, 0))
			_sparks.sparks(p, GREEN, 50, 6.0, 0.8, 1.2)
			_sparks.ring(p, Vector3(1.0, 0.7, 0.4), 4.5, 0.8, 2.0)
			_sparks.ring(p, GREEN, 2.4, 0.5, 1.6)
			_sparks.flash(p, Vector3(1.0, 0.65, 0.35), 9.0, 0.9)
			_shake = 1.0
		"cleared":
			_shake = 0.0
		"wave":
			_begin(e)


## A wave that runs out over the net.
func _wave(p: Vector3, power: float) -> void:
	_waves.append({"at": p, "age": 0.0, "power": power})
	if _waves.size() > 6:
		_waves.pop_front()


func _process(real: float) -> void:
	var e := game.engine
	if e == null:
		return
	var delta := real * game.pace
	_time += delta
	_arrive = maxf(0.0, _arrive - delta / 1.3)
	_fleet.show_all(game, delta, _arrive)
	var lowest := 0.0
	for i in N.COLS * N.ROWS:
		if e.alive[i] == 1:
			lowest = maxf(lowest, e.invader_pos(i).y)
	_alarm = move_toward(_alarm, clampf((lowest - 125.0) / 60.0, 0.0, 1.0), real * 0.6)
	for t in _twins:
		t[1].visible = t[0].visible
		t[1].transform = t[0].transform
	for w in _waves:
		w["age"] += delta
	_waves = _waves.filter(func(w): return w["age"] < 1.3)
	# the cannon
	_recoil = maxf(0.0, _recoil - delta * 6.0)
	_cannon.visible = e.phase != N.Phase.DYING and not (e.phase == N.Phase.OVER)
	_cannon.position = world(Vector2(game.seen("cannon", Vector2(e.cannon_x, 0)).x + N.CANNON_W * 0.5, N.CANNON_Y + 4))
	_gun.position.y = -_recoil * 0.09
	_gun.rotation.z = lerp_angle(_gun.rotation.z, -e.move_x * 0.10, 1.0 - exp(-delta * 10.0))
	_shot.visible = not e.shot.is_empty()
	if _shot.visible:
		_shot.position = world(game.seen("shot", e.shot["pos"]))
	_show_bombs(e)
	_show_ufo(e)
	for s in 4:
		if _wounds[s].find(0.0) != 0 or _wounds[s][N.SHIELD_W * 8] > 0.0 or _hurt(s):
			for k in _wounds[s].size():
				_wounds[s][k] = maxf(0.0, _wounds[s][k] - delta * 2.2)
			_draw_shield(e, s)
		elif e.phase == N.Phase.PLAY and lowest > N.SHIELD_Y - 16:
			_draw_shield(e, s)                                       # machines walk through it
	_place_camera(real, delta, lowest)
	_sparks.tick(delta, camera.position)
	_light(e)


func _hurt(s: int) -> bool:
	for w in _wounds[s]:
		if w > 0.0:
			return true
	return false


func _make_bomb(kind: String) -> Node3D:
	var n := _model("bomb_" + kind)
	_halo(n, BOMBS[kind], 0.65, 0.8)
	return n


func _make_ufo() -> Node3D:
	var n := _model("mothership")
	_halo(n, Vector3(1.0, 0.10, 0.06), 2.6, 0.45)
	return n


## Everything that only turns up later is made once and drawn while the loading screen is up, too small to be seen, so that the
## game does not stop when the first of it comes.
func _warm() -> void:
	var all := Node3D.new()
	all.scale = Vector3.ONE * 0.001
	all.position = Vector3(5.6, 6.0, 0.0)
	add_child(all)
	for kind in BOMBS:
		_make_bomb(kind).reparent(all, false)
	_make_ufo().reparent(all, false)
	_sparks.plates(all.position, Vector3.ZERO, 8, 0.01, 0.01)
	_sparks.sparks(all.position, Vector3.ZERO, 4, 0.01, 0.3, 0.01)
	_sparks.ring(all.position, Vector3.ZERO, 0.01)
	get_tree().create_timer(0.5).timeout.connect(func(): all.visible = false)


func _show_bombs(e: NovaEngine) -> void:
	while _bombs.size() > e.bombs.size():
		_bombs.pop_back().queue_free()
	for i in e.bombs.size():
		var b: Dictionary = e.bombs[i]
		if i >= _bombs.size() or _bombs[i].get_meta("kind") != b["kind"]:
			var n := _make_bomb(b["kind"])
			n.set_meta("kind", b["kind"])
			if i < _bombs.size():
				_bombs[i].queue_free()
				_bombs[i] = n
			else:
				_bombs.append(n)
		var n := _bombs[i]
		n.position = world(game.seen("bomb%d" % i, b["pos"]), 0.02)
		match b["kind"]:
			"rolling": n.rotation.z = -_time * 9.0
			"squiggly": n.scale.x = 1.0 if fmod(_time, 0.16) < 0.08 else -1.0
			_: n.rotation.y = _time * 7.0


func _show_ufo(e: NovaEngine) -> void:
	if e.ufo.is_empty():
		if _ufo:
			_twins.pop_back()[1].queue_free()
			_ufo.queue_free()
			_ufo = null
		return
	if _ufo == null:
		_ufo = _make_ufo()
		_twin(_ufo)
	_ufo.position = world(game.seen("ufo", Vector2(e.ufo["x"] + 8.0, N.UFO_Y + 4)))
	_ufo.rotation = Vector3(0.22, 0, -0.10 * e.ufo["dir"] + sin(_time * 3.0) * 0.04)
	(_ufo.find_child("lights", true, false) as Node3D).rotation.y = _time * 4.0


## Tells every material which lamps are about, and the water what glows over it.
func _light(e: NovaEngine) -> void:
	var at := PackedVector4Array()
	var cols := PackedVector3Array()
	if _shot.visible:
		var p := _shot.position
		at.append(Vector4(p.x, p.y, p.z, 0.40))
		cols.append(WHITE)
	for l in _sparks.lamps:
		var k: float = 1.0 - l["age"] / l["life"]
		var p: Vector3 = l["pos"]
		at.append(Vector4(p.x, p.y, p.z, l["power"] * k * k * lerpf(1.0, 0.35, _near)))
		cols.append(l["col"])
	for i in mini(e.bombs.size(), _bombs.size()):
		var p := _bombs[i].position
		at.append(Vector4(p.x, p.y, p.z, 0.20))
		cols.append(BOMBS[e.bombs[i]["kind"]])
	at.resize(6)
	cols.resize(6)
	_arena.sky.set_shader_parameter("alarm", _alarm)
	for m in _all():
		m.set_shader_parameter("lamps", at)
		m.set_shader_parameter("lamp_cols", cols)
		m.set_shader_parameter("alarm", _alarm)
		m.set_shader_parameter("close", _near)
	var ws := PackedVector4Array()
	for w in _waves:
		var p: Vector3 = w["at"]
		ws.append(Vector4(p.x, p.y, w["age"] * 6.5, w["power"] * pow(1.0 - w["age"] / 1.3, 2.0)))
	ws.resize(6)
	_arena.pane.set_shader_parameter("waves", ws)
	_field.fill(Color.BLACK)
	for i in N.COLS * N.ROWS:
		if e.alive[i] == 1 and _fleet.at[i] != Vector3.INF:
			var p := _fleet.at[i]
			_dab(p, 3, 2, NovaLook.ROWS[i / N.COLS] * 0.8)
	for s in 4:
		var bmp: PackedByteArray = e.shields[s]
		for y in range(0, N.SHIELD_H, 4):
			for x in range(1, N.SHIELD_W, 4):
				if bmp[(y + 1) * N.SHIELD_W + x] == 1:
					_dab(world(Vector2(N.shield_x(s) + x, N.SHIELD_Y + y + 2)), 1, 1, GREEN * 0.55)
	if _cannon.visible:
		_dab(_cannon.position, 3, 2, WHITE * 0.7)
	if _shot.visible:
		_dab(_shot.position, 1, 2, Vector3.ONE)
	_field_tex.update(_field)


func _dab(p: Vector3, w: int, h: int, c: Vector3) -> void:
	_field.fill_rect(Rect2i(int(p.x / PX / 4.0) - w / 2, int((N.H - p.y / PX) / 4.0) - h / 2, w, h).intersection(Rect2i(0, 0, 56, 64)), Color(c.x, c.y, c.z))


func _aim(dist: float, yaw: float, pitch: float) -> void:
	var target := Vector3(5.6, 6.35, 0.0)
	var dir := Vector3(0, -(0.36 + pitch), 1.0).normalized().rotated(Vector3.BACK, yaw)
	camera.position = target + dir * dist
	camera.look_at(target, Vector3.UP.rotated(Vector3.BACK, yaw))


## The distance at which the arena fills the screen, bisected.
func _fit(aspect: float) -> void:
	var lo := 10.0
	var hi := 110.0
	var vp := get_viewport().get_visible_rect().size
	for i in 22:
		var mid := (lo + hi) * 0.5
		_aim(mid, 0.0, 0.0)
		var ok := true
		for x in [-1.3, 12.5]:
			for y in [0.65, 12.75]:
				var s := camera.unproject_position(Vector3(x, y, 0.1))
				ok = ok and not camera.is_position_behind(Vector3(x, y, 0.1)) and s.x > vp.x * 0.015 and s.x < vp.x * 0.985 and s.y > vp.y * 0.01 and s.y < vp.y * 0.99
		if ok:
			hi = mid
		else:
			lo = mid
	_dist = hi
	_fit_aspect = aspect


func _last_machine(otherwise: Vector3) -> Vector3:
	for i in N.COLS * N.ROWS:
		if game.engine.alive[i] == 1 and _fleet.at[i] != Vector3.INF:
			return _fleet.at[i]
	return otherwise


func _place_camera(real: float, delta: float, _lowest: float) -> void:
	var e := game.engine
	var aspect := get_viewport().get_visible_rect().size.aspect()
	if absf(aspect - _fit_aspect) > 0.001:
		_fit(aspect)
	# a slow drift, a little lean towards the cannon, a low way in while the fleet is set down
	_lean = lerpf(_lean, (e.cannon_x + N.CANNON_W * 0.5) * PX - 5.6, 1.0 - exp(-real * 3.0))
	var intro := smoothstep(0.0, 1.0, _arrive)
	_aim(_dist * (1.0 - intro * 0.22), sin(_time * 0.21) * 0.012 + _lean * 0.004 + intro * 0.30, sin(_time * 0.17) * 0.012 + _alarm * 0.05 + intro * 0.45)
	# beside the last machine as the shot comes up
	if game.closing() and _near == 0.0:
		_spot = _last_machine(world(game.doom_pos))
		_side = 1.0 if _spot.x < 5.6 else -1.0
	_near = move_toward(_near, 1.0 if game.closing() else 0.0, real / (0.45 if game.closing() else 1.3))
	if game.closing():
		_spot = _spot.lerp(_last_machine(world(game.doom_pos)), 1.0 - exp(-real * 9.0))       # it marches on to where the shot will find it
	if _near > 0.0:
		var eye := _spot + Vector3(_side * (0.95 + sin(_time * 0.35) * 0.1), -0.95, 1.45)
		var to := Transform3D(Basis(), eye).looking_at(_spot + Vector3(0, -0.08, 0), Vector3.UP)
		camera.global_transform = camera.global_transform.interpolate_with(to, smoothstep(0.0, 1.0, _near))
	camera.position += Vector3(sin(_time * 47.0), cos(_time * 41.0), 0) * _shake * _shake * (0.28 if Settings.camera_shake else 0.0)
	_shake = maxf(0.0, _shake - delta * 1.6)
