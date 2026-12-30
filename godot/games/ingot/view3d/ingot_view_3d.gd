class_name IngotView3D
extends Node3D
## Ingot Run in 3D: an old brick strongroom at night, cut open like a doll's house. Cell (x, y) sits at world (x, -y, 0):
## brickwork laid brick by brick (ingot_walls.gd), the rooms behind it (ingot_rooms.gd), a burglar and the night watch
## animated from their rigs, holes that come apart and close, bullion, and a brass ladder to the roof at the end.

const T = IngotLevel.T
const M := "res://games/ingot/art/models/"
const LANTERN := 0.40    ## from its handle to its foot, in metres
const TUNICS := [Color(0.16, 0.23, 0.42), Color(0.20, 0.30, 0.24), Color(0.36, 0.17, 0.16), Color(0.30, 0.27, 0.36)]

@export var game: IngotGame

var camera: Camera3D
var _env: Environment
var _board: Node3D
var _walls: IngotWalls
var _rooms: IngotRooms
var _fx: IngotEffects
var _gold := {}        ## cell -> node
var _runner := {}
var _guards := {}      ## index -> {node, anim, last, face}
var _time := 0.0
var _shake := 0.0
var _cam := Vector3.ZERO
var _was: Array = []
var _finale: IngotFinale
var key: DirectionalLight3D
var _full := 1.0
var _blue: Array
var _near := false     ## --near: the camera keeps close to the runner (for pictures)


func _ready() -> void:
	_env = Photo.environment(IngotPhoto.T + "vault.hdr", 0.55, 0.30, 90.0)
	_full = _env.background_energy_multiplier
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.012, 0.018, 0.034)
	_env.tonemap_exposure = 1.15
	_env.ssao_radius = 0.5
	_env.ssao_intensity = 3.6
	_blue = [_env.ambient_light_sky_contribution, _env.ambient_light_color, _env.ambient_light_energy]
	_env.glow_enabled = true
	_env.glow_intensity = 0.5
	_env.glow_hdr_threshold = 1.3
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	key = DirectionalLight3D.new()       # the light of the open side: it only lifts the brickwork out of the dark
	key.rotation_degrees = Vector3(-38, 28, 0)
	key.light_color = Color(1.0, 0.86, 0.72)
	key.light_energy = 0.34
	key.light_angular_distance = 1.5
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 60.0
	key.shadow_blur = 1.4
	add_child(key)
	camera = Camera3D.new()
	camera.fov = 34
	camera.current = true
	camera.near = 0.2
	camera.far = 90.0
	add_child(camera)
	_near = OS.get_cmdline_user_args().has("--near")
	_was = Photo.smooth_view(get_viewport())
	_fx = IngotEffects.new()
	add_child(_fx)
	game.level_started.connect(_on_level)
	if game.engine:
		_on_level(game.engine)


func _exit_tree() -> void:
	Photo.restore_view(get_viewport(), _was)


func _on_level(e: IngotEngine) -> void:
	if _board:
		_board.queue_free()
	_board = Node3D.new()
	add_child(_board)
	_gold.clear()
	_guards.clear()
	_finale = null
	camera.fov = 34
	camera.attributes = null
	key.light_energy = 0.34
	_env.background_energy_multiplier = _full
	_env.ambient_light_sky_contribution = _blue[0]
	_env.ambient_light_color = _blue[1]
	_env.ambient_light_energy = _blue[2]
	e.event.connect(_on_event)
	var lv := e.level
	_walls = IngotWalls.new()
	_board.add_child(_walls)
	_walls.build(lv)
	_rooms = IngotRooms.new()
	_board.add_child(_rooms)
	_rooms.build(lv, _walls.chimneys)
	for c in lv.gold:
		_pile(c)
	_runner = _person("runner", Color(0, 0, 0, 0))
	for i in e.guards.size():
		_guards[i] = _person("guard", TUNICS[i % TUNICS.size()])
	_cam = Vector3(lv.w * 0.5 - 0.5, -lv.h * 0.5 + 0.5, 0)
	_place_camera(e, 1.0)


func _person(model: String, tint: Color) -> Dictionary:
	var n := (load(M + model + ".glb") as PackedScene).instantiate() as Node3D
	IngotPhoto.dress(n, "", tint)
	n.scale = Vector3.ONE * 1.28
	for m in n.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).layers = 2 if model == "guard" else 6
	_board.add_child(n)
	var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
	_loop(ap)
	var v := {"node": n, "anim": ap, "last": "", "face": 1}
	var l := OmniLight3D.new()
	l.omni_attenuation = 1.3
	if model == "guard":         # the night watch goes round with a lantern
		var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
		var lamp := IngotPhoto.model("set_lantern")
		lamp.scale = Vector3.ONE * 0.62
		for m in lamp.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_board.add_child(lamp)
		v["lantern"] = lamp
		v["bones"] = sk
		v["hand"] = maxi(sk.find_bone("hand.L"), sk.find_bone("hand_L"))
		l.light_color = Color(1.0, 0.68, 0.36)
		l.light_energy = 3.2
		l.omni_range = 3.4
		l.position = Vector3(0, 0.15, 0.55)
		lamp.add_child(l)
	else:                        # and a little of the lamps' light keeps to the runner, so that the eye finds them
		l.light_color = Color(1.0, 0.86, 0.70)
		l.light_energy = 5.0
		l.omni_range = 2.4
		l.position = Vector3(0, 1.25, 1.0)
		n.add_child(l)
		l.light_cull_mask = 4       # on them alone: it would wash their shadow off the floor
		v["glow"] = l
	n.add_child(IngotPhoto.contact(0.72, 0.50, 0.9))
	return v


## A pile of bullion on the floor of its cell, never set down quite straight.
func _pile(c: Vector2i) -> void:
	var g := IngotPhoto.model("stack")
	g.transform = Transform3D(Basis(Vector3.UP, sin(c.x * 3.7 + c.y * 1.9) * 0.35).scaled(Vector3.ONE * 1.35), Vector3(c.x, -c.y - 0.5, 0.08))
	g.add_child(IngotPhoto.contact(0.66, 0.62))
	for m in g.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).get_parent() != g or m != g.get_child(-1):
			(m as MeshInstance3D).material_overlay = IngotPhoto.own("shine", {})
	var star := MeshInstance3D.new()
	var card := QuadMesh.new()
	card.size = Vector2(1.7, 1.7)
	star.mesh = card
	star.material_override = IngotPhoto.own("glint", {})
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star.position = Vector3(0, 0.16, 0.35)
	g.add_child(star)
	_board.add_child(g)
	if not _rooms.solid(c.x, c.y + 1) and not _rooms.at(c.x, c.y + 1) in [IngotLevel.T.LADDER, IngotLevel.T.HIDDEN_LADDER]:
		for part in [[Vector3(0.86, 0.035, 1.75), Vector3(0, -0.018, -0.62)], [Vector3(0.05, 0.09, 1.6), Vector3(-0.3, -0.08, -0.7)], [Vector3(0.05, 0.09, 1.6), Vector3(0.3, -0.08, -0.7)]]:
			var b := MeshInstance3D.new()        # nothing under it: a shelf let into the wall
			var box := BoxMesh.new()
			box.size = part[0]
			b.mesh = box
			b.position = Vector3(c.x, -c.y - 0.5, 0) + part[1]
			b.material_override = IngotPhoto.worn("beam")
			_board.add_child(b)
	_gold[c] = g


func _loop(ap: AnimationPlayer) -> void:
	if ap == null:
		return
	for a in ap.get_animation_list():
		ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR if a in ["idle", "run", "climb", "bar", "hang", "fall", "trapped", "cheer", "show"] else Animation.LOOP_NONE


func _on_event(kind: String, d: Dictionary) -> void:
	var e := game.engine
	match kind:
		"dig":
			var c: Vector2i = d["cell"]
			_walls.dig(c, signf(e.runner["cell"].x - c.x))
			_fx.dig(Vector3(c.x, -c.y + 0.4, 0.4))
		"refill":
			var c: Vector2i = d["cell"]
			_walls.close(c, 1.0)
			_fx.dust(Vector3(c.x, -c.y, 0.5))
		"gold":
			var c: Vector2i = d["cell"]
			if _gold.has(c):
				_fx.sparkle(_gold[c].position + Vector3(0, 0, 0.3))
				_gold[c].queue_free()
				_gold.erase(c)
		"all_gold":
			for h in _rooms.exits:
				h.visible = true
				h.position.y = level_drop(e)
				create_tween().tween_property(h, "position:y", 0.0, 1.1).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		"trapped", "crushed":
			var c: Vector2i = d["cell"]
			_fx.dust(Vector3(c.x, -c.y, 0.3))
			if kind == "crushed":
				_shake = 0.3
		"respawn":
			var c: Vector2i = d["cell"]
			_fx.sparkle(Vector3(c.x, -c.y, 0.3))
		"died":
			_shake = 0.5
	# gold a guard dropped (or carried off) shows where the engine has it
	for c in e.gold:
		if not _gold.has(c):
			_pile(c)
	for c in _gold.keys():
		if not e.gold.has(c):
			_gold[c].queue_free()
			_gold.erase(c)


func _process(delta: float) -> void:
	_time += delta
	var e := game.engine
	if e == null:
		return
	for c in e.holes:
		var t: float = e.holes[c]
		if t > IngotEngine.HOLE_OPEN:
			_walls.close(c, minf((t - IngotEngine.HOLE_OPEN) / IngotEngine.HOLE_REFILL, 0.999))
	_walls.step(delta)
	_update_actor(_runner, e.runner, e, delta, true)
	for i in e.guards.size():
		if _guards.has(i):
			_update_actor(_guards[i], e.guards[i], e, delta, false)
			_carry_lantern(_guards[i])
	_place_camera(e, delta)


func _update_actor(v: Dictionary, a: Dictionary, e: IngotEngine, delta: float, is_runner: bool) -> void:
	var n: Node3D = v["node"]
	var ap: AnimationPlayer = v["anim"]
	if is_runner and e.phase == IngotEngine.Phase.CLEARED:
		if _finale == null:
			_finale = IngotFinale.new()
			_board.add_child(_finale)
			_finale.begin(v, camera, e.level, key, _env)
		var act := _finale.step(delta, v, camera)
		if act != v["last"]:
			v["last"] = act
			ap.play(act, 0.25)
			ap.speed_scale = 1.4 if act == "climb" else 1.0
		return
	var p := e.pos(a)
	n.position = Vector3(p.x, -p.y - 0.5, 0.1)
	n.visible = a["state"] != "respawn"
	var here := e.at(a["cell"])
	var want := "idle"
	var faced := true  # run and bar face the way of travel; the rest face the camera
	match a["state"]:
		"move":
			var d: Vector2i = a["to"] - a["cell"]
			if d.y != 0:
				want = "climb" if (here == T.LADDER or e.at(a["to"]) == T.LADDER) else "fall"
				faced = false
			elif here == T.BAR or e.at(a["to"]) == T.BAR:
				want = "bar"
			else:
				want = "run"
		"fall": want = "fall"; faced = false
		"dig": want = "dig_left" if a["face"] < 0 else "dig_right"; faced = false
		"trapped": want = "trapped"; faced = false
		"climb_out": want = "climb_out"; faced = false
		"dead": want = "die"; faced = false
		_:
			faced = false
			if here == T.BAR:
				want = "hang"
			elif here == T.LADDER and not e.supported(a["cell"] + Vector2i(0, 0), a):
				want = "climb"
	if a["state"] == "climb_out":
		n.position.y = -a["cell"].y - 0.5  # the clip lifts the body itself
	var yaw := 0.0
	if faced:
		yaw = PI * 0.5 if a["face"] > 0 else -PI * 0.5
	n.rotation.y = lerp_angle(n.rotation.y, yaw, minf(1.0, delta * 14.0))
	if ap and want != v["last"] and ap.has_animation(want):
		v["last"] = want
		ap.play(want, 0.1)
	if ap and want == "run":
		ap.speed_scale = a["speed"] / (1.89 if is_runner else 1.51) * 0.5
	elif ap and want in ["climb", "bar"]:
		ap.speed_scale = a["speed"] / 1.5
	elif ap:
		ap.speed_scale = 1.0


## The way out is let down through the roof: it starts this much higher.
func level_drop(_e: IngotEngine) -> float:
	return 7.0


## The lantern hangs from the left fist, upright whatever the arm does, swinging a little.
func _carry_lantern(v: Dictionary) -> void:
	var sk: Skeleton3D = v["bones"]
	var lamp: Node3D = v["lantern"]
	lamp.visible = v["node"].visible
	var fist := sk.global_transform * (sk.get_bone_global_pose(v["hand"]) * Vector3(0, 0.04, 0))
	var n: Node3D = v["node"]
	lamp.transform = Transform3D(Basis.from_euler(Vector3(0, n.rotation.y, sin(_time * 6.0 + n.position.x * 3.0) * 0.12)).scaled(Vector3.ONE * 0.62), fist) * Transform3D(Basis(), Vector3(0, -LANTERN, 0))


func _place_camera(e: IngotEngine, delta: float) -> void:
	if _finale:
		return
	if _near and _runner.has("node"):
		var at: Vector3 = _runner["node"].position + Vector3(0, 0.5, 0)
		camera.position = camera.position.lerp(at + Vector3(0.5, 0.5, 4.2), 1.0 if delta >= 1.0 else minf(1.0, delta * 5.0))
		camera.look_at(Vector3(camera.position.x - 0.5, camera.position.y - 0.45, 0), Vector3.UP)
		return
	var lv := e.level
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var half_h := maxf(lv.h * 0.5 + 1.45, (lv.w * 0.5 + 1.2) / aspect)
	var dist := half_h / tan(deg_to_rad(camera.fov * 0.5))
	var target := Vector3(lv.w * 0.5 - 0.5, -lv.h * 0.5 + 0.85, 0)
	_cam = _cam.lerp(target, minf(1.0, delta * 3.0))
	_shake = maxf(0.0, _shake - delta * 2.0)
	var j := Vector3(sin(_time * 50.0), cos(_time * 43.0), 0) * _shake * _shake * (0.3 if Settings.camera_shake else 0.0)
	camera.position = _cam + Vector3(0, 1.8, dist) + j
	camera.look_at(_cam + j, Vector3.UP)
