class_name CaveView3D
extends Node3D
## The photographic view of a running cave: a cut through the ground, seen from the front. Cell (x, y) sits at
## (x, -y, 0), things stand out toward the camera, gravity points down the screen. It only reads the engine; the rules
## stay in CaveEngine. Objects glide between cells using the engine's move list, so motion is smooth at any frame rate.
## The earth is one surface shaped by a small map (shaders/earth.gdshader); bricks, stones, gems and insects are drawn
## by the hundred with multimeshes; the miner and the way out are models of their own.

const E = preload("res://games/glimmerdeep/engine/cave_elements.gd")
const D = preload("res://games/glimmerdeep/engine/cave_directions.gd")
const MODELS := "res://games/glimmerdeep/art/models/"

enum Kind { DIRT, BRICK, STEEL, BOULDER, DIAMOND, FIREFLY, BUTTERFLY, AMOEBA, MAGIC, GATE, PORTAL, HERO, BLAST, OTHER }

const MARGIN := Vector2i(14, 10)      ## cells of rock drawn around the cave
const FINE := 13                       ## points of the earth's sheet along a cell
const BOULDERS := 4
const PEBBLES := 3
const ROLL := 1.9                      ## how far a boulder turns when it rolls one cell (its size, in radians)
const HERO := 0.53                     ## the size of a man of 1.8 m in cells
const KEY_DIR := Vector3(-0.45, 0.62, 0.64)

@export var game: CaveGame

var _mm := {}                          ## name -> MultiMeshInstance3D
var _counts := {}
var _came_from := {}                   ## cell index -> previous cell (Vector2) for objects that moved in the last frame
var _ids := {}                         ## cell index -> which stone or gem lies there: it keeps its shape as it moves
var _turned := {}                      ## stone id -> how far it has rolled so far
var _next_id := 1
var _camera: Camera3D
var _lamp: OmniLight3D
var _beam: SpotLight3D
var _on_hero: OmniLight3D
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _trauma := 0.0
var _time := 0.0
var _hatch_zoom := 1.0
var _fx: CaveEffects
var _hero_facing := 1.0
var _landed := {}                      ## cell index -> time an object landed there (for the bounce)
var _env: Environment
var _key: DirectionalLight3D
## Two-player race: the other player's game, drawn here as a see-through ghost of their hero in their colour.
var ghost: CaveGame
var ghost_color := Color(0.4, 0.8, 1.0)
var _ghost_node: GlimmerMiner
var _ghost_since := 9.0
var _ghost_cell := Vector2i(-1, -1)
var _ghost_from := Vector2i(-1, -1)
# the earth
var _earth: Node3D
var _earth_mat: ShaderMaterial
var _slime_mat: ShaderMaterial
var _slime: Node3D
var _slime_tiles: Array = []           ## [sheet, the cells it covers]: hidden where nothing lives
var _live := PackedInt32Array()        ## the cells to draw each frame: cell, element, kind
var _map_image: Image
var _map_tex: ImageTexture
var _map_now := PackedFloat32Array()   ## what is drawn, two values a texel (soil, slime)
var _map_goal := PackedFloat32Array()
var _moving_texels := {}               ## those not yet what they should be
var _seen := PackedInt32Array()        ## the engine's map as last read, what each cell holds and its kind
var _elements := PackedInt32Array()
var _kinds := PackedInt32Array()
const EACH_FRAME := ["gem", "butterfly", "firefly", "portal", "leaf", "beyond", "blast", "other", "halo", "boulder_0", "boulder_1", "boulder_2", "boulder_3"]
const WALLS := [Kind.BRICK, Kind.STEEL, Kind.MAGIC]
var _size := Vector2i.ZERO
var _brick_mat: ShaderMaterial
var _hero: GlimmerMiner
var _hero_dir := Vector2i.ZERO         ## where he is going this frame, and went the one before
var _hero_was := Vector2i.ZERO
var _hero_yaw := 0.0
var _hero_pushes := false
var _hero_still := 0.0
var _exit_light: OmniLight3D
var _door := Vector2(-99, -99)         ## where the ground opens on a way in or out
var _shade_mat: ShaderMaterial         ## the same earth, seen only by the lights
var _finale: GlimmerFinale
var _next_finale: GlimmerFinale        ## built with the cave, shown when it is cleared
var _leaving := -1.0                   ## seconds since he went out by the door, his cave cleared
var _open := 0.0                       ## how far the way out has swung open
var _view_was := []
var _put_away: Array[Node] = []
const GOODBYE := 1.7                   ## seconds at the door before the last scene
## The Descent: each cave deeper down has its own earth, air and light.
const THEMES := [
	{"soil": Color(0.45, 0.325, 0.22), "rock": Color(0.29, 0.26, 0.24), "grit": 0.45, "damp": 0.2, "brick": Color(1.0, 0.86, 0.78), "lamp": Color(1.0, 0.78, 0.5), "key": Color(1.0, 0.93, 0.84), "fog": Color(0.05, 0.045, 0.04)},
	{"soil": Color(0.56, 0.42, 0.26), "rock": Color(0.42, 0.36, 0.28), "grit": 0.7, "damp": 0.1, "brick": Color(1.0, 0.88, 0.75), "lamp": Color(1.0, 0.78, 0.48), "key": Color(1.0, 0.95, 0.86), "fog": Color(0.06, 0.05, 0.035)},
	{"soil": Color(0.3, 0.215, 0.16), "rock": Color(0.25, 0.22, 0.21), "grit": 0.4, "damp": 0.45, "brick": Color(0.9, 0.78, 0.7), "lamp": Color(1.0, 0.68, 0.38), "key": Color(0.95, 0.9, 0.88), "fog": Color(0.04, 0.03, 0.02)},
	{"soil": Color(0.4, 0.36, 0.23), "rock": Color(0.3, 0.31, 0.26), "grit": 0.35, "damp": 0.35, "brick": Color(0.95, 0.85, 0.78), "lamp": Color(1.0, 0.82, 0.58), "key": Color(1.0, 0.96, 0.88), "fog": Color(0.035, 0.045, 0.035)},
	{"soil": Color(0.34, 0.33, 0.35), "rock": Color(0.27, 0.28, 0.32), "grit": 0.5, "damp": 0.4, "brick": Color(0.85, 0.8, 0.85), "lamp": Color(1.0, 0.85, 0.7), "key": Color(0.88, 0.92, 1.0), "fog": Color(0.03, 0.033, 0.05)},
	{"soil": Color(0.32, 0.31, 0.2), "rock": Color(0.25, 0.27, 0.21), "grit": 0.35, "damp": 0.6, "brick": Color(0.85, 0.82, 0.72), "lamp": Color(1.0, 0.86, 0.6), "key": Color(0.94, 1.0, 0.9), "fog": Color(0.03, 0.045, 0.03)},
	{"soil": Color(0.6, 0.52, 0.42), "rock": Color(0.47, 0.44, 0.4), "grit": 0.65, "damp": 0.1, "brick": Color(1.05, 0.88, 0.8), "lamp": Color(1.0, 0.84, 0.62), "key": Color(1.0, 0.96, 0.9), "fog": Color(0.055, 0.05, 0.045)},
	{"soil": Color(0.46, 0.24, 0.16), "rock": Color(0.33, 0.22, 0.19), "grit": 0.55, "damp": 0.25, "brick": Color(0.95, 0.76, 0.68), "lamp": Color(1.0, 0.66, 0.4), "key": Color(1.0, 0.9, 0.82), "fog": Color(0.06, 0.03, 0.022)},
]


func _ready() -> void:
	_view_was = [get_viewport().msaa_3d, get_viewport().use_taa, get_viewport().screen_space_aa]
	get_viewport().msaa_3d = Viewport.MSAA_4X     # small things move fast here: blending frames would smear them
	get_viewport().use_taa = false
	_build_environment()
	_build_pieces()
	if game.player == 0:
		GlimmerFinale.warm()
	_fx = CaveEffects.new()
	add_child(_fx)
	game.cave_started.connect(_on_cave_started)
	game.frame_done.connect(_on_frame_done)
	game.cave_finished.connect(_on_cave_finished)
	if game.engine:
		_on_cave_started(game.engine)


# ---------------------------------------------------------------- setup

func _build_environment() -> void:
	var env := Photo.environment(GlimmerPhoto.T + "cellar.hdr", 0.62, 1.15, 150.0)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.009, 0.008)
	env.ssao_radius = 0.55
	env.ssao_intensity = 2.4
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.3
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.tonemap_exposure = 1.2
	_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_key = DirectionalLight3D.new()
	_key.basis = Basis.looking_at(-KEY_DIR, Vector3.UP)
	_key.light_energy = 1.55
	_key.light_angular_distance = 1.2
	_key.shadow_enabled = true
	_key.shadow_bias = 0.03
	_key.shadow_normal_bias = 1.2
	_key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_key.directional_shadow_max_distance = 40.0
	add_child(_key)

	_lamp = OmniLight3D.new()
	_lamp.light_energy = 4.2
	_lamp.omni_range = 9.0
	_lamp.omni_attenuation = 1.1
	_lamp.shadow_enabled = false
	_lamp.light_cull_mask = 1          # not on him: so close it bleaches his clothes
	add_child(_lamp)
	_beam = SpotLight3D.new()          # the lamp on the helmet
	_beam.light_energy = 5.0
	_beam.spot_range = 7.0
	_beam.spot_angle = 34.0
	_beam.spot_angle_attenuation = 0.8
	_beam.shadow_enabled = true
	_beam.shadow_bias = 0.04
	add_child(_beam)
	_on_hero = OmniLight3D.new()       # what his own lamp would throw back at him: he must stand out from the earth
	_on_hero.light_cull_mask = 2
	_on_hero.light_energy = 1.0 if Look.compat() else 3.0      # the browser's renderer burns him white
	_on_hero.light_specular = 0.6
	_on_hero.omni_range = 3.5
	_on_hero.omni_attenuation = 0.6
	add_child(_on_hero)
	_exit_light = OmniLight3D.new()
	_exit_light.light_color = Color(1.0, 0.86, 0.62)
	_exit_light.omni_range = 5.0
	_exit_light.light_energy = 0.0
	add_child(_exit_light)

	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.current = true
	add_child(_camera)


static func _mesh_from_scene(path: String) -> Mesh:
	var root := (load(path) as PackedScene).instantiate()
	var found: Mesh = null
	for n in root.find_children("*", "MeshInstance3D", true, false):
		found = (n as MeshInstance3D).mesh
		break
	root.free()
	return found


## The way out: a short low passage behind the door, its far end full of daylight that slides along the walls.
static func _passage() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const DEPTH := 10
	const ROUND := 24
	for j in DEPTH + 1:
		var d := float(j) / DEPTH
		for i in ROUND + 1:
			var a := TAU * i / ROUND
			var e := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.45) * 0.38, signf(sin(a)) * pow(absf(sin(a)), 0.45) * 0.44)       # nearly square
			e *= 1.0 - 0.3 * d + 0.05 * sin(a * 5.0 + d * 9.0) * d
			var l := 0.08 + 1.0 * d * d * (1.25 if e.y < -0.2 else 0.8)
			st.set_color(Color(l, l, l))
			st.set_uv(Vector2(i * 0.05, d * 0.7))
			st.add_vertex(Vector3(e.x, e.y, -1.7 * d))
	for j in DEPTH:
		for i in ROUND:
			var a := j * (ROUND + 1) + i
			for k in [a, a + ROUND + 1, a + 1, a + 1, a + ROUND + 1, a + ROUND + 2]:
				st.add_index(k)
	var n := (DEPTH + 1) * (ROUND + 1)      # the daylight itself
	for q in [Vector2(-0.4, -0.45), Vector2(0.4, -0.45), Vector2(0.4, 0.45), Vector2(-0.4, 0.45)]:
		st.set_color(Color(7, 7, 7))
		st.set_uv(Vector2(0.4, 0.4) + q * 0.01)
		st.add_vertex(Vector3(q.x, q.y, -1.7))
	for k in [0, 1, 2, 0, 2, 3]:
		st.add_index(n + k)
	return st.commit()


func _pieces(n: String, mesh: Mesh, material: Material, shadow := true, custom := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = custom
	mm.mesh = mesh
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = material
	if not shadow:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	_mm[n] = inst
	_counts[n] = 0
	return inst


func _model(n: String) -> Mesh:
	return _mesh_from_scene(MODELS + n + ".glb")


static func _round_glow() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.4, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1), Color(0.45, 0.45, 0.45), Color(0.1, 0.1, 0.1), Color(0, 0, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	return t


func _build_pieces() -> void:
	_brick_mat = GlimmerPhoto.brick()
	for i in 3:
		_pieces("brick_%d" % i, _model("brick_%d" % i), _brick_mat, true, true)
	for i in 2:
		_pieces("half_%d" % i, _model("half_%d" % i), _brick_mat, true, true)
	var core := BoxMesh.new()
	core.size = Vector3.ONE
	var mortar := StandardMaterial3D.new()
	mortar.albedo_texture = GlimmerPhoto.tex("grit_col.jpg")
	mortar.normal_enabled = true
	mortar.normal_texture = GlimmerPhoto.tex("grit_nrm.jpg")
	mortar.uv1_triplanar = true
	mortar.uv1_world_triplanar = true
	mortar.uv1_scale = Vector3.ONE * 0.6
	mortar.albedo_color = Color(1.5, 1.4, 1.3)
	mortar.roughness = 1.0
	mortar.metallic_specular = 0.2
	_pieces("mortar", core, mortar)
	_pieces("iron", _model("tubbing"), GlimmerPhoto.worn("iron", "tubbing"))
	for i in BOULDERS:
		_pieces("boulder_%d" % i, _model("boulder_%d" % i), GlimmerPhoto.scan("boulder_%d" % i))
	for i in PEBBLES:
		_pieces("pebble_%d" % i, _model("pebble_%d" % i), GlimmerPhoto.scan("pebble"), false)
	_pieces("gem", _model("gem"), GlimmerPhoto.gem())
	_pieces("butterfly", _model("butterfly"), GlimmerPhoto.butterfly(), true, true)
	_pieces("firefly", _model("firefly"), GlimmerPhoto.firefly(), true, true)
	var portal := _pieces("portal", _model("portal"), null)
	var leaf := _pieces("leaf", _model("leaf"), null)
	for pair in [[portal, "portal"], [leaf, "leaf"]]:
		var mesh: Mesh = (pair[0] as MultiMeshInstance3D).multimesh.mesh.duplicate()
		for k in mesh.get_surface_count():
			mesh.surface_set_material(k, GlimmerPhoto.material_for(mesh.surface_get_material(k), pair[1]))
		(pair[0] as MultiMeshInstance3D).multimesh.mesh = mesh
	var beyond := _passage()
	var day := StandardMaterial3D.new()
	day.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	day.vertex_color_use_as_albedo = true
	day.cull_mode = BaseMaterial3D.CULL_DISABLED
	day.albedo_texture = GlimmerPhoto.tex("rock_col.jpg")
	_pieces("beyond", beyond, day, false)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 40
	ball.rings = 24
	var fire := ShaderMaterial.new()
	fire.shader = load(GlimmerPhoto.S + "blast.gdshader")
	fire.set_shader_parameter("t_cloud", GlimmerPhoto.tex("cloud.jpg"))
	_pieces("blast", ball, fire, false)
	var glow := QuadMesh.new()
	glow.size = Vector2.ONE
	var soft := StandardMaterial3D.new()
	soft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	soft.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	soft.vertex_color_use_as_albedo = true
	soft.albedo_texture = _round_glow()
	_pieces("halo", glow, soft, false)
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 0.8, 0.8)
	_pieces("other", box, GlimmerPhoto.worn("timber", ""))
	_hero = GlimmerMiner.new()
	add_child(_hero)
	for n in _hero.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).layers = 2


## The sheet of earth (and the one of slime), in squares of 8 cells so that only what is seen is drawn.
func _build_earth(w: int, h: int) -> void:
	if _earth:
		_earth.queue_free()
		_slime.queue_free()
	_size = Vector2i(w, h)
	var tw := w + MARGIN.x * 2
	var th := h + MARGIN.y * 2
	_map_image = Image.create(tw, th, false, Image.FORMAT_RGBA8)
	_map_tex = ImageTexture.create_from_image(_map_image)
	_map_now.resize(tw * th * 2)
	_map_goal.resize(tw * th * 2)
	_earth_mat = ShaderMaterial.new()
	_earth_mat.shader = load(GlimmerPhoto.S + "earth.gdshader")
	_slime_mat = ShaderMaterial.new()
	_slime_mat.shader = load(GlimmerPhoto.S + "slime.gdshader")
	for m in [_earth_mat, _slime_mat]:
		m.set_shader_parameter("t_map", _map_tex)
		m.set_shader_parameter("map_size", Vector2(tw, th))
		m.set_shader_parameter("map_from", -Vector2(MARGIN))
		m.set_shader_parameter("t_cloud", GlimmerPhoto.tex("cloud.jpg"))
	for k in ["soil", "grit", "rock"]:
		_earth_mat.set_shader_parameter("t_" + k, GlimmerPhoto.tex(k + "_col.jpg"))
		_earth_mat.set_shader_parameter("t_%s_n" % k, GlimmerPhoto.tex(k + "_nrm.jpg"))
	_earth = Node3D.new()
	_slime = Node3D.new()
	add_child(_earth)
	add_child(_slime)
	const TILE := 8
	var sheet := PlaneMesh.new()
	sheet.orientation = PlaneMesh.FACE_Z
	sheet.size = Vector2(TILE, TILE)
	sheet.subdivide_width = TILE * FINE - 1
	sheet.subdivide_depth = TILE * FINE - 1
	var fine := sheet.duplicate() as PlaneMesh       # the slime has a rounder skin
	fine.subdivide_width = TILE * 20 - 1
	fine.subdivide_depth = TILE * 20 - 1
	var rough := sheet.duplicate() as PlaneMesh      # what throws the shadows: the same shape, coarser
	rough.subdivide_width = TILE * 7 - 1
	rough.subdivide_depth = TILE * 7 - 1
	var shade := _earth_mat.duplicate() as ShaderMaterial
	_shade_mat = shade
	shade.shader = Shader.new()
	shade.shader.code = _earth_mat.shader.code.replace("spatial;", "spatial;\n#define ONLY_SHAPE")
	_slime_tiles.clear()
	for y in range(-MARGIN.y, h + MARGIN.y, TILE):
		for x in range(-MARGIN.x, w + MARGIN.x, TILE):
			for pair in [[_earth, _earth_mat], [_slime, _slime_mat]]:
				if pair[0] == _slime and (x + TILE < 0 or y + TILE < 0 or x > w or y > h):
					continue
				var mi := MeshInstance3D.new()
				mi.mesh = sheet
				mi.material_override = pair[1]
				mi.position = Vector3(x + TILE * 0.5 - 0.5, -y - TILE * 0.5 + 0.5, 0)
				mi.custom_aabb = AABB(Vector3(-TILE * 0.5, -TILE * 0.5, -0.8), Vector3(TILE, TILE, 1.8))
				pair[0].add_child(mi)
				if pair[0] == _slime:
					mi.mesh = fine
					_slime_tiles.append([mi, Rect2i(x - 1, y - 1, TILE + 2, TILE + 2)])
					continue
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var dark := mi.duplicate() as MeshInstance3D
				dark.mesh = rough
				dark.material_override = shade
				dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				pair[0].add_child(dark)


static func kind_of(e: int) -> int:
	match e:
		E.DIRT, E.DIRT2, E.DIRT_SLOPED_UP_RIGHT, E.DIRT_SLOPED_UP_LEFT, E.DIRT_SLOPED_DOWN_LEFT, \
				E.DIRT_SLOPED_DOWN_RIGHT, E.DIRT_BALL, E.DIRT_BALL_F, E.DIRT_LOOSE, E.DIRT_LOOSE_F:
			return Kind.DIRT
		E.BRICK, E.BRICK_SLOPED_UP_RIGHT, E.BRICK_SLOPED_UP_LEFT, E.BRICK_SLOPED_DOWN_LEFT, E.BRICK_SLOPED_DOWN_RIGHT, \
				E.BRICK_NON_SLOPED, E.BRICK_EATABLE, E.H_EXPANDING_WALL, E.V_EXPANDING_WALL, E.EXPANDING_WALL, \
				E.FALLING_WALL, E.FALLING_WALL_F:
			return Kind.BRICK
		E.MAGIC_WALL:
			return Kind.MAGIC
		E.STEEL, E.STEEL_SLOPED_UP_RIGHT, E.STEEL_SLOPED_UP_LEFT, E.STEEL_SLOPED_DOWN_LEFT, E.STEEL_SLOPED_DOWN_RIGHT, \
				E.STEEL_EXPLODABLE, E.STEEL_EATABLE, E.H_EXPANDING_STEEL_WALL, E.V_EXPANDING_STEEL_WALL, \
				E.EXPANDING_STEEL_WALL, E.PRE_STEEL_1, E.PRE_STEEL_2, E.PRE_STEEL_3, E.PRE_STEEL_4:
			return Kind.STEEL
		E.STONE, E.STONE_F, E.MEGA_STONE, E.MEGA_STONE_F, E.FLYING_STONE, E.FLYING_STONE_F, E.WAITING_STONE, \
				E.CHASING_STONE, E.NUT, E.NUT_F:
			return Kind.BOULDER
		E.DIAMOND, E.DIAMOND_F, E.FLYING_DIAMOND, E.FLYING_DIAMOND_F:
			return Kind.DIAMOND
		E.AMOEBA, E.AMOEBA_2:
			return Kind.AMOEBA
		E.PRE_OUTBOX, E.OUTBOX, E.PRE_INVIS_OUTBOX, E.INVIS_OUTBOX, E.INBOX:
			return Kind.GATE
		E.SPACE, E.LAVA:
			return -1
	if (E.FLAGS[e] & E.P_PLAYER) != 0 or (e >= E.PRE_PL_1 and e <= E.PRE_PL_3):
		return Kind.HERO
	if (e >= E.FIREFLY_1 and e <= E.FIREFLY_4) or (e >= E.ALT_FIREFLY_1 and e <= E.ALT_FIREFLY_4):
		return Kind.FIREFLY
	if (e >= E.BUTTER_1 and e <= E.BUTTER_4) or (e >= E.ALT_BUTTER_1 and e <= E.ALT_BUTTER_4):
		return Kind.BUTTERFLY
	if (e >= E.EXPLODE_1 and e <= E.EXPLODE_5) or (e >= E.PRE_DIA_1 and e <= E.PRE_DIA_5) \
			or (e >= E.NITRO_EXPL_1 and e <= E.NITRO_EXPL_4) or (e >= E.PRE_STONE_1 and e <= E.PRE_STONE_4):
		return Kind.BLAST
	return Kind.OTHER


# ---------------------------------------------------------------- game events

func _on_cave_started(engine: CaveEngine) -> void:
	_end_finale()
	if game.player == 0 and _next_finale == null:
		_next_finale = GlimmerFinale.new()
		_next_finale.build()
	if _size != Vector2i(engine.w, engine.h):
		_build_earth(engine.w, engine.h)
	var th: Dictionary = THEMES[game.cave_no % THEMES.size()] if game.pack else THEMES[0]
	_earth_mat.set_shader_parameter("soil_tint", th["soil"])
	_earth_mat.set_shader_parameter("rock_tint", th["rock"])
	_earth_mat.set_shader_parameter("grit", th["grit"])
	_earth_mat.set_shader_parameter("damp", th["damp"])
	_brick_mat.set_shader_parameter("tint", th["brick"])
	_lamp.light_color = th["lamp"]
	_on_hero.light_color = (th["lamp"] as Color).lerp(Color.WHITE, 0.6)
	_fx.soil = th["soil"]
	for i in BOULDERS:
		GlimmerPhoto.scan("boulder_%d" % i).set_shader_parameter("dust_col", th["soil"])
	GlimmerPhoto.scan("pebble").set_shader_parameter("dust_col", th["soil"])
	_beam.light_color = (th["lamp"] as Color).lerp(Color.WHITE, 0.4)
	_key.light_color = th["key"]
	_env.background_color = th["fog"]
	for n in _mm:
		var room := engine.w * engine.h
		if (n as String).begins_with("brick") or (n as String).begins_with("half"):
			room *= 8
		(_mm[n] as MultiMeshInstance3D).multimesh.instance_count = room
		(_mm[n] as MultiMeshInstance3D).multimesh.visible_instance_count = -1 if (n as String).begins_with("pebble") else 0
		(_mm[n] as MultiMeshInstance3D).custom_aabb = AABB(Vector3(-1, -engine.h - 1, -2), Vector3(engine.w + 2, engine.h + 2, 4))
	_came_from.clear()
	_ids.clear()
	_turned.clear()
	_next_id = 1
	_open = 0.0
	_hatch_zoom = 1.0
	_elements.resize(engine.w * engine.h)
	_map_goal.fill(1.0)
	for i in range(1, _map_goal.size(), 2):
		_map_goal[i] = 0.0
	_map_image.fill(Color(1, 1, 0))
	_read_cave(engine, true)
	_map_now = _map_goal.duplicate()
	var mid := Vector3(engine.w * 0.5 - 0.5, -engine.h * 0.5 + 0.5, 0.0)
	_cam_look = mid
	_cam_pos = mid + Vector3(0, 4, maxf(engine.w, engine.h * 1.8) * 1.05)
	_camera.position = _cam_pos
	_camera.look_at(_cam_look)


## The cave is cleared: time slows, the camera goes in to the door he left by, then to the trolley where his gems fall.
func _on_cave_finished(engine: CaveEngine, success: bool) -> void:
	if not success or game.player != 0:
		return
	game.linger_ms = (GOODBYE + GlimmerFinale.LASTS) * 1000.0
	_leaving = 0.0
	var gems := engine.diamonds_collected
	get_tree().create_timer(GOODBYE).timeout.connect(func():
		if _leaving < 0.0 or not game.finished:
			return
		_finale = _next_finale if _next_finale else GlimmerFinale.new()
		_next_finale = null
		_finale.gems = gems
		_finale.lamp = _lamp.light_color
		_finale.soil = _fx.soil
		for n in get_children():
			if n is Node3D and n.visible and n != _camera:
				n.visible = false
				_put_away.append(n)
		add_child(_finale))


func _end_finale() -> void:
	_leaving = -1.0
	if _finale:
		_finale.queue_free()
		_finale = null
		_camera.current = true
	for n in _put_away:
		n.visible = true
	_put_away.clear()


func _on_frame_done(engine: CaveEngine, _frame_ms: float) -> void:
	_came_from.clear()
	var ids := {}
	for m in engine.moves:
		var to_x: int = (m.x + D.DX[m.z] + engine.w) % engine.w
		var to_y: int = (m.y + D.DY[m.z] + engine.h) % engine.h
		var to := to_y * engine.w + to_x
		_came_from[to] = Vector2(m.x, m.y)
		var id: int = _ids.get(int(m.y) * engine.w + int(m.x), 0)
		if id:
			ids[to] = id
			if to_y == int(m.y):
				_turned[id] = float(_turned.get(id, 0.0)) + (ROLL if to_x < m.x else -ROLL)
	for i in ids:
		_ids[i] = ids[i]
	if engine.last_horizontal_direction == D.LEFT:
		_hero_facing = -1.0
	elif engine.last_horizontal_direction == D.RIGHT:
		_hero_facing = 1.0
	_hero_was = _hero_dir
	var here := engine.player_y * engine.w + engine.player_x
	var was = _came_from.get(here)
	_hero_dir = Vector2i(engine.player_x - int(was.x), engine.player_y - int(was.y)) if was != null else Vector2i.ZERO
	var ahead: int = here + _hero_dir.x
	_hero_pushes = _hero_dir.x != 0 and _came_from.has(ahead) and _came_from[ahead] == Vector2(engine.player_x, engine.player_y)
	_read_cave(engine)
	for ev in engine.events:
		_fx.on_event(ev, engine)
		if ev[0] == "effect" and ev[4]:
			_landed[int(ev[3]) * engine.w + int(ev[2])] = _time
		if ev[0] == "explosion":
			var hero_died: bool = (E.FLAGS[ev[1]] & E.P_PLAYER) != 0
			if Settings.camera_shake:
				_trauma = 1.0 if hero_died else minf(1.0, _trauma + 0.55)
			if hero_died:
				_slow_motion()


## Reads the cave once an engine frame, cell by cell, and only looks into the cells that changed: what the earth's map
## should show there (soil 1, walls half: soil leans on them but does not spill; the rest open), what moves, what is built.
func _read_cave(engine: CaveEngine, fresh := false) -> void:
	var count := engine.w * engine.h
	if fresh:
		_seen.resize(count)
		_seen.fill(-1)
		_kinds.resize(count)
		_kinds.fill(-2)      # nothing read yet
		_moving_texels.clear()
	_live.clear()
	var slime_changed := fresh
	var walls_changed := fresh
	var tw := _size.x + MARGIN.x * 2
	for i in count:
		var raw: int = engine.map[i]
		var kind := _kinds[i]
		if raw != _seen[i]:
			_seen[i] = raw
			var e := E.nonscanned_pair(raw)
			var was := kind
			kind = kind_of(e)
			_elements[i] = e
			if kind != was:
				_kinds[i] = kind
				slime_changed = slime_changed or kind == Kind.AMOEBA or was == Kind.AMOEBA
				walls_changed = walls_changed or kind in WALLS or was in WALLS
				if fresh or kind == Kind.DIRT or was == Kind.DIRT:
					_set_pebbles(i, kind == Kind.DIRT)
				var v := 0.0
				if kind == Kind.DIRT:
					v = 1.0
				elif kind in WALLS or kind == Kind.OTHER:
					v = 0.66 if kind == Kind.STEEL else 0.52
				elif kind == Kind.AMOEBA:
					v = 0.12
				var texel := (i / engine.w + MARGIN.y) * tw + i % engine.w + MARGIN.x
				_map_goal[texel * 2] = v
				_map_goal[texel * 2 + 1] = 1.0 if kind == Kind.AMOEBA else 0.0
				_moving_texels[texel] = true
		if kind >= 0 and kind != Kind.DIRT and kind != Kind.AMOEBA and kind not in WALLS:
			_live.append(i)
			_live.append(_elements[i])
			_live.append(kind)
	if walls_changed:
		_draw_walls(engine)
	if slime_changed:
		for tile in _slime_tiles:
			var area: Rect2i = tile[1]
			var here := false
			for y in range(maxi(area.position.y, 0), mini(area.end.y, engine.h)):
				for x in range(maxi(area.position.x, 0), mini(area.end.x, engine.w)):
					here = here or _kinds[y * engine.w + x] == Kind.AMOEBA
			(tile[0] as MeshInstance3D).visible = here


func _move_map(delta: float) -> void:
	if _moving_texels.is_empty():
		return
	var tw := _size.x + MARGIN.x * 2
	for i in _moving_texels.keys():
		var a := move_toward(_map_now[i * 2], _map_goal[i * 2], delta * 9.0)
		var b := move_toward(_map_now[i * 2 + 1], _map_goal[i * 2 + 1], delta * 2.2)
		_map_now[i * 2] = a
		_map_now[i * 2 + 1] = b
		_map_image.set_pixel(i % tw, i / tw, Color(a, 0.0, b))
		if a == _map_goal[i * 2] and b == _map_goal[i * 2 + 1]:
			_moving_texels.erase(i)
	_map_tex.update(_map_image)


# ---------------------------------------------------------------- drawing

static func _hash(a: float, b: float) -> float:
	var h := sin(a * 12.9898 + b * 78.233) * 43758.5453
	return h - floorf(h)


func _id_at(i: int) -> int:
	var id: int = _ids.get(i, 0)
	if id == 0:
		id = _next_id
		_next_id += 1
		_ids[i] = id
	return id


func _process(delta: float) -> void:
	var engine := game.engine
	if engine == null:
		return
	if _finale:
		return
	_time += delta
	_move_map(delta)
	var t := game.frame_progress
	for n in EACH_FRAME:
		_counts[n] = 0
	_door = Vector2(-99, -99)
	var hero_pos := Vector3(engine.player_x, -engine.player_y, 0)
	var hero_seen := false
	var hero_grow := 1.0
	var w := engine.w
	_open = move_toward(_open, 1.0 if engine.gate_open else 0.0, delta * 1.1)
	_exit_light.light_energy = 0.0
	for at in range(0, _live.size(), 3):
		var i := _live[at]
		var e := _live[at + 1]
		var kind := _live[at + 2]
		var x := i % w
		var y := i / w
		var pos := Vector3(x, -y, 0)
		var from = _came_from.get(i)
		if from != null:
			# the hero answers at once: his first step takes a third of a frame, then he runs evenly; things glide all along
			var k := t if kind != Kind.HERO or _hero_was == _hero_dir else clampf(t * 3.0, 0.0, 1.0)
			pos = Vector3(from.x, -from.y, 0).lerp(pos, k)
		var hop := 0.0
		var landed = _landed.get(i)
		if landed != null:
			var age: float = _time - landed
			if age < 0.3:
				hop = absf(sin(age / 0.3 * TAU * 0.75)) * exp(-age * 12.0) * 0.06
			else:
				_landed.erase(i)
		match kind:
			Kind.BOULDER:
				var id := _id_at(i)
				var roll: float = _turned.get(id, 0.0)
				if from != null and absf(from.x - x) > 0.1 and absf(from.x - x) < 1.5:
					roll -= (ROLL if from.x > x else -ROLL) * (1.0 - t)
				var rest := Basis(Vector3(_hash(id, 1.0) - 0.5, 1.0, _hash(id, 2.0) - 0.5).normalized(), _hash(id, 3.0) * TAU)
				var tone := 0.62 + 0.42 * _hash(id, 4.0)
				pos.y += hop
				_add("boulder_%d" % (id % BOULDERS), Transform3D((Basis(Vector3.BACK, roll) * rest).scaled(Vector3.ONE * (0.86 + 0.19 * _hash(id, 6.0))), pos), Color(tone, tone, tone))
			Kind.DIAMOND:
				var id := _id_at(i)
				var turn := _time * 0.9 + id * 2.4
				var b := Basis(Vector3.RIGHT, 0.62) * Basis(Vector3.BACK, 0.16 * sin(id * 1.7)) * Basis(Vector3.UP, turn) * Basis.from_scale(Vector3.ONE * 0.4)
				pos.y += hop + 0.1
				_add("gem", Transform3D(b, pos + Vector3(0, 0, 0.12)), Color(0.8 + 0.2 * _hash(id, 7.0), 0.95, 0.9 + 0.1 * _hash(id, 8.0)))
			Kind.FIREFLY, Kind.BUTTERFLY:
				var fly := "firefly" if kind == Kind.FIREFLY else "butterfly"
				var seed_ := _hash(_id_at(i), 5.0)
				var head := Vector2(x - from.x, from.y - y) if from != null else Vector2(0, 1)
				var yaw := atan2(-head.x, head.y)
				var b := Basis(Vector3.BACK, yaw) * Basis(Vector3.RIGHT, 1.05 if kind == Kind.BUTTERFLY else 1.3)
				pos += Vector3(0.04 * sin(_time * 5.0 + seed_ * 20.0), 0.05 * sin(_time * 7.0 + seed_ * 9.0), 0.15)
				_add(fly, Transform3D(b.scaled(Vector3.ONE * (1.15 if kind == Kind.BUTTERFLY else 1.45)), pos), Color.WHITE, Color(seed_, 0, 0))
				if kind == Kind.FIREFLY:
					var beat := 0.75 + 0.35 * sin(_time * 3.0 + seed_ * TAU)
					_add("halo", Transform3D(Basis.from_scale(Vector3.ONE * 1.5), pos + b * Vector3(0.0, 0.0, -0.28) + Vector3(0, 0, 0.1)), Color(1.0, 0.42, 0.1) * 0.6 * beat)
			Kind.HERO:
				hero_seen = true
				hero_pos = pos
				if e >= E.PRE_PL_1 and e <= E.PRE_PL_3:
					hero_grow = float(e - E.PRE_PL_1 + 1) / 4.0
			Kind.GATE:
				_draw_gate(e, pos)
			Kind.BLAST:
				var stage := _blast_stage(e)
				var k := (stage + t) / 5.0
				var hot := Color(1.0, 0.42, 0.1, 1.0 - k)
				if e >= E.PRE_DIA_1 and e <= E.PRE_DIA_5:
					hot = Color(0.25, 0.75, 1.0, 1.0 - k)
				_add("blast", Transform3D(Basis(Vector3.BACK, i * 1.3).scaled(Vector3.ONE * (0.95 + k * 0.9)), pos + Vector3(0, 0, 0.1)), hot)
			_:
				_add("other", Transform3D(Basis(), pos), Color.WHITE)
	if _leaving >= 0.0 and engine.player_state == CaveRendered.PlayerState.EXITED:
		_open = 1.0
		_draw_gate(E.OUTBOX, Vector3(engine.player_x, -engine.player_y, 0))      # the door he stands at
	for n in EACH_FRAME:
		(_mm[n] as MultiMeshInstance3D).multimesh.visible_instance_count = _counts[n]
	for m in [_earth_mat, _shade_mat]:
		m.set_shader_parameter("door", _door)
	_place_hero(hero_seen, hero_pos, hero_grow, delta)
	_update_ghost(delta)
	_update_camera(engine, hero_pos, delta)
	var alive := hero_seen and engine.player_state == CaveRendered.PlayerState.LIVING
	_lamp.position = hero_pos + Vector3(0.0, 0.35, 1.3)
	_lamp.visible = alive
	_on_hero.position = hero_pos + Vector3(-0.5 * _hero_facing, 0.7, 1.5)
	_beam.visible = alive
	if alive:             # the flame on his helmet: what the eye finds first
		_add("halo", Transform3D(Basis.from_scale(Vector3.ONE * (2.6 + 0.12 * sin(_time * 23.0))), _hero.flame.global_position + Vector3(0, 0, -0.22)), Color(1.0, 0.55, 0.18) * 2.4)
		_add("halo", Transform3D(Basis.from_scale(Vector3.ONE * 0.42), _hero.flame.global_position + Vector3(0, 0, 0.32)), Color(1.0, 0.72, 0.32) * 5.0)
		(_mm["halo"] as MultiMeshInstance3D).multimesh.visible_instance_count = _counts["halo"]
	_beam.global_position = _hero.flame.global_position
	_beam.look_at(_beam.position + _hero.flame.global_basis.z * Vector3(1, 1, 0.5) + Vector3(0, -0.12, 0.0), Vector3.UP if absf(_hero.flame.global_basis.z.normalized().y) < 0.95 else Vector3.RIGHT)
	var gem_mat := GlimmerPhoto.gem()
	gem_mat.set_shader_parameter("light", 1.6)       # seen from afar they must call
	gem_mat.set_shader_parameter("lamp_pos", _lamp.position)
	gem_mat.set_shader_parameter("lamp_col", _lamp.light_color if alive else Color.BLACK)
	_brick_mat.set_shader_parameter("magic_on", 1.0 if engine.magic_wall_state == 1 else 0.0)


func _place_hero(seen: bool, pos: Vector3, grow: float, delta: float) -> void:
	_hero.visible = seen
	if not seen:
		return
	var want := 0.45 * _hero_facing
	if _leaving >= 0.0:      # out of the cave: he turns to us and throws his arms up
		_hero_dir = Vector2i.ZERO
		pos.z += 0.3
	if _hero_dir == Vector2i.ZERO:
		_hero_still += delta
		_hero.pace()
		_hero.play("cheer" if _leaving >= 0.0 else "tap" if _hero_still > 1.6 else "idle", 0.15)
	else:
		_hero_still = 0.0
		if _hero_dir.x != 0:
			want = 1.3 * signf(_hero_dir.x)
			_hero.play("push" if _hero_pushes else "run", 0.06)
		else:
			want = PI + 0.3 * _hero_facing
			_hero.play("climb", 0.08)
		_hero.pace(game.engine.speed * 0.001 * (2.0 if _hero_dir.x != 0 else 2.6))      # two cells, or more, to a stride
	_hero_yaw = lerp_angle(_hero_yaw, want, 1.0 - exp(-delta * 16.0))
	_hero.transform = Transform3D(Basis(Vector3.UP, _hero_yaw).scaled(Vector3(1.1, 1.0, 1.1) * HERO * grow), pos + Vector3(0, -0.5, 0.26))


func _draw_gate(e: int, pos: Vector3) -> void:
	_add("portal", Transform3D(Basis(), pos), Color.WHITE)
	var out := e != E.INBOX
	if not out or _open > 0.0:
		_door = Vector2(pos.x, pos.y)
	var k := smoothstep(0.0, 1.0, _open) if out else 0.0
	# the door swings on its left post
	var hinge := Transform3D(Basis(Vector3.UP, -1.75 * k), pos + Vector3(-0.345, -0.06, -0.24))
	_add("leaf", hinge * Transform3D(Basis(), Vector3(0.345, 0.0, 0.0)), Color.WHITE)
	var glow := k * (1.0 + 0.12 * sin(_time * 3.0))
	if not out:
		glow = 0.25 + 0.25 * sin(_time * 6.0)
	_add("beyond", Transform3D(Basis(), pos + Vector3(0, -0.03, -0.2)), Color(1.0, 0.85, 0.62) * (0.02 + 1.5 * glow))
	_exit_light.position = pos + Vector3(0, 0.05, 0.25)
	_exit_light.light_energy = 3.2 * glow


## Bricks in running bond and iron panels: only when a wall changed.
func _draw_walls(engine: CaveEngine) -> void:
	for n in _counts:
		if (n as String).begins_with("brick") or (n as String).begins_with("half") or n in ["mortar", "iron"]:
			_counts[n] = 0
	var w := engine.w
	var h := engine.h
	var wall := PackedByteArray()
	wall.resize(w * h)
	for i in w * h:
		var k := _kinds[i]
		wall[i] = 1 if k == Kind.BRICK else 2 if k == Kind.MAGIC else 3 if k == Kind.STEEL else 0
	for y in h:
		for x in w:
			var i := y * w + x
			match wall[i]:
				1, 2:
					_brick_cell(x, y, wall, w, h)
				3:
					var turn := (int(_hash(x, y) * 4.0)) * PI * 0.5
					_add("iron", Transform3D(Basis.from_euler(Vector3((_hash(y, x) - 0.5) * 0.05, (_hash(x, y + 9.0) - 0.5) * 0.05, turn + (_hash(x + 5.0, y) - 0.5) * 0.02)), Vector3(x, -y, -0.03 * _hash(y + 3.0, x))), Color.WHITE)
	for n in _counts:
		if (n as String).begins_with("brick") or (n as String).begins_with("half") or n in ["mortar", "iron"]:
			(_mm[n] as MultiMeshInstance3D).multimesh.visible_instance_count = _counts[n]


## The stones stuck in one cell of soil: each cell has its own places in the multimeshes, so digging one touches no other.
func _set_pebbles(i: int, there: bool) -> void:
	var x := i % _size.x
	var y := i / _size.x
	for k in 3:
		var mm := (_mm["pebble_%d" % (k)] as MultiMeshInstance3D).multimesh
		var a := _hash(x + k * 17.0, y)
		if not there:       # what was dug out of here lies on the floor of the tunnel, if it has one
			var under := i + _size.x
			var lies := under < _kinds.size() and _kinds[i] == -1 and (_kinds[under] == Kind.DIRT or _kinds[under] in WALLS)
			if not lies:
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
				continue
			var q := Vector3(x + _hash(a, y) * 0.9 - 0.45, -y - 0.44 + 0.05 * a, _hash(y, a) * 0.6 - 0.3)
			mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(a * 40.0, a * 90.0, a * 60.0)).scaled(Vector3.ONE * (0.08 + 0.14 * a * a)), q))
			continue
		if a < 0.5:
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			mm.set_instance_color(i, Color.WHITE * 0.6)
			continue
		var s := 0.05 + 0.13 * pow(_hash(x, y + k * 11.0), 3.0)
		var p := Vector3(x + _hash(x * 3.1 + k, y) * 0.8 - 0.4, -y + _hash(x, y * 2.7 + k) * 0.8 - 0.4, 0.4 + 0.04 * _hash(y, x + k))
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(a * 40.0, a * 90.0, a * 60.0)).scaled(Vector3.ONE * s * 1.6), p))
		mm.set_instance_color(i, Color.WHITE * (0.42 + 0.4 * _hash(k, x + y * 3.0)))


func _brick_cell(x: int, y: int, wall: PackedByteArray, w: int, h: int) -> void:
	var solid := func(cx: int, cy: int) -> bool:
		return cx >= 0 and cy >= 0 and cx < w and cy < h and (wall[cy * w + cx] == 1 or wall[cy * w + cx] == 2)
	var left: bool = solid.call(x - 1, y)
	var right: bool = solid.call(x + 1, y)
	var magic := 1.0 if wall[y * w + x] == 2 else 0.0
	_add("mortar", Transform3D(Basis.from_scale(Vector3(1.0 if left and right else 0.97, 0.965, 0.9)), Vector3(x + (0.0 if left == right else (0.012 if right else -0.012)), -y, 0)), Color.WHITE)
	var behind: bool = not solid.call(x, y - 1) or not left or not right     # the second row shows from above and from the sides
	for r in 5:
		var py := -y + 0.4 - r * 0.2
		var spots := []      # [middle, whole]
		if (y * 5 + r) % 2 == 0:
			spots = [[-0.25, true], [0.25, true]]
		else:
			spots = [[0.0, true], [0.5, true] if right else [0.375, false]]
			if not left:
				spots.append([-0.375, false])
		for s in spots:
			for row in (2 if behind else 1):
				var px: float = x + s[0]
				var a := _hash(px * 7.3 + row * 3.0, py * 9.1)
				var b := _hash(py * 5.7, px * 3.3 + row)
				var jut := (a - 0.5) * 0.05 + (0.03 if b > 0.93 else 0.0)
				var xf := Transform3D(Basis.from_euler(Vector3((b - 0.5) * 0.06, (a - 0.5) * 0.08, (_hash(a, b) - 0.5) * 0.06)), Vector3(px, py, 0.25 - row * 0.5 + jut))
				var n := "brick_%d" % (int(a * 91.0) % 3) if s[1] else "half_%d" % (int(a * 91.0) % 2)
				_add(n, xf, Color.WHITE, Color(int(b * 31.99), 0.7 + 0.55 * a, int(a * 37.0) % 4, magic))


func _update_ghost(delta: float) -> void:
	if ghost == null or ghost.engine == null:
		return
	if _ghost_node == null:
		_ghost_node = GlimmerMiner.new()
		add_child(_ghost_node)
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = "shader_type spatial;\nrender_mode unshaded, depth_prepass_alpha;\nuniform vec4 c : source_color;\nvoid fragment() { ALBEDO = c.rgb * (0.6 + 0.9 * pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0)); ALPHA = c.a; }"
		m.set_shader_parameter("c", Color(ghost_color, 0.42))
		for n in _ghost_node.find_children("*", "MeshInstance3D", true, false):
			(n as MeshInstance3D).material_override = m
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var e := ghost.engine
	var alive := e.player_state == CaveRendered.PlayerState.LIVING
	_ghost_node.visible = alive and e.hatched
	var cell := Vector2i(e.player_x, e.player_y)
	if cell != _ghost_cell:  # glide from the last cell like the heroes do, a third of a step
		_ghost_from = _ghost_cell if _ghost_cell.distance_to(cell) < 1.5 else cell
		_ghost_cell = cell
		_ghost_since = 0.0
	var k := clampf(ghost.frame_progress * 3.0, 0.0, 1.0)
	var p := Vector2(_ghost_from).lerp(Vector2(cell), k)
	var step := _ghost_cell - _ghost_from
	_ghost_since += delta
	var runs := _ghost_since < e.speed * 0.0015
	_ghost_node.play(("run" if step.x != 0 else "climb") if runs else "idle")
	_ghost_node.pace(e.speed * 0.002 if runs else 0.0)
	var yaw := (1.3 * signf(step.x) if step.x != 0 else PI) if runs else 0.4
	_ghost_node.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * HERO), Vector3(p.x, -p.y - 0.5, 0.26))


## A short slow-motion when the hero dies (the whole game slows down, then eases back).
func _slow_motion() -> void:
	Engine.time_scale = 0.25
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_interval(0.6)
	tw.tween_method(func(v: float): Engine.time_scale = v, 0.25, 1.0, 0.5)


func _exit_tree() -> void:
	if _next_finale:
		_next_finale.free()
		_next_finale = null
	Engine.time_scale = 1.0
	var v := get_viewport()
	v.msaa_3d = _view_was[0]
	v.use_taa = _view_was[1]
	v.screen_space_aa = _view_was[2]


func _add(n: String, xf: Transform3D, color: Color, custom := Color(0, 0, 0, 0)) -> void:
	var mm := (_mm[n] as MultiMeshInstance3D).multimesh
	var k: int = _counts[n]
	if k >= mm.instance_count:
		return
	mm.set_instance_transform(k, xf)
	mm.set_instance_color(k, color)
	if mm.use_custom_data:
		mm.set_instance_custom_data(k, custom)
	_counts[n] = k + 1


static func _blast_stage(e: int) -> int:
	if e >= E.EXPLODE_1 and e <= E.EXPLODE_5: return e - E.EXPLODE_1
	if e >= E.PRE_DIA_1 and e <= E.PRE_DIA_5: return e - E.PRE_DIA_1
	if e >= E.NITRO_EXPL_1 and e <= E.NITRO_EXPL_4: return e - E.NITRO_EXPL_1
	return e - E.PRE_STONE_1


func _update_camera(engine: CaveEngine, hero_pos: Vector3, delta: float) -> void:
	var visible_h := 13.0
	var dist := visible_h * 0.5 / tan(deg_to_rad(_camera.fov * 0.5))
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var half_w := visible_h * 0.5 * aspect
	var target := hero_pos
	target.x = clampf(target.x, half_w - 1.0, maxf(half_w - 1.0, engine.w - half_w))
	target.y = clampf(target.y, -engine.h + visible_h * 0.5 - 0.5, maxf(-engine.h + visible_h * 0.5, -visible_h * 0.5 + 2.2))
	if engine.hatched:
		_hatch_zoom = maxf(0.0, _hatch_zoom - delta * 1.2)
	var z := _hatch_zoom * _hatch_zoom
	var wide := Vector3(engine.w * 0.5 - 0.5, -engine.h * 0.5 + 0.5, 0.0)
	var look := target.lerp(wide, z)
	var want := look + Vector3(0.0, 4.5 + 2.0 * z, dist + z * dist * 1.1)
	var k := 1.0 - exp(-delta * 4.0)
	if _leaving >= 0.0:
		_leaving += delta
		look = Vector3(engine.player_x, -engine.player_y + 0.1, 0.0)
		want = look + Vector3(-1.4, 0.7, 4.2)
		k = 1.0 - exp(-delta * 2.6)
	_cam_pos = _cam_pos.lerp(want, k)
	_cam_look = _cam_look.lerp(look, k)
	_trauma = maxf(0.0, _trauma - delta * 1.6)
	var shake := _trauma * _trauma * 0.35
	var jitter := Vector3(sin(_time * 53.0), sin(_time * 47.0 + 1.3), 0.0) * shake
	_camera.position = _cam_pos + jitter
	_camera.look_at(_cam_look + jitter * 0.5)
