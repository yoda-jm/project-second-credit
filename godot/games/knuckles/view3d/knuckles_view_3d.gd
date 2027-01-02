class_name KnucklesView3D
extends Node3D
## Neon Knuckles in 3D: a rainy night city built along the stage (x), fighters on the street (z is depth), a side camera
## that follows the scroll. Three themes: the street (brick fronts, steamed-up shop windows, neon in glass tubes), the docks
## (a pier, containers, a freighter, the lit town across the water) and the rooftops. The wet ground mirrors the scene for
## real: a second camera, under the ground, films it (`_mirror`, shaders/wet_ground.gdshader). Materials: knuckles_photo.gd.
## The last blow of a stage is seen in slow motion from close by, then the winners (`_close_up`).

const B = preload("res://games/knuckles/engine/brawl_engine.gd")
const M := "res://games/knuckles/art/models/"
const MODEL := {"thug": "thug", "knifer": "knifer", "bruiser": "bruiser", "boss": "boss"}
## the models' build (knuckles_fighters.py): the jog covers 3.0 m per cycle-second at scale 1, so it is played
## at the fighter's speed over this
const BUILD := {"knifer": 0.97, "bruiser": 1.16, "boss": 1.08}
const JOG_SPEED := 3.0
const NEON: Array[Color] = [Color(1.0, 0.2, 0.6), Color(0.2, 0.9, 1.0), Color(0.6, 0.3, 1.0), Color(1.0, 0.75, 0.2), Color(0.3, 1.0, 0.5),
	Color(1.0, 0.3, 0.2)]
## street buildings (knuckles_city.py): width in metres
const BLDG := {"bldg_0": 7.5, "bldg_1": 7.5, "bldg_2": 10.0, "bldg_3": 7.5, "bldg_4": 10.0, "bldg_5": 5.0, "bldg_6": 5.0, "bldg_7": 7.5}
const FRONT := -5.4  ## the building fronts on the street
const KERB := -4.0   ## the far kerb (parked cars stand just in front of it)
const NEAR := 3.2    ## the near kerb
const GROUND_LAYER := 3   ## the ground itself is not in its own mirror
const FIGHTER_LAYER := 2  ## fighters also sit on this render layer, for their own rim and key lights

@export var game: KnucklesGame

var _camera: Camera3D
var _env: Environment
var _set: Node3D
var _fx: KnucklesEffects
var _rain: CPUParticles3D
var _nodes := {}  ## fighter id -> {node, anim, weapon_slot, weapon}
var _items := {}  ## item id -> node
var _cam_x := 8.0
var _time := 0.0
var _shake := 0.0
var _mats := {}
var _flicker: Array = []  ## [neon material, phase]
var _grounds: Array[ShaderMaterial] = []
var _mirror: SubViewport
var _mirror_cam: Camera3D
var _splashes: Array[Vector4] = []
var _was: Array = []
var _close := 0.0        ## 0: the game's view, 1: the close-up
var _focus := Vector3.ZERO
var _orbit := 0.0
var _last_down := -1
var _punch := 0.0


func _ready() -> void:
	_was = Photo.smooth_view(get_viewport())
	_build_env()
	_build_mirror()
	_fx = KnucklesEffects.new()
	add_child(_fx)
	for i in 6:
		_splashes.append(Vector4(0, 0, 1, 0))
	game.stage_started.connect(_on_stage)
	if game.engine:
		_on_stage(game.engine)


func _exit_tree() -> void:
	Photo.restore_view(get_viewport(), _was)


func _build_env() -> void:
	_env = Photo.environment(KnucklesPhoto.T + "city.hdr", 0.30, 1.1 if Look.compat() else 0.50, 180.0)
	_env.background_mode = Environment.BG_COLOR          # the photograph lights the scene; the night itself is darker
	_env.background_color = Color(0.022, 0.024, 0.05)
	if Look.compat():                 # the browser's renderer takes no light from a sky it does not show
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color(0.56, 0.54, 0.70)
		_env.ambient_light_energy = 0.55
	_env.tonemap_white = 5.0
	_env.tonemap_exposure = 1.15
	_env.ssao_radius = 0.5
	_env.glow_enabled = true
	_env.glow_intensity = 0.75
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 1.0
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_env.set_glow_level(1, 0.5)
	_env.set_glow_level(2, 0.9)
	_env.set_glow_level(4, 0.8)
	_env.set_glow_level(5, 0.5)
	Look.fog(_env, Color(0.12, 0.1, 0.22), 0.012)
	_env.fog_sky_affect = 0.0
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.15
	_env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-50, -30, 0)
	moon.light_color = Color(0.55, 0.66, 1.0)
	moon.light_energy = 0.35
	add_child(moon)
	# the fighters get their own soft key light from the camera side and two coloured rims from behind, so they stand
	# out from the busy set (lights on the fighter layer only)
	for l: Array in [[Vector3(-28, 24, 0), Color(1.0, 0.88, 0.78), 1.5, 0.4], [Vector3(-18, 158, 0), Color(0.45, 0.72, 1.0), 2.2, 1.0], [Vector3(-14, -150, 0), Color(1.0, 0.32, 0.7), 1.7, 1.0]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		d.light_specular = l[3]
		d.light_cull_mask = 1 << (FIGHTER_LAYER - 1)
		add_child(d)
	_camera = Camera3D.new()
	_camera.fov = 42
	_camera.far = 400.0
	_camera.current = true
	add_child(_camera)
	if not Look.compat():
		var at := CameraAttributesPractical.new()
		at.dof_blur_far_distance = 7.0
		at.dof_blur_far_transition = 5.0
		at.dof_blur_amount = 0.06
		_camera.attributes = at


## The camera under the ground: what it films, upside down, is what the wet ground mirrors.
func _build_mirror() -> void:
	_mirror = SubViewport.new()
	_mirror.use_hdr_2d = not Look.compat()
	_mirror.positional_shadow_atlas_size = 0
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_mirror.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_mirror)
	_mirror_cam = Camera3D.new()
	_mirror_cam.fov = 42
	_mirror_cam.far = 200.0
	_mirror_cam.cull_mask = 0xFFFFF & ~(1 << (GROUND_LAYER - 1))
	var e := _env.duplicate() as Environment
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = 1.0
	e.glow_enabled = false
	e.ssao_enabled = false
	e.adjustment_enabled = false
	_mirror_cam.environment = e
	_mirror.add_child(_mirror_cam)
	_mirror_cam.current = true


# ------------------------------------------------------------------ helpers

func _scene(name: String) -> Node3D:
	return KnucklesPhoto.dress((load(M + name + ".glb") as PackedScene).instantiate())


func _put(name: String, pos: Vector3, rot_y: float = 0.0, parent: Node3D = null) -> Node3D:
	var n := _scene(name)
	n.position = pos
	n.rotation.y = rot_y
	(parent if parent else _set).add_child(n)
	return n


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## A long strip along the stage, cut into short boxes: each piece gets its own nearby lights (the compatibility
## renderer lights a mesh with its eight nearest lights only).
func _strip(L: float, y: float, z: float, size: Vector3, mat: Material) -> void:
	var seg := 12.0
	var x := -20.0
	while x < L:
		var b := _box(_set, Vector3(x + seg * 0.5, y, z), Vector3(seg + 0.001, size.y, size.z), mat)
		if mat is ShaderMaterial and _grounds.has(mat):
			b.layers = 1 << (GROUND_LAYER - 1)
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		x += seg


func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var key := "glow%s%s" % [c, energy]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = energy > 0.0
	m.emission = c
	m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


## Neon in glass tubes.
func _neon(c: Color, energy: float = 2.6) -> ShaderMaterial:
	var key := "neon%s%s" % [c, energy]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(KnucklesPhoto.S + "neon.gdshader")
		m.set_shader_parameter("colour", c)
		m.set_shader_parameter("power", energy)
		_mats[key] = m
	return _mats[key]


func _glass() -> ShaderMaterial:
	return KnucklesPhoto.own("shop_glass", {"t_clouds": "clouds.png"})


## A ground that is wet: the scan it is made of, its colour, how much water stands on it.
func _wet_ground(scan: String, mean: Color, tint: Color, scale_: float, pools: float, bump := 1.0, turned := false) -> ShaderMaterial:
	var key := "wet" + scan
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(KnucklesPhoto.S + "wet_ground.gdshader")
		m.set_shader_parameter("t_col", load(KnucklesPhoto.T + scan + "_col.jpg"))
		m.set_shader_parameter("t_nrm", load(KnucklesPhoto.T + scan + "_nrm.jpg"))
		m.set_shader_parameter("t_clouds", load(KnucklesPhoto.T + "clouds.png"))
		m.set_shader_parameter("t_mirror", _mirror.get_texture())
		m.set_shader_parameter("mean", mean)
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("scale", scale_)
		m.set_shader_parameter("pools", pools)
		m.set_shader_parameter("bump", bump)
		m.set_shader_parameter("turned", 1.0 if turned else 0.0)
		_mats[key] = m
	if not _grounds.has(_mats[key]):
		_grounds.append(_mats[key])
	return _mats[key]


## Replaces the materials named in `map` (glTF material names from the Blender scripts) on every mesh of a model.
func _dress(n: Node, map: Dictionary) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i)
			if m and map.has(m.resource_name):
				(mi as MeshInstance3D).set_surface_override_material(i, map[m.resource_name])


func _light(parent: Node3D, pos: Vector3, c: Color, energy: float, rng_: float, shine := 0.05) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = c
	l.light_energy = energy
	l.omni_range = rng_
	l.omni_attenuation = 1.4
	l.light_specular = shine
	parent.add_child(l)
	return l


func _pick(rng: RandomNumberGenerator, a: Array) -> Variant:
	return a[rng.randi_range(0, a.size() - 1)]


## Rising steam from a manhole or a vent: soft puffs that grow and fade.
func _steam(pos: Vector3, amount: int = 14, size: float = 1.0) -> void:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 3.5
	p.preprocess = 3.5
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.3
	p.direction = Vector3(0.1, 1, 0)
	p.spread = 12.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0.25, 0.15, 0)
	p.scale_amount_min = 0.75 * size
	p.scale_amount_max = 1.25 * size
	p.scale_amount_curve = Fx.size_curve(true)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.2, Color(1, 1, 1, 0.22))
	g.add_point(0.6, Color(1, 1, 1, 0.12))
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	p.mesh = q
	p.material_override = Fx.material("smoke", Color(0.75, 0.75, 0.85))
	p.position = pos
	_set.add_child(p)


## Rain streaks that follow the camera.
func _make_rain(amount: int, alpha: float) -> void:
	_rain = CPUParticles3D.new()
	_rain.amount = amount
	_rain.lifetime = 0.7
	_rain.preprocess = 1.0
	_rain.local_coords = false
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(14, 0.5, 4.5)
	_rain.direction = Vector3(0.12, -1, 0.05)
	_rain.spread = 1.5
	_rain.initial_velocity_min = 15.0
	_rain.initial_velocity_max = 18.0
	_rain.gravity = Vector3(0, -6, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.008, 0.4)
	_rain.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_color = Color(0.7, 0.75, 0.95, alpha * 0.7)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rain.material_override = m
	_set.add_child(_rain)


## Towers far away, with windows from the tower shader and a red light on top.
func _tower(pos: Vector3, size: Vector3, seed_: float, lit: float = 0.3) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	var key := "tower%s" % lit
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://games/knuckles/shaders/tower.gdshader")
		m.set_shader_parameter("lit_ratio", lit)
		m.set_shader_parameter("brightness", 0.55)
		m.set_shader_parameter("wall", Color(0.028, 0.025, 0.035))
		_mats[key] = m
	mi.material_override = _mats[key]
	mi.set_instance_shader_parameter("seed", seed_)
	mi.position = pos + Vector3(0, size.y * 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_set.add_child(mi)


## The lit town far away: a photograph on a long curved card.
func _skyline(x: float, y: float, z: float, high: float, strength: float) -> void:
	var m := KnucklesPhoto.own("skyline", {"t_town": "skyline.jpg", "strength": strength}, "skyline%s" % strength)
	var wide := high * 875.0 / 325.0
	for i in range(-2, 5):
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(wide, high)
		mi.mesh = q
		mi.material_override = m
		mi.scale.x = -1.0 if i % 2 else 1.0          # mirrored every other time: no seam
		mi.position = Vector3(x + i * wide, y + high * 0.5, z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_set.add_child(mi)


# ------------------------------------------------------------------ the set

func _on_stage(e: BrawlEngine) -> void:
	if _set:
		_set.queue_free()
	_set = Node3D.new()
	add_child(_set)
	_nodes.clear()
	_items.clear()
	_flicker.clear()
	_grounds.clear()
	_close = 0.0
	_orbit = 0.0
	_last_down = -1
	_rain = null
	e.event.connect(_on_event)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(e.level.name)
	match e.level.theme:
		"docks": _build_docks(e, rng)
		"rooftops": _build_rooftops(e, rng)
		_: _build_street(e, rng)
	_cam_x = e.scroll + e.view_width * 0.5
	_place_camera(1.0, e)
	_warm(e)


func _build_street(e: BrawlEngine, rng: RandomNumberGenerator) -> void:
	var L := e.level.length + 30.0
	Look.fog(_env, Color(0.10, 0.085, 0.17), 0.016)
	# the road: rain-wet asphalt, kerbs with a gutter of water, paving on both sides
	var asphalt := _wet_ground("asphalt", Color(0.355, 0.353, 0.332), Color(0.17, 0.17, 0.18), 0.28, 0.55)
	var walk := _wet_ground("pavement", Color(0.526, 0.482, 0.434), Color(0.30, 0.29, 0.28), 0.42, 0.32)
	var kerb := KnucklesPhoto.city().material("curb")
	_strip(L, -0.1, (KERB + NEAR) * 0.5, Vector3(0, 0.2, NEAR - KERB + 0.1), asphalt)
	_strip(L, 0.05, (FRONT - 4.0 + KERB) * 0.5, Vector3(0, 0.2, KERB - FRONT + 4.0), walk)
	_strip(L, 0.05, NEAR + 2.0, Vector3(0, 0.2, 4.0), walk)
	for z in [KERB + 0.08, NEAR - 0.08]:
		_strip(L, 0.06, z, Vector3(0, 0.22, 0.18), kerb)
	var paint := KnucklesPhoto.own("road_paint", {"t_clouds": "clouds.png", "colour": Color(0.62, 0.60, 0.54)}, "paint")
	var yellow := KnucklesPhoto.own("road_paint", {"t_clouds": "clouds.png", "colour": Color(0.66, 0.46, 0.09)}, "yellow")
	var mid := (KERB + NEAR) * 0.5
	for i in int(L / 4.0) + 5:  # dashed centre line, solid edge lines
		_box(_set, Vector3(-18 + i * 4.0, 0.004, mid), Vector3(2.0, 0.01, 0.13), paint)
	_strip(L, 0.003, KERB + 1.95, Vector3(0, 0.01, 0.1), paint)  # the parking lane
	_strip(L, 0.003, NEAR - 0.5, Vector3(0, 0.01, 0.1), yellow)
	var cross_x := 40.0 + rng.randf_range(-6, 6)
	var z := KERB + 0.6
	while z < NEAR - 0.6:  # a zebra crossing
		_box(_set, Vector3(cross_x, 0.005, z), Vector3(3.0, 0.01, 0.45), paint)
		z += 0.9
	# manholes, a few breathing steam (outside the fighters' band)
	var mx := 8.0
	while mx < L:
		var mz := NEAR - 0.75 if rng.randf() < 0.6 else KERB + 1.4
		_put("manhole", Vector3(mx, 0.0, mz))
		if rng.randf() < 0.7:
			_steam(Vector3(mx, 0.1, mz))
		mx += rng.randf_range(16, 26)
	# the buildings: shop fronts with neon signs, lit rooms above; now and then an alley between them
	var x := -18.0
	var bag: Array = BLDG.keys()
	var k := 0
	while x < L:
		if k % bag.size() == 0:
			for i in range(bag.size() - 1, 0, -1):  # a fresh order of the fronts, from the stage's rng
				var j := rng.randi_range(0, i)
				var t: String = bag[i]
				bag[i] = bag[j]
				bag[j] = t
		var name: String = bag[k % bag.size()]
		k += 1
		var w: float = BLDG[name]
		_building(name, Vector3(x + w * 0.5, 0, FRONT), rng)
		x += w
		if rng.randf() < 0.25 and x < L - 10:
			_alley(x, rng)
			x += 3.0
	# lamps along the far kerb, their pools of light on the road
	var lx := 4.0
	while lx < L:
		_put("street_lamp", Vector3(lx, 0, KERB - 0.35), PI)
		var sl := SpotLight3D.new()
		sl.position = Vector3(lx, 5.0, KERB + 0.95)
		sl.rotation_degrees = Vector3(-90, 0, 0)
		sl.light_color = Color(1.0, 0.78, 0.5)
		sl.light_energy = 9.0
		sl.spot_range = 9.0
		sl.spot_angle = 50.0
		sl.spot_attenuation = 0.8
		sl.shadow_enabled = not Look.compat()   # its shadows speckle there
		_set.add_child(sl)
		_light(_set, Vector3(lx, 4.6, KERB + 1.0), Color(1.0, 0.8, 0.55), 0.8, 9.0)
		_light(_set, Vector3(lx + 7.0, 4.0, NEAR + 2.5), Color(1.0, 0.78, 0.55), 2.6, 10.0)  # the lamps behind the camera
		lx += 14.0
	# parked cars in the far lane, never in front of the fight
	var cx := 11.0
	while cx < L:
		_put("covered_car", Vector3(cx, 0, KERB + 1.05), PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5)
		cx += 7.0 * rng.randi_range(4, 6)
	# street furniture on the far sidewalk
	var fx := 2.0
	while fx < L:
		var what := rng.randi_range(0, 5)
		var at := Vector3(fx, 0.15, KERB - 0.4)
		match what:
			0: _put("hydrant", at, rng.randf_range(-0.3, 0.3))
			1: _put("bin", at + Vector3(0, 0, -0.05))
			2: _put("meter", at + Vector3(0, 0, 0.1))
			3: _put("sign_post", at + Vector3(0, 0, 0.1), PI * 0.5 if rng.randf() < 0.3 else 0.0)
			4:
				_put("trash_bags", Vector3(fx, 0.15, FRONT + 0.5))
				_put("trash_bags", Vector3(fx + 0.7, 0.15, FRONT + 0.4), 1.3)
			5:
				_put("barrel", Vector3(fx, 0.15, FRONT + 0.7), rng.randf() * 6.0)
				_put("carton", Vector3(fx + 0.85, 0.15, FRONT + 0.6), rng.randf() * 6.0)
				if rng.randf() < 0.6:
					_put("carton", Vector3(fx + 0.8, 0.64, FRONT + 0.6), rng.randf() * 6.0)
		fx += rng.randf_range(4.0, 8.0)
	_make_rain(1600, 0.16)


## One street building, dressed: brick tint, the sign's two neon colours, the shop's glow, the awning's stripes.
func _building(name: String, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var n := _put(name, pos)
	var wall: String = _pick(rng, ["brick_red", "brick_red", "brick_dark", "brick_grey"])
	var c1: Color = _pick(rng, NEON)
	var c2: Color = _pick(rng, NEON)
	while c2 == c1:
		c2 = _pick(rng, NEON)
	var shop := Color(1.0, 0.80, 0.56).lerp(c1, 0.12)
	var neon1 := _neon(c1)
	if rng.randf() < 0.3:  # a sign with a tired transformer, buzzing on and off
		neon1 = neon1.duplicate()
		_flicker.append([neon1, rng.randf() * 10.0])
	var cloth := KnucklesPhoto.people().material("rib")
	_dress(n, {"brick": KnucklesPhoto.city().material(wall), "glass": _glass(), "neon": neon1, "neon2": _neon(c2, 2.2), "shop_glow": KnucklesPhoto.own("pane", {"t_clouds": "clouds.png", "colour": shop, "power": 0.55}, "pane%s" % c1), "bulb": _glow(Color(1.0, 0.85, 0.62), 3.0),
		"goods_a": _glow(Color(0.30, 0.07, 0.05), 0.12), "goods_b": _glow(Color(0.35, 0.26, 0.10), 0.12), "goods_c": _glow(Color(0.10, 0.17, 0.26), 0.12), "goods_d": _glow(Color(0.42, 0.38, 0.32), 0.12), "counter": KnucklesPhoto.city().material("tank_wood"),
		"room_warm": _glow(Color(0.85, 0.48, 0.20), 0.28), "room_side": _glow(Color(0.50, 0.30, 0.16), 0.2), "room_cool": _glow(Color(0.30, 0.42, 0.66), 0.4), "room_cool_side": _glow(Color(0.2, 0.26, 0.4), 0.15), "blind": _glow(Color(0.6, 0.42, 0.24), 0.18),
		"curtain_red": _glow(Color(0.35, 0.06, 0.06), 0.12), "curtain_teal": _glow(Color(0.06, 0.22, 0.22), 0.12), "tv": _glow(Color(0.3, 0.5, 0.9), 1.2),
		"awning_a": KnucklesPhoto.own("awning", {"t_col": "burlap_col.jpg", "t_nrm": "burlap_nrm.jpg", "t_clouds": "clouds.png", "colour": c2.darkened(0.5).lerp(Color(0.2, 0.05, 0.05), 0.4)}, "aw%s" % c2),
		"awning_b": KnucklesPhoto.own("awning", {"t_col": "burlap_col.jpg", "t_nrm": "burlap_nrm.jpg", "t_clouds": "clouds.png", "colour": Color(0.55, 0.52, 0.46)}, "aw")})
	_light(_set, pos + Vector3(-BLDG[name] * 0.2, 3.5, 1.3), c1, 2.6, 7.0)          # the sign lights the front and the pavement
	_light(_set, pos + Vector3(BLDG[name] * 0.22, 3.5, 1.3), c1.lerp(c2, 0.35), 2.2, 7.0)
	_light(_set, pos + Vector3(rng.randf_range(-2, 2), 3.2, 5.0), c1.lerp(Color(0.6, 0.6, 1.0), 0.3), 1.8, 8.0)  # and the road
	_light(_set, pos + Vector3(0, 1.5, 1.2), shop, 1.6, 5.0)         # the shop window's spill
	_light(_set, pos + Vector3(0, 6.4, 1.6), Color(1.0, 0.72, 0.5), 1.0, 5.0)  # the lit rooms above
	if rng.randf() < 0.5:
		_put("camera", pos + Vector3(rng.randf_range(-1.0, 1.0), 4.2, 0.05))


## A narrow alley: a back wall with a caged bulb, a dumpster, steam from a vent.
func _alley(x: float, rng: RandomNumberGenerator) -> void:
	_box(_set, Vector3(x + 1.5, 4.0, FRONT - 3.4), Vector3(3.2, 8.0, 0.4), KnucklesPhoto.city().material("brick_dark"))
	_box(_set, Vector3(x + 1.5, 0.05, FRONT - 1.6), Vector3(3.2, 0.2, 3.6), _wet_ground("asphalt", Color(), Color(), 0.0, 0.0)).layers = 1 << (GROUND_LAYER - 1)
	_put("shutter_door", Vector3(x + 1.0, 0.15, FRONT - 3.1)).scale = Vector3(1.25, 1.0, 1.0)
	_put("utility_box", Vector3(x + 2.45, 1.1, FRONT - 3.2))
	_box(_set, Vector3(x + 1.5, 3.1, FRONT - 3.1), Vector3(0.7, 0.07, 0.09), _neon(Color(0.75, 1.0, 0.85), 2.4))
	_light(_set, Vector3(x + 1.5, 2.9, FRONT - 2.4), Color(0.6, 1.0, 0.78), 2.6, 5.5)
	_put("trash_bags", Vector3(x + 2.2, 0.15, FRONT - 1.5), rng.randf() * 6.0)
	_put("bin", Vector3(x + 2.5, 0.15, FRONT - 0.6), rng.randf() * 6.0)
	_put("carton", Vector3(x + 0.5, 0.15, FRONT - 1.9), rng.randf() * 6.0)
	_steam(Vector3(x + 0.6, 0.2, FRONT - 1.2), 10)


func _build_docks(e: BrawlEngine, rng: RandomNumberGenerator) -> void:
	var L := e.level.length + 30.0
	Look.fog(_env, Color(0.07, 0.085, 0.16), 0.006)
	var planks := _wet_ground("pier", Color(0.42, 0.37, 0.32), Color(0.20, 0.175, 0.155), 0.30, 0.18, 1.0, true)
	var concrete := KnucklesPhoto.city().material("concrete")
	_strip(L, -0.1, -3.0, Vector3(0, 0.2, 19.0), planks)   # the pier deck, from the quay edge to past the camera
	_strip(L, -0.35, -12.6, Vector3(0, 0.7, 1.2), concrete)  # the quay's edge beam
	_strip(L, 0.02, -11.9, Vector3(0, 0.06, 0.25), _glow(Color(0.8, 0.6, 0.1), 0.05))  # the edge's yellow line
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(L + 400, 260)
	plane.subdivide_width = 120
	plane.subdivide_depth = 60
	water.mesh = plane
	var wm := ShaderMaterial.new()
	wm.shader = load("res://core/art/shaders/water.gdshader")
	wm.set_shader_parameter("normal_map", load("res://core/art/textures/water/normal.png"))
	wm.set_shader_parameter("deep", Color(0.005, 0.01, 0.025))
	wm.set_shader_parameter("mid", Color(0.01, 0.025, 0.05))
	wm.set_shader_parameter("shallow", Color(0.02, 0.04, 0.07))
	wm.set_shader_parameter("sky", Color(0.08, 0.07, 0.14))
	water.material_override = wm
	water.position = Vector3(L * 0.5, -1.4, -13.2 - 130)
	_set.add_child(water)
	# the quay: bollards with their ropes, hanging tyre fenders
	var bx := 3.0
	while bx < L:
		_put("bollard", Vector3(bx, 0.0, -11.6))
		bx += rng.randf_range(8, 12)
	var fender := StandardMaterial3D.new()
	fender.albedo_color = Color(0.03, 0.03, 0.03)
	fender.roughness = 0.7
	for i in int(L / 6.0):
		var t := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.22
		tm.outer_radius = 0.42
		t.mesh = tm
		t.material_override = fender
		t.position = Vector3(i * 6.0 + 1.5, -0.55, -13.25)
		t.rotation = Vector3(PI * 0.5, 0, 0)
		_set.add_child(t)
	# the freighter alongside, and ships and cranes across the basin
	var sx := 20.0
	while sx < L + 40:
		_put("ship", Vector3(sx, -1.4, -36.0), 0.0 if rng.randf() < 0.5 else PI)
		var hl := _light(_set, Vector3(sx, 6.0, -28.0), Color(1.0, 0.8, 0.5), 3.0, 20.0)
		hl.light_specular = 0.5
		sx += rng.randf_range(80, 100)
	_put("ship", Vector3(L * 0.9 + 40, -1.4, -75.0), PI)
	for cx in range(-10, int(L) + 60, 34):
		_put("crane", Vector3(cx + rng.randf_range(-4, 4), 0.0, -58.0 - rng.randf_range(0, 6)), rng.randf_range(-0.6, 0.6) + PI * 0.5)
	# the far quay and the city across the water
	_box(_set, Vector3(L * 0.5, -0.5, -62.0), Vector3(L + 300, 2.0, 12.0), concrete)
	_skyline(40.0, -4.0, -92.0, 46.0, 0.55)
	for i in 10:  # dock lights across the water, their reflections in the swell
		_box(_set, Vector3(-40 + i * (L + 80) / 10.0, 9.0, -64.0), Vector3(0.35, 0.15, 0.15), _glow(Color(1.0, 0.7, 0.35), 6.0))
	# stacks of containers behind the fight, with gaps that let the harbour show through
	var x := -14.0
	while x < L:
		var cols := rng.randi_range(1, 2)
		for c in cols:
			var h := 1 if rng.randf() < 0.45 else 2
			var z := -7.4 - rng.randf_range(0, 0.4)
			for k in h:
				var box := _put("container_%d" % rng.randi_range(0, 3), Vector3(x + c * 6.25, k * 2.6, z), PI if rng.randf() < 0.5 else 0.0)
				box.rotation.y += rng.randf_range(-0.02, 0.02)
		if rng.randf() < 0.5:  # one turned end-on, further back, doors to the camera
			_put("container_%d" % rng.randi_range(0, 3), Vector3(x + cols * 6.25 + 2.5, 0, -9.5), PI * 0.5)
		x += cols * 6.25 + rng.randf_range(10.0, 16.0)
	# floodlights on the pier, crates, drums and coiled rope
	var lx := 6.0
	while lx < L:
		_put("dock_light", Vector3(lx, 0, -3.9))
		_light(_set, Vector3(lx, 4.4, -2.8), Color(1.0, 0.68, 0.35), 2.8, 13.0)
		_light(_set, Vector3(lx + 8.0, 3.0, 5.0), Color(0.45, 0.6, 1.0), 1.2, 10.0)  # cold light off the water
		lx += 16.0
	for i in int(L / 9.0):
		var px := rng.randf_range(0, L - 5)
		match i % 4:
			0: _put("crate", Vector3(px, 0, -3.6), rng.randf_range(0, 1))
			1: _put("rope_coil", Vector3(px, 0, -3.5))
			2:
				_put("barrel", Vector3(px, 0, -3.7))
			3:
				_put("crate", Vector3(px, 0, -3.7), 0.3)
				_put("crate", Vector3(px + 0.1, 0.6, -3.7), 1.0)
	_make_rain(900, 0.12)


func _build_rooftops(e: BrawlEngine, rng: RandomNumberGenerator) -> void:
	var L := e.level.length + 30.0
	Look.fog(_env, Color(0.12, 0.08, 0.19), 0.006)
	var tar := _wet_ground("gravel", Color(0.251, 0.235, 0.213), Color(0.15, 0.15, 0.17), 0.45, 0.5)
	var brick := KnucklesPhoto.city().material("brick_red")
	var coping := KnucklesPhoto.city().material("stone")
	_strip(L, -0.1, 2.0, Vector3(0, 0.2, 18.0), tar)
	_strip(L, -10.3, -1.0, Vector3(0, 20.0, 10.0), brick)
	_strip(L, 0.55, -6.3, Vector3(0, 1.1, 0.35), brick)       # the parapet
	_strip(L, 1.15, -6.3, Vector3(0, 0.1, 0.5), coping)
	_strip(L, 0.08, -5.95, Vector3(0, 0.16, 0.3), coping)      # the flashing along its foot
	# the kit between the fight and the parapet
	var x := -6.0
	var kinds := ["water_tank", "ac_unit", "vents", "antenna", "stair_hut", "ac_unit", "vents"]
	while x < L:
		var kind: String = _pick(rng, kinds)
		var zz := -4.6 if kind in ["water_tank", "stair_hut"] else -4.2
		var n := _put(kind, Vector3(x, 0, zz), 0.0 if kind in ["stair_hut", "water_tank"] else rng.randf_range(-0.2, 0.2))
		if kind == "stair_hut":
			_dress(n, {"brick": brick})
			_light(_set, Vector3(x, 2.4, zz + 2.0), Color(1.0, 0.8, 0.55), 1.5, 6.0)
		x += rng.randf_range(7.0, 12.0)
	# neon tubes on the parapet, each lighting its stretch of roof, and string lights sagging between poles
	var lx := 0.0
	var k := 0
	var tube := CylinderMesh.new()
	tube.top_radius = 0.035
	tube.bottom_radius = 0.035
	tube.height = 2.4
	tube.radial_segments = 10
	while lx < L:
		var c := NEON[k % NEON.size()]
		for j in 2:
			var t := MeshInstance3D.new()
			t.mesh = tube
			t.material_override = _neon(c if j == 0 else NEON[(k + 2) % NEON.size()], 2.6)
			t.position = Vector3(lx, 1.45 + j * 0.2, -6.08)
			t.rotation.z = PI * 0.5
			_set.add_child(t)
		_light(_set, Vector3(lx, 2.4, -4.5), c, 2.4, 11.0)
		_light(_set, Vector3(lx + 5.0, 5.0, 3.0), Color(0.55, 0.6, 1.0), 1.0, 12.0)  # moonlit fill
		_light(_set, Vector3(lx + 5.0, 2.5, 6.5), NEON[(k + 3) % NEON.size()].lerp(Color.WHITE, 0.3), 2.2, 9.0)  # signs behind the camera
		lx += 10.0
		k += 1
	_string_lights(L)
	# the neighbours' roofs, lower, with a billboard and water towers; then the skyline
	var nx := -20.0
	var b := 0
	while nx < L + 20:
		var w := rng.randf_range(14, 24)
		var h := rng.randf_range(-6.0, -2.0)
		_box(_set, Vector3(nx + w * 0.5, h - 20.0, -16.0), Vector3(w - 0.5, 40.0, 16.0), brick)
		_box(_set, Vector3(nx + w * 0.5, h + 0.5, -8.2), Vector3(w - 0.5, 1.0, 0.4), brick)
		if b % 2 == 0:
			var bb := _put("billboard_%d" % ((b / 2) % 2), Vector3(nx + w * 0.5, h, -14.0))
			var c: Color = _pick(rng, NEON)
			_dress(bb, {"neon": _neon(c), "neon2": _neon(_pick(rng, NEON), 2.2)})
			_light(_set, Vector3(nx + w * 0.5, h + 4.0, -11.0), c, 3.0, 14.0)
		else:
			_put("water_tank", Vector3(nx + w * 0.3, h, -12.0))
			_put("water_tank", Vector3(nx + w * 0.65, h, -15.0))
		nx += w
		b += 1
	_skyline(30.0, -12.0, -95.0, 50.0, 0.55)
	for i in 12:
		var tx := rng.randf_range(-40, L + 40)
		var th := rng.randf_range(-4, 12)
		var tz := rng.randf_range(-80, -32)
		var tw := rng.randf_range(6, 12)
		_tower(Vector3(tx, -30.0, tz), Vector3(tw, th + 30.0, tw * rng.randf_range(0.7, 1.3)), float(i), 0.3)
		_box(_set, Vector3(tx, th + 0.15, tz), Vector3(0.3, 0.3, 0.3), _glow(Color(1, 0.1, 0.1), 6.0))
		if rng.randf() < 0.15:  # a neon crown on some towers
			_box(_set, Vector3(tx, th - 1.0, tz + tw * 0.5 + 0.1), Vector3(tw * 0.9, 0.25, 0.1), _neon(_pick(rng, NEON), 2.2))
	_make_rain(900, 0.12)


## Warm bulbs on a wire, sagging between poles along the parapet (one multimesh).
func _string_lights(L: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var s := SphereMesh.new()
	s.radius = 0.06
	s.height = 0.12
	s.radial_segments = 8
	s.rings = 4
	mm.mesh = s
	var span := 8.0
	var per := 14
	var n := int(L / span) + 2
	mm.instance_count = n * per
	for i in n:
		for j in per:
			var t := float(j) / per
			var px := -4.0 + (i + t) * span
			var py := 2.9 - 0.7 * 4.0 * t * (1.0 - t)
			mm.set_instance_transform(i * per + j, Transform3D(Basis(), Vector3(px, py, -5.9)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _glow(Color(1.0, 0.8, 0.5), 3.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_set.add_child(mi)
	var wire := _glow(Color(0.05, 0.05, 0.05), 0.0)
	for i in n:
		_box(_set, Vector3(-4.0 + i * span, 1.6, -6.0), Vector3(0.06, 3.2, 0.06), wire)


# ------------------------------------------------------------------ fighters and items

func _fighter_node(f: Dictionary) -> Dictionary:
	var name: String = "hero_a" if f["player"] == 0 else ("hero_b" if f["player"] == 1 else MODEL.get(f["kind"], "thug"))
	var n := _scene(name)
	_set.add_child(n)
	var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
	for a in ap.get_animation_list():
		ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR if a in ["idle", "walk", "grab", "held"] else Animation.LOOP_NONE
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 1 | (1 << (FIGHTER_LAYER - 1))
	var skel: Skeleton3D = n.find_child("Skeleton3D", true, false)
	var slot: BoneAttachment3D = null
	if skel:
		slot = BoneAttachment3D.new()
		slot.bone_name = "hand.R"
		skel.add_child(slot)
	return {"node": n, "anim": ap, "slot": slot, "weapon": "", "wnode": null, "last": "", "build": BUILD.get(name, 1.0), "from": Vector3.INF, "to": Vector3.INF, "stamp": -1.0}


func _set_weapon(d: Dictionary, kind: String) -> void:
	if d["weapon"] == kind:
		return
	if d["wnode"]:
		d["wnode"].queue_free()
		d["wnode"] = null
	d["weapon"] = kind
	if kind != "" and d["slot"]:
		var w := _scene(kind)
		w.position = Vector3(-0.012, 0.075, -0.07)  # in the fist: the grip runs along the hand's local +Z
		d["slot"].add_child(w)
		d["wnode"] = w


func _anim_for(f: Dictionary) -> String:
	match f["state"]:
		B.S.WALK: return "walk"
		B.S.JUMP: return "jump_kick" if f["attack"] == "jump_kick" else "jump"
		B.S.ATTACK:
			var a: String = f["attack"]
			return {"knife": "punch", "crate": "bat", "charge": "walk"}.get(a, a)
		B.S.HITSTUN: return "hit"
		B.S.DOWN: return "ko" if f["hp"] <= 0 else "down"
		B.S.GETUP: return "getup"
		B.S.GRABBED: return "held"
		B.S.GRABBING: return "grab"
		B.S.THROWN: return "thrown"
		B.S.DEAD: return "ko"
	return "idle"


# ------------------------------------------------------------------ events

func _on_event(kind: String, d: Dictionary) -> void:
	var e := game.engine
	match kind:
		"hit":
			var by := e.by_id(d["id"])
			var heavy: bool = d["damage"] >= 14
			_fx.hit(d["pos"] + Vector3(0, 0, 0.3), heavy, float(by.get("facing", 1)))
			_shake = maxf(_shake, 0.45 if heavy else 0.18)
			_punch = maxf(_punch, 1.0 if heavy else 0.35)
			var v := e.by_id(d["target"])
			if not v.is_empty() and v["player"] < 0:
				_last_down = d["target"]
		"knockdown", "slam":
			_splash(d["pos"], 1.0 if kind == "slam" else 0.6)
			_fx.splash(d["pos"] + Vector3(0, 0.08, 0), kind == "slam")
			if kind == "slam":
				_shake = 0.7
				_punch = 1.0
		"ko":
			_fx.ko(d["pos"] + Vector3(0, 0.5, 0))
		"weapon_break":
			var f := e.by_id(d["id"])
			if not f.is_empty():
				_fx.splinters(f["pos"] + Vector3(f["facing"] * 0.8, 1.2, 0))


func _splash(at: Vector3, strength: float) -> void:
	_splashes.pop_back()
	_splashes.push_front(Vector4(at.x, at.z, 0.0, strength))


## Everything the stage will need is drawn once, tiny, behind the loading screen: no stop when it first appears.
func _warm(e: BrawlEngine) -> void:
	var box := Node3D.new()
	_set.add_child(box)
	box.position = Vector3(_cam_x, 1.2, 0.0)
	var kinds := {"bat": 1, "knife": 1, "crate": 1, "hero_a": 1, "hero_b": 1}
	for w in e.level.waves:
		for f in w["enemies"]:
			kinds[MODEL.get(f["kind"], "thug")] = 1
	for m: String in kinds:
		var n := _scene(m)
		n.scale = Vector3.ONE * 0.003
		box.add_child(n)
	for tex in ["glow", "smoke", "soft"]:
		_fx.burst(box.position, Color.BLACK, 1, 0.1, 0.1, 0.001, 0.0, 0.0, 1.0, tex)
	get_tree().create_timer(0.5).timeout.connect(box.queue_free)


# ------------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	var e := game.engine
	if e == null or _set == null:
		return
	_time += delta
	var pace: float = 0.0 if game.frozen() else game.pace
	var alive := {}
	for f in e.fighters:
		alive[f["id"]] = true
		if not _nodes.has(f["id"]):
			_nodes[f["id"]] = _fighter_node(f)
		var d: Dictionary = _nodes[f["id"]]
		var n: Node3D = d["node"]
		if d["stamp"] != e.time:                  # between two ticks: slow motion stays smooth
			d["from"] = d["to"] if (d["to"] as Vector3).distance_to(f["pos"]) < 0.8 else f["pos"]
			d["to"] = f["pos"]
			d["stamp"] = e.time
		n.position = (d["from"] as Vector3).lerp(d["to"], game.alpha)
		if pace == 0.0 and f["state"] in [B.S.HITSTUN, B.S.DOWN]:
			n.position.x += sin(_time * 190.0) * 0.022           # the blow shakes whoever takes it
		var won: bool = e.phase == B.Phase.CLEAR and f["player"] >= 0 and f["alive"]
		n.rotation.y = lerp_angle(n.rotation.y, 0.25 * f["facing"] if won else PI * 0.5 * f["facing"], 1.0 - exp(-delta * (5.0 if won else 20.0)))
		var a := "victory" if won and game.end_time > 0.25 else _anim_for(f)
		var ap: AnimationPlayer = d["anim"]
		if a != d["last"] or (f["state"] == B.S.ATTACK and f["t"] < 0.02):
			ap.play(a, 0.06, 1.3 if f["state"] == B.S.ATTACK else 1.0)
			if a == "down" and d["last"] == "thrown":
				ap.seek(0.4, true)  # a throw lands straight into the fall's landing
			d["last"] = a
		if a == "walk":  # the jog's feet keep pace with the ground
			var v: Vector3 = f["vel"]
			ap.speed_scale = clampf(Vector2(v.x, v.z).length() / (JOG_SPEED * d["build"]), 0.6, 1.8) * pace
		else:
			ap.speed_scale = pace
		_set_weapon(d, f["weapon"])
		# the fallen sink away once the fight has moved on; blinking while invulnerable
		n.visible = not (f["invuln"] > 0.0 and fmod(_time, 0.12) >= 0.07)
		if f["state"] == B.S.DEAD and not ap.is_playing() and f["player"] < 0:
			d["gone"] = d.get("gone", 0.0) + delta
			n.position.y = -0.5 * smoothstep(2.0, 4.0, d["gone"])
			n.visible = d["gone"] < 4.0
	# items on the ground
	var seen := {}
	for it in e.items:
		seen[it["id"]] = true
		if not _items.has(it["id"]):
			var n := _scene(it["kind"])
			n.position = it["pos"] + Vector3(0, 0.05, 0)
			n.rotation = Vector3(PI * 0.5 if it["kind"] != "crate" else 0.0, randf() * TAU, 0)
			_set.add_child(n)
			_items[it["id"]] = n
	for id in _items.keys():
		if not seen.has(id):
			_items[id].queue_free()
			_items.erase(id)
	for f in _flicker:  # buzzing signs: mostly on, dropping out in short stutters
		var ph: float = _time * 1.7 + f[1]
		(f[0] as ShaderMaterial).set_shader_parameter("on", 0.1 if fmod(ph, 6.0) < 0.35 and sin(ph * 60.0) > -0.2 else 1.0)
	_ground(delta * pace, e)
	_place_camera(delta, e)
	if _rain:
		_rain.position = Vector3(_cam_x + 1.0, 8.5, -1.0)


## Who stands on the wet ground (a soft shadow under each) and what fell into it.
func _ground(delta: float, e: BrawlEngine) -> void:
	var on: Array[Vector4] = []
	for f in e.fighters:
		var d: Dictionary = _nodes.get(f["id"], {})
		if d.is_empty() or not (d["node"] as Node3D).visible or on.size() >= 14:
			continue
		var n: Node3D = d["node"]
		var lying: bool = f["state"] in [B.S.DOWN, B.S.DEAD]
		on.append(Vector4(n.position.x - (0.6 * f["facing"] if lying else 0.0), n.position.z, 1.0 if lying else 0.5, 0.75 * clampf(1.0 - n.position.y * 0.5, 0.2, 1.0)))
	while on.size() < 14:
		on.append(Vector4(0, 0, 1, 0))
	for i in _splashes.size():
		_splashes[i].z = minf(_splashes[i].z + delta * 0.8, 1.0)
	for m in _grounds:
		m.set_shader_parameter("body", on)
		m.set_shader_parameter("splash", _splashes)


func _place_camera(delta: float, e: BrawlEngine) -> void:
	_cam_x = lerpf(_cam_x, e.scroll + e.view_width * 0.5, 1.0 - exp(-delta * 4.0))
	_shake = maxf(0.0, _shake - delta * 3.0)
	_punch = maxf(0.0, _punch - delta * 6.0)
	var s := _shake * _shake * (0.25 if Settings.camera_shake else 0.0)
	var j := Vector3(sin(_time * 70.0), sin(_time * 61.0), 0) * s
	var at := Transform3D(Basis(), Vector3(_cam_x, 2.45, 10.3 - 0.10 * _punch)).looking_at(Vector3(_cam_x, 1.85, -0.3))
	var fov := 42.0
	var near: bool = game.ending or e.phase == B.Phase.CLEAR
	_close = move_toward(_close, 1.0 if near else 0.0, delta / (0.55 if near else 1.0))
	if _close > 0.0:
		var c := _close_up(delta, e)
		var k := smoothstep(0.0, 1.0, _close)
		at = at.interpolate_with(c, k)
		fov = lerpf(fov, 34.0, k)
	_camera.transform = at
	_camera.position += j * (1.0 - 0.7 * _close)
	_camera.fov = fov
	if _camera.attributes:
		(_camera.attributes as CameraAttributesPractical).dof_blur_far_enabled = _close > 0.15
	# the same eye under the ground
	var size := Vector2i(get_viewport().get_visible_rect().size * get_viewport().get_screen_transform().get_scale() * (0.35 if Look.compat() else 0.5))
	size = size.clamp(Vector2i(64, 64), Vector2i(1280, 720))
	if _mirror.size != size:
		_mirror.size = size
	var look := -_camera.basis.z
	var p := _camera.position
	_mirror_cam.transform = Transform3D(Basis(), Vector3(p.x, -p.y, p.z)).looking_at(Vector3(p.x + look.x, -p.y - look.y, p.z + look.z))
	_mirror_cam.fov = fov


## Near the last one to fall, then slowly round the winners.
func _close_up(delta: float, e: BrawlEngine) -> Transform3D:
	var to := _focus
	var won := e.phase == B.Phase.CLEAR
	if won:
		to = Vector3.ZERO
		var n := 0
		for f in e.players():
			if f["alive"] and _nodes.has(f["id"]):
				to += (_nodes[f["id"]]["node"] as Node3D).position
				n += 1
		to = to / maxf(n, 1)
		_orbit += delta
	elif _nodes.has(_last_down):
		to = (_nodes[_last_down]["node"] as Node3D).position
	_focus = to if _close < 0.05 else _focus.lerp(to, 1.0 - exp(-delta * (2.2 if won else 9.0)))
	var spread := 0.0
	if won:
		for f in e.players():
			if f["alive"]:
				spread = maxf(spread, absf(f["pos"].x - to.x))
	var a := (-0.42 + 0.16 * _orbit) if won else -0.30
	var far := 3.9 + spread * 1.5
	var from := _focus + Vector3(sin(a) * far, 0.95 + 0.06 * _orbit, cos(a) * far)
	from.z = maxf(from.z, KERB + 1.5)
	return Transform3D(Basis(), from).looking_at(_focus + Vector3(0, 1.08 if won else 0.9, 0))
