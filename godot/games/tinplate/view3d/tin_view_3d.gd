class_name TinView3D
extends Node3D
## Tinplate Turbo in 3D: each track is a tabletop diorama seen from above through a tilt-shift lens: a printed-tin road
## with kerbs and striped tin barriers, a bridge where a figure-eight crosses itself, a garden, a canyon, snow, a
## harbour by night, a neon city, autumn woods around it, toys scattered about. The tin cars roll on spinning wheels,
## lean in the slides, fly off ramps, leave skid marks and puffs of dust, splash through puddles and slither on oil;
## the start gantry counts down. World = the board (x 0..48, z 0..28), the road at y = 0 (higher on the bridge).

const T = preload("res://games/tinplate/engine/tin_engine.gd")
const M := "res://games/tinplate/art/models/"
const BARRIER_SHADER := preload("res://games/tinplate/shaders/tin_barrier.gdshader")
## a barrier's cross-section: how far out (away from the road), how high
const PROFILE := [Vector2(0.03, 0.02), Vector2(0.03, 0.1), Vector2(-0.02, 0.15), Vector2(-0.03, 0.21), Vector2(0.03, 0.255), Vector2(-0.03, 0.3),
	Vector2(-0.02, 0.36), Vector2(0.03, 0.41), Vector2(0.075, 0.425), Vector2(0.1, 0.4)]
const CAR_R := 0.21              ## wheel radius, for their spin
## per theme: the ground's scan, its tint, its second colour, tile size; sun colour, pitch/yaw, energy; ambient colour and
## energy; exposure; night; barrier colour; dust on the road
const THEMES := [
	{"scan": "grass", "tint": Color(0.62, 0.62, 0.48), "other": Color(0.33, 0.37, 0.2), "mix": 0.6, "tile": 0.085, "sun": Color(1.0, 0.9, 0.74), "at": Vector2(-42, -35), "power": 3.4,
		"sky": Color(0.86, 0.9, 1.0), "fill": 0.75, "expo": 1.0, "night": false, "bar": Color(0.5, 0.05, 0.035), "dust": Color(0.4, 0.34, 0.24)},
	{"scan": "sand", "tint": Color(0.98, 1.08, 1.14), "other": Color(0.6, 0.5, 0.38), "mix": 0.5, "tile": 0.07, "sun": Color(1.0, 0.8, 0.56), "at": Vector2(-28, 42), "power": 3.6,
		"sky": Color(0.9, 0.86, 0.9), "fill": 0.7, "expo": 0.95, "night": false, "bar": Color(0.06, 0.16, 0.42), "dust": Color(0.62, 0.42, 0.29)},
	{"scan": "snow", "tint": Color(1.12, 1.14, 1.18), "other": Color(0.85, 0.88, 0.95), "mix": 0.0, "tile": 0.09, "sun": Color(1.0, 0.92, 0.8), "at": Vector2(-30, -52), "power": 2.4,
		"sky": Color(0.72, 0.82, 1.0), "fill": 0.75, "expo": 0.85, "night": false, "bar": Color(0.05, 0.22, 0.12), "dust": Color(0.8, 0.82, 0.86)},
	{"scan": "pier", "tint": Color(0.75, 0.75, 0.75), "other": Color(0.3, 0.3, 0.3), "mix": 0.0, "tile": 0.07, "sun": Color(0.6, 0.7, 1.0), "at": Vector2(-50, 30), "power": 0.8,
		"sky": Color(0.5, 0.6, 0.95), "fill": 0.45, "expo": 1.3, "night": true, "bar": Color(0.62, 0.4, 0.05), "dust": Color(0.25, 0.22, 0.18)},
	{"scan": "cobble", "tint": Color(0.55, 0.55, 0.6), "other": Color(0.3, 0.3, 0.3), "mix": 0.0, "tile": 0.085, "sun": Color(0.7, 0.6, 1.0), "at": Vector2(-50, -30), "power": 0.6,
		"sky": Color(0.55, 0.5, 0.85), "fill": 0.42, "expo": 1.3, "night": true, "bar": Color(0.03, 0.42, 0.5), "dust": Color(0.2, 0.2, 0.2)},
	{"scan": "leaves", "tint": Color(0.78, 0.78, 0.74), "other": Color(0.5, 0.3, 0.1), "mix": 0.35, "tile": 0.1, "sun": Color(1.0, 0.74, 0.46), "at": Vector2(-22, 58), "power": 4.4,
		"sky": Color(0.86, 0.84, 0.95), "fill": 0.65, "expo": 1.0, "night": false, "bar": Color(0.55, 0.2, 0.03), "dust": Color(0.4, 0.26, 0.12)},
]

@export var game: TinGame

var camera: Camera3D
var _env: Environment
var _we: WorldEnvironment
var _sun: DirectionalLight3D
var _stage: Node3D
var _cars: Array[Node3D] = []
var _wheels: Array = []          ## per car: [fl, fr, rl, rr]
var _keys: Array = []
var _lights: Array = []          ## per car headlight
var _wrench: Node3D
var _gantry_mats: Array[StandardMaterial3D] = []
var _skids: Array = []           ## the open chunk's segments: [a, b, half width (Vector2), y, alpha]
var _skid_mesh: MeshInstance3D
var _skid_im: ImmediateMesh
var _skid_mat: StandardMaterial3D
var _skid_chunks: Array[MeshInstance3D] = []   ## baked marks (they stay for the race)
const SKID_CHUNK := 160
const SKID_CHUNKS := 40
var _fx: Bursts
var _time := 0.0
var _shake := 0.0
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _theme := 0
var _windmills: Array[Node3D] = []
var _air := []
var _was: Array = []
var _feet: Array[MeshInstance3D] = []
var _lamps_lit := 0
var _cells := {}                  ## how far each square of the board is from the road's middle
var _near := 0.0                 ## 0 the whole board, 1 the winner's close-up
var _side := 0.0                 ## where the close-up stands round the car


func _ready() -> void:
	_we = WorldEnvironment.new()
	add_child(_we)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.light_angular_distance = 0.55
	_sun.directional_shadow_max_distance = 90.0
	add_child(_sun)
	camera = Camera3D.new()
	camera.fov = 34
	camera.far = 600.0
	camera.current = true
	var ca := CameraAttributesPractical.new()
	ca.dof_blur_far_enabled = true
	ca.dof_blur_near_enabled = true
	ca.dof_blur_amount = 0.07
	camera.attributes = ca
	add_child(camera)
	_was = Photo.smooth_view(get_viewport())
	if not Look.compat():
		# small quick cars: smoothing over time would smear them
		get_viewport().use_taa = false
		get_viewport().msaa_3d = Viewport.MSAA_4X
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	RenderingServer.camera_attributes_set_dof_blur_bokeh_shape(RenderingServer.DOF_BOKEH_CIRCLE)
	RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_HIGH, false)
	_fx = Bursts.new()
	_fx.size_unit = 22.0
	add_child(_fx)
	game.race_started.connect(_on_race)
	if game.engine:
		_on_race(game.engine)


func _exit_tree() -> void:
	Photo.restore_view(get_viewport(), _was)
	RenderingServer.camera_attributes_set_dof_blur_bokeh_shape(ProjectSettings.get_setting("rendering/camera/depth_of_field/depth_of_field_bokeh_shape"))
	RenderingServer.camera_attributes_set_dof_blur_quality(ProjectSettings.get_setting("rendering/camera/depth_of_field/depth_of_field_bokeh_quality"), ProjectSettings.get_setting("rendering/camera/depth_of_field/depth_of_field_use_jitter"))


func _scene(name: String) -> Node3D:
	var path := M + name + ".glb"
	if ResourceLoader.exists(path):
		var n: Node3D = (load(path) as PackedScene).instantiate()
		TinPhoto.dress(n, name, _theme % 6 == 5, 1.0 if _theme % 6 == 2 else 0.0)
		return n
	return null


func _mat(col: Color, rough := 0.5, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	return m


func _box(size: Vector3, col: Color, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = TinPhoto.photo().material("steel")
	mi.position = at
	return mi


# ------------------------------------------------------------------ a race

func _on_race(e: TinEngine) -> void:
	e.event.connect(_on_event)
	if _stage:
		_stage.queue_free()
	_stage = Node3D.new()
	add_child(_stage)
	_theme = e.track.theme
	_skids.clear()
	_windmills.clear()
	_air = [false, false, false, false]
	_build_environment(e)
	_build_ground(e)
	_build_road(e.track)
	_build_barriers(e.track)
	_build_bridge(e.track)
	_build_hazards(e.track)
	_build_trackside(e.track)
	_build_props(e.track)
	_cells.clear()
	for x in range(-9, 58):
		for y in range(-7, 35):
			_cells[Vector2i(x, y)] = _road_dist(e.track, Vector2(x + 0.5, y + 0.5))
	_nap(e.track)
	_build_cars(e)
	_skid_chunks.clear()
	_skid_im = ImmediateMesh.new()
	_skid_mesh = MeshInstance3D.new()
	_skid_mesh.mesh = _skid_im
	_skid_mat = _mat(Color(1, 1, 1, 1), 0.7)
	_skid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_skid_mat.vertex_color_use_as_albedo = true
	_skid_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_skid_mesh.material_override = _skid_mat
	_skid_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(_skid_mesh)
	_wrench = null
	if _cam_pos == Vector3.ZERO:
		_place_camera(1.0, true)


func _build_environment(e: TinEngine) -> void:
	var th: Dictionary = THEMES[_theme % THEMES.size()]
	_env = Photo.environment(TinPhoto.T + "workshop.hdr", 1.0, th["fill"], 40.0)
	_env.background_mode = Environment.BG_SKY        # the workshop itself, out of focus behind the close-ups
	_env.ambient_light_color = th["sky"]
	_env.ambient_light_sky_contribution = 0.55
	_env.background_energy_multiplier = 1.4 if not th["night"] else 0.35
	_env.tonemap_exposure = th["expo"]
	_env.glow_enabled = true
	_env.glow_intensity = 0.5 if not th["night"] else 0.8
	_env.glow_hdr_threshold = 1.6
	_env.ssao_radius = 0.7
	_env.ssao_intensity = 3.0
	_env.ssr_enabled = th["night"] and not Look.compat()
	_env.fog_enabled = false
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.04
	_env.adjustment_contrast = 1.08
	_we.environment = _env
	var rot: Vector2 = th["at"]
	_sun.rotation_degrees = Vector3(rot.x, rot.y, 0)
	_sun.light_color = th["sun"]
	_sun.light_energy = th["power"]


func _build_ground(e: TinEngine) -> void:
	var th: Dictionary = THEMES[_theme % THEMES.size()]
	# the board: a raised slab of the theme's ground, its tin sides printed with a band, on a wooden table
	var board := Rect2(-9.0, -6.5, 66.0, 41.0)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = board.size
	pm.subdivide_width = 8
	pm.subdivide_depth = 6
	g.mesh = pm
	g.position = Vector3(board.get_center().x, -0.02, board.get_center().y)
	var gm := TinPhoto.laid("tin_ground", th["scan"])
	gm.set_shader_parameter("tint", th["tint"])
	gm.set_shader_parameter("other", th["other"])
	gm.set_shader_parameter("other_amount", th["mix"])
	gm.set_shader_parameter("tile", th["tile"])
	gm.set_shader_parameter("snow", 1.0 if th["scan"] == "snow" else 0.0)
	gm.set_shader_parameter("twice", 0.0 if th["scan"] in ["pier", "cobble"] else 1.0)
	gm.set_shader_parameter("wet", 0.55 if th["night"] else 0.0)
	gm.set_shader_parameter("bump", 1.4 if th["scan"] != "snow" else 0.7)
	g.material_override = gm
	_stage.add_child(g)
	var band := TinPhoto.photo().material("frame")
	for side in [[Vector3(board.get_center().x, -0.75, board.position.y - 0.5), Vector3(board.size.x + 2.0, 1.8, 1.0)],
			[Vector3(board.get_center().x, -0.75, board.end.y + 0.5), Vector3(board.size.x + 2.0, 1.8, 1.0)],
			[Vector3(board.position.x - 0.5, -0.75, board.get_center().y), Vector3(1.0, 1.8, board.size.y)],
			[Vector3(board.end.x + 0.5, -0.75, board.get_center().y), Vector3(1.0, 1.8, board.size.y)]]:
		var wall := _box(side[1], Color.WHITE, side[0])
		wall.material_override = band
		_stage.add_child(wall)
	var table := MeshInstance3D.new()
	var tm := PlaneMesh.new()
	tm.size = Vector2(260, 180)
	table.mesh = tm
	table.position = Vector3(24, -1.62, 14)
	var tbl := TinPhoto.laid("tin_ground", "plank")
	tbl.set_shader_parameter("tile", 0.021)
	tbl.set_shader_parameter("twice", 0.0)
	tbl.set_shader_parameter("tint", Color(0.42, 0.3, 0.2))
	tbl.set_shader_parameter("sheen", 0.5)
	tbl.set_shader_parameter("board_min", Vector2(-400, -400))
	tbl.set_shader_parameter("board_max", Vector2(400, 400))
	table.material_override = tbl
	_stage.add_child(table)
	match _theme:
		2:
			_add_weather(Color(1, 1, 1, 0.9), Vector3(0, -1.5, 0), 0.12, 300)
		5:
			_add_weather(Color(0.95, 0.5, 0.15, 0.95), Vector3(0.6, -0.8, 0.3), 0.18, 90)
		4:
			_add_weather(Color(0.6, 0.4, 1.0, 0.5), Vector3(0, 0.3, 0), 0.06, 120)


func _add_weather(col: Color, grav: Vector3, size: float, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(32, 0.5, 20)
	p.position = Vector3(24, 10, 14)
	p.direction = Vector3(0, -1, 0)
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.8
	p.gravity = grav
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	p.mesh = q
	p.material_override = Fx.material("soft", col)
	_stage.add_child(p)


## The road: a ribbon along the samples, the width across, following the bridge's height; UV.x across, UV.y metres.
func _build_road(t: TinTrack) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := t.count()
	for s in n:
		var a := s
		var b := (s + 1) % n
		var la := t.pos[a] + t.left_normal(a) * t.width * 0.5
		var ra := t.pos[a] - t.left_normal(a) * t.width * 0.5
		var lb := t.pos[b] + t.left_normal(b) * t.width * 0.5
		var rb := t.pos[b] - t.left_normal(b) * t.width * 0.5
		var ya := t.height[a] + 0.01
		var yb := t.height[b] + 0.01
		var va := s * TinTrack.STEP
		var vb := (s + 1) * TinTrack.STEP
		# clockwise seen from above (Godot's front faces)
		var quad := [[Vector3(ra.x, ya, ra.y), Vector2(0, va)], [Vector3(lb.x, yb, lb.y), Vector2(1, vb)], [Vector3(la.x, ya, la.y), Vector2(1, va)],
			[Vector3(ra.x, ya, ra.y), Vector2(0, va)], [Vector3(rb.x, yb, rb.y), Vector2(0, vb)], [Vector3(lb.x, yb, lb.y), Vector2(1, vb)]]
		for v in quad:
			st.set_normal(Vector3.UP)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var th: Dictionary = THEMES[_theme % THEMES.size()]
	var m := TinPhoto.laid("tin_road", "road")
	m.set_shader_parameter("chip", load(TinPhoto.T + "paint_chip.jpg"))
	m.set_shader_parameter("dust", th["dust"])
	m.set_shader_parameter("dusty", [0.4, 0.8, 0.75, 0.3, 0.2, 0.6][_theme % 6])
	m.set_shader_parameter("wet", 1.0 if th["night"] else 0.0)
	m.set_shader_parameter("width", t.width)
	m.set_shader_parameter("start_y", (t.count() - 2) * TinTrack.STEP)
	mi.material_override = m
	_stage.add_child(mi)


## Striped tin barriers along both edges (lower ones duck under the bridge's deck, which has its own railings).
func _build_barriers(t: TinTrack) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := t.count()
	var posts: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		var off := t.width * 0.5 + 0.12
		# in a tight bend the inside line would fold over itself: leave out the points that come too near the road
		var kept: Array[int] = []
		for s in n:
			var p: Vector2 = t.pos[s] + t.left_normal(s) * off * side
			var clear := true
			for k in range(-14, 15):
				if t.pos[(s + k + n) % n].distance_to(p) < off - 0.07:
					clear = false
			if clear:
				kept.append(s)
		for m in kept.size():
			var s := kept[m]
			var a := s
			var b: int = kept[(m + 1) % kept.size()]
			var pa: Vector2 = t.pos[a] + t.left_normal(a) * off * side
			var pb: Vector2 = t.pos[b] + t.left_normal(b) * off * side
			var ya := t.height[a]
			var yb := t.height[b]
			var va := s * TinTrack.STEP
			var vb := (b if b > s else b + n) * TinTrack.STEP
			var la: Vector2 = t.left_normal(a) * side
			var lb: Vector2 = t.left_normal(b) * side
			for k in PROFILE.size() - 1:
				var p0: Vector2 = PROFILE[k]
				var p1: Vector2 = PROFILE[k + 1]
				var u0 := float(k) / (PROFILE.size() - 1)
				var u1 := float(k + 1) / (PROFILE.size() - 1)
				var corner := func(base: Vector2, l: Vector2, y: float, q: Vector2, i: int, v: float) -> Array:
					# smooth over the folds: the normal of a point is that of its neighbours' chord
					var before: Vector2 = PROFILE[maxi(i - 1, 0)]
					var after: Vector2 = PROFILE[mini(i + 1, PROFILE.size() - 1)]
					var c := (after - before).normalized()
					return [Vector3(base.x + l.x * q.x, y + q.y, base.y + l.y * q.x), Vector3(-l.x * c.y, c.x, -l.y * c.y).normalized(), Vector2(float(i) / (PROFILE.size() - 1), v)]
				var A: Array = corner.call(pa, la, ya, p0, k, va)
				var B: Array = corner.call(pb, lb, yb, p0, k, vb)
				var C: Array = corner.call(pb, lb, yb, p1, k + 1, vb)
				var D: Array = corner.call(pa, la, ya, p1, k + 1, va)
				for v in ([A, C, B, A, D, C] if side < 0.0 else [A, B, C, A, C, D]):
					st.set_normal(v[1])
					st.set_uv(v[2])
					st.add_vertex(v[0])
			if s % 4 == 0:
				var post := Transform3D(Basis(Vector3.UP, -t.dir[a].angle()), Vector3(pa.x + la.x * 0.12, ya + 0.17, pa.y + la.y * 0.12))
				posts.append(post)
	var pm := MultiMesh.new()
	pm.transform_format = MultiMesh.TRANSFORM_3D
	var pb2 := BoxMesh.new()
	pb2.size = Vector3(0.09, 0.44, 0.06)
	pm.mesh = pb2
	pm.instance_count = posts.size()
	for i in posts.size():
		pm.set_instance_transform(i, posts[i])
	var pmi := MultiMeshInstance3D.new()
	pmi.multimesh = pm
	pmi.material_override = TinPhoto.photo().material("steel")
	_stage.add_child(pmi)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = BARRIER_SHADER
	m.set_shader_parameter("col_b", THEMES[_theme % THEMES.size()]["bar"])
	for k in [["chip", "paint_chip"], ["detail", "detail"], ["cloud", "cloud"]]:
		m.set_shader_parameter(k[0], load(TinPhoto.T + k[1] + ".jpg"))
	m.set_shader_parameter("glow", [0.0, 0.0, 0.0, 0.25, 1.6, 0.0][_theme % 6])
	mi.material_override = m
	_stage.add_child(mi)


## Where the road is lifted: a deck edge, pillars down to the ground every few metres.
func _build_bridge(t: TinTrack) -> void:
	var n := t.count()
	var pillar := TinPhoto.photo().material("concrete")
	var slab := SurfaceTool.new()
	slab.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in n:
		var h := t.height[s]
		if h < 0.4:
			continue
		# the deck: a slab that follows the road's slope
		var b := (s + 1) % n
		var o := t.width * 0.5 + 0.32
		var la: Vector2 = t.left_normal(s) * o
		var lb: Vector2 = t.left_normal(b) * o
		var ring := func(q: Vector2, l: Vector2, y: float) -> Array:
			return [Vector3(q.x + l.x, y - 0.012, q.y + l.y), Vector3(q.x + l.x, y - 0.34, q.y + l.y), Vector3(q.x - l.x, y - 0.34, q.y - l.y), Vector3(q.x - l.x, y - 0.012, q.y - l.y)]
		var A: Array = ring.call(t.pos[s], la, h)
		var B: Array = ring.call(t.pos[b], lb, t.height[b])
		var mid := Vector3(t.pos[s].x, h - 0.17, t.pos[s].y)
		for k in 4:
			var q := [A[k], A[(k + 1) % 4], B[(k + 1) % 4], B[k]]
			var nm: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]).normalized()
			if nm.dot((q[0] + q[1]) * 0.5 - mid) < 0.0:
				nm = -nm
			var faces_out: bool = (q[2] - q[0]).cross(q[1] - q[0]).dot(nm) > 0.0
			for v in ([0, 1, 2, 0, 2, 3] if faces_out else [0, 2, 1, 0, 3, 2]):
				slab.set_normal(nm)
				slab.add_vertex(q[v])
		if s % 7 == 0 and h > 1.0:
			for side in [-1.0, 1.0]:
				var p: Vector2 = t.pos[s] + t.left_normal(s) * side * (t.width * 0.5 + 0.1)
				var c := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.18
				cm.bottom_radius = 0.24
				cm.height = h
				c.mesh = cm
				c.material_override = pillar
				c.position = Vector3(p.x, h * 0.5 - 0.1, p.y)
				_stage.add_child(c)
	var dm := MeshInstance3D.new()
	dm.mesh = slab.commit()
	if dm.mesh.get_surface_count() > 0:
		dm.material_override = pillar
		_stage.add_child(dm)


## The track's surroundings: a printed verge outside the barriers, gravel traps outside the tight bends with tyre
## walls at their apexes, banner boards along the straights, and clouds' shadows drifting over day tracks.
func _build_trackside(t: TinTrack) -> void:
	var n := t.count()
	var th: Dictionary = THEMES[_theme % THEMES.size()]
	var night: bool = th["night"]
	var verge := SurfaceTool.new()
	verge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gravel := SurfaceTool.new()
	gravel.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any_gravel := false
	for side in [-1.0, 1.0]:
		for s in n:
			var a := s
			var b := (s + 1) % n
			if t.height[a] > 0.3 or t.height[b] > 0.3:
				continue
			var o0 := t.width * 0.5 + 0.25
			var o1 := o0 + 0.7
			var la: Vector2 = t.left_normal(a) * side
			var lb: Vector2 = t.left_normal(b) * side
			_strip(verge, t.pos[a] + la * o0, t.pos[b] + lb * o0, t.pos[b] + lb * o1, t.pos[a] + la * o1, 0.012, s * TinTrack.STEP)
			# gravel outside a tight bend (the outside is away from the turn)
			if absf(t.bend[a]) > 0.1 and signf(t.bend[a]) == -side:
				var g1 := o1 + 2.6
				if _road_dist(t, t.pos[a] + la * (g1 + 0.5)) > t.width * 0.5 + 0.8:
					_strip(gravel, t.pos[a] + la * o1, t.pos[b] + lb * o1, t.pos[b] + lb * g1, t.pos[a] + la * g1, 0.014, s * TinTrack.STEP)
					any_gravel = true
	var vm := MeshInstance3D.new()
	vm.mesh = verge.commit()
	var vsm := TinPhoto.laid("tin_gravel", "gravel")
	vsm.set_shader_parameter("tint", (th["dust"] as Color).lightened(0.35))
	vm.material_override = vsm
	vm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(vm)
	if any_gravel:
		var gm := MeshInstance3D.new()
		gm.mesh = gravel.commit()
		var gsm := TinPhoto.laid("tin_gravel", "gravel")
		gsm.set_shader_parameter("tint", (th["dust"] as Color).lightened(0.5))
		gm.material_override = gsm
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(gm)
	# tyre walls at the apexes of the tightest bends (inside), three stacks each
	for s in n:
		var b := t.bend[s]
		if absf(b) < 0.14 or absf(b) < absf(t.bend[(s - 1 + n) % n]) or absf(b) < absf(t.bend[(s + 1) % n]) or t.height[s] > 0.3:
			continue
		var inside: Vector2 = t.left_normal(s) * signf(b)
		for k in [-2, 0, 2]:
			var q: int = (s + k + n) % n
			var p: Vector2 = t.pos[q] + inside * (t.width * 0.5 + 0.75)
			if _road_dist(t, p) < t.width * 0.5 + 0.6:
				continue
			var ty := _scene("tyre_stack")
			if ty:
				ty.position = Vector3(p.x, 0, p.y)
				_stage.add_child(ty)
	# banner boards along the straights, facing the road
	var cols := [[Color(0.7, 0.5, 0.08), Color(0.06, 0.15, 0.4)], [Color(0.5, 0.05, 0.035), Color(0.68, 0.66, 0.58)],
		[Color(0.06, 0.25, 0.12), Color(0.7, 0.5, 0.08)]]
	var bsh: Shader = load("res://games/tinplate/shaders/tin_banner.gdshader")
	var run := 0
	var placed := 0
	for s in n:
		run = run + 1 if absf(t.bend[s]) < 0.03 else 0
		if run < 10 or s % 12 != 0 or t.height[s] > 0.3:
			continue
		var side := 1.0 if (s / 12) % 2 == 0 else -1.0
		var p: Vector2 = t.pos[s] + t.left_normal(s) * side * (t.width * 0.5 + 1.35)
		if _road_dist(t, p) < t.width * 0.5 + 1.0:
			continue
		var board := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.2, 0.55, 0.06)
		board.mesh = bm
		var m := ShaderMaterial.new()
		m.shader = bsh
		var cc: Array = cols[placed % cols.size()]
		m.set_shader_parameter("col_a", cc[0])
		m.set_shader_parameter("col_b", cc[1])
		m.set_shader_parameter("chip", load(TinPhoto.T + "paint_chip.jpg"))
		m.set_shader_parameter("cloud", load(TinPhoto.T + "cloud.jpg"))
		m.set_shader_parameter("place", float(s) * 0.37)
		board.material_override = m
		board.position = Vector3(p.x, 0.42, p.y)
		board.rotation.y = -t.dir[s].angle()
		_stage.add_child(board)
		for leg in [-1.4, 1.4]:
			_stage.add_child(_box(Vector3(0.06, 0.4, 0.06), Color(0.3, 0.3, 0.32), Vector3(p.x, 0.2, p.y) + Vector3(t.dir[s].x, 0, t.dir[s].y) * leg))
		placed += 1


## What stands on the board's skin: flocked grass, fallen leaves or pebbles, thick away from the road.
func _nap(t: TinTrack) -> void:
	var kind: String = {0: "grass", 1: "pebble", 5: "leaf"}.get(_theme % 6, "")
	if kind == "" or Look.compat():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"grass":
			for k in 7:
				var at := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.11
				var side := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * 0.016
				var tip := at + Vector3(rng.randf_range(-0.13, 0.13), rng.randf_range(0.09, 0.19), rng.randf_range(-0.13, 0.13))
				for v in [[at - side, 0.45], [at + side, 0.45], [tip, 1.15]]:
					st.set_normal(Vector3.UP)
					st.set_color(Color(v[1], v[1], v[1]))
					st.add_vertex(v[0])
		"leaf":
			for v in [Vector3(-0.055, 0.03, 0), Vector3(-0.01, 0.055, 0.032), Vector3(0.06, 0.045, 0), Vector3(-0.055, 0.03, 0), Vector3(0.06, 0.045, 0), Vector3(0.0, 0.06, -0.03)]:
				st.set_normal(Vector3.UP)
				st.set_color(Color.WHITE)
				st.add_vertex(v)
		"pebble":
			var sm := SphereMesh.new()
			sm.radius = 0.09
			sm.height = 0.11
			sm.radial_segments = 7
			sm.rings = 4
			st.append_from(sm, 0, Transform3D())
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://games/tinplate/shaders/tin_nap.gdshader")
	# in pieces, so that a close-up draws only its own
	var parts := {}
	var patch := FastNoiseLite.new()
	patch.frequency = 0.16
	for i in {"grass": 130000, "leaf": 17000, "pebble": 1900}[kind]:
		var p := Vector2(rng.randf_range(-8.7, 56.7), rng.randf_range(-6.2, 34.2))
		var bare := _cells.get(Vector2i((p / 1.0).floor()), 99.0) as float
		if bare < t.width * 0.5 + (0.75 if kind != "leaf" else 0.3) + rng.randf() * 0.4:
			continue
		if kind == "grass" and patch.get_noise_2dv(p) < -0.12 + rng.randf() * 0.25 and rng.randf() < 0.8:
			continue
		var key := Vector2i((p / 11.0).floor())
		if not parts.has(key):
			parts[key] = []
		parts[key].append(p)
	for key in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		var ps: Array = parts[key]
		mm.instance_count = ps.size()
		for i in ps.size():
			var q: Vector2 = ps[i]
			var k := rng.randf_range(0.6, 1.3)
			if kind == "grass":
				k *= 0.75 + 0.9 * smoothstep(0.0, 0.45, patch.get_noise_2dv(q))
			var col: Color
			match kind:
				"grass": col = Color(0.1, 0.125, 0.04).lerp(Color(0.3, 0.25, 0.12), pow(rng.randf(), 2.0)) * rng.randf_range(0.5, 1.45)
				"leaf": col = [Color(0.27, 0.12, 0.045), Color(0.34, 0.21, 0.07), Color(0.14, 0.075, 0.04), Color(0.21, 0.06, 0.035)][rng.randi() % 4] * rng.randf_range(0.5, 1.2)
				_: col = Color(0.2, 0.125, 0.08).lerp(Color(0.3, 0.22, 0.15), rng.randf()) * rng.randf_range(0.6, 1.1)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(k, k * rng.randf_range(0.6, 1.2), k))
			if kind == "pebble":
				b = b.scaled(Vector3.ONE * (0.35 + 1.3 * pow(rng.randf(), 4.0)))
			mm.set_instance_transform(i, Transform3D(b, Vector3(q.x, -0.02, q.y)))
			mm.set_instance_color(i, col)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind == "pebble" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(mi)


func _strip(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2, y: float, v: float) -> void:
	var pts := [[a, Vector2(0, v)], [c, Vector2(1, v + TinTrack.STEP)], [b, Vector2(0, v + TinTrack.STEP)],
		[a, Vector2(0, v)], [d, Vector2(1, v)], [c, Vector2(1, v + TinTrack.STEP)]]
	# facing up whichever side of the road they are on
	var nrm := Vector3(c.x - a.x, 0, c.y - a.y).cross(Vector3(b.x - a.x, 0, b.y - a.y))
	if nrm.y < 0.0:
		pts = [pts[0], pts[2], pts[1], pts[3], pts[5], pts[4]]
	for q in pts:
		st.set_normal(Vector3.UP)
		st.set_uv(q[1])
		st.add_vertex(Vector3(q[0].x, y, q[0].y))


## A spill on the road: its outline, its thin edge and what it mirrors are the shader's.
func _spill(t: TinTrack, at: Vector2, oily: bool) -> void:
	var n := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.3, 2.6)
	n.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://games/tinplate/shaders/tin_spill.gdshader")
	m.set_shader_parameter("cloud", load(TinPhoto.T + "cloud.jpg"))
	m.set_shader_parameter("oily", 1.0 if oily else 0.0)
	m.set_shader_parameter("place", at.x * 0.37 + at.y * 0.11)
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# lying on the road's slope
	var s := t.nearest_global(at)
	var c := t.count()
	var along := Vector3(t.pos[(s + 1) % c].x - t.pos[(s - 1 + c) % c].x, t.height[(s + 1) % c] - t.height[(s - 1 + c) % c], t.pos[(s + 1) % c].y - t.pos[(s - 1 + c) % c].y).normalized()
	var up := Vector3.UP.slide(along).normalized()
	n.basis = Basis(along, up, along.cross(up))
	n.position = Vector3(at.x, t.height[s], at.y) + up * 0.035
	_stage.add_child(n)


func _build_hazards(t: TinTrack) -> void:
	for o in t.oil:
		_spill(t, o, true)
	for w in t.puddles:
		_spill(t, w, false)
	for r in t.ramps:
		var n := _scene("ramp")
		if n == null:
			n = _box(Vector3(3.0, 0.3, t.width - 0.4), Color(0.95, 0.65, 0.15), Vector3(0, 0.15, 0))
		var holder := Node3D.new()
		holder.add_child(n)
		# its lip (local x = 1.5) where the jump happens; its deck as wide as the road
		holder.position = Vector3(t.pos[r].x, t.height[r], t.pos[r].y) - Vector3(t.dir[r].x, 0, t.dir[r].y) * 1.5
		holder.rotation.y = -t.dir[r].angle()
		holder.scale = Vector3(1.0, 1.0, (t.width - 0.3) / 2.2)
		_stage.add_child(holder)


## Toys and scenery round the road: a few big pieces on the straights (the start gantry, a grandstand), then a scatter
## by theme where the road is far enough away.
func _build_props(t: TinTrack) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(t.name)
	_gantry_mats.clear()
	var g := _scene("start_gantry")
	var s0 := t.count() - 2
	if g:
		g.position = Vector3(t.pos[s0].x, t.height[s0], t.pos[s0].y)
		g.rotation.y = -t.dir[s0].angle() + PI * 0.5
		var k := (t.width + 1.6) / 10.0
		g.scale = Vector3(maxf(k, 0.6), maxf(k, 0.6), maxf(k, 0.6))
		_stage.add_child(g)
		for li in 5:
			var lamp := g.find_child("light_%d" % li, true, false)
			if lamp == null:
				continue
			var lm := _mat(Color(1.0, 0.15, 0.1), 0.4, 0.0, 3.0)
			for mi in ([lamp] if lamp is MeshInstance3D else []) + lamp.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = lm
			_gantry_mats.append(lm)
	# the grandstand along the longest straight's outside
	var best := 0
	var run := 0
	var best_run := 0
	for s in t.count():
		if absf(t.bend[s]) < 0.02:
			run += 1
			if run > best_run:
				best_run = run
				best = s - run / 2
		else:
			run = 0
	var stand := _scene("grandstand")
	if stand:
		var p: Vector2 = t.pos[best] + t.left_normal(best) * (t.width * 0.5 + 3.5)
		if not _clear(t, p, 4.5):
			p = t.pos[best] - t.left_normal(best) * (t.width * 0.5 + 3.5)
		if _clear(t, p, 4.0):
			stand.position = Vector3(p.x, 0, p.y)
			var to := t.pos[best] - p
			stand.rotation.y = -to.angle() + PI * 0.5
			_stage.add_child(stand)
	# the scatter
	var kinds: Array = [["tree_broad", "tree_feather", "house", "windmill_toy", "hay_bale"], ["rock", "rock", "tyre_stack", "cone", "hay_bale", "rock"],
		["tree_fir", "tree_fir", "house", "tyre_stack"], ["house", "tyre_stack", "cone", "barrier"], ["house", "tyre_stack", "cone"],
		["tree_broad", "tree_feather", "tree_broad", "hay_bale", "house"]][_theme % 6]
	var night: bool = THEMES[_theme % THEMES.size()]["night"]
	var lamps := 0
	# groves, a village and a few loners where the road is far enough, instead of an even sprinkle
	var trees: Array = {0: ["tree_broad", "tree_feather", "tree_broad"], 1: ["rock"], 2: ["tree_fir"], 3: ["tyre_stack", "cone"], 4: ["cone"], 5: ["tree_broad", "tree_feather"]}[_theme % 6]
	var extra: Array = kinds
	var spots: Array[Vector2] = []
	for k in 40:
		var c := Vector2(rng.randf_range(-7.0, 55.0), rng.randf_range(-5.0, 33.0))
		if _road_dist(t, c) > t.width * 0.5 + 4.0:
			spots.append(c)
	var groves := spots.slice(0, 6)
	for gc in groves:
		var c: Vector2 = gc
		var rad := rng.randf_range(4.0, 6.5)
		var taken: Array[Vector2] = []
		var a := 0.0
		while a < 26.0:
			var p: Vector2 = c + Vector2.from_angle(a * 2.4) * rad * sqrt(a / 26.0)
			a += 1.0
			p += Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))
			if _road_dist(t, p) < t.width * 0.5 + 1.8 or p.x < -7.5 or p.x > 55.5 or p.y < -5.0 or p.y > 33.0:
				continue
			# room for each crown
			if taken.any(func(o: Vector2) -> bool: return o.distance_to(p) < 1.75):
				continue
			taken.append(p)
			var kind: String = trees[rng.randi() % trees.size()]
			var nd: Node3D = _rock(rng) if kind == "rock" else _scene(kind)
			if nd == null:
				continue
			nd.position = Vector3(p.x, 0, p.y)
			nd.rotation.y = rng.randf() * TAU
			var sc := rng.randf_range(0.42, 0.8) if kind.begins_with("tree") else rng.randf_range(0.75, 1.25)
			nd.scale = Vector3(sc, sc, sc)
			_stage.add_child(nd)
	# the village: houses in a row, facing the same way
	if spots.size() > 6 and _theme != 1:
		var c: Vector2 = spots[6]
		var facing := rng.randf() * TAU
		for k in 5:
			var p: Vector2 = c + Vector2.from_angle(facing) * (k - 2) * 4.7 + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.9, 0.9))
			if _road_dist(t, p) < t.width * 0.5 + 2.2:
				continue
			var h := _scene("house")
			if h == null:
				continue
			h.position = Vector3(p.x, 0, p.y)
			h.rotation.y = -facing + PI * 0.5 + rng.randf_range(-0.3, 0.3) + (PI if k % 2 == 1 else 0.0)
			h.scale = Vector3(rng.randf_range(0.82, 1.05), rng.randf_range(0.75, 1.05), rng.randf_range(0.82, 1.05))
			_stage.add_child(h)
			if night:
				var l := OmniLight3D.new()
				l.light_color = Color(1.0, 0.75, 0.4)
				l.light_energy = 0.9
				l.omni_range = 3.5
				l.position = Vector3(0, 1.0, 1.8)
				h.add_child(l)
	# loners and lamps
	lamps = 0
	for k in range(7, spots.size()):
		var p: Vector2 = spots[k]
		var near := _road_dist(t, p)
		if night and lamps < 12 and near < t.width * 0.5 + 6.0:
			_lamp(p)
			lamps += 1
			continue
		var kind: String = extra[rng.randi() % extra.size()]
		var nd: Node3D = _rock(rng) if kind == "rock" else _scene(kind)
		if nd == null:
			continue
		nd.position = Vector3(p.x, 0, p.y)
		nd.rotation.y = rng.randf() * TAU
		if kind.begins_with("tree"):
			nd.scale = Vector3.ONE * rng.randf_range(0.5, 0.9)
		_stage.add_child(nd)
		if kind == "windmill_toy":
			var sails := nd.find_child("sails", true, false) as Node3D
			if sails:
				_windmills.append(sails)
	# lamps along the road on a night track
	if night:
		for s in range(0, t.count(), 22):
			if lamps >= 14:
				break
			var p: Vector2 = t.pos[s] + t.left_normal(s) * (t.width * 0.5 + 1.4) * (1.0 if s % 44 == 0 else -1.0)
			if _road_dist(t, p) > t.width * 0.5 + 1.0:
				_lamp(p)
				lamps += 1


## A desert boulder: a squashed, lumpy sphere of red rock.
func _rock(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var r := _scene(["boulder_a", "boulder_b"][rng.randi() % 2])
	r.scale = Vector3(rng.randf_range(0.5, 1.5), rng.randf_range(0.5, 1.2), rng.randf_range(0.5, 1.4))
	r.position.y = -0.3 * r.scale.y
	n.add_child(r)
	return n


func _lamp(p: Vector2) -> void:
	var post := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.09
	cm.height = 3.0
	post.mesh = cm
	post.material_override = TinPhoto.photo().material("steel")
	post.position = Vector3(p.x, 1.5, p.y)
	_stage.add_child(post)
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.15
	sm.height = 0.3
	bulb.mesh = sm
	var col: Color = Color(1.0, 0.8, 0.5) if _theme != 4 else [Color(1.0, 0.2, 0.8), Color(0.1, 0.9, 1.0), Color(0.6, 0.3, 1.0)][int(p.x) % 3]
	bulb.material_override = _mat(col, 0.3, 0.0, 4.0)
	bulb.position = Vector3(p.x, 3.0, p.y)
	_stage.add_child(bulb)
	# an enamelled shade over it, a foot under the post
	for part in [[0.05, 0.36, 0.17, 3.16], [0.12, 0.2, 0.08, 0.03]]:
		var hood := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = part[0]
		hm.bottom_radius = part[1]
		hm.height = part[2]
		hm.cap_bottom = false
		hood.mesh = hm
		hood.material_override = TinPhoto.photo().material("steel")
		hood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hood.position = Vector3(p.x, part[3], p.y)
		_stage.add_child(hood)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 13.0
	l.omni_range = 11.0
	l.light_specular = 0.35
	_lamps_lit += 1
	l.shadow_enabled = _lamps_lit % 2 == 1 and not Look.compat()
	l.omni_attenuation = 1.3
	l.position = Vector3(p.x, 3.0, p.y)
	_stage.add_child(l)


func _road_dist(t: TinTrack, p: Vector2) -> float:
	var best := INF
	for s in range(0, t.count(), 2):
		best = minf(best, t.pos[s].distance_to(p))
	return best


func _clear(t: TinTrack, p: Vector2, r: float) -> bool:
	return _road_dist(t, p) > t.width * 0.5 + r


func _build_cars(e: TinEngine) -> void:
	_cars.clear()
	_feet.clear()
	_wheels.clear()
	_keys.clear()
	_lights.clear()
	var night: bool = THEMES[_theme % THEMES.size()]["night"]
	for c in e.cars:
		var root := Node3D.new()
		var body := _scene("car")
		var col: Color = T.COLOURS[c["i"]]
		if body == null:
			body = Node3D.new()
			body.add_child(_box(Vector3(1.9, 0.45, 0.95), col, Vector3(0, 0.4, 0)))
			body.add_child(_box(Vector3(0.8, 0.35, 0.8), col.lightened(0.2), Vector3(-0.1, 0.8, 0)))
		else:
			for mi in body.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				for k in m.mesh.get_surface_count():
					var sm := m.mesh.surface_get_material(k)
					if sm and sm.resource_name.contains("car_paint"):
						var pm := TinPhoto.photo().material("tin_car_%d" % c["i"], "car")
						m.set_surface_override_material(k, pm)
					elif sm and sm.resource_name == "car_glow":
						var lens := _mat(Color(0.86, 0.85, 0.8), 0.13, 0.85)
						if night:
							lens.emission_enabled = true
							lens.emission = Color(1.0, 0.9, 0.7)
							lens.emission_energy_multiplier = 3.0
						m.set_surface_override_material(k, lens)
					elif sm and sm.resource_name == "car_tail_glow":
						m.set_surface_override_material(k, _mat(Color(0.35, 0.015, 0.01), 0.14, 0.0, 0.0))
					elif sm and sm.resource_name == "car_glass":
						var gl := _mat(Color(0.75, 0.8, 0.78, 0.12), 0.13)
						gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						m.set_surface_override_material(k, gl)
		# its number, stencilled on the bonnet and both flanks
		if not Look.compat():
			for q in [[Vector3(0.56, 0.5, 0), Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0)), 0.22],
					[Vector3(-0.06, 0.27, 0.442), Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)), 0.16],
					[Vector3(-0.06, 0.27, -0.442), Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)), 0.16]]:
				var dc := Decal.new()
				dc.texture_albedo = load(TinPhoto.T + "number_%d.png" % (c["i"] + 1))
				dc.size = Vector3(q[2], 0.5 if q[0].z == 0.0 else 0.2, q[2])
				dc.transform = Transform3D(q[1], q[0])
				dc.upper_fade = 0.01
				dc.lower_fade = 0.01
				body.add_child(dc)
		body.name = "body"
		root.add_child(body)
		var wl := []
		for wn in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]:
			wl.append(body.find_child(wn, true, false))
		_wheels.append(wl)
		_keys.append(body.find_child("key", true, false))
		var hl: SpotLight3D = null
		if night:
			hl = SpotLight3D.new()
			hl.light_color = Color(1.0, 0.95, 0.8)
			hl.light_energy = 3.0
			hl.spot_range = 9.0
			hl.spot_angle = 32.0
			hl.position = Vector3(1.0, 0.5, 0)
			hl.rotation = Vector3(0, -PI * 0.5, 0)
			hl.rotate_object_local(Vector3.RIGHT, -0.25)
			root.add_child(hl)
		_lights.append(hl)
		_stage.add_child(root)
		# the dark where it stands, finer than any shadow map; it stays on the road when the car flies
		var foot := MeshInstance3D.new()
		var fq := PlaneMesh.new()
		fq.size = Vector2(2.5, 1.5)
		foot.mesh = fq
		var fm := ShaderMaterial.new()
		fm.shader = load("res://games/tinplate/shaders/tin_foot.gdshader")
		foot.material_override = fm
		foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(foot)
		_feet.append(foot)
		_cars.append(root)


# ------------------------------------------------------------------ events

func _on_event(kind: String, d: Dictionary) -> void:
	var e := game.engine
	match kind:
		"bump":
			var c := e.cars[d["car"]]
			var p := _at(c) + Vector3(0, 0.4, 0)
			_fx.burst(p, Color(1.0, 0.85, 0.5), 10 + int(d["speed"] * 2), 3.0, 0.4, 0.06, 1.0, -8.0, 1.0, "glow")
			_shake = maxf(_shake, clampf(d["speed"] * 0.03, 0.05, 0.3))
		"knock":
			var a := _at(e.cars[d["a"]])
			var b := _at(e.cars[d["b"]])
			_fx.burst((a + b) * 0.5 + Vector3(0, 0.4, 0), Color(1.0, 0.9, 0.6), 14, 3.0, 0.3, 0.06, 1.0, -6.0, 1.0, "glow")
		"oil":
			var c := e.cars[d["car"]]
			_fx.burst(_at(c), Color(0.1, 0.1, 0.12), 12, 2.0, 0.6, 0.12, 0.0, -6.0, 0.5)
		"splash":
			var c := e.cars[d["car"]]
			_fx.burst(_at(c) + Vector3(0, 0.1, 0), Color(0.75, 0.88, 1.0), 26, 3.5, 0.6, 0.1, 1.0, -12.0, 1.0, "glow")
		"jump":
			_air[d["car"]] = true
		"land":
			var c := e.cars[d["car"]]
			_fx.burst(_at(c), Color(0.85, 0.8, 0.7), 16, 2.5, 0.6, 0.2, 0.0, -2.0, 0.4, "smoke")
			_shake = maxf(_shake, 0.25)
		"wrench":
			var p: Vector2 = d["pos"]
			_fx.burst(Vector3(p.x, 0.8, p.y), Color(1.0, 0.85, 0.3), 30, 4.0, 0.7, 0.08, 1.0, -4.0, 1.0, "glow")
			_fx.flash(Vector3(p.x, 0.5, p.y), Color(1.0, 0.85, 0.4), 2.5)
		"finish":
			var c := e.cars[d["car"]]
			if d["place"] == 1:
				for k in 5:
					_fx.burst(_at(c) + Vector3(randf_range(-2, 2), 2.5, randf_range(-2, 2)), Color.from_hsv(k / 5.0, 0.7, 1.0), 30, 4.0, 1.2, 0.08, 1.0, -3.0, 1.0, "glow")


func _at(c: Dictionary) -> Vector3:
	var p: Vector2 = c["pos"]
	return Vector3(p.x, c["y"], p.y)


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	_time += delta
	_shake = maxf(0.0, _shake - delta * 2.0)
	var e := game.engine
	if e == null or _stage == null or _cars.size() != e.cars.size():
		return
	for i in e.cars.size():
		_place_car(e, i, delta)
	_place_wrench(e, delta)
	_gantry(e)
	for w in _windmills:
		w.rotation.x += delta * 2.0
	_draw_skids(delta)
	_place_camera(delta)


func _place_car(e: TinEngine, i: int, delta: float) -> void:
	var c := e.cars[i]
	var n := _cars[i]
	var p: Vector2 = c["pos"]
	var ahead: Vector2 = c["vel"] * game.lead() if game.has_method("lead") and e.phase != T.Phase.COUNTDOWN else Vector2.ZERO
	n.position = Vector3(p.x + ahead.x, c["y"], p.y + ahead.y)
	var body := n.get_node("body") as Node3D
	n.rotation.y = -float(c["heading"])
	var foot := _feet[i]
	foot.position = Vector3(n.position.x, n.position.y + 0.016, n.position.z)
	foot.rotation.y = n.rotation.y
	foot.visible = not c["air"] and not Look.compat()
	var v: Vector2 = c["vel"]
	var speed := v.length()
	var fwd := Vector2.from_angle(c["heading"])
	var along := v.dot(fwd)
	# lean into the slide, pitch with the throttle; in the air, nose up then down
	var lat := v.dot(Vector2(-fwd.y, fwd.x))
	body.rotation.x = lerpf(body.rotation.x, clampf(lat * 0.025, -0.18, 0.18), minf(1.0, delta * 8.0))
	var pitch: float = -0.04 * c["throttle"] if not c["air"] else clampf(c["vy"] * 0.03, -0.3, 0.3)
	body.rotation.z = lerpf(body.rotation.z, pitch, minf(1.0, delta * 6.0))
	var wl: Array = _wheels[i]
	for k in wl.size():
		var w := wl[k] as Node3D
		if w == null:
			continue
		w.rotation.z -= along / CAR_R * delta
		if k < 2:
			w.rotation.y = -float(c["steer"]) * 0.45
	var key := _keys[i] as Node3D
	if key:
		key.rotation.x += (2.0 + speed * 0.4) * delta
	# tyre traces where the rear tyres slide, or spin off the line (they stay for the race), and dust
	var spin: bool = c["throttle"] > 0.0 and along > 0.5 and along < 6.5 and c["lap"] < 0 and e.phase != T.Phase.COUNTDOWN
	var sliding: bool = c["slide"] > 1.1 and speed > 3.0
	if (sliding or spin) and not c["air"]:
		var side := Vector2(-fwd.y, fwd.x)
		var alpha: float = clampf((c["slide"] - 1.1) / 3.0, 0.0, 1.0) * 0.5 + 0.42 if sliding else 0.5
		for s in [-1.0, 1.0]:
			var wp: Vector2 = p - fwd * 0.58 + side * s * 0.4
			var prev: Vector2 = c.get("skid_%d" % int(s), Vector2.INF)
			if prev != Vector2.INF and prev.distance_to(wp) < 4.0 and prev.distance_to(wp) > 0.05:
				var d := (wp - prev).normalized()
				_skids.append([prev, wp, Vector2(-d.y, d.x) * 0.095, c["y"] + 0.022, alpha])
			c["skid_%d" % int(s)] = wp
	else:
		c.erase("skid_-1")
		c.erase("skid_1")
	if c["slide"] > 2.2 and not c["air"] and speed > 4.0:
		if randf() < 0.3:
			_fx.burst(n.position - Vector3(fwd.x, 0, fwd.y) * 0.8 + Vector3(0, 0.15, 0), Color(0.62, 0.6, 0.57, 0.3), 2, 0.8, 0.8, 0.2, 0.0, 0.6, 0.6, "smoke")


## The open chunk of marks is redrawn each frame; a full one is baked into a mesh that stays (the oldest go after
## SKID_CHUNKS of them).
func _draw_skids(_delta: float) -> void:
	if _skids.size() >= SKID_CHUNK:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for sk in _skids:
			_skid_quad(st, sk)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _skid_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(mi)
		_skid_chunks.append(mi)
		if _skid_chunks.size() > SKID_CHUNKS:
			_skid_chunks.pop_front().queue_free()
		_skids.clear()
	_skid_im.clear_surfaces()
	if _skids.is_empty():
		return
	_skid_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for sk in _skids:
		_skid_quad(_skid_im, sk)
	_skid_im.surface_end()


func _skid_quad(target: Object, sk: Array) -> void:
	var a: Vector2 = sk[0]
	var b: Vector2 = sk[1]
	var w: Vector2 = sk[2]
	var y: float = sk[3]
	var col := Color(0.015, 0.012, 0.01, sk[4])
	for q in [a - w, b + w, b - w, a - w, a + w, b + w]:
		var v := Vector3(q.x, y, q.y)
		if target is SurfaceTool:
			(target as SurfaceTool).set_color(col)
			(target as SurfaceTool).add_vertex(v)
		else:
			(target as ImmediateMesh).surface_set_color(col)
			(target as ImmediateMesh).surface_add_vertex(v)


func _place_wrench(e: TinEngine, _delta: float) -> void:
	if e.wrench.is_empty():
		if _wrench:
			_wrench.queue_free()
			_wrench = null
		return
	if _wrench == null:
		_wrench = _scene("wrench")
		if _wrench == null:
			_wrench = _box(Vector3(0.6, 0.12, 0.18), Color(0.8, 0.82, 0.85))
		_stage.add_child(_wrench)
		_fx.burst(Vector3(e.wrench["pos"].x, 0.6, e.wrench["pos"].y), Color(1.0, 0.85, 0.4), 20, 2.0, 0.5, 0.06, 1.0, -2.0, 1.0, "glow")
	var p: Vector2 = e.wrench["pos"]
	_wrench.position = Vector3(p.x, e.wrench["y"] + 0.55 + 0.12 * sin(_time * 4.0), p.y)
	_wrench.rotation.y = _time * 2.5
	_wrench.scale = Vector3.ONE * (1.3 + 0.1 * sin(_time * 8.0))


## The start gantry's lights: red through the countdown, green at the go.
func _gantry(e: TinEngine) -> void:
	# the reds come on one by one through the countdown, then all go green
	var lit := int((3.0 - e.phase_t) / 3.0 * _gantry_mats.size()) + 1
	for k in _gantry_mats.size():
		var col := Color(0.2, 1.0, 0.3)
		if e.phase == T.Phase.COUNTDOWN:
			col = Color(1.0, 0.12, 0.08) if k < lit else Color(0.18, 0.03, 0.02)
		var m := _gantry_mats[k]
		m.albedo_color = col
		m.emission = col
		m.emission_energy_multiplier = 3.0 if col.r + col.g > 0.5 else 0.2


func _place_camera(delta: float, snap := false) -> void:
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var half_v := tan(deg_to_rad(camera.fov * 0.5))
	var el := deg_to_rad(57.0)
	var dist := maxf(17.0 / half_v, 27.5 / (half_v * aspect))
	var look := Vector3(24.0, 0.0, 14.8)
	var pos := look + Vector3(sin(_time * 0.05) * 0.8, sin(el), cos(el)) * Vector3(1, dist, dist)
	pos.x = look.x + sin(_time * 0.05) * 0.8
	var e := game.engine
	# at the start it rises from the grid; at the end it comes down to the winner and drifts round
	var low := smoothstep(0.5, 2.6, e.phase_t) if e and e.phase == T.Phase.COUNTDOWN else 0.0
	var won: bool = e != null and game.has_method("over_for_players") and game.over_for_players()
	var who := 0
	if e:
		for i in e.cars.size():
			if e.cars[i]["place"] == 1:
				who = i
	if won and _near == 0.0:
		_side = -float(e.cars[who]["heading"]) + 0.65
		if sin(_side) > 0.3:                     # from the front of the board, where the sun shows its paint
			_side = -float(e.cars[who]["heading"]) - 0.65
	_near = minf(1.0, _near + delta / 1.8) if won else 0.0
	var w := 0.0
	var npos := pos
	var nlook := look
	if won:
		w = smoothstep(0.0, 1.0, _near)
		_side += delta * 0.12
		nlook = _cars[who].position + Vector3(0, 0.35, 0)
		npos = nlook + Vector3(cos(_side) * 4.6, 1.35, -sin(_side) * 4.6)
		# the results come up in the middle: the car makes room, to their left
		var room := smoothstep(0.0, 1.2, game.mode_t if game.mode == TinGame.Mode.RESULTS else 0.0)
		var aside := (nlook - npos).normalized().cross(Vector3.UP).normalized() * 1.85 * room
		npos += (npos - nlook) * 0.28 * room
		nlook += aside
		npos += aside
	elif low > 0.0 and _cars.size() == 4:
		w = low
		var mid := Vector3.ZERO
		for c in _cars:
			mid += c.position * 0.25
		# from behind, the lights over the line in sight
		var h := float(e.cars[0]["heading"])
		var a := -h + PI - 0.45 + e.phase_t * 0.1
		nlook = mid + Vector3(cos(h) * 1.4, 0.9, sin(h) * 1.4)
		npos = mid + Vector3(cos(a) * 6.2, 1.7, -sin(a) * 6.2)
	_cam_pos = pos.lerp(npos, w)
	_cam_look = look.lerp(nlook, minf(1.0, w * 1.15))
	var j := Vector3(sin(_time * 47.0), cos(_time * 41.0), 0) * _shake * _shake * (0.5 if Settings.camera_shake else 0.0) * (1.0 - w * 0.9)
	camera.position = _cam_pos + j
	camera.look_at(_cam_look, Vector3.UP)
	camera.near = lerpf(1.0, 0.1, w)
	_sun.directional_shadow_max_distance = lerpf(90.0, 40.0, w)
	var ca := camera.attributes as CameraAttributesPractical
	var focus := _cam_pos.distance_to(_cam_look)
	ca.dof_blur_far_distance = focus + lerpf(6.0, 1.4, w)
	ca.dof_blur_far_transition = lerpf(14.0, 5.0, w)
	ca.dof_blur_near_distance = focus - lerpf(6.0, 1.3, w)
	ca.dof_blur_near_transition = lerpf(10.0, 1.5, w)
