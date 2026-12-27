class_name RelicView3D
extends Node3D
## Relic Run in 3D: a jungle temple seen from the side, one screen at a time (the camera slides to the next screen as
## the explorer crosses into it). Cut stone blocks stand in front of an inner wall lit by torches (temple_builder.gd);
## spikes spring from the floor, darts whistle out of carved holes, the boulder rolls, dynamite blows cracked stone into
## the chunks it is made of. At the way out the camera comes down to the explorer.
## Tile (x, y) is world (x + 0.5, -(y + 0.5)): one unit a tile, y up.

const E = preload("res://games/relic/engine/relic_engine.gd")
const M := "res://games/relic/art/models/"
const FLAME := preload("res://games/relic/shaders/flame.gdshader")
const DAYLIGHT := preload("res://games/relic/shaders/daylight.gdshader")
const PIT_WATER := preload("res://games/relic/shaders/pit_water.gdshader")
const ANIM := {"ground": "idle", "crawl": "crawl", "climb": "climb", "air": "jump"}

@export var game: RelicGame

var camera: Camera3D
var _env: Environment
var _stage: Node3D
var _hero: Node3D
var _hero_anim: AnimationPlayer
var _hero_last := ""
var _cam_pos := Vector3.ZERO
var _tiles := {}          ## cell -> node (only the breakable ones, to remove)
var _spikes: Array[Node3D] = []
var _crushers: Array[Node3D] = []
var _darts := {}
var _shots: Array[Node3D] = []
var _bombs: Array[Node3D] = []
var _enemies := {}
var _pickups: Array[Node3D] = []
var _boulder: Node3D
var _fx: Bursts
var _time := 0.0
var _shake := 0.0
var _one_shot := 0.0      ## seconds a one-shot hero animation still has
var _torches: Array[Dictionary] = []   ## {light, energy, seed}
var _shafts: Array[Node3D] = []
var _chunks: Array[Dictionary] = []    ## flying stone: {node, vel, spin, floor, still}
var _doorway := Vector3.ZERO
var _lamp: OmniLight3D
var _contact_mat: StandardMaterial3D
var _water_mat: StandardMaterial3D
var _near := 0.0          ## 0 the whole screen .. 1 close to the explorer
var _drift := 0.0
var _was: Array = []


static func world(p: Vector2, z := 0.0) -> Vector3:
	return Vector3(p.x, -p.y, z)


func _ready() -> void:
	_env = Photo.environment(RelicPhoto.T + "cellar.hdr", 0.5, 0.75, 200.0)
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.004, 0.004, 0.004)
	_env.ambient_light_color = Color(0.62, 0.72, 0.9)
	_env.ambient_light_sky_contribution = 0.55
	_env.tonemap_exposure = 1.25
	_env.glow_enabled = true
	_env.glow_intensity = 0.5
	_env.glow_bloom = 0.03
	_env.glow_hdr_threshold = 1.3
	_env.ssao_radius = 0.5
	_was = Photo.smooth_view(get_viewport())
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52, -50, 0)      # the day from high on the open side, raking across the stone
	key.light_energy = 1.6
	key.light_color = Color(1.0, 0.93, 0.82)
	key.shadow_blur = 1.4
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 26.0
	key.shadow_enabled = true
	add_child(key)
	_lamp = OmniLight3D.new()                      # a little light goes with the explorer
	_lamp.light_color = Color(1.0, 0.8, 0.58)
	_lamp.light_energy = 3.4
	_lamp.omni_range = 4.5
	_lamp.omni_attenuation = 1.0
	_lamp.light_specular = 0.4
	add_child(_lamp)
	camera = Camera3D.new()
	camera.fov = 34
	camera.current = true
	add_child(camera)
	_fx = Bursts.new()
	_fx.size_unit = 23.3   # this game's sizes: its median burst about 0.4 m across, a little more at birth
	add_child(_fx)
	game.level_started.connect(_on_level)
	if game.engine:
		_on_level(game.engine)


func _exit_tree() -> void:
	Photo.restore_view(get_viewport(), _was)


## A model in its photographic materials. The mask goes by the model's name.
func _scene(name: String) -> Node3D:
	var n := (load(M + name + ".glb") as PackedScene).instantiate() as Node3D
	RelicPhoto.dress(n, name)
	for g: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):      # embers and eyes: lit, not lamps
		for i in g.mesh.get_surface_count():
			var m := g.mesh.surface_get_material(i) as StandardMaterial3D
			if m and m.emission_enabled:
				m.emission_energy_multiplier = minf(m.emission_energy_multiplier, 1.6)
	return n


func _play(ap: AnimationPlayer, anim: String, loop := false) -> void:
	if ap and ap.has_animation(anim):
		ap.get_animation(anim).loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		ap.play(anim, 0.1)


func _on_level(e: RelicEngine) -> void:
	e.event.connect(_on_event)
	if _stage:
		_stage.queue_free()
	_stage = Node3D.new()
	add_child(_stage)
	_tiles.clear()
	_spikes.clear()
	_crushers.clear()
	_darts.clear()
	_shots.clear()
	_bombs.clear()
	_enemies.clear()
	_pickups.clear()
	_torches.clear()
	_shafts.clear()
	_chunks.clear()
	_near = 0.0
	var lv := e.level
	var busy := {}
	for list: Array in [e.spikes, e.shooters, e.crushers, e.pickups]:
		for t: Dictionary in list:
			busy[Vector2i(t["cell"])] = true
	var holes := {}
	for t: Dictionary in e.shooters:
		holes[Vector2i(t["cell"])] = true
	for i in range(-1, 2):
		busy[lv.exit + Vector2i(i, 0)] = true
	TempleBuilder.new(lv, _stage, busy, holes).build()
	for y in lv.h:
		for x in lv.w:
			var c := Vector3(x + 0.5, -(y + 0.5), 0)
			match lv.at(x, y):
				"B":
					var n := _scene("breakable_a" if (x + y) % 2 else "breakable_b")
					n.position = c
					Photo.seed_of(n, x * 1.7 + y * 2.3)
					_stage.add_child(n)
					_tiles[Vector2i(x, y)] = n
				"=":
					var n := _scene("platform_a" if (x * 5 + y) % 3 else "platform_b")
					n.position = c
					if x % 2: n.rotation.y = PI
					_stage.add_child(n)
				"H":
					var n := _scene("ladder_a" if (y * 7 + x) % 2 else "ladder_b")
					n.position = c + Vector3(0, -0.5, 0.1)
					_stage.add_child(n)
				"~":
					_water(c, lv.at(x, y - 1) != "~")
	# torches on the inner wall, now and then in open space
	for y in range(1, lv.h - 1):
		for x in range(1, lv.w - 1):
			if lv.at(x, y) == "." and y % 12 == 6 and x % 20 in [4, 15] and lv.at(x, y + 1) != "#":
				_torch(Vector3(x + 0.5, -(y + 0.5), TempleBuilder.WALL_Z + 0.06))
	# the exit
	var door := _scene("exit_door")
	door.position = Vector3(lv.exit.x + 0.5, -(lv.exit.y + 1.0), -0.52)
	_stage.add_child(door)
	_doorway = door.position
	var high := 1
	while high < 4 and lv.at(lv.exit.x, lv.exit.y - high) != "#":
		high += 1
	door.scale = Vector3.ONE * minf(1.0, (high + 0.12) / 3.15)   # it fits under its ceiling
	for g in door.find_children("daylight*", "MeshInstance3D", true, false):
		var gm := ShaderMaterial.new()
		gm.shader = DAYLIGHT
		gm.set_shader_parameter("view", load("res://games/relic/art/textures/jungle.jpg"))
		(g as MeshInstance3D).material_override = gm
	var dl := SpotLight3D.new()                  # daylight falling down the stairs and out onto the floor
	dl.light_color = Color(0.86, 0.94, 1.0)
	dl.light_energy = 24.0
	dl.spot_range = 7.0
	dl.spot_angle = 58.0
	dl.spot_angle_attenuation = 2.2
	dl.shadow_enabled = true
	dl.spot_attenuation = 1.1
	dl.position = Vector3(0, 2.1, 0.0)
	dl.rotation_degrees = Vector3(-42, 180, 0)
	door.add_child(dl)
	for s in e.spikes:
		var n := _scene("spikes")
		_stage.add_child(n)
		_spikes.append(n)
	for sh in e.shooters:
		var n := _scene("dart_hole")
		n.position = world(Vector2(sh["cell"]) + Vector2(0.5, 0.5), 0.04)
		n.scale.x = sh["dir"]
		_stage.add_child(n)
	for cr in e.crushers:
		var n := _scene("crusher")
		_stage.add_child(n)
		_crushers.append(n)
	for pk in e.pickups:
		var n := _scene({"$": ["treasure_idol", "treasure_gem", "treasure_coin"][pk["cell"].x % 3], "a": "ammo_box", "x": "dynamite_box"}[pk["kind"]])
		n.position = world(Vector2(pk["cell"]) + Vector2(0.5, 1.0), 0.05)
		n.rotation.y = 0.45 if pk["kind"] != "$" else 0.12
		_contact(n, {"$": 0.6, "a": 0.8, "x": 1.0}[pk["kind"]], 0.62)
		_stage.add_child(n)
		_pickups.append(n)
	if not e.boulder.is_empty():
		_boulder = _scene("boulder")
		_stage.add_child(_boulder)
	else:
		_boulder = null
	_hero = _scene("explorer")
	_hero.scale = Vector3.ONE * 0.88
	_contact(_hero, 0.95, 0.6)
	_stage.add_child(_hero)
	_hero_anim = _hero.find_child("AnimationPlayer", true, false)
	_hero_last = ""
	_cam_pos = _screen_centre(e)
	_place_camera(1.0)


## The soft dark where something stands on the ground: under everything that has weight.
func _contact(n: Node3D, wide: float, deep := 0.5, up := 0.035) -> void:
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(wide, deep)
	m.mesh = q
	if _contact_mat == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0, 0, 0, 0.82), Color(0, 0, 0, 0.5), Color(0, 0, 0, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_contact_mat = StandardMaterial3D.new()
		_contact_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_contact_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_contact_mat.albedo_texture = t
	m.material_override = _contact_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position.y = up
	m.name = "contact"
	n.add_child(m)


## A torch: the forged bracket, a fire that faces the camera, and the light it throws.
func _torch(at: Vector3) -> void:
	var t := _scene("torch")
	t.position = at
	_stage.add_child(t)
	var f := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.74, 0.98)
	q.center_offset = Vector3(0, 0.4, 0)
	f.mesh = q
	var fm := ShaderMaterial.new()
	fm.shader = FLAME
	f.material_override = fm
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.position = Vector3(0, 0.44, 0.2)
	f.set_instance_shader_parameter("seed", fposmod(at.x * 0.37, 1.0))
	t.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.66, 0.34)
	l.light_energy = 9.0
	l.omni_range = 9.0
	l.omni_attenuation = 1.75
	l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	l.shadow_enabled = true
	l.shadow_bias = 0.04
	l.position = Vector3(0, 0.75, 0.62)
	t.add_child(l)
	_torches.append({"light": l, "energy": 9.0, "seed": at.x * 3.7 + at.y})


## Black standing water at the bottom of a pit: a still surface over a murky depth.
func _water(c: Vector3, top: bool) -> void:
	var body := MeshInstance3D.new()
	var b := QuadMesh.new()
	b.size = Vector2(1.0, 0.72 if top else 1.0)
	body.mesh = b
	body.position = c + Vector3(0, -0.14 if top else 0.0, 0.4)
	var bm := ShaderMaterial.new()
	bm.shader = PIT_WATER
	var up := 0
	while game.engine.level.at(int(c.x), int(-c.y) - up - 1) == "~":
		up += 1
	bm.set_shader_parameter("surface_y", c.y + up + 0.22)
	body.material_override = bm
	_stage.add_child(body)
	if not top:
		return
	var w := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(1.0, 1.24)
	w.mesh = q
	w.position = c + Vector3(0, 0.225, -0.22)
	if _water_mat == null:
		_water_mat = StandardMaterial3D.new()
		_water_mat.albedo_color = Color(0.03, 0.036, 0.018)
		_water_mat.roughness = 0.2
		_water_mat.metallic_specular = 0.5
		_water_mat.normal_enabled = true
		var nt := NoiseTexture2D.new()
		nt.seamless = true
		nt.as_normal_map = true
		nt.bump_strength = 1.2
		nt.noise = FastNoiseLite.new()
		_water_mat.normal_texture = nt
		_water_mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
		_water_mat.uv1_triplanar = true
		_water_mat.uv1_world_triplanar = true
	w.material_override = _water_mat
	_stage.add_child(w)


## A burning fuse: a spray of thin streaks thrown from a tiny white point, and a thread of light on the ground.
func _fizz(tip: Node3D) -> void:
	if tip == null:
		return
	if tip is MeshInstance3D:
		(tip as MeshInstance3D).transparency = 1.0
	var p := CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(0.006, 0.07, 0.006)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(4.0, 2.3, 0.8)
	m.material = sm
	p.mesh = m
	p.amount = 34
	p.lifetime = 0.28
	p.direction = Vector3(0.2, 1, 0.3)
	p.spread = 75.0
	p.particle_flag_align_y = true
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 2.4
	p.gravity = Vector3(0, -5, 0)
	p.scale_amount_min = 0.3
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = tip.position
	tip.get_parent().add_child(p)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.7, 0.36)
	l.light_energy = 1.6
	l.omni_range = 2.2
	l.position = tip.position + Vector3(0, 0.12, 0.15)
	tip.get_parent().add_child(l)


## The cracked block flies apart along its cracks.
func _shatter(cell: Vector2i) -> void:
	var r := (load(M + "rubble.glb") as PackedScene).instantiate() as Node3D
	var mat := RelicPhoto.photo().material("block")
	var fl := cell.y
	while fl + 1 < game.engine.level.h and game.engine.level.at(cell.x, fl + 1) not in ["#", "="]:
		fl += 1
	for n in r.find_children("rubble_*", "MeshInstance3D", true, false):
		var c := n as MeshInstance3D
		var off := c.position
		r.remove_child(c) if c.get_parent() == r else c.get_parent().remove_child(c)
		c.owner = null
		c.material_override = mat
		c.position = world(Vector2(cell) + Vector2(0.5, 0.5)) + off
		_stage.add_child(c)
		_chunks.append({"node": c, "vel": Vector3(off.x * 6.0 + randf_range(-2.2, 2.2), randf_range(0.5, 5.0), randf_range(-0.6, 2.2)),
			"spin": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)), "floor": -(fl + 1.0) + 0.1, "still": false, "age": 0.0})
	r.queue_free()


func _fly(delta: float) -> void:
	for k in range(_chunks.size() - 1, -1, -1):
		var c: Dictionary = _chunks[k]
		c["age"] += delta
		var n: MeshInstance3D = c["node"]
		if c["age"] > 7.0:
			n.scale = n.scale.move_toward(Vector3.ONE * 0.01, delta * 1.5)
			if n.scale.x < 0.05:
				n.queue_free()
				_chunks.remove_at(k)
			continue
		if c["still"]:
			continue
		c["vel"].y -= 15.0 * delta
		n.position += c["vel"] * delta
		n.position.z = clampf(n.position.z, -0.6, 0.7)
		n.rotation += c["spin"] * delta
		if n.position.y < c["floor"] and n.position.z < 0.55:
			n.position.y = c["floor"]
			c["vel"] = Vector3(c["vel"].x * 0.5, absf(c["vel"].y) * 0.28, c["vel"].z * 0.4)
			c["spin"] *= 0.4
			if c["vel"].length() < 0.7:
				c["still"] = true


func _screen_centre(e: RelicEngine) -> Vector3:
	var s := e.screen
	return Vector3(s.x * RelicLevel.SW + RelicLevel.SW * 0.5, -(s.y * RelicLevel.SH + RelicLevel.SH * 0.5), 0)


func _on_event(kind: String, d: Dictionary) -> void:
	var e := game.engine
	match kind:
		"shot":
			_one_shot = 0.3
			_play(_hero_anim, "shoot")
			var p: Vector2 = e.hero["pos"] + Vector2(e.hero["facing"] * 0.6, -0.95)
			_fx.burst(world(p, 0.3), Color(1.0, 0.7, 0.3), 5, 2.6, 0.1, 0.005, 1.0, 0.0, 1.0, "glow")
			_fx.flash(world(p, 0.3) + Vector3(0, -2.5, 0.5), Color(1.0, 0.8, 0.4), 1.5)
		"plant":
			_one_shot = 0.5
			_play(_hero_anim, "plant")
		"boom":
			var p := world(d["pos"], 0.4)
			_fx.burst(p, Color(1.0, 0.6, 0.2), 40, 5.0, 0.7, 0.2, 1.0, -4.0, 1.0, "glow")
			_fx.burst(p, Color(0.35, 0.3, 0.25), 30, 3.0, 1.2, 0.3, 0.0, -2.0, 1.0, "smoke")
			_fx.flash(p + Vector3(0, -2.5, 1.0), Color(1.0, 0.6, 0.3), 4.0)
			_shake = 0.5
		"break":
			var c: Vector2i = d["cell"]
			if _tiles.has(c):
				_tiles[c].queue_free()
				_tiles.erase(c)
				_shatter(c)
			_fx.burst(world(Vector2(c) + Vector2(0.5, 0.5), 0.3), Color(0.6, 0.5, 0.4), 16, 3.0, 0.8, 0.12, 0.0, -12.0, 1.0)
		"hit":
			_fx.burst(world(d["pos"], 0.3), Color(0.9, 0.8, 0.6), 10 if not d["dead"] else 22, 2.5, 0.4, 0.08, 1.0, -6.0, 1.0, "glow")
		"dart_hit":
			_fx.burst(world(d["pos"], 0.3), Color(0.8, 0.7, 0.6), 6, 1.5, 0.3, 0.05, 0.0, -6.0, 1.0)
		"crush":
			_shake = 0.35
			if not e.boulder.is_empty() and e.boulder["done"] and _boulder:
				_fx.burst(world(e.boulder["pos"], 0.3), Color(0.55, 0.5, 0.45), 30, 4.0, 1.0, 0.18, 0.0, -12.0, 1.0)
		"die":
			_play(_hero_anim, "die")
			_one_shot = 2.0
			_fx.burst(world(d["pos"] + Vector2(0, -0.7), 0.3), Color(1.0, 0.9, 0.6), 18, 2.5, 0.6, 0.08, 1.0, -3.0, 1.0, "glow")
			_shake = 0.3
		"exit":
			_play(_hero_anim, "cheer", true)
			_one_shot = 9.0
		"pickup":
			_fx.burst(world(d["pos"], 0.3), Color(1.0, 0.75, 0.35), 12, 2.4, 0.5, 0.012, 1.0, 1.0, 1.0, "glow")


func _process(delta: float) -> void:
	_time += delta
	var e := game.engine
	if e == null or _hero == null:
		return
	# the explorer
	var h := e.hero
	_hero.position = world(h["pos"], 0.23 if h["state"] == "climb" else 0.0)  # on a ladder, just in front of it
	_hero.scale = Vector3(0.88 * h["facing"], 0.88, 0.88)
	_hero.visible = not (e.phase == E.Phase.DYING and e.phase_t < 0.8)
	(_hero.get_node("contact") as Node3D).visible = h["state"] in ["ground", "crawl"]
	_one_shot = maxf(0.0, _one_shot - delta)
	if _one_shot <= 0.0:
		var st: String = h["state"]
		var want: String = ANIM.get(st, "idle")
		if st == "ground" and absf(h["vel"].x) > 0.1: want = "walk"
		if st == "air" and h["vel"].y > 0.0: want = "fall"
		if st == "climb" and not (e.up or e.down): want = "climb"
		if want != _hero_last:
			_hero_last = want
			_play(_hero_anim, want, want != "jump")
		# play the cycles at the speed the engine moves (the model's stride per cycle, measured)
		if st == "crawl" and _hero_anim:
			_hero_anim.speed_scale = 2.35 if absf(h["vel"].x) > 0.1 else 0.0
		elif st == "climb" and _hero_anim:
			_hero_anim.speed_scale = 2.6 if (e.up or e.down) else 0.0
		elif _hero_anim:
			_hero_anim.speed_scale = 1.04 if want == "walk" else 1.0
	else:
		_hero_last = ""
		if _hero_anim:
			_hero_anim.speed_scale = 1.0
	# traps
	for i in e.spikes.size():
		var s: Dictionary = e.spikes[i]
		_spikes[i].position = world(Vector2(s["cell"]) + Vector2(0.5, 1.0), 0.0) + Vector3(0, -0.8 * (1.0 - s["up"]), 0)
		_spikes[i].visible = s["up"] > 0.02
	for i in e.crushers.size():
		var cr: Dictionary = e.crushers[i]
		_crushers[i].position = world(Vector2(cr["cell"]) + Vector2(0.5, cr["drop"]), 0.0)
	var live := {}
	for d in e.darts:
		live[d["id"]] = true
		if not _darts.has(d["id"]):
			var n := _scene("dart")
			n.scale.x = d["dir"]
			_stage.add_child(n)
			_darts[d["id"]] = n
		_darts[d["id"]].position = world(d["pos"], 0.1)
	for id in _darts.keys():
		if not live.has(id):
			_darts[id].queue_free()
			_darts.erase(id)
	while _shots.size() < e.shots.size():
		var n := MeshInstance3D.new()
		var sm := CapsuleMesh.new()          # a tracer
		sm.radius = 0.014
		sm.height = 0.34
		n.rotation.z = PI * 0.5
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.9, 0.5)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.8, 0.4)
		m.emission_energy_multiplier = 1.6
		sm.material = m
		n.mesh = sm
		_stage.add_child(n)
		_shots.append(n)
	for i in _shots.size():
		_shots[i].visible = i < e.shots.size()
		if _shots[i].visible:
			_shots[i].position = world(e.shots[i]["pos"], 0.2)
	while _bombs.size() < e.bombs.size():
		var n := _scene("dynamite")
		_contact(n, 0.55, 0.5)
		_fizz(n.find_child("spark", true, false) as Node3D)
		_stage.add_child(n)
		_bombs.append(n)
	for i in _bombs.size():
		_bombs[i].visible = i < e.bombs.size()
		if _bombs[i].visible:
			_bombs[i].position = world(e.bombs[i]["pos"], 0.2)
			var sp := _bombs[i].find_child("spark", true, false) as Node3D
			if sp: sp.scale = Vector3.ONE * (1.6 + 0.9 * sin(_time * 47.0) * sin(_time * 31.0))
	for i in e.pickups.size():
		_pickups[i].visible = not e.pickups[i]["taken"]
		if e.pickups[i]["kind"] == "$":
			_pickups[i].rotation.y = _time * 0.7
	# enemies
	for en in e.enemies:
		var id: int = en["id"]
		if not _enemies.has(id):
			var n := _scene(en["kind"])
			if en["kind"] != "bat":
				_contact(n, 0.95, 0.6)
			_stage.add_child(n)
			var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
			_play(ap, "fly" if en["kind"] == "bat" else "walk", true)
			if ap:
				ap.speed_scale = {"automaton": 1.33, "skeleton": 1.2}.get(en["kind"], 1.0)
			_enemies[id] = n
		var n: Node3D = _enemies[id]
		if not en["alive"]:
			if n.visible and not n.has_meta("gone"):
				n.set_meta("gone", true)
				var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
				if ap and ap.has_animation("die"):
					ap.speed_scale = 1.0
					_play(ap, "die")
				var tw := create_tween()
				tw.tween_interval(1.6)
				tw.tween_property(n, "scale", Vector3(n.scale.x, 0.02, n.scale.z), 0.3)
				tw.tween_callback(func(): n.visible = false)
			continue
		var bat: bool = en["kind"] == "bat"
		n.position = world(en["pos"] + (Vector2(0, -0.35) if bat else Vector2.ZERO))  # a bat's origin is its body
		n.scale = Vector3(en["facing"] * 0.94, 0.94, 0.94)
	# the boulder rolls
	if _boulder and not e.boulder.is_empty():
		var bp: Vector2 = e.boulder["pos"]
		var old := _boulder.position.x
		_boulder.position = world(bp, 0.0)
		_boulder.rotation.z -= (_boulder.position.x - old) / 0.9
		_boulder.visible = not e.boulder["done"]
		if e.boulder["rolling"] and not e.boulder["done"]:
			_shake = maxf(_shake, 0.12)
	_lamp.position = _hero.position + Vector3(-0.6 * h["facing"], 2.0, 1.9)
	_shake = maxf(0.0, _shake - delta * 1.5)
	_fly(delta)
	for t in _torches:                 # fire never holds still
		var l: OmniLight3D = t["light"]
		var k: float = _time * 1.0 + t["seed"]
		l.light_energy = t["energy"] * (1.0 + 0.09 * sin(k * 11.0) + 0.07 * sin(k * 17.3 + 1.0) + 0.05 * sin(k * 29.0))
		var gp := l.global_position
		l.visible = absf(gp.x - _cam_pos.x) < RelicLevel.SW * 0.5 + 6.0 and absf(gp.y - _cam_pos.y) < RelicLevel.SH * 0.5 + 6.0
	_place_camera(delta)


func _place_camera(delta: float) -> void:
	var e := game.engine
	var target := _screen_centre(e)
	_cam_pos = _cam_pos.lerp(target, minf(1.0, delta * 9.0))
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var need := maxf(RelicLevel.SH * 0.5 + 0.9, (RelicLevel.SW * 0.5 + 0.3) / aspect)
	var dist := need / tan(deg_to_rad(camera.fov * 0.5))
	var j := Vector3(sin(_time * 50.0), cos(_time * 43.0), 0) * _shake * _shake * (0.4 if Settings.camera_shake else 0.0)
	# out at last: down beside the explorer in the daylight of the doorway, then slowly round
	var leaving := e.phase == E.Phase.CLEARED
	_near = move_toward(_near, 1.0 if leaving else 0.0, delta / 1.3) if leaving else 0.0
	_drift = _drift + delta if leaving else 0.0
	var look := _cam_pos + Vector3(0, 0.1, 0)
	var from := _cam_pos + Vector3(0, 0.6, dist)
	if _near > 0.0:
		var k := _near * _near * (3.0 - 2.0 * _near)
		var at := _doorway + Vector3(0.1, 1.15, 0.5)
		var a := 0.62 - 0.13 * _drift
		from = from.lerp(at + Vector3(sin(a) * 4.6, 0.35, cos(a) * 4.6), k)
		look = look.lerp(at, k)
	camera.position = from + j
	camera.look_at(look + j, Vector3.UP)
