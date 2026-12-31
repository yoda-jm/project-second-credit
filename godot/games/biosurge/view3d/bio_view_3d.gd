class_name BioView3D
extends Node3D
## Biosurge in 3D: a hive of machines (BioHive) seen from above, the way through it edged with light. A level opens behind the
## craft, low between the walls, and the camera climbs to where the game is played from; when the master of the level falls it goes
## down again, round it as it breaks up, then after the craft as it leaves. World: engine (x, d) -> (x, 0, -d).

const B = preload("res://games/biosurge/engine/bio_engine.gd")
const M := "res://games/biosurge/art/models/"
## per level: the hive's two neon colours, its machines' hearts, what they shoot (linear); the columns' shape
const HIVES := [
	{"a": Vector3(0.02, 0.42, 1.0), "b": Vector3(0.04, 1.0, 0.45), "foe": Vector3(1.0, 0.05, 0.42), "orb": Vector3(1.0, 0.34, 0.03), "shape": Vector4(1.0, 0.35, 0.0, 1.0)},
	{"a": Vector3(1.0, 0.07, 0.45), "b": Vector3(0.32, 0.12, 1.0), "foe": Vector3(0.12, 1.0, 0.20), "orb": Vector3(1.0, 0.62, 0.05), "shape": Vector4(0.8, 0.60, 0.0, 1.5)},
	{"a": Vector3(0.35, 0.72, 1.0), "b": Vector3(0.42, 0.10, 1.0), "foe": Vector3(1.0, 0.05, 0.16), "orb": Vector3(1.0, 0.36, 0.03), "shape": Vector4(1.2, 0.30, 2.0, 0.6)},
	{"a": Vector3(1.0, 0.26, 0.02), "b": Vector3(1.0, 0.05, 0.03), "foe": Vector3(0.04, 0.70, 1.0), "orb": Vector3(0.95, 0.12, 0.90), "shape": Vector4(0.9, 0.22, 3.0, 1.3)},
	{"a": Vector3(1.0, 0.03, 0.10), "b": Vector3(0.70, 0.05, 1.0), "foe": Vector3(0.30, 1.0, 0.05), "orb": Vector3(1.0, 0.66, 0.05), "shape": Vector4(1.3, 0.45, 0.0, 2.2)},
]
const CYAN := Vector3(0.06, 0.80, 1.0)
const GOLD := Vector3(1.0, 0.62, 0.12)
const FINALE := 7.2                    ## seconds from a master's end to the shop
const BLAST := 1.7                     ## when it goes up
const HALOS := 260

@export var game: BioGame

var camera: Camera3D
var _hive: BioHive
var _sparks: BioSparks
var _stage: Node3D
var _look: Dictionary
var _ship: Node3D
var _body: Node3D
var _pods: Array[Node3D] = []
var _flames: Array[MeshInstance3D] = []
var _drone: Node3D
var _shield: MeshInstance3D
var _laser: MeshInstance3D
var _shots: MultiMesh
var _orbs: MultiMesh
var _halos: MultiMesh
var _halo_n := 0
var _made := {}
var _foes := {}
var _drops := {}
var _boss: Node3D
var _boss_mats: Array = []
var _glows: Array[ShaderMaterial] = []
var _time := 0.0
var _shake := 0.0
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _low := 1.0                        ## 1: the camera is behind the craft
var _done := -1.0                      ## seconds since the master fell
var _burst := 0
var _gone := 0.0                       ## how far the craft has flown on since
var _muzzle := 0.0


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.004, 0.005, 0.010)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = env
	we.name = "Air"
	add_child(we)
	camera = Camera3D.new()
	camera.far = 200.0
	camera.current = true
	add_child(camera)
	_hive = BioHive.new()
	add_child(_hive)
	_sparks = BioSparks.new()
	add_child(_sparks)
	_build_batches()
	_build_ship()
	game.level_started.connect(_on_level)
	if game.engine:
		_on_level(game.engine)


static func w(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, -p.y)


## A model, dressed: made once, then copied.
func _scene(name: String) -> Node3D:
	if not _made.has(name):
		var n := (load(M + name + ".glb") as PackedScene).instantiate() as Node3D
		BioLook.dress(n, name)
		_made[name] = n
	return (_made[name] as Node3D).duplicate() as Node3D


func _exit_tree() -> void:
	for n in _made.values():
		n.free()
	_made.clear()


func _show(parent: Node, mesh: Mesh, m: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = at
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n


func _flat(size: Vector2) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	q.orientation = PlaneMesh.FACE_Y
	return q


func _glow(kind: int, col: Vector3, power: float) -> ShaderMaterial:
	var m := BioLook.glow(kind, col, power)
	_glows.append(m)
	return m


func _batch(mesh: Mesh, m: Material, count: int, custom := false) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-40, -30, -900), Vector3(100, 60, 1000))
	add_child(n)
	return mm


func _build_batches() -> void:
	var bolt := CapsuleMesh.new()
	bolt.radius = 0.055
	bolt.height = 0.75
	bolt.radial_segments = 8
	bolt.rings = 2
	_shots = _batch(bolt, BioLook.of("glow_c"), 160)
	var ball := SphereMesh.new()
	ball.radius = 0.15
	ball.height = 0.30
	ball.radial_segments = 14
	ball.rings = 7
	_orbs = _batch(ball, BioLook.of("glow_o"), 160)
	var m := _glow(0, Vector3.ONE, 1.0)
	m.set_shader_parameter("many", 1.0)
	_halos = _batch(_flat(Vector2(2, 2)), m, HALOS, true)


func _build_ship() -> void:
	_ship = Node3D.new()
	add_child(_ship)
	_body = Node3D.new()
	_body.scale = Vector3.ONE * 1.18
	_ship.add_child(_body)
	_body.add_child(_scene("ship"))
	# on the ship's mounts; pod_side is built for the right wing, so the left one is mirrored
	for spec in [["pod_side", Vector3(-0.40, 0, 0.05), "side"], ["pod_side", Vector3(0.40, 0, 0.05), "side"], ["pod_rear", Vector3(0, 0, 0.60), "rear"]]:
		var pd := _scene(spec[0])
		pd.position = spec[1]
		if spec[1].x < 0.0:
			pd.scale.x = -1.0
		pd.set_meta("needs", spec[2])
		_body.add_child(pd)
		_pods.append(pd)
	for x in [-0.10, 0.10]:
		for tilt in [0.0, PI * 0.5]:                          # two crossed quads, for the camera from above and from behind
			var hold := Node3D.new()
			hold.position = Vector3(x, 0.03, 0.60)
			hold.rotation.z = tilt
			_body.add_child(hold)
			var q := _flat(Vector2(0.26, 1.0))
			_flames.append(_show(hold, q, _glow(4, CYAN, 1.5), Vector3(0, 0, 0.5)))
	var ball := SphereMesh.new()
	ball.radius = 1.05
	ball.height = 2.1
	_shield = _show(_ship, ball, BioLook.shader("shield"))
	_glows.append(_shield.material_override)
	_laser = _show(self, _flat(Vector2(1.5, 1.0)), _glow(3, CYAN, 1.5))
	_laser.visible = false
	_drone = _scene("drone")
	_drone.scale = Vector3.ONE * 1.2
	add_child(_drone)


# ------------------------------------------------------------------ a level

func _on_level(e: BioEngine) -> void:
	e.event.connect(_on_event)
	if _stage:
		_stage.queue_free()
	_stage = Node3D.new()
	add_child(_stage)
	_foes.clear()
	_drops.clear()
	_done = -1.0
	_gone = 0.0
	_low = 1.0
	_look = HIVES[e.level % 5]
	_hive.build(e, _look["shape"])
	var boss := "boss_%d" % (e.level % 5 + 1)
	_boss = _scene(boss)
	_boss_mats = BioLook.owned(boss)
	_boss.visible = false
	_stage.add_child(_boss)
	_warm()
	var map := BioHive.chart(e)
	for m in _all():
		m.set_shader_parameter("walls", map)
		m.set_shader_parameter("metres", float(e.left.size()))
		for k in ["a", "b", "foe", "orb"]:
			m.set_shader_parameter({"a": "neon_a", "b": "neon_b"}.get(k, k), _look[k])
	var air: Vector3 = _look["a"] * 0.020 + _look["b"] * 0.011 + Vector3(0.001, 0.0015, 0.003)
	(get_node("Air") as WorldEnvironment).environment.background_color = Color(air.x, air.y, air.z).linear_to_srgb()
	_cam_pos = Vector3.ZERO
	_place_ship(e, 0.0)
	_place_camera(e, 0.0)


## Everything that only comes later is shown once, tiny, at the start: no stop when it does come.
func _warm() -> void:
	var at := Node3D.new()
	at.scale = Vector3.ONE * 0.0005
	at.position = Vector3(8, 1, -8)
	_stage.add_child(at)
	for n in ["drifter", "dart", "spinner", "turret", "worm_head", "worm_seg", "pod", "crab", "credit", "power_gun", "power_speed", "power_shield", "power_life"]:
		at.add_child(_scene(n))
	at.add_child(_scene("boss_%d" % (game.engine.level % 5 + 1)))
	for k in 4:
		_sparks.plates(Vector3(0, -20, 0), Vector3.ONE, 1, 0.1, 0.01)
	_sparks.sparks(Vector3(0, -20, 0), Vector3.ONE, 1, 0.1)
	_sparks.ring(Vector3(0, -20, 0), Vector3.ONE, 0.01, 0.1)
	get_tree().create_timer(0.4).timeout.connect(at.queue_free)


func _all() -> Array:
	return BioLook.all() + _hive.mats + _glows + _sparks.mats()


# ------------------------------------------------------------------ events

func _on_event(kind: String, d: Dictionary) -> void:
	var foe: Vector3 = _look["foe"]
	match kind:
		"shoot":
			_muzzle = 1.0
		"hit":
			var p := w(d["pos"]) + Vector3(0, 0.3, 0)
			_sparks.sparks(p, CYAN if d["kind"] == "wall" else GOLD, 4, 5.0, 0.25, 0.7, Vector3(0, 0.3, 0.5), 0.0)
		"kill":
			var p := w(d["pos"]) + Vector3(0, 0.25, 0)
			var big: bool = d["kind"] in ["pod", "turret", "crab"]
			_sparks.plates(p, foe, 16 if big else 7, 5.5 if big else 4.0, 1.7 if big else 1.0)
			_sparks.sparks(p, GOLD, 34 if big else 18, 11.0 if big else 8.0, 0.55, 1.2 if big else 0.9, Vector3.ZERO, 0.0)
			_sparks.sparks(p, foe, 14, 6.0, 0.7, 1.0, Vector3.ZERO, 0.0)
			_sparks.ring(p, foe, 3.2 if big else 1.7, 0.5, 1.3, true)
			_sparks.flash(p + Vector3(0, 0.7, 0), Vector3(1.0, 0.55, 0.25), 9.0 if big else 4.5, 0.45 if big else 0.3)
			_shake = maxf(_shake, 0.25 if big else 0.1)
		"player_hit":
			_shake = maxf(_shake, 0.4)
			_sparks.sparks(_ship.position + Vector3(0, 0.3, 0), Vector3(1.0, 0.25, 0.08), 16, 6.0, 0.35, 0.9, Vector3.ZERO, 0.0)
			_sparks.flash(_ship.position + Vector3(0, 1, 0), Vector3(1.0, 0.15, 0.05), 5.0)
		"die":
			var p := w(d["pos"]) + Vector3(0, 0.3, 0)
			_sparks.plates(p, CYAN, 20, 5.0, 1.0)
			_sparks.sparks(p, GOLD, 60, 13.0, 0.9, 1.3, Vector3.ZERO, 0.0)
			_sparks.sparks(p, CYAN, 40, 8.0, 1.1, 1.0, Vector3.ZERO, 0.0)
			_sparks.ring(p, CYAN, 5.5, 0.8, 1.8, true)
			_sparks.flash(p + Vector3(0, 1, 0), Vector3(1.0, 0.7, 0.4), 16.0, 0.8)
			_shake = 1.0
		"credit":
			_sparks.sparks(w(d["pos"]) + Vector3(0, 0.3, 0), GOLD, 8, 4.0, 0.3, 0.6, Vector3.ZERO, 0.0)
		"pickup", "shield":
			_sparks.ring(_ship.position + Vector3(0, 0.2, 0), CYAN, 2.4, 0.6, 1.4, true)
		"boss_hit":
			_boss.set_meta("flash", 0.09)
			if randf() < 0.35:
				var c := w(game.engine.boss["core"]) + Vector3(randf_range(-0.7, 0.7), 0.9, randf_range(-0.2, 0.7))
				_sparks.sparks(c, GOLD, 5, 7.0, 0.3, 0.8, Vector3(0, 0.3, 0.7), 0.0)
		"boss_die":
			_done = 0.0
			_burst = 0
			_shake = 0.8


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	var e := game.engine
	if e == null or _stage == null:
		return
	if _done >= 0.0:
		_done += delta
		if _done < BLAST + 0.9:                                # slowly, as it breaks up
			delta *= lerpf(0.28, 1.0, smoothstep(BLAST + 0.3, BLAST + 0.9, _done))
	_time += delta
	_shake = maxf(0.0, _shake - delta * 1.8)
	_muzzle = maxf(0.0, _muzzle - delta * 9.0)
	_halo_n = 0
	_place_ship(e, delta)
	_place_shots(e)
	_place_foes(e, delta)
	_place_drops(e, delta)
	_place_boss(e, delta)
	_place_camera(e, delta)
	_sparks.tick(delta, camera.position)
	_hive.follow(-e.scroll - _gone, delta)
	_halos.visible_instance_count = _halo_n
	_light(e)


## A soft light round something, for this frame. It faces up in play, the camera when that is low.
func _halo(p: Vector3, col: Vector3, size: float, power: float) -> void:
	if _halo_n >= HALOS:
		return
	var b := Basis.from_scale(Vector3.ONE * size)
	if _low > 0.02:
		b = Basis(camera.basis.x, camera.basis.z, -camera.basis.y).scaled(Vector3.ONE * size)
	_halos.set_instance_transform(_halo_n, Transform3D(b, p))
	_halos.set_instance_custom_data(_halo_n, Color(col.x, col.y, col.z, power))
	_halo_n += 1


func _place_ship(e: BioEngine, delta: float) -> void:
	if _done > BLAST + 0.5:                                    # off it goes
		_gone += delta * lerpf(1.0, 30.0, smoothstep(BLAST + 0.5, FINALE - 1.0, _done))
	var p: Vector2 = e.ship["pos"]
	if _done > 0.0:                                            # to the middle of the way
		p.x = lerpf(p.x, B.W * 0.5, smoothstep(BLAST, BLAST + 2.0, _done))
	_ship.position = w(p) + Vector3(0, 0, -_gone)
	var v: Vector2 = e.ship["vel"]
	_body.rotation.z = lerpf(_body.rotation.z, float(e.ship["bank"]) * 1.2 if _done < 0.0 else sin(_time * 1.3) * 0.15, minf(1.0, delta * 10.0))
	_body.rotation.x = lerpf(_body.rotation.x, -v.y / B.SPEED * 0.12, minf(1.0, delta * 8.0))
	_ship.visible = e.phase != B.Phase.DYING and (e.phase != B.Phase.OVER) and (e.ship["hurt"] <= 0.0 or _done >= 0.0 or fmod(_time, 0.1) < 0.06)
	for pd in _pods:
		pd.visible = bool(e.loadout[pd.get_meta("needs")])
	var push := 0.75 + 0.35 * clampf(v.y / B.SPEED, -1.0, 1.0) + (1.6 * smoothstep(BLAST, BLAST + 2.0, _done) if _done > 0.0 else 0.0) + 0.12 * sin(_time * 60.0)
	for f in _flames:
		f.scale.z = push
		f.position.z = push * 0.5
	if _ship.visible:
		_halo(_ship.position + Vector3(0, 0.05, 0.85), CYAN, 0.75, 0.55 * push)
	_shield.visible = e.shield > 0.0 and _ship.visible
	_shield.scale = Vector3.ONE * (1.0 + 0.04 * sin(_time * 10.0))
	_drone.visible = bool(e.loadout["drone"]) and _ship.visible
	_drone.position = w(e.drone_pos()) + _ship.position - w(e.ship["pos"])
	(_drone.find_child("spin", true, false) as Node3D).rotation.y += delta * 7.0
	# the laser
	var on: bool = e.firing and e.loadout["laser"] and e.phase in [B.Phase.PLAY, B.Phase.BOSS] and _ship.visible
	_laser.visible = on
	if on:
		var reach := e.laser_reach()
		_laser.position = _ship.position + Vector3(0, 0.15, -0.8 - reach * 0.5)
		_laser.scale = Vector3(1.0 + 0.2 * sin(_time * 40.0), 1.0, reach)
		_halo(_ship.position + Vector3(0, 0.2, -0.85), CYAN, 0.9, 1.0)
		_halo(_ship.position + Vector3(0, 0.2, -0.8 - reach), CYAN, 1.3, 1.1)
	elif _muzzle > 0.0 and _ship.visible:
		_halo(_ship.position + Vector3(0, 0.15, -0.95), CYAN, 0.6, 0.9 * _muzzle)


func _place_shots(e: BioEngine) -> void:
	var n := mini(e.shots.size(), 160)
	for i in n:
		var s: Dictionary = e.shots[i]
		var v: Vector2 = s["vel"]
		var p := w(s["pos"]) + Vector3(0, 0.2, 0)
		var b := Basis(Vector3.UP, atan2(-v.x, v.y)) * Basis(Vector3.RIGHT, PI * 0.5)
		_shots.set_instance_transform(i, Transform3D(b * Basis.from_scale(Vector3(2.0, 0.7, 2.0)) if s["kind"] == "homing" else b, p))
		_halo(p, CYAN, 0.62 if s["kind"] == "homing" else 0.42, 0.6)
	_shots.visible_instance_count = n
	n = mini(e.bullets.size(), 160)
	var pulse := 1.0 + 0.18 * sin(_time * 18.0)
	for i in n:
		var p := w(e.bullets[i]["pos"]) + Vector3(0, 0.2, 0)
		_orbs.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * pulse), p))
		_halo(p, _look["orb"], 0.72, 1.0)
	_orbs.visible_instance_count = n


func _place_foes(e: BioEngine, delta: float) -> void:
	var live := {}
	for f in e.foes:
		var id: int = f["id"]
		live[id] = true
		var kind: String = f["kind"]
		if not _foes.has(id):
			var made := _scene(("worm_head" if f.get("lead", false) else "worm_seg") if kind == "worm" else kind)
			made.scale = Vector3.ONE * 1.12
			for part in ["left", "right", "spin", "head", "body"]:
				var q := made.find_child(part, true, false)
				if q:
					made.set_meta(part, q)
			_stage.add_child(made)
			_foes[id] = made
		var n: Node3D = _foes[id]
		if f["dead"]:
			n.visible = false
			continue
		var was := n.position
		n.position = w(f["pos"])
		var beat := 0.0
		match kind:
			"drifter":
				beat = sin(_time * 5.0 + id) * 0.45
				n.rotation.y = sin(_time * 0.8 + id) * 0.4
			"dart":
				var v: Vector2 = f["vel"]
				beat = -0.35 * smoothstep(1.0, 7.0, v.length())
				if v.length() > 0.1:
					n.rotation.y = atan2(v.x, -v.y)                   # it faces +Z at 0
				_halo(n.position - Vector3(v.x, 0, -v.y).normalized() * 0.55, _look["foe"], 0.45, 0.9)
			"spinner":
				(n.get_meta("spin") as Node3D).rotation.y += delta * 9.0
			"pod":
				(n.get_meta("spin") as Node3D).rotation.y -= delta * 1.6
				_halo(n.position + Vector3(0, 0.6, 0), _look["foe"], 1.1, 0.35 + 0.25 * sin(_time * 5.0 + id))
			"turret":
				var to: Vector2 = (e.ship["pos"] as Vector2) - f["pos"]
				(n.get_meta("head") as Node3D).rotation.y = atan2(to.x, -to.y)
			"crab":
				n.rotation.y = -PI * 0.5 * float(f.get("side", 1.0))
				beat = sin(_time * 9.0 + id) * 0.16
			"worm":
				var v := n.position - was
				if f.get("lead", false) and was != Vector3.ZERO and v.length() > 0.001:
					n.rotation.y = lerp_angle(n.rotation.y, atan2(-v.x, -v.z), minf(1.0, delta * 12.0))
				elif not f.get("lead", false):
					n.rotation.y += delta * 2.0
		if n.has_meta("left"):
			var axis := "y" if kind == "crab" else "z"
			(n.get_meta("left") as Node3D).rotation[axis] = -beat
			(n.get_meta("right") as Node3D).rotation[axis] = beat
		if f["flash"] > 0.0:
			n.scale = Vector3.ONE * 1.26
			_halo(n.position + Vector3(0, 0.4, 0), Vector3(1.0, 0.8, 0.6), 0.9, 0.8)
		else:
			n.scale = n.scale.lerp(Vector3.ONE * 1.12, minf(1.0, delta * 10.0))
	for id in _foes.keys():
		if not live.has(id):
			(_foes[id] as Node3D).queue_free()
			_foes.erase(id)


func _place_drops(e: BioEngine, delta: float) -> void:
	var live := {}
	for dr in e.drops:
		var key := int(dr.get("vid", 0))
		if key == 0:
			dr["vid"] = randi() % 1000000 + 1
			key = dr["vid"]
		live[key] = true
		if not _drops.has(key):
			var made := _scene("credit" if dr["kind"] == "credit" else "power_" + str(dr["kind"]))
			made.scale = Vector3.ONE * (1.25 if dr["kind"] == "credit" else 1.7)
			_stage.add_child(made)
			_drops[key] = made
		var n: Node3D = _drops[key]
		n.position = w(dr["pos"]) + Vector3(0, 0.3 + 0.1 * sin(_time * 4.0 + key), 0)
		if dr["kind"] == "credit":
			n.rotation = Vector3(sin(_time * 3.0 + key) * 0.8, _time * 2.0, 0)
		else:
			n.rotation = Vector3(sin(_time * 2.0 + key) * 0.25, 0, cos(_time * 2.3 + key) * 0.25)
		_halo(n.position, GOLD if dr["kind"] == "credit" else CYAN, 0.7 if dr["kind"] == "credit" else 1.2, 0.22 if dr["kind"] == "credit" else 0.45)
	for key in _drops.keys():
		if not live.has(key):
			(_drops[key] as Node3D).queue_free()
			_drops.erase(key)


func _place_boss(e: BioEngine, delta: float) -> void:
	if e.boss.is_empty():
		return
	var at := w(e.boss["pos"])
	if not _boss.visible and _done < 0.0:
		_boss.visible = true
		_boss.position = at + Vector3(0, -16.0, -4.0)              # up out of the abyss
	_boss.position = _boss.position.lerp(at, minf(1.0, delta * 2.4))
	var t: float = e.boss["t"] + maxf(0.0, _done) * 3.0
	var fl: float = _boss.get_meta("flash", 0.0)
	_boss.set_meta("flash", maxf(0.0, fl - delta))
	var hurt: float = 1.0 - clampf(e.boss["hp"] / e.boss["max"], 0.0, 1.0)
	for m in _boss_mats:
		m.set_shader_parameter("hot", 0.22 if fl > 0.0 else 0.0 if _done < 0.0 else smoothstep(0.0, BLAST, _done) * 0.55)
	var hive := e.level % 5 == 4
	for side in [1.0, -1.0]:
		var sfx := "_l" if side > 0.0 else "_r"
		var jaw := _boss.find_child("jaw" + sfx, true, false) as Node3D
		if jaw:
			jaw.rotation.y = side * (sin(t * 2.0) * 0.22 + (0.1 if hive else 0.0))
		var arm := _boss.find_child("arm" + sfx, true, false) as Node3D
		if arm:
			arm.rotation.y = side * sin(t * 1.4 + 0.6) * 0.16
	for f in ["spin_a", "spin_b"]:
		var fan := _boss.find_child(f, true, false) as Node3D
		if fan:
			fan.rotation.y += delta * (9.0 + hurt * 9.0) * (1.0 if f == "spin_a" else -1.0)
	var core := _boss.find_child("core", true, false) as Node3D
	core.scale = Vector3.ONE * (1.0 + 0.03 * sin(t * 6.0) + (0.05 if fl > 0.0 else 0.0))
	if not _boss.visible:
		return
	var c := _boss.position + Vector3(0, 0.9, 1.2)
	_halo(c, _look["foe"], 2.6, 0.10 + 0.04 * sin(t * 6.0) + 0.10 * minf(fl * 10.0, 1.0))
	if _done < 0.0:
		if hurt > 0.5 and randf() < delta * 14.0 * hurt:           # it is coming apart
			_sparks.sparks(_boss.position + Vector3(randf_range(-3, 3), 0.6, randf_range(-1, 1.5)), GOLD, 7, 5.0, 0.5, 0.8, Vector3(0, 0.6, 0), 2.0)
		return
	# its end: blast after blast, then all of it
	while _burst < 9 and _done > 0.10 + _burst * 0.17:
		_burst += 1
		var p := _boss.position + Vector3(randf_range(-3.2, 3.2), 0.6, randf_range(-1.6, 1.8))
		_sparks.plates(p, _look["foe"], 6, 5.0, 1.5)
		_sparks.sparks(p, GOLD, 22, 10.0, 0.6, 1.2, Vector3(0, 0.4, 0), 0.0)
		_sparks.ring(p, _look["foe"], 2.4, 0.5, 1.3, true)
		_sparks.flash(p + Vector3(0, 0.8, 0), Vector3(1.0, 0.55, 0.25), 8.0, 0.35)
		_shake = maxf(_shake, 0.35)
	if _done > BLAST:
		_boss.visible = false
		var p := _boss.position + Vector3(0, 0.5, 0.6)
		for k in 8:
			_sparks.plates(p + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-1.2, 1.2)), _look["foe"], 24, 11.0, 2.6)
		_sparks.sparks(p, GOLD, 170, 24.0, 1.2, 1.7, Vector3.ZERO, 0.0)
		_sparks.sparks(p, _look["foe"], 90, 14.0, 1.5, 1.4, Vector3.ZERO, 0.0)
		_sparks.ring(p, Vector3(1.0, 0.8, 0.6), 13.0, 1.1, 1.6, true)
		_sparks.ring(p, _look["foe"], 8.0, 0.8, 1.6, true)
		_sparks.flash(p + Vector3(0, 1.5, 0), Vector3(1.0, 0.7, 0.4), 40.0, 1.1)
		_shake = 1.3


func _place_camera(e: BioEngine, delta: float) -> void:
	# from above, as it is played
	var sx: float = (e.ship["pos"].x - B.W * 0.5) * 0.12
	var look := Vector3(B.W * 0.5 + sx, 0.0, -(e.scroll + B.SCREEN * 0.5))
	var pos := look + Vector3(0, 25.0, 6.5)
	var k := minf(1.0, delta * 6.0) if _cam_pos != Vector3.ZERO else 1.0
	_cam_pos = _cam_pos.lerp(pos, k)
	_cam_look = _cam_look.lerp(look, k)
	pos = _cam_pos
	look = _cam_look
	var up := Vector3.FORWARD
	var fov := 40.0
	# behind the craft, low between the walls
	var s := _ship.position
	var behind := s + Vector3(0.0, 1.5, 4.6)
	var ahead := s + Vector3(0, 0.5, -9.0)
	if _done < 0.0:
		_low = 1.0 - smoothstep(0.7, 3.0, e.time)
		var side := Vector3(1.6 * (1.0 - smoothstep(0.0, 1.6, e.time)), 0, 0)
		_blend(pos, look, behind + side, ahead, _low, fov, up)
	else:
		var a := 0.75 - _done * 0.35
		var c := _boss.position
		var close := c + Vector3(sin(a) * 8.0, 5.2 - _done * 0.7, 1.0 + cos(a) * 8.5)
		var to := smoothstep(BLAST + 0.35, BLAST + 2.0, _done)
		_low = smoothstep(0.0, 0.8, _done)
		_blend(pos, look, close.lerp(behind, to), (c + Vector3(0, 0.2, 0.4)).lerp(ahead, to), _low, fov, up)
	var j := Vector3(sin(_time * 47.0), 0, cos(_time * 41.0)) * _shake * _shake * (0.4 if Settings.camera_shake else 0.0) * lerpf(1.0, 0.3, _low)
	camera.position += j


func _blend(p0: Vector3, l0: Vector3, p1: Vector3, l1: Vector3, k: float, fov: float, up: Vector3) -> void:
	var q0 := Basis.looking_at(l0 - p0, up).get_rotation_quaternion()
	var q1 := Basis.looking_at(l1 - p1, Vector3.UP).get_rotation_quaternion()
	camera.position = p0.lerp(p1, k)
	camera.quaternion = q0.slerp(q1, k)
	camera.fov = lerpf(fov, 58.0, k)


## Tells every material the time and the lamps that are about.
func _light(e: BioEngine) -> void:
	var at := PackedVector4Array()
	var cols := PackedVector3Array()
	var lamp := func(p: Vector3, power: float, col: Vector3) -> void:
		if at.size() < 8 and power > 0.0:
			at.append(Vector4(p.x, p.y, p.z, power))
			cols.append(col)
	for l in _sparks.lamps:
		lamp.call(l["pos"], l["power"] * pow(1.0 - l["age"] / l["life"], 1.5), l["col"])
	if _ship.visible:
		lamp.call(_ship.position + Vector3(0, 0.9, -0.9), 0.5 + 1.1 * _muzzle, CYAN)
	if _boss.visible:
		lamp.call(_boss.position + Vector3(0, 1.6, 2.0), 0.9, _look["foe"])
	for b in e.bullets:
		if at.size() >= 8:
			break
		lamp.call(w(b["pos"]) + Vector3(0, 0.5, 0), 0.5, _look["orb"])
	at.resize(8)
	cols.resize(8)
	for m in _all():
		m.set_shader_parameter("now", _time)
		m.set_shader_parameter("low", _low)
		m.set_shader_parameter("lamps", at)
		m.set_shader_parameter("lamp_cols", cols)
