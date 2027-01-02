class_name TumbleView3D
extends Node3D
## Tumbletop as an old fairground automaton: a pyramid of painted boxes on a sea of painted waves, in a little theatre with a red curtain.
## The top of each box is made of slats that turn under Pip's feet to show the next colour (tumble_slats.gd). Pip is a wind-up
## toy on springs, the serpent a chain of turned wood, the discs come from a music box. The set is in tumble_theatre.gd, the
## materials in tumble_photo.gd. When a round is won the slats spin all over the pyramid, seen from close by, then the curtain falls.

const T = preload("res://games/tumbletop/engine/tumble_engine.gd")
const M := "res://games/tumbletop/art/models/"
const TOP := Vector3(0, 0.5, 0)
const HOP_H := 0.65
const CHAR_SCALE := 1.35  ## the characters a size up, so they read at the camera's distance
## per level: the backcloth (high, low, its rays, its hills), clouds, waves, the boxes' sides, the light, and the three pictures
const THEMES := [
	{"name": "Dawn Isles", "high": Color(0.25, 0.42, 0.55), "low": Color(0.85, 0.55, 0.36), "ray": Color(0.92, 0.72, 0.44), "hill": Color(0.16, 0.22, 0.30), "cloud": Color(0.86, 0.68, 0.52), "cloud_low": Color(0.50, 0.26, 0.20),
		"wave": Color(0.03, 0.15, 0.22), "side": Color(0.045, 0.075, 0.20), "side2": Color(0.09, 0.15, 0.34), "light": Color(1.0, 0.86, 0.68), "power": 1.0,
		"tops": [Color(0.05, 0.13, 0.46), Color(0.05, 0.52, 0.56), Color(1.0, 0.43, 0.01)]},
	{"name": "Candy Noon", "high": Color(0.20, 0.50, 0.66), "low": Color(0.80, 0.80, 0.62), "ray": Color(0.90, 0.84, 0.62), "hill": Color(0.16, 0.34, 0.20), "cloud": Color(0.90, 0.86, 0.74), "cloud_low": Color(0.38, 0.50, 0.56),
		"wave": Color(0.02, 0.24, 0.30), "side": Color(0.25, 0.035, 0.07), "side2": Color(0.44, 0.09, 0.14), "light": Color(1.0, 0.95, 0.85), "power": 1.1,
		"tops": [Color(0.62, 0.03, 0.10), Color(0.20, 0.62, 0.40), Color(0.95, 0.60, 0.05)]},
	{"name": "Sunset Reach", "high": Color(0.24, 0.12, 0.28), "low": Color(0.85, 0.30, 0.12), "ray": Color(0.92, 0.50, 0.18), "hill": Color(0.14, 0.07, 0.14), "cloud": Color(0.85, 0.48, 0.30), "cloud_low": Color(0.36, 0.11, 0.14),
		"wave": Color(0.05, 0.07, 0.17), "side": Color(0.02, 0.10, 0.09), "side2": Color(0.05, 0.20, 0.17), "light": Color(1.0, 0.76, 0.52), "power": 1.0,
		"tops": [Color(0.02, 0.24, 0.20), Color(0.82, 0.24, 0.32), Color(0.95, 0.30, 0.01)]},
	{"name": "Starlight", "high": Color(0.015, 0.025, 0.09), "low": Color(0.07, 0.09, 0.24), "ray": Color(0.10, 0.13, 0.32), "hill": Color(0.02, 0.03, 0.08), "cloud": Color(0.30, 0.34, 0.52), "cloud_low": Color(0.07, 0.08, 0.19),
		"wave": Color(0.02, 0.04, 0.12), "side": Color(0.06, 0.03, 0.12), "side2": Color(0.14, 0.07, 0.24), "light": Color(0.84, 0.88, 1.0), "power": 0.85,
		"tops": [Color(0.18, 0.05, 0.34), Color(0.10, 0.48, 0.80), Color(0.93, 0.84, 0.60)]},
]

@export var game: TumbleGame

var camera: Camera3D
var _env: Environment
var _key: DirectionalLight3D
var _foot: OmniLight3D
var _lens: CameraAttributesPractical
var _was: Array
var _set: TumbleTheatre
var _models := {}
var _slats: TumbleSlats
var _stage: Node3D
var _hero: Node3D
var _hero_body: Node3D
var _parts := {}             ## Pip's body, lids, key, springs and feet
var _blink := 2.0
var _won := -1.0             ## seconds since the round was won
var _discs: Array[Node3D] = []
var _enemy_nodes := {}      ## enemy dictionary id -> node
var _serpent_trail: Array[Vector3] = []
var _fx: Bursts
var _time := 0.0
var _shake := 0.0
var _focus := 0.0            ## closing in on Pip when he is caught
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _next_id := 0
var _land := 0.0             ## Pip's landing squash
var _theme: Dictionary

func _ready() -> void:
	_env = Photo.environment(TumblePhoto.T + "workshop_env.hdr", 1.0, 0.95 if Look.compat() else 0.42, 200.0)
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.02, 0.012, 0.01)
	_env.tonemap_exposure = 1.05
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.18
	_env.glow_enabled = true
	_env.glow_intensity = 0.5
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_key = DirectionalLight3D.new()           # the lamp of the booth, high on the left
	_key.shadow_enabled = true
	_key.rotation_degrees = Vector3(-52, 8, 0)
	_key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_key.directional_shadow_max_distance = 34.0
	_key.shadow_blur = 1.6
	_key.shadow_normal_bias = 1.2
	add_child(_key)
	_foot = OmniLight3D.new()                 # the footlights, warm, from below
	_foot.position = Vector3(5.2, -5.6, 5.2)
	_foot.omni_range = 13.0
	_foot.light_color = Color(1.0, 0.62, 0.32)
	_foot.light_energy = 1.2
	_foot.light_specular = 0.4
	add_child(_foot)
	camera = Camera3D.new()
	camera.fov = 34
	camera.current = true
	camera.far = 80.0
	if not Look.compat():
		_lens = CameraAttributesPractical.new()
		_lens.dof_blur_far_enabled = true
		_lens.dof_blur_amount = 0.045
		camera.attributes = _lens
	add_child(camera)
	_was = Photo.smooth_view(get_viewport())
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50, 300)     # 3 ms less
	tree_exiting.connect(func():
		Photo.restore_view(get_viewport(), _was)
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50, 300))
	_set = TumbleTheatre.new()
	add_child(_set)
	_slats = TumbleSlats.new()
	add_child(_slats)
	_slats.clicked.connect(func(_p): _set.work = maxf(_set.work, 0.35))
	_fx = Bursts.new()
	_fx.size_unit = 20.7   # this game's sizes: its median burst about 0.4 m across, a little more at birth
	add_child(_fx)
	_warm()
	game.level_started.connect(_on_level)
	if game.engine:
		_on_level(game.engine)


func _scene(name: String) -> Node3D:
	if not _models.has(name):
		_models[name] = load(M + name + ".glb")
	return TumblePhoto.dress((_models[name] as PackedScene).instantiate(), name)


## Everything that appears later is drawn once, too small to see, while the curtain is still drawn: nothing stops the game then.
func _warm() -> void:
	var box := Node3D.new()
	add_child(box)
	box.position = Vector3(1.6, -1.0, 1.6)
	for m in ["red", "green", "purple", "serpent", "serpent_segment", "imp", "disc"]:
		var n := _scene(m)
		n.scale = Vector3.ONE * 0.004
		box.add_child(n)
	for tex in ["glow", "smoke"]:
		_fx.burst(box.position, Color.BLACK, 1, 0.1, 0.1, 0.001, 0.0, 0.0, 1.0, tex)
	get_tree().create_timer(0.5).timeout.connect(box.queue_free)


## Pip: an orange wind-up toy with a brass horn for a nose, two springs for legs and a key in his back.
func _make_hero() -> Node3D:
	var root := Node3D.new()
	_hero_body = _scene("pip")
	root.add_child(_hero_body)
	_parts.clear()
	for k in ["body", "lids", "key", "spring_l", "spring_r", "foot_l", "foot_r"]:
		var n := _hero_body.find_child(k, true, false) as Node3D
		_parts[k] = n
		n.set_meta("at", n.position)
	_hero_body.scale = Vector3.ONE * 0.95
	return root


## lift: how far the body rides above its feet; kick: the feet swung back; lean: the body tipped; lids: 0 open, 1 shut.
func _pose_hero(lift: float, kick: float, lean: float, lids: float, key: float) -> void:
	for k: String in _parts:
		var n: Node3D = _parts[k]
		var at: Vector3 = n.get_meta("at")
		match k:
			"body", "lids", "key":
				n.position = at + Vector3(0, lift, 0) if k == "body" else _parts["body"].position + (at - _parts["body"].get_meta("at")).rotated(Vector3.RIGHT, lean)
				n.rotation.x = lean + (lerpf(0.9, -0.15, lids) if k == "lids" else 0.0)
				if k == "key":
					n.rotation = Vector3(lean, 0, 0)
					n.rotate_object_local(Vector3.BACK, key)
			"spring_l", "spring_r":
				n.scale.y = maxf(0.25, (0.15 + lift) / 0.15)
				n.rotation.x = kick * 0.5
			_:
				n.rotation.x = kick


func _make_enemy(kind: String) -> Node3D:
	var n := _scene(kind)
	match kind:
		"green":
			var l := OmniLight3D.new()
			l.light_color = Color(0.3, 1.0, 0.45)
			l.light_energy = 1.2
			l.omni_range = 1.8
			l.position = Vector3(0, 0.3, 0)
			n.add_child(l)
		"serpent":
			n.set_meta("segments", [])
			for i in 8:
				var s := _scene("serpent_segment")
				s.scale = Vector3.ONE * (1.12 - i * 0.085)
				add_child(s)  # segments follow the head's trail in world space
				n.get_meta("segments").append(s)
	return n


func _make_disc() -> Node3D:
	var n := _scene("disc")
	var gl := OmniLight3D.new()
	gl.light_energy = 0.9
	gl.light_color = Color(0.5, 0.8, 1.0)
	gl.omni_range = 1.8
	gl.position = Vector3(0, 0.3, 0)
	n.add_child(gl)
	return n


func _on_level(e: TumbleEngine) -> void:
	e.event.connect(_on_event)
	if _stage:
		_stage.queue_free()
	for k in _enemy_nodes:
		_free_enemy(_enemy_nodes[k])
	_enemy_nodes.clear()
	_stage = Node3D.new()
	add_child(_stage)
	_discs.clear()
	_theme = THEMES[e.level % THEMES.size()]
	var th := _theme
	_key.light_color = th["light"]
	_key.light_energy = 1.9 * th["power"]
	_set.paint(th, e.level % THEMES.size() == 3)
	_set.open = 0.0
	_set.joy = 0.0
	TumblePhoto.paint("side_paint", "cube", th["side"])
	TumblePhoto.paint("side_face", "cube", th["side2"])
	_slats.paint(th["tops"][0], th["tops"][1], th["tops"][2])
	var faces := {}
	for c in TumbleEngine.cells():
		faces[c] = _face(e.tiles[TumbleEngine.index(c)])
	_slats.reset(faces)
	for d in e.discs:
		var n := _make_disc()
		_stage.add_child(n)
		_discs.append(n)
	_hero = _make_hero()
	_hero.scale = Vector3.ONE * CHAR_SCALE
	_stage.add_child(_hero)
	_serpent_trail.clear()
	_won = -1.0
	_focus = 0.0
	if _cam_pos == Vector3.ZERO:
		_place_camera(1.0, true)


func _top_color(state: int) -> Color:
	var e := game.engine
	var tops: Array = _theme["tops"]
	if state <= 0:
		return tops[0]
	if state >= e.target():
		return tops[2]
	return tops[1]


## The picture a cube shows for a state: 0 plain, 1 on the way, 2 done.
func _face(state: int) -> int:
	return 0 if state <= 0 else 2 if state >= game.engine.target() else 1


func _disc_pos(i: int) -> Vector3:
	var d: Dictionary = game.engine.discs[i]
	var c := Vector2i(d["row"], -1) if d["side"] < 0 else Vector2i(d["row"], d["row"] + 1)
	return TumbleEngine.cube3(c) + Vector3(0, 0.35, 0)


func _on_event(kind: String, d: Dictionary) -> void:
	var e := game.engine
	match kind:
		"paint":
			var c: Vector2i = d["cell"]
			_slats.show_face(c, _face(d["state"]), e.hero["dir"] in ["dl", "dr"])
			_slats.gleam(c, 0.8)
			_set.work = 1.0
			var col := _top_color(d["state"])
			var p := TumbleEngine.cube3(c) + TOP
			_fx.burst(p + Vector3(0, 0.1, 0), col, 7 if d["done"] else 3, 2.2, 0.5, 0.035, 1.0, -4.0, 1.0, "glow")
		"undo":
			var c: Vector2i = d["cell"]
			_slats.show_face(c, _face(e.tiles[TumbleEngine.index(c)]), false)
			_fx.burst(TumbleEngine.cube3(c) + TOP, Color(0.5, 0.5, 0.6), 10, 1.5, 0.5, 0.08, 0.0, -3.0, 1.0, "smoke")
		"land":
			if d["who"] == "hero" and TumbleEngine.on_pyramid(d["cell"]):
				_slats.dip(d["cell"])
				_land = 1.0
		"die":
			_shake = 0.8
			_focus = 1.0
			var p := _hero.global_position + Vector3(0, 0.3, 0)
			_fx.burst(p, Color(1.0, 0.6, 0.3), 30, 3.0, 0.8, 0.1, 1.0, -3.0, 1.0, "glow")
		"freeze":
			_fx.burst(_hero.global_position + Vector3(0, 0.4, 0), Color(0.5, 1.0, 0.6), 40, 4.0, 1.0, 0.1, 1.0, 0.0, 1.0, "glow")
			_fx.flash(Vector3(1.5, -3, 1.5), Color(0.5, 1.0, 0.6), 2.0)
		"catch":
			_fx.burst(_hero.global_position + Vector3(0, 0.4, 0), Color(0.5, 1.0, 0.4), 24, 3.0, 0.7, 0.09, 1.0, -3.0, 1.0, "glow")
		"lure":
			_shake = 0.3
		"hatch":
			_serpent_trail.clear()
			_shake = 0.2
		"disc":
			_fx.burst(_hero.global_position + Vector3(0, 0.3, 0), Color(0.7, 0.9, 1.0), 30, 3.0, 0.8, 0.09, 1.0, -1.0, 1.0, "glow")
		"cleared":
			_won = 0.0
			_set.joy = 1.0
			for c in TumbleEngine.cells():
				var far := TumbleEngine.cube3(c).distance_to(TumbleEngine.cube3(e.hero_cell()))
				_slats.spin(c, 3, 0.55 + far * 0.2)


func _free_enemy(n: Node3D) -> void:
	if n.has_meta("segments"):
		for s in n.get_meta("segments"):
			(s as Node3D).queue_free()
	n.queue_free()


static func _yaw(dir: String) -> float:
	return {"ur": 0.0, "ul": PI * 0.5, "dr": -PI * 0.5, "dl": PI}.get(dir, PI)


## Where an actor hopping from a to b is at progress t, with its hop's arc.
static func _arc(a: Vector2i, b: Vector2i, t: float) -> Vector3:
	var pa := TumbleEngine.cube3(a) + TOP
	var pb := TumbleEngine.cube3(b) + TOP
	return pa.lerp(pb, t) + Vector3(0, sin(t * PI) * HOP_H, 0)


func _process(delta: float) -> void:
	_time += delta
	var e := game.engine
	if e == null or _hero == null:
		return
	_slats.step(delta)
	# discs spin and bob; a used one is gone (the ride carries it)
	for i in _discs.size():
		var dn := _discs[i]
		var used: bool = e.discs[i]["used"]
		var riding: bool = e.phase == T.Phase.RIDE and e._ride.get("disc", -1) == i
		dn.visible = not used or riding
		if not riding:
			dn.position = _disc_pos(i) + Vector3(0, sin(_time * 2.0 + i) * 0.06, 0)
		(dn.find_child("plate", true, false) as Node3D).rotation.y = _time * 1.6
	_place_hero(e, delta)
	_place_enemies(e)
	_shake = maxf(0.0, _shake - delta * 1.6)
	if _won >= 0.0:
		_won += delta
		_set.work = 1.0
	var shut := e.phase == T.Phase.CLEARED and e.phase_t < 1.0
	_set.open = move_toward(_set.open, 0.0 if shut else 1.0, delta / (0.85 if shut else 1.1))
	_set.step(delta)
	_focus = maxf(0.0, _focus - delta * 0.6)
	_land = maxf(0.0, _land - delta * 6.0)
	_place_camera(delta)


func _place_hero(e: TumbleEngine, delta: float) -> void:
	var h := e.hero
	var p: Vector3
	if e.phase == T.Phase.RIDE:
		var i: int = e._ride["disc"]
		var k := 1.0 - e.phase_t / T.RIDE_TIME
		var a := _disc_pos(i)
		var top := TopPos()
		var mid := a.lerp(top, 0.5) + Vector3(0, 3.0, 0)
		var s := smoothstep(0.0, 1.0, k)
		p = a.lerp(mid, s).lerp(mid.lerp(top + Vector3(0, 0.3, 0), s), s)
		_discs[i].position = p - Vector3(0, 0.05, 0)
		p += Vector3(0, 0.08, 0)
	elif h["state"] == "fall":
		var ft: float = h["fall_t"]
		p = _arc(h["at"], h["to"], 1.0) - Vector3(0, ft * ft * 9.0, 0)
		_hero.rotation.z = ft * 6.0
	else:
		var t: float = h["t"]
		p = _arc(h["at"], h["to"], t) if t < 1.0 else TumbleEngine.cube3(h["to"]) + TOP
		_hero.rotation.z = 0.0
	_hero.position = p + Vector3(0, _slats.dip_of(h["to"]) if h["state"] == "stand" and h["t"] >= 1.0 else 0.0, 0)
	_blink -= delta
	if _blink < -0.12:
		_blink = randf_range(1.5, 4.0)
	var shut := 1.0 if _blink < 0.0 else 0.0
	var t2: float = h["t"]
	if e.phase == T.Phase.DYING and h["state"] != "fall":
		_pose_hero(-0.11, 0.0, 0.5, 0.75, _time * 30.0)            # the spring has gone
	elif h["state"] == "fall":
		_pose_hero(0.08, sin(_time * 30.0) * 0.7, 0.2, 0.0, _time * 25.0)
	elif e.phase == T.Phase.CLEARED:
		var b := absf(sin(_time * 6.0))
		p.y += b * 0.22
		_hero.position = p
		_pose_hero(0.05 * b - 0.05 * (1.0 - b), -0.5 * b, -0.12, 0.0, _time * 9.0)
	elif t2 < 1.0:
		_pose_hero(0.10 * sin(t2 * PI) - 0.07 * clampf(1.0 - t2 * 8.0, 0.0, 1.0), -0.9 * sin(t2 * PI), 0.22 * cos(t2 * PI), 0.0, _time * 12.0)
	else:
		_pose_hero(0.012 * sin(_time * 4.0) - 0.10 * sin(_land * PI), 0.0, 0.0, shut, _time * 2.0)
	var want := _yaw(h["dir"])
	_hero.rotation.y = lerp_angle(_hero.rotation.y, want, minf(1.0, delta * 18.0))
	_hero.visible = not (e.phase == T.Phase.DYING and e.phase_t < 0.5 and fmod(_time, 0.2) < 0.1 and h["state"] != "fall")


func TopPos() -> Vector3:
	return TumbleEngine.cube3(Vector2i(0, 0)) + TOP


func _place_enemies(e: TumbleEngine) -> void:
	var live := {}
	for en in e.enemies:
		var id: int = en.get_or_add("id", _next_id + 1)
		_next_id = maxi(_next_id, id)
		live[id] = true
		var n: Node3D = _enemy_nodes.get(id)
		if n == null or n.get_meta("kind", "") != en["kind"]:
			if n:
				_free_enemy(n)
			n = _make_enemy(en["kind"])
			n.set_meta("kind", en["kind"])
			n.scale = Vector3.ONE * CHAR_SCALE
			_stage.add_child(n)
			_enemy_nodes[id] = n
		var from: Vector2i = en.get("from_cell", en["to"])
		var t: float = en["t"]
		var p := _arc(from, en["to"], t)
		if en.get("drop", 0.0) > 0.0:
			p += Vector3(0, en["drop"] * en["drop"] * 14.0, 0)
		if en.has("fall_t"):
			p -= Vector3(0, en["fall_t"] * en["fall_t"] * 9.0, 0)
		n.position = p
		if en["kind"] in ["red", "green"]:            # hard balls: they roll as they leap
			var way := TumbleEngine.cube3(en["to"]) - TumbleEngine.cube3(from)
			var mesh := n.get_child(0) as Node3D
			var turn := Basis(Vector3(way.z, 0, -way.x).normalized(), t * PI) if way.length() > 0.1 and t < 1.0 else Basis()
			mesh.transform = Transform3D(turn, Vector3(0, 0.22, 0) - turn * Vector3(0, 0.22, 0))
		elif en["kind"] == "purple":                 # the egg rocks, more and more before it hatches
			n.rotation.z = sin(_time * 9.0) * (0.10 + 0.25 * (en["to"] as Vector2i).x / 6.0)
		elif en["kind"] == "imp":
			var b := sin(t * PI) if t < 1.0 else 0.25 * sin(_time * 7.0)
			(n.find_child("head", true, false) as Node3D).position.y = 0.22 + 0.12 * b
			(n.find_child("spring", true, false) as Node3D).scale.y = 1.0 + 0.75 * b
		elif en["kind"] == "serpent":
			n.position.y += 0.40 + 0.03 * sin(_time * 3.0)
			(n.find_child("jaw", true, false) as Node3D).rotation.x = 0.16 + 0.16 * sin(_time * 5.0) + 0.2 * clampf(2.5 - n.position.distance_to(_hero.position), 0.0, 1.0)
		if e.frozen > 0.0:
			n.position += Vector3(sin(_time * 40.0) * 0.02, 0, 0)
		if en["kind"] in ["serpent", "imp"]:
			var d: Vector2i = en["to"] - from
			for k in T.DIRS:
				if T.DIRS[k] == d:
					n.rotation.y = lerp_angle(n.rotation.y, _yaw(k), 0.3)
		if n.has_meta("segments"):
			_trail(n)
	for id in _enemy_nodes.keys():
		if not live.has(id):
			var n: Node3D = _enemy_nodes[id]
			_fx.burst(n.global_position + Vector3(0, 0.2, 0), Color(1, 1, 1), 8, 1.5, 0.4, 0.07, 0.0, -2.0, 1.0, "smoke")
			_free_enemy(n)
			_enemy_nodes.erase(id)


## The serpent's body follows the path its head took, each link turned towards the one before it. A new one lies coiled.
func _trail(n: Node3D) -> void:
	var head := n.global_position + n.global_basis.z * 0.20 * CHAR_SCALE
	if _serpent_trail.is_empty():
		for i in 60:
			var a := n.rotation.y + i * 0.22
			_serpent_trail.append(n.position + Vector3(sin(a) * 0.27, -0.22 - 0.004 * i, cos(a) * 0.27))
	if _serpent_trail[0].distance_to(head) > 0.04:
		_serpent_trail.push_front(head)
		if _serpent_trail.size() > 200:
			_serpent_trail.resize(200)
	var segs: Array = n.get_meta("segments")
	var gap := 0.17
	var want := 0.10
	var acc := 0.0
	var j := 0
	var before := head
	for i in range(1, _serpent_trail.size()):
		acc += _serpent_trail[i].distance_to(_serpent_trail[i - 1])
		if j < segs.size() and acc >= want:
			var s := segs[j] as Node3D
			s.visible = true
			# the neck rises to the head, the rest lies on the boxes
			s.global_position = _serpent_trail[i] - Vector3(0, 0.22 * smoothstep(0.0, 3.0, float(j)), 0)
			var d := before - s.global_position
			if d.length() > 0.02 and absf(d.normalized().y) < 0.98:
				s.look_at(before, Vector3.UP)
				s.scale = Vector3.ONE * (1.12 - j * 0.085)
			before = s.global_position
			j += 1
			want += gap
	for k in range(j, segs.size()):
		(segs[k] as Node3D).visible = false


## The camera looks at the theatre from the front, drifting a little and leaning towards Pip. A won round is seen from close by, as the
## slats turn; he is seen closer too when he is caught.
func _place_camera(delta: float, snap := false) -> void:
	var e := game.engine
	var centre := Vector3(1.6, -2.75, 1.6)
	var hp := _hero.position if _hero else centre
	var yaw := deg_to_rad(45.0 + sin(_time * 0.21) * 3.0)
	var pitch := deg_to_rad(24.0 + sin(_time * 0.17) * 1.0)
	var dist := 16.9
	var aspect := get_viewport().get_visible_rect().size.aspect()
	if aspect < 1.5:
		dist *= 1.5 / aspect
	var look := centre.lerp(hp, 0.18)
	var quick := 3.5
	if e and e.phase == T.Phase.RIDE:
		look = centre.lerp(hp, 0.4)
	elif e and e.phase == T.Phase.CLEARED and e.phase_t > 1.05:
		hp = TumbleEngine.cube3(e.hero_cell()) + TOP
		yaw = deg_to_rad(45.0 - 38.0 + 30.0 * smoothstep(0.0, 4.0, _won))
		pitch = deg_to_rad(17.0)
		dist = 4.3
		look = hp + Vector3(0, 0.12, 0)
		quick = 4.5
	var near := smoothstep(0.0, 1.0, _focus)
	dist *= 1.0 - 0.3 * near
	look = look.lerp(hp, 0.5 * near)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var j := Vector3(sin(_time * 47.0), cos(_time * 39.0), 0) * _shake * _shake * (0.25 if Settings.camera_shake else 0.0)
	var k := 1.0 if snap else minf(1.0, delta * quick)
	_cam_pos = _cam_pos.lerp(look + dir * dist, k)
	_cam_look = _cam_look.lerp(look, k)
	camera.position = _cam_pos + j
	camera.look_at(_cam_look, Vector3.UP)
	if _lens:
		var d := _cam_pos.distance_to(_cam_look)
		_lens.dof_blur_far_distance = d + minf(4.5, d * 0.35)
		_lens.dof_blur_far_transition = 5.0
