class_name FloeView3D
extends Node3D
## Slipfloe on a frozen lake: blocks sawn from the clear ice, with a low winter sun behind them, a bank of cut snow round the arena,
## an otter in its winter coat, and fiddler crabs that thaw out of the ice. The three lanterns are blocks with a flame inside.
## All that is ice or snow is worked out from one map of the blocks (shaders/lake.gdshaderinc), kept up to date here; the snow the
## blocks and the otter sweep from the lake is remembered too. A cleared stage ends close to the last crab, then to the otter.
## Cell (x, y) is world (x - 6, 0, y - 7).

const E = preload("res://games/slipfloe/engine/floe_engine.gd")
const SWEEP := 16             ## texels of the swept map a cell
## the stage in turn: where the sun stands (degrees round from the far side, and up), its colour, the sky's, how bright the sky is seen
const HOURS := [
	[-42.0, 31.0, Vector3(4.1, 3.35, 2.45), Vector3(0.26, 0.36, 0.50), 0.9],
	[38.0, 24.0, Vector3(4.4, 3.0, 1.75), Vector3(0.22, 0.31, 0.47), 0.8],
	[-58.0, 17.0, Vector3(3.8, 2.05, 1.05), Vector3(0.27, 0.35, 0.53), 0.6],
	[30.0, 38.0, Vector3(0.42, 0.58, 0.90), Vector3(0.085, 0.13, 0.24), 0.2],
]

@export var game: FloeGame

var camera: Camera3D
var _lens: CameraAttributesPractical
var _env: Environment
var _was := []
var _sun: DirectionalLight3D
var _to_sun := Vector3.UP
var _shared: Array[ShaderMaterial] = []      ## all that know the map and the sun
var _ice: ShaderMaterial
var _snow: ShaderMaterial
var _lake: ShaderMaterial
var _ice_mesh: Array[Mesh] = []
var _cap_mesh: Array[Mesh] = []
var _map: Image
var _map_tex: ImageTexture
var _trail: Image
var _trail_tex: ImageTexture
var _swept := false
var _chips: FloeChips
var _stage: Node3D
var _blocks := {}      ## cell -> {node, kind, egg}
var _slides := {}      ## id -> node
var _mites := {}       ## id -> {node, anim, last, dir, way}
var _flung: Array[Dictionary] = []     ## crabs on their way out: {n, v, w, t}
var _otter: Node3D
var _otter_anim: AnimationPlayer
var _walls := {}       ## side (Vector2i) -> Array of nodes
var _shake_t := {}     ## side -> seconds
var _fx: Bursts
var _time := 0.0
var _stage_t := 0.0
var _cam_shake := 0.0
var _clear_t := -1.0
var _last := Vector3.ZERO      ## where the last crab was hit
var _bright := 1.0             ## of the lanterns
var _dist := 30.0
var _fit_aspect := 0.0
var _lamp_light := 1.0
var _paw := 0.0
var _fill := Vector3.ONE       ## the light in the otter's coat
var _seat := Vector3.ZERO      ## from the otter to where it is best seen from, once the stage is won


static func cell(c: Vector2, y := 0.0) -> Vector3:
	return Vector3(c.x - 6.0, y, c.y - 7.0)


func _ready() -> void:
	_env = Photo.environment(FloePhoto.T + "lake.hdr", 1.0, 1.0)
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.6, 0.66, 0.74)
	_env.tonemap_exposure = 0.80
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.18
	_env.adjustment_contrast = 1.10
	_env.glow_enabled = true
	_env.glow_intensity = 0.22
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.8
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.light_angular_distance = 0.5
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_fade_start = 1.0
	_sun.shadow_bias = 0.05
	_sun.shadow_normal_bias = 1.5
	_sun.shadow_blur = 1.6
	add_child(_sun)
	camera = Camera3D.new()
	camera.fov = 30
	camera.near = 0.2
	camera.far = 140.0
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
	(film.material as ShaderMaterial).shader = load(FloePhoto.SH + "film.gdshader")
	under.add_child(film)
	_was = Photo.smooth_view(get_viewport())
	_fx = Bursts.new()
	_fx.size_unit = 26.5   # this game's sizes: its median burst about 0.4 m across, a little more at birth
	add_child(_fx)
	_map = Image.create(E.W, E.H, false, Image.FORMAT_RGBA8)
	_map_tex = ImageTexture.create_from_image(_map)
	_trail = Image.create(E.W * SWEEP, E.H * SWEEP, false, Image.FORMAT_R8)
	_trail_tex = ImageTexture.create_from_image(_trail)
	_ice = _surface("ice")
	_snow = _surface("snow")
	_chips = FloeChips.new()
	_shared.append_array(_chips.glass)
	add_child(_chips)
	for i in 3:
		_ice_mesh.append(FloePhoto.mesh_of("ice_%d" % i))
	for i in 4:
		_cap_mesh.append(FloePhoto.mesh_of("cap_%d" % i))
	_build_world()
	game.stage_started.connect(_on_stage)
	if game.engine:
		_on_stage(game.engine)


func _exit_tree() -> void:
	Photo.restore_view(get_viewport(), _was)


func _surface(name: String) -> ShaderMaterial:
	var m := FloePhoto.shader(name)
	_shared.append(m)
	return m


func _put(mesh: Mesh, mat: Material, at := Vector3.ZERO, to: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	to.add_child(mi)
	return mi


func _play(ap: AnimationPlayer, anim: String, loop := false, speed := 1.0) -> void:
	if ap and ap.has_animation(anim):
		ap.get_animation(anim).loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		ap.play(anim, 0.12, speed)


func _build_world() -> void:
	_lake = _surface("lake")
	FloeShore.build(self, _lake, _snow, _ice, _surface("water"))
	var bank := _surface("snow")
	bank.set_shader_parameter("bank", 1.0)
	var pieces: Array[Mesh] = []
	for i in 4:
		pieces.append(FloePhoto.mesh_of("bank_%d" % i))
	for side in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var list: Array = []
		var count := E.W if side.x == 0 else E.H
		for i in count:
			var c := Vector2.ZERO
			match side:
				Vector2i(0, -1): c = Vector2(i, -0.79)
				Vector2i(0, 1): c = Vector2(i, E.H - 1 + 0.79)
				Vector2i(-1, 0): c = Vector2(-0.79, i)
				Vector2i(1, 0): c = Vector2(E.W - 1 + 0.79, i)
			var w := _put(pieces[(i * 7 + side.x * 2 + side.y + 9) % 3], bank, cell(c, -0.03))
			var h := sin(i * 12.9 + side.x * 7.0 + side.y * 3.0)
			w.rotation = Vector3(h * 0.05, (0.0 if side.x == 0 else PI * 0.5) + (PI if h > 0.0 else 0.0) + h * 0.07, sin(i * 4.1) * 0.03)
			w.scale = Vector3(1.05 + 0.13 * sin(i * 7.9 + side.x), 1.0 + 0.20 * sin(i * 5.3 + side.y), 1.0 + 0.16 * sin(i * 3.7 + side.x * 2.0))
			w.set_meta("base", w.position)
			list.append(w)
		_walls[side] = list
		_shake_t[side] = 0.0
	for c in [Vector2(-0.8, -0.8), Vector2(E.W - 0.2, -0.8), Vector2(-0.8, E.H - 0.2), Vector2(E.W - 0.2, E.H - 0.2)]:
		_put(pieces[3], bank, cell(c, -0.03)).rotation.y = c.x * 1.3 + c.y


func _on_stage(e: FloeEngine) -> void:
	e.event.connect(_on_event)
	if _stage:
		_stage.queue_free()
	_stage = Node3D.new()
	add_child(_stage)
	_blocks.clear()
	_slides.clear()
	_mites.clear()
	_flung.clear()
	_chips.clear()
	_chips.rate = 1.0
	_clear_t = -1.0
	_seat = Vector3.ZERO
	_stage_t = 0.0
	_bright = 1.0
	_trail.fill(Color(0, 0, 0))
	_swept = true
	_light(e.stage)
	_otter = FloePhoto.scene("otter")
	_stage.add_child(_otter)
	_otter.scale = Vector3.ONE * 1.32
	_otter_anim = _otter.find_child("AnimationPlayer", true, false)
	_fill = (HOURS[e.stage % HOURS.size()][3] as Vector3) * 1.5 + (HOURS[e.stage % HOURS.size()][2] as Vector3) * 0.09
	_play(_otter_anim, "idle", true)
	_sync_blocks(e)
	_fit_aspect = 0.0
	_place_camera()


## Another stage, another hour of the day.
func _light(stage: int) -> void:
	var h: Array = HOURS[stage % HOURS.size()]
	var az := deg_to_rad(h[0])
	var el := deg_to_rad(h[1])
	_to_sun = Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	var c: Vector3 = h[2]
	var top := maxf(c.x, maxf(c.y, c.z))
	_sun.look_at_from_position(_to_sun * 20.0, Vector3.ZERO, Vector3.UP)
	_sun.light_energy = top
	_sun.light_color = Color(c.x / top, c.y / top, c.z / top).linear_to_srgb()
	var sky: Vector3 = h[3]
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(sky.x, sky.y, sky.z).linear_to_srgb()
	_env.ambient_light_energy = 1.0
	var turn := 0.1025 - az / TAU
	_env.sky_rotation = Vector3(0, turn * TAU, 0)
	(_env.sky.sky_material as PanoramaSkyMaterial).energy_multiplier = h[4]
	_lamp_light = clampf(1.6 - top * 0.33, 0.25, 1.3)
	_env.tonemap_exposure = lerpf(0.80, 1.5, clampf(1.5 - top * 0.5, 0.0, 1.0))
	for s in _shared:
		s.set_shader_parameter("sun_dir", _to_sun)
		s.set_shader_parameter("sun_col", c)
		s.set_shader_parameter("sky_col", sky)
		s.set_shader_parameter("env_energy", h[4])
		s.set_shader_parameter("env_turn", turn)
		s.set_shader_parameter("t_map", _map_tex)
		s.set_shader_parameter("t_trail", _trail_tex)


static func _seed_of(c: Vector2i) -> float:
	return fposmod(c.x * 0.618 + c.y * 0.2713 + 0.05, 1.0)


func _block_node(kind: int, egg: bool, seed: float) -> Node3D:
	var n := Node3D.new()
	var k := int(seed * 997.0)
	var mi := _put(_ice_mesh[k % 3], _ice, Vector3.ZERO, n)
	mi.set_instance_shader_parameter("seed", seed)
	mi.set_instance_shader_parameter("kind", 1.0 if kind == E.GEM else 2.0 if egg else 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_meta("ice", mi)
	n.set_meta("seed", seed)
	if kind != E.GEM and not egg and k % 5 != 0:         # nothing hides a crab in the ice
		var cap := _put(_cap_mesh[(k / 5) % 4], _snow, Vector3.ZERO, n)
		cap.rotation.y = (k / 20 % 4) * PI * 0.5
	return n


func _sync_blocks(e: FloeEngine) -> void:
	for y in E.H:
		for x in E.W:
			var c := Vector2i(x, y)
			var v := e.at(c)
			var have: Dictionary = _blocks.get(c, {})
			if v == E.EMPTY and not have.is_empty():
				(have["node"] as Node3D).queue_free()
				_blocks.erase(c)
			elif v != E.EMPTY and (have.is_empty() or have["kind"] != v or have["egg"] != e.eggs.has(c)):
				var seed := _seed_of(c)
				if not have.is_empty():
					seed = have["node"].get_meta("seed")
					(have["node"] as Node3D).queue_free()
				for s in _slides.values():                       # the block that has just come to rest here stays the same one
					if (s as Node3D).position.distance_to(cell(Vector2(c))) < 0.3:
						seed = s.get_meta("seed")
				var n := _block_node(v, e.eggs.has(c), seed)
				n.position = cell(Vector2(c))
				_stage.add_child(n)
				_blocks[c] = {"node": n, "kind": v, "egg": e.eggs.has(c)}
			var b: Dictionary = _blocks.get(c, {})
			_map.set_pixel(x, y, Color(b["node"].get_meta("seed"), 1.0 if v == E.GEM else 0.0, 1.0 if b["egg"] else 0.0, 1.0) if not b.is_empty() else Color(0, 0, 0, 0))
	_map_tex.update(_map)


## Takes the loose snow off the lake round a point.
func _sweep(at: Vector2, half: Vector2, much: float) -> void:
	var p := (at + Vector2(0.5, 0.5)) * SWEEP
	var h := half * SWEEP
	for y in range(maxi(0, int(p.y - h.y)), mini(E.H * SWEEP, int(p.y + h.y) + 1)):
		for x in range(maxi(0, int(p.x - h.x)), mini(E.W * SWEEP, int(p.x + h.x) + 1)):
			var k := much * clampf((1.15 - maxf(absf(x + 0.5 - p.x) / h.x, absf(y + 0.5 - p.y) / h.y)) * 5.0, 0.0, 1.0)
			if _trail.get_pixel(x, y).r < k:
				_trail.set_pixel(x, y, Color(k, 0, 0))
				_swept = true


func _on_event(kind: String, d: Dictionary) -> void:
	var e := game.engine
	match kind:
		"push":
			_play(_otter_anim, "push")
		"shake":
			_play(_otter_anim, "kick_wall")
			_shake_t[d["side"]] = 0.5
			_cam_shake = 0.15
			for w in _walls[d["side"]]:
				_powder(w.position + Vector3(0, 0.6, 0), 3, 0.7, 0.8)
		"slide":
			_sync_blocks(e)
		"stop":
			_sync_blocks(e)
			var p := cell(Vector2(d["cell"]), 0.0)
			_powder(p + Vector3(0, 0.12, 0), 8, 1.6, 0.6)
			_chips.shatter(p, Vector3.ZERO, 6, 0.6, 0.29)
		"shatter":
			var p := cell(Vector2(d["cell"]))
			var f := Vector2(e.otter["facing"])
			_chips.shatter(p, Vector3.ZERO if d.get("chewed", false) else Vector3(f.x, 0, f.y) * 4.0, 72)
			_powder(p + Vector3(0, 0.6, 0), 14, 2.0, 0.8)
			_cam_shake = maxf(_cam_shake, 0.12)
			_sync_blocks(e)
		"crush":
			_last = cell(d["pos"])
			_powder(_last + Vector3(0, 0.2, 0), 16, 2.6, 0.8)
			_chips.shatter(_last + Vector3(0, 0.95, 0), Vector3.ZERO, 14, 0.8, 0.12)
			_cam_shake = 0.2
		"stomp":
			_last = cell(d["pos"])
			_powder(_last + Vector3(0, 0.15, 0), 8, 1.6, 0.5)
		"hatch":
			_chips.shatter(cell(Vector2(d["cell"])), Vector3.ZERO, 50, 0.8)
			_powder(cell(Vector2(d["cell"]), 0.4), 12, 1.6, 0.7)
			_sync_blocks(e)
		"gems":
			_bright = 5.0
		"die":
			_play(_otter_anim, "die")
			_cam_shake = 0.4
		"cleared":
			_clear_t = 0.0


## Loose snow thrown up.
func _powder(at: Vector3, amount: int, speed: float, life: float) -> void:
	var c := Color(0.86, 0.90, 0.96, 0.5) if _lamp_light < 1.2 else Color(0.35, 0.42, 0.55, 0.5)
	_fx.burst(at, c, amount, speed, life, 0.05, 0.0, -3.0, 0.8, "smoke")
	_fx.burst(at, c, amount, speed * 1.6, life * 0.7, 0.012, 0.0, -8.0, 1.0)


func _process(delta: float) -> void:
	_time += delta
	_stage_t += delta
	var e := game.engine
	if e == null or _otter == null:
		return
	var rate := 1.0
	if game.slow_for > 0.0 and _clear_t < 0.0:
		rate = 0.12
		if not e.mites.is_empty():
			_last = cell(game.seen("m%d" % e.mites[0]["id"], e.mites[0]["pos"]))
	if _clear_t >= 0.0:
		_clear_t += delta
		rate = lerpf(0.12, 1.0, smoothstep(0.8, 2.2, _clear_t))
	_chips.rate = rate
	_update_otter(delta, e)
	_update_slides(e)
	_update_mites(delta, rate, e)
	for side in _walls:
		_shake_t[side] = maxf(0.0, _shake_t[side] - delta)
		var k: float = _shake_t[side]
		for w in _walls[side]:
			w.position = (w.get_meta("base") as Vector3) + Vector3(side.x, 0, side.y) * sin(k * 60.0) * k * 0.12
	_bright = move_toward(_bright, 2.2 if e.gem_done else 1.0, delta * 2.0)
	_lamps(e)
	var feet := PackedVector4Array()
	var along := Vector3(sin(_otter.rotation.y), 0, cos(_otter.rotation.y)) * 0.22
	var across := Vector3(along.z, 0, -along.x) * 0.5
	var up := _otter_anim != null and _otter_anim.current_animation == "cheer"      # sitting up, it only stands on its hind feet
	for p: Vector3 in ([_otter.position - along * 2.45 + across, _otter.position - along * 2.45 - across] if up else [_otter.position - along * 0.6, _otter.position - along * 2.3]):
		feet.append(Vector4(p.x, p.z, 0.11 if up else 0.17, 1.0))
	for v in _mites.values():
		if feet.size() < 8:
			feet.append(Vector4(v["node"].position.x, v["node"].position.z, 0.30, 1.0))
	while feet.size() < 8:
		feet.append(Vector4(0, 0, 1, 0))
	_lake.set_shader_parameter("feet", feet)
	if _swept:
		_swept = false
		_trail_tex.update(_trail)
	_cam_shake = maxf(0.0, _cam_shake - delta * 1.5)
	_place_camera()


func _update_otter(delta: float, e: FloeEngine) -> void:
	var o := e.otter
	_otter.position = cell(game.seen("otter", o["pos"]))
	var f := Vector2(o["facing"])
	var to := atan2(f.x, f.y)
	if _clear_t > 1.2:                                   # it turns to look at us
		if _seat != Vector3.ZERO:
			to = atan2(_seat.x, _seat.z) + 0.45
	_otter.rotation.y = lerp_angle(_otter.rotation.y, to, minf(1.0, delta * (14.0 if _clear_t < 0.0 else 3.0)))
	# a long animal turns about its middle, its body over the cell
	_otter.position -= Vector3(sin(_otter.rotation.y), 0, cos(_otter.rotation.y)) * -0.36
	if o["moving"]:
		_paw += delta
		if _paw > 0.07:
			_paw = 0.0
			_sweep(Vector2(o["pos"]) + Vector2(-f.y, f.x) * (0.13 if fmod(_time, 0.14) < 0.07 else -0.13), Vector2(0.09, 0.09), 0.6)
	var cur := _otter_anim.current_animation
	if e.phase == E.Phase.CLEARED:
		if _clear_t > 1.0 and cur != "cheer":
			_otter_anim.play("cheer", 0.6)
			_otter_anim.get_animation("cheer").loop_mode = Animation.LOOP_LINEAR
	elif e.phase == E.Phase.PLAY:
		if cur not in ["push", "kick_wall"] or not _otter_anim.is_playing():
			var want := "walk" if o["moving"] else "idle"
			if cur != want:
				_play(_otter_anim, want, true, 1.3 if want == "walk" else 1.0)
	elif e.phase == E.Phase.READY and cur in ["die", "cheer"]:
		_play(_otter_anim, "idle", true)
	_otter_anim.speed_scale = 0.15 if game.slow_for > 0.0 and _clear_t < 0.0 else 1.0
	_chips.beads = [_otter.position]


func _update_slides(e: FloeEngine) -> void:
	var live := {}
	var there := PackedVector4Array()
	for s in e.slides:
		live[s["id"]] = true
		if not _slides.has(s["id"]):
			var from := Vector2i((s["pos"] as Vector2).round())
			var n := _block_node(s["kind"], s["egg"], _seed_of(from))
			_stage.add_child(n)
			_slides[s["id"]] = n
		var n: Node3D = _slides[s["id"]]
		n.position = cell(game.seen("s%d" % s["id"], s["pos"]))
		_sweep(s["pos"], Vector2(0.44, 0.44), 1.0)
		if there.size() < 4:
			there.append(Vector4(n.position.x, n.position.z, n.get_meta("seed"), 1.0))
		if randf() < 0.5:
			_powder(n.position + Vector3(s["dir"].x, 0.06, s["dir"].y) * 0.5, 2, 0.9, 0.45)
	for id in _slides.keys():
		if not live.has(id):
			_slides[id].queue_free()
			_slides.erase(id)
	while there.size() < 4:
		there.append(Vector4.ZERO)
	for m in _shared:
		m.set_shader_parameter("movers", there)


func _update_mites(delta: float, rate: float, e: FloeEngine) -> void:
	var alive := {}
	for m in e.mites:
		var id: int = m["id"]
		alive[id] = true
		if not _mites.has(id):
			var n := FloePhoto.scene("crab")
			n.scale = Vector3.ONE * 1.02
			_stage.add_child(n)
			_mites[id] = {"node": n, "anim": n.find_child("AnimationPlayer", true, false), "last": "", "dir": Vector2.DOWN, "way": 1.0}
		var v: Dictionary = _mites[id]
		var node: Node3D = v["node"]
		var md := Vector2(m["dir"])
		var at := cell(game.seen("m%d" % id, m["pos"]))
		if m["carried"]:
			v["dir"] = (at - node.position).limit_length(1.0)
		node.position = at
		var want := "walk"
		if m["hatch"] > 0.0: want = "hatch"
		elif m["stun"] > 0.0: want = "stunned"
		elif m["chew"] > 0.0: want = "chew"
		elif m["carried"]: want = "stunned"
		var way: float = v["way"]
		if md != Vector2.ZERO and want == "walk":           # crabs go sideways, whichever side is nearer
			var a := atan2(-md.y, md.x)
			way = 1.0
			if absf(angle_difference(node.rotation.y, a)) > PI * 0.5:
				a += PI
				way = -1.0
			node.rotation.y = lerp_angle(node.rotation.y, a, minf(1.0, delta * 10.0))
		elif md != Vector2.ZERO and want == "chew":         # and turn to face the ice
			node.rotation.y = lerp_angle(node.rotation.y, atan2(md.x, md.y), minf(1.0, delta * 8.0))
		if v["last"] != want or v["way"] != way:
			v["last"] = want
			v["way"] = way
			_play(v["anim"], want, want != "hatch", way * (2.0 if want == "walk" else 1.0))
		(v["anim"] as AnimationPlayer).speed_scale = rate
	for id in _mites.keys():
		if not alive.has(id):
			var v: Dictionary = _mites[id]
			_play(v["anim"], "stunned", true, 1.6)
			var away: Vector3 = v["dir"] if v["dir"] is Vector3 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
			away = away.normalized() if away.length() > 0.001 else Vector3.BACK
			_flung.append({"n": v["node"], "a": v["anim"], "v": -away * 1.6 + Vector3(away.z, 0, -away.x) * randf_range(-2.0, 2.0) + Vector3(0, 7.5, 0), "w": Vector3(randf_range(4, 8), randf_range(-5, 5), randf_range(-4, 4)), "t": 0.0})
			_mites.erase(id)
	for f in _flung:                                       # knocked clean out of the arena
		var n: Node3D = f["n"]
		f["t"] += delta * rate
		(f["a"] as AnimationPlayer).speed_scale = rate
		f["v"] += Vector3(0, -14.0, 0) * delta * rate
		n.position += f["v"] * delta * rate
		n.rotation += f["w"] * delta * rate
		if n.position.y < 0.1 and f["v"].y < 0.0:
			_powder(n.position, 8, 1.4, 0.5)
			n.queue_free()
			f["t"] = 99.0
	_flung = _flung.filter(func(f): return f["t"] < 90.0)


## The flames: the lanterns in the ice, then the lamps left about.
func _lamps(e: FloeEngine) -> void:
	var there := PackedVector4Array()
	var flick := func(k: float) -> float: return 1.0 + 0.10 * sin(_time * 11.0 + k * 3.0) * sin(_time * 7.3 + k) + 0.05 * sin(_time * 23.0 + k * 5.0)
	var lit := func(n: Node3D):
		var p: float = _bright * flick.call(n.get_meta("seed") * 40.0)
		(n.get_meta("ice") as MeshInstance3D).set_instance_shader_parameter("power", p)
		there.append(Vector4(n.position.x, 0.42, n.position.z, 0.16 * p * (0.6 + _lamp_light)))
	for c in _blocks:
		if _blocks[c]["kind"] == E.GEM:
			lit.call(_blocks[c]["node"])
	for s in e.slides:
		if s["kind"] == E.GEM and _slides.has(s["id"]):
			lit.call(_slides[s["id"]])
	for i in FloeShore.LAMPS.size():
		var p: Vector3 = FloeShore.LAMPS[i][1]
		there.append(Vector4(p.x, p.y + 0.22, p.z, 0.14 * _lamp_light * flick.call(i * 2.0)))
	there = there.slice(0, 8)
	while there.size() < 8:
		there.append(Vector4.ZERO)
	for m in _shared:
		m.set_shader_parameter("lamps", there)


func _fit(aspect: float) -> void:
	# the distance at which the arena fills the screen, bisected
	var pts: Array[Vector3] = []
	for x in [-7.1, 7.1]:
		for z in [-8.1, 8.2]:
			for y in [0.7, 0.0]:
				pts.append(Vector3(x, y, z))
	var lo := 10.0
	var hi := 110.0
	var vp := get_viewport().get_visible_rect().size
	var margin := Vector2(vp.x * 0.02, vp.y * 0.02)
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
	var dir := Vector3(0, 0.92, 0.39 + pitch).normalized().rotated(Vector3.UP, yaw)
	camera.position = target + dir * dist + jitter
	camera.look_at(target + jitter * 0.5, Vector3.UP)


## From where the otter is seen with no block in between: low if it can be, on the shaded side, so that its coat is rimmed with light.
func _best_seat() -> Vector3:
	var at := _otter.position + Vector3(0, 0.35, 0)
	var best := Vector3(0, 5.0, 2.0)
	var most := -99.0
	for up: float in [1.15, 1.7, 2.6, 3.8]:
		for i in 24:
			var a := i * TAU / 24.0
			var to := Vector3(sin(a) * 3.5, up, cos(a) * 3.5)
			var good := -up * 0.9 + 1.2 * Vector2(to.x, to.z).normalized().dot(Vector2(_to_sun.x, _to_sun.z).normalized()) + 0.8 * cos(a)
			for k in 40:
				for side: float in [-0.3, 0.3]:
					var p := at + to * (k / 40.0) + Vector3(cos(a), 0, -sin(a)) * side
					var c := Vector2i(roundi(p.x + 6.0), roundi(p.z + 7.0))
					if (p.y < 1.02 and game.engine.at(c) > 0) or (p.y < 0.75 and game.engine.at(c) == -1):
						good -= 1.0 if k > 3 else 0.3
			if good > most:
				most = good
				best = to
	return best


func _place_camera() -> void:
	var aspect := get_viewport().get_visible_rect().size.aspect()
	if absf(aspect - _fit_aspect) > 0.001:
		_fit(aspect)
	var yaw := sin(_time * 0.21) * 0.015
	var pitch := sin(_time * 0.17) * 0.012
	var dist := _dist
	var intro := clampf(1.0 - _stage_t / 1.9, 0.0, 1.0)      # a low way in
	intro = intro * intro * (3.0 - 2.0 * intro)
	yaw += intro * 0.30
	pitch += intro * 0.45
	dist *= 1.0 - intro * 0.22
	var j := Vector3(sin(_time * 50.0), 0, cos(_time * 43.0)) * _cam_shake * _cam_shake * (0.4 if Settings.camera_shake else 0.0)
	_aim(dist, yaw, pitch, j)
	var near := 0.0
	var look_t := maxf(_clear_t, 0.0) + game.slow_for
	var sharp_at := Vector3.ZERO
	if look_t > 0.0:                                  # down to the last crab, then over to the otter
		near = smoothstep(0.0, 1.0, look_t)
		near = 1.0 - pow(1.0 - near, 2.0)
		var side := -1.0 if _to_sun.x > 0.0 else 1.0
		var over := smoothstep(1.0, 2.8, _clear_t)
		var turn := side * (0.30 + look_t * 0.045)
		var a := _last + Vector3(0, 0.45, 0.0)
		var b := _otter.position + Vector3(0, 0.42, 0)
		var look := a.lerp(b, over)
		sharp_at = look
		if _clear_t > 0.9 and _seat == Vector3.ZERO:
			_seat = _best_seat()
		var eye := look + (Vector3(sin(turn) * 5.6, 3.6, cos(turn) * 5.6)).slerp(_seat.rotated(Vector3.UP, (_clear_t - 3.5) * 0.02) * lerpf(1.06, 0.92, smoothstep(2.0, 7.0, _clear_t)) if _seat != Vector3.ZERO else Vector3(0, 5, 2), over)
		var from := camera.global_transform
		var to := Transform3D(Basis(), eye).looking_at(look, Vector3.UP)
		camera.global_transform = from.interpolate_with(to, near)
	var calm := 1.0 - near                            # what helps to read the game is not wanted close by
	for m in _shared:
		m.set_shader_parameter("calm", calm)
	_lake.set_shader_parameter("hero", Vector4(_otter.position.x, _otter.position.z, 1.0 - 0.45 * clampf(_lamp_light, 0.0, 1.0), 0.0))
	FloePhoto.fur_fill(_fill * (1.0 + 1.3 * calm))
	FloePhoto.crab_glow(calm)
	var sharp := near > 0.5 and not Look.compat()
	_sun.directional_shadow_max_distance = lerpf(_dist + 16.0, 22.0, smoothstep(0.7, 1.0, near))
	_lens.dof_blur_far_enabled = sharp
	_lens.dof_blur_near_enabled = sharp
	if sharp:
		var d := camera.position.distance_to(sharp_at)
		_lens.dof_blur_far_distance = d + 1.0
		_lens.dof_blur_far_transition = 5.0
		_lens.dof_blur_near_distance = d - 1.0
		_lens.dof_blur_near_transition = 1.5
