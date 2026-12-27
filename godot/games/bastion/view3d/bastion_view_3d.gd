class_name BastionView3D
extends Node3D
## The siege table of a Bastion Coast game: an island in a wooden tray of sea, under a workshop window. Cell (x, y) sits
## at (x, 0, y). Materials: siege_photo.gd; models: tools/blender/bastion_siege.py. Reads the engine each frame and
## reacts to its events (shots, impacts, sinking ships). Also turns mouse positions into map cells.
## Versus: each player's walls, territory, cursor, cannons and home castle take the player's colour.

const K := 8  ## texels of the map's fields per cell
const TUFTS := 26  ## of static grass, a cell
const RIM := 1.7  ## sea between the map and the tray's edge
const LAND_H := 0.35
const FOV := 34.0
const PLAYER := Color(0.35, 0.65, 1.0)

@export var game: BastionGame

var _camera: Camera3D
var _ground: MeshInstance3D  ## the island: a flat grid that siege_ground.gdshader shapes from `field`
var _ground_mat: ShaderMaterial
var _field: Image
var _ground_key := ""  ## the map the ground was built for
var _tops: MultiMeshInstance3D  ## the ramparts' walks, one per wall cell
var _faces: Array[MultiMeshInstance3D] = []  ## their outer sides with the merlons, one per open side (three patterns)
var _rubble: Array[MultiMeshInstance3D] = []
var _zone_img: Image
var _zone_tex: ImageTexture
var _scar_img: Image
var _scar_tex: ImageTexture
var _scar_brush: Image
var finale: SiegeFinale
var _lens: CameraAttributesPractical  ## the depth of field of the close-ups
var _was := []  ## the viewport's own smoothing, given back on leaving
var _balls: MultiMeshInstance3D
var _ghost: MultiMeshInstance3D
var _ghost_mat: ShaderMaterial
var _cross: MeshInstance3D
var _castles: Array[Node3D] = []
var _flag_y := 0.0
var _cannons := {}  ## Vector2i -> Node3D
var _ships := {}    ## ship id -> Node3D
var _sinking: Array = []  ## [node, age]
var _fx: BastionEffects
var _time := 0.0
var _shake := 0.0
var _cam_base := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _cam_dist_battle := 30.0
var _cam_dist_place := 30.0
var _top := 0.0  ## 0 battle framing, 1 placement framing (eased)
var _top_lin := 0.0
var _top_goal := 0.0
var _land_dirty := true
var _decor := {}  ## prop name -> its MultiMeshInstance3Ds (leaves and wood)
var _lots := 4 if Look.compat() else TUFTS
var _quoins: MultiMeshInstance3D  ## the dressed corners of the walls
var _tufts: MultiMeshInstance3D  ## static grass on the open turf
var _sea: MeshInstance3D
var _sea_mat: ShaderMaterial
var _tray: Node3D  ## the wooden rim and the table it stands on
var _zone_pulse := 0.0
var _last_enclosed := 0
var _wakes := {}  ## ship id -> CPUParticles3D
var _holes: MultiMeshInstance3D
var _pegs: MultiMeshInstance3D
var _blocked_cache := ""
var _blocked_t := 0.0
# versus
var _crosses: Array[MeshInstance3D] = []  ## one aiming ring per player
var _marks: Array[MeshInstance3D] = []  ## a coloured ring around each player's home castle
var _blocked_p: Array[String] = ["", "", ""]
var _last_cells := {}  ## player -> enclosed cells (the territory pulse)


func _ready() -> void:
	game.view = self
	_build_world()
	_fx = BastionEffects.new()
	add_child(_fx)
	game.started.connect(_on_started)
	if game.engine:
		_on_started(game.engine)


func _build_world() -> void:
	_was = [get_viewport().use_taa, get_viewport().msaa_3d, get_viewport().screen_space_aa]
	if not Look.compat():
		get_viewport().msaa_3d = Viewport.MSAA_4X
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	var env := Photo.environment(SiegePhoto.T + "workshop.hdr", 1.0, 0.5, 40.0)
	env.ssao_radius = 0.6
	env.tonemap_exposure = 1.15
	if Look.compat():  # no light bounces there: a flat one, and a gentler curve
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.86, 0.87, 0.9)
		env.ambient_light_energy = 0.6
		env.adjustment_enabled = true
		env.adjustment_saturation = 0.75
	env.ssr_enabled = not Look.compat()  # the sea mirrors the coast, castles and ships
	env.ssr_max_steps = 40
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.2
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43, -52, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 2.7
	sun.light_angular_distance = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 75.0
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.8
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	if Look.compat():
		sun.light_energy = 1.5
	add_child(sun)
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.current = true
	add_child(_camera)

	_sea = MeshInstance3D.new()
	_sea_mat = ShaderMaterial.new()
	_sea_mat.shader = load(SiegePhoto.SH + "siege_sea.gdshader")
	_sea_mat.set_shader_parameter("waves", load(SiegePhoto.T + "waves_nrm.jpg"))
	_sea.material_override = _sea_mat
	_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sea)
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = load(SiegePhoto.SH + "siege_ground.gdshader")
	for t in ["grass", "rock", "sand", "court"]:
		_ground_mat.set_shader_parameter(t + "_col", load(SiegePhoto.T + t + "_col.jpg"))
		_ground_mat.set_shader_parameter(t + "_nrm", load(SiegePhoto.T + t + "_nrm.jpg"))
	for m: ShaderMaterial in [_ground_mat, _sea_mat]:
		m.set_shader_parameter("cloud", load(SiegePhoto.T + "cloud.jpg"))
		m.set_shader_parameter("sand_col", load(SiegePhoto.T + "sand_col.jpg"))
	_ground_mat.set_shader_parameter("land_h", LAND_H)
	_ground = MeshInstance3D.new()
	_ground.material_override = _ground_mat
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)
	_tray = Node3D.new()
	add_child(_tray)

	_tops = _mm(SiegePhoto.mesh("wall_top"), null)
	for v in ["a", "b", "c"]:
		_faces.append(_mm(SiegePhoto.mesh("wall_face_" + v), null))
	_quoins = _mm(SiegePhoto.mesh("wall_quoin"), null)
	for v in ["a", "b"]:
		_rubble.append(_mm(SiegePhoto.mesh("rubble_" + v), null))
	_balls = _mm(SiegePhoto.mesh("ball"), null)
	var gbox := BoxMesh.new()
	gbox.size = Vector3(0.94, 0.6, 0.94)
	_ghost_mat = _mark_mat(0, Color.WHITE)
	_ghost = _mm(gbox, _ghost_mat)
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var disc := PlaneMesh.new()  # a gap in a wall: a peg with a red pennon stands in it, in a pulsing glow
	disc.size = Vector2(1.6, 1.6)
	_holes = _mm(disc, _mark_mat(3, Color.WHITE))
	_pegs = _mm(_peg_mesh(), null)
	_pegs.multimesh.instance_count = 64
	_holes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holes.multimesh.instance_count = 64
	for prop in ["tree_broad", "tree_fir", "boulder_a", "boulder_b"]:
		var list := []
		for m in SiegePhoto.meshes(prop):
			list.append(_mm(m, null))
		_decor[prop] = list
	_tufts = _mm(SiegePhoto.mesh("tuft"), null)
	_tufts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cross = MeshInstance3D.new()
	var sight := PlaneMesh.new()
	sight.size = Vector2(2.0, 2.0)
	_cross.mesh = sight
	_cross.material_override = _mark_mat(1, Color(1.0, 0.36, 0.24))
	_cross.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cross)
	for i in 3:
		var col: Color = BastionGame.PLAYER_COLORS[i]
		var ring := MeshInstance3D.new()
		ring.mesh = sight
		ring.material_override = _mark_mat(1, col.lightened(0.15))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		add_child(ring)
		_crosses.append(ring)
		var mark := MeshInstance3D.new()
		var mt := PlaneMesh.new()
		mt.size = Vector2(4.2, 4.2)
		mark.mesh = mt
		mark.material_override = _mark_mat(2, col.lightened(0.1))
		mark.visible = false
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mark)
		_marks.append(mark)


func _exit_tree() -> void:
	Photo.restore_view(get_viewport(), _was)


static func _mark_mat(kind: int, col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SiegePhoto.SH + "siege_mark.gdshader")
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("tint", col)
	return m


static func _peg_mesh() -> Mesh:
	var pole := CylinderMesh.new()
	pole.top_radius = 0.025
	pole.bottom_radius = 0.035
	pole.height = 1.3
	pole.radial_segments = 8
	var cloth := PrismMesh.new()
	cloth.size = Vector3(0.42, 0.62, 0.02)
	var out := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.append_from(pole, 0, Transform3D(Basis(), Vector3(0, 0.6, 0)))
	st.commit(out)
	st = SurfaceTool.new()
	st.append_from(cloth, 0, Transform3D(Basis(Vector3.FORWARD, PI * 0.5) , Vector3(0.33, 1.02, 0)))
	st.commit(out)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.2, 0.12)
	wood.roughness = 0.8
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.75, 0.05, 0.03)
	red.roughness = 0.9
	red.emission_enabled = true  # it has to be seen in a shadow too
	red.emission = Color(0.35, 0.02, 0.01)
	out.surface_set_material(0, wood)
	out.surface_set_material(1, red)
	return out


func _mm(mesh: Mesh, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	if mat:
		inst.material_override = mat
	add_child(inst)
	return inst


func _on_started(e: BastionEngine) -> void:
	_end_finale()
	for n in _castles: n.queue_free()
	for k in _cannons: _cannons[k].queue_free()
	for k in _ships: _ships[k].queue_free()
	_castles.clear()
	_cannons.clear()
	_ships.clear()
	var n := e.map.w * e.map.h
	for inst in [_tops, _ghost] + _rubble:
		inst.multimesh.instance_count = n
	_tufts.multimesh.instance_count = n * _lots
	_quoins.multimesh.instance_count = n * 2
	for inst in _faces:
		inst.multimesh.instance_count = n * 2
	_last_enclosed = 0
	_last_cells.clear()
	for m in _marks:
		m.visible = false
	for c in _crosses:
		c.visible = false
	_scar_img = Image.create(e.map.w * 4, e.map.h * 4, false, Image.FORMAT_L8)
	_scar_tex = ImageTexture.create_from_image(_scar_img)
	_zone_img = Image.create(e.map.w, e.map.h, false, Image.FORMAT_RGBA8)
	_zone_tex = ImageTexture.create_from_image(_zone_img)
	_ground_mat.set_shader_parameter("scars", _scar_tex)
	_ground_mat.set_shader_parameter("zone", _zone_tex)
	_ground_mat.set_shader_parameter("versus", 1.0 if e.versus else 0.0)
	var key := "%s/%d" % [e.map.name, e.map.w]  # the ground only changes with the map
	if key != _ground_key:
		_ground_key = key
		_lay_ground(e)
	_balls.multimesh.instance_count = 64
	for k in _decor:
		for inst in _decor[k]:
			inst.multimesh.instance_count = n
	for c in e.map.castles:
		var node := SiegePhoto.model("castle")
		node.position = Vector3(c.x + 0.5, LAND_H, c.y + 0.5)
		add_child(node)
		_castles.append(node)
		node.rotation.y = 0.0
		_flag_y = (node.find_child("flag", true, false) as Node3D).position.y
	e.event.connect(_on_event)
	_land_dirty = true
	_cam_look = Vector3(e.map.w * 0.5 - 0.5, 0, e.map.h * 0.5 + 0.4)
	_fit_camera(e)


## The map as soft fields for the ground and sea shaders: land (r), rocks (g), the shelf round the coast (b), the trodden
## ways between the castles (a). Then the grids they are drawn on, and the tray that holds it all.
func _lay_ground(e: BastionEngine) -> void:
	var W := e.map.w
	var H := e.map.h
	var land := Image.create(W * 2, H * 2, false, Image.FORMAT_RF)
	var rock := Image.create(W * 2, H * 2, false, Image.FORMAT_RF)
	var way := Image.create(W * 2, H * 2, false, Image.FORMAT_RF)
	for y in H * 2:
		for x in W * 2:
			var t := e.map.at(x / 2, y / 2)
			land.set_pixel(x, y, Color(0.0 if t == CoastMap.Terrain.WATER else 1.0, 0, 0))
			rock.set_pixel(x, y, Color(1.0 if t == CoastMap.Terrain.ROCK else 0.0, 0, 0))
	for i in e.map.castles.size():  # each castle's own apron, and the way to its nearest neighbours
		var a := Vector2(e.map.castles[i]) + Vector2(0.5, 0.5)
		for y in range(-5, 6):
			for x in range(-5, 6):
				_dab(way, a + Vector2(x, y) * 0.5, 0.75 * smoothstep(2.6, 1.0, Vector2(x, y).length() * 0.5))
		for j in range(i + 1, e.map.castles.size()):
			var b := Vector2(e.map.castles[j]) + Vector2(0.5, 0.5)
			var side := (b - a).orthogonal().normalized()
			var n := int(a.distance_to(b) * 3.0)
			for k in n:
				var t := float(k) / n
				_dab(way, a.lerp(b, t) + side * (sin(t * 7.0 + i * 2.0) * 0.8 * sin(t * PI)), 0.8)
	var shelf := land.duplicate() as Image
	for i in 3:
		_soften(land, 1)
	_soften(rock, 1)
	_soften(way, 1)
	for i in 2:
		_soften(shelf, 2)
	var field := Image.create(W * K, H * K, false, Image.FORMAT_RGBAF)
	for im: Image in [land, rock, shelf, way]:
		im.resize(W * K, H * K, Image.INTERPOLATE_CUBIC)
	var cloud := (load(SiegePhoto.T + "cloud.jpg") as Texture2D).get_image()
	if cloud.is_compressed():
		cloud.decompress()
	cloud.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	var noise := func(u: float, v: float) -> float:
		return cloud.get_pixel(posmod(int(u * 256.0), 256), posmod(int(v * 256.0), 256)).r
	for y in H * K:
		for x in W * K:
			var p := Vector2(x + 0.5, y + 0.5) / K - Vector2(0.5, 0.5)
			# the coast wanders a little off the map's squares
			var q := Vector2(noise.call(p.x * 0.061, p.y * 0.061), noise.call(p.y * 0.057 + 0.4, p.x * 0.057 + 0.4)) - Vector2(0.5, 0.5)
			q += (Vector2(noise.call(p.x * 0.19 + 0.7, p.y * 0.19 + 0.7), noise.call(p.y * 0.21 + 0.1, p.x * 0.21 + 0.1)) - Vector2(0.5, 0.5)) * 0.5
			q = (q * 1.5 * K + Vector2(x, y)).clamp(Vector2.ZERO, Vector2(W * K - 1, H * K - 1))
			var l := clampf(land.get_pixelv(q).r, 0, 1)
			l += 0.11 * noise.call(p.x * 0.13, p.y * 0.13) * smoothstep(0.02, 0.1, l) * smoothstep(0.6, 0.3, l)
			# land that runs off the map ends in a shore too, within its last half cell
			var rim: float = float(mini(mini(x, W * K - 1 - x), mini(y, H * K - 1 - y))) / K + 0.25 * (noise.call(p.x * 0.23, p.y * 0.23) - 0.5)
			l *= smoothstep(0.02, 0.5, rim) if mini(mini(x, W * K - 1 - x), mini(y, H * K - 1 - y)) > 0 else 0.0
			field.set_pixel(x, y, Color(l, clampf(rock.get_pixelv(q).r, 0, 1), clampf(shelf.get_pixelv(q).r, 0, 1), clampf(way.get_pixelv(q).r, 0, 1)))
	field.convert(Image.FORMAT_RGBAH)
	_field = field
	var tex := ImageTexture.create_from_image(field)
	for m: ShaderMaterial in [_ground_mat, _sea_mat]:
		m.set_shader_parameter("field", tex)
		m.set_shader_parameter("map_size", Vector2(W, H))
	var mid := Vector3(W * 0.5 - 0.5, 0, H * 0.5 - 0.5)
	var grid := PlaneMesh.new()
	grid.size = Vector2(W, H)
	grid.subdivide_width = W * K - 1
	grid.subdivide_depth = H * K - 1
	grid.custom_aabb = AABB(Vector3(-W * 0.5, -1, -H * 0.5), Vector3(W, 2.5, H))
	_ground.mesh = grid
	_ground.position = mid
	var water := PlaneMesh.new()
	water.size = Vector2(W + RIM * 2, H + RIM * 2)
	water.subdivide_width = W * 4
	water.subdivide_depth = H * 4
	_sea.mesh = water
	_sea.position = mid
	for c in _tray.get_children():
		c.queue_free()
	var wood := SiegePhoto.photo().material("tray")
	var hx := W * 0.5 + RIM
	var hz := H * 0.5 + RIM
	for r in [[Vector3(hx * 2 + 1.8, 1.7, 0.9), Vector3(0, -0.45, hz + 0.45)], [Vector3(hx * 2 + 1.8, 1.7, 0.9), Vector3(0, -0.45, -hz - 0.45)],
			[Vector3(0.9, 1.7, hz * 2), Vector3(hx + 0.45, -0.45, 0)], [Vector3(0.9, 1.7, hz * 2), Vector3(-hx - 0.45, -0.45, 0)]]:
		_tray.add_child(_plank(r[0], mid + r[1], wood))
	var table := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(150, 110)
	table.mesh = pm
	table.position = mid + Vector3(0, -1.3, 0)
	table.material_override = SiegePhoto.photo().material("table")
	_tray.add_child(table)


## How bare the ground is at `p`: trodden, or falling away to the shore.
func _way_at(p: Vector3) -> float:
	var q := Vector2i(((Vector2(p.x, p.z) + Vector2(0.5, 0.5)) * K).floor())
	if q.x < 0 or q.y < 0 or q.x >= _field.get_width() or q.y >= _field.get_height():
		return 1.0
	var c := _field.get_pixelv(q)
	return 1.0 if c.r < 0.24 or c.g > 0.3 else c.a


static func _dab(img: Image, p: Vector2, v: float) -> void:
	var q := Vector2i(((p + Vector2(0.5, 0.5)) * 2.0).floor())
	if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
		img.set_pixelv(q, Color(maxf(img.get_pixelv(q).r, v), 0, 0))


## A cheap blur, about `r` cells wide (the image has two texels a cell).
static func _soften(img: Image, r: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	img.resize(w / 2 / r, h / 2 / r, Image.INTERPOLATE_TRILINEAR if r > 1 else Image.INTERPOLATE_BILINEAR)
	img.resize(w, h, Image.INTERPOLATE_CUBIC)


## A length of the tray's rim, its edges rounded off.
static func _plank(size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var h := size * 0.5
	var c := 0.12
	var along_x := size.x > size.z
	var ring := [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]
	var a := h.z if along_x else h.x
	var pts: Array[Vector2] = [Vector2(-a, -h.y), Vector2(-a, h.y - c), Vector2(-a + c * 0.3, h.y - c * 0.3), Vector2(-a + c, h.y), Vector2(a - c, h.y), Vector2(a - c * 0.3, h.y - c * 0.3), Vector2(a, h.y - c), Vector2(a, -h.y)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ln := h.x if along_x else h.z
	for i in pts.size() - 1:
		var q: Array[Vector3] = []
		for u in [-ln, ln]:
			for p in [pts[i], pts[i + 1]]:
				q.append(Vector3(u, p.y, p.x) if along_x else Vector3(p.x, p.y, u))
		var order := [0, 2, 1, 1, 2, 3]
		var n := (q[2] - q[0]).cross(q[1] - q[0]).normalized()
		var out := Vector3(q[0].x + q[1].x, 0, q[0].z + q[1].z) * (Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)) + Vector3(0, q[0].y + q[1].y, 0)
		if n.dot(out) > 0.0:
			order = [0, 1, 2, 1, 3, 2]
		else:
			n = -n
		for k in order:
			st.set_normal(n if n.dot(out) > 0 else -n)
			st.set_color(Color.WHITE)
			st.add_vertex(q[k])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = at
	return mi


## Two framings of the whole map: angled for the battle, steeper (closer to top-down) for placing cannons and
## walls, where seeing every cell clearly matters more. Each is pulled back until the map fits the screen.
const BATTLE_DIR := Vector3(0, 21, 17)
const PLACE_DIR := Vector3(0, 30, 8)


func _fit_camera(e: BastionEngine) -> void:
	_cam_dist_battle = _fit_distance(e, BATTLE_DIR.normalized())
	_cam_dist_place = _fit_distance(e, PLACE_DIR.normalized())
	_cam_base = _cam_look + BATTLE_DIR.normalized() * _cam_dist_battle


func _fit_distance(e: BastionEngine, dir: Vector3) -> float:
	var corners := [Vector3(-1.5, 0, -1.0), Vector3(e.map.w + 0.5, 0, -1.0), Vector3(0.5, 0, e.map.h - 0.6),
		Vector3(e.map.w - 1.5, 0, e.map.h - 0.6)]
	var dist := 12.0
	var vp := get_viewport().get_visible_rect().size
	while dist < 95.0:
		_camera.position = _cam_look + dir * dist
		_camera.look_at(_cam_look)
		var ok := true
		for c in corners:
			var sp := _camera.unproject_position(c)
			if _camera.is_position_behind(c) or sp.x < 0 or sp.y < 24 or sp.x > vp.x or sp.y > vp.y - 24:
				ok = false
				break
		if ok:
			break
		dist += 0.5
	return dist


## The camera swings along an arc between the two framings (0 battle, 1 placement), easing in and out.
func _update_camera_arc(e: BastionEngine, delta: float) -> void:
	var placing := e.phase in [BastionEngine.Phase.CHOOSE, BastionEngine.Phase.CANNONS, BastionEngine.Phase.BUILD]
	_top_goal = 1.0 if placing else 0.0
	_top_lin = move_toward(_top_lin, _top_goal, delta / 1.4)
	var k := smoothstep(0.0, 1.0, _top_lin)
	var dir := BATTLE_DIR.normalized().slerp(PLACE_DIR.normalized(), k)
	_cam_base = _cam_look + dir * lerpf(_cam_dist_battle, _cam_dist_place, k)
	_top = k


## Map cell under a screen position (null when off the board).
func screen_to_cell(screen: Vector2):
	var from := _camera.project_ray_origin(screen)
	var dir := _camera.project_ray_normal(screen)
	if absf(dir.y) < 0.001:
		return null
	var t := (LAND_H - from.y) / dir.y
	var p := from + dir * t
	return Vector2(p.x, p.z)


func _on_event(kind: String, d: Dictionary) -> void:
	var e := game.engine
	match kind:
		"cannon_placed":
			var node := SiegePhoto.model("cannon")
			node.position = Vector3(d["pos"].x + 0.5, LAND_H, d["pos"].y + 0.5)
			node.scale = Vector3.ONE * 0.01
			add_child(node)
			create_tween().tween_property(node, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_cannons[d["pos"]] = node
			_fx.dust(node.position, 14)
			if e.versus:  # a coloured plinth: whose cannon it is
				var base := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.95
				cyl.bottom_radius = 1.0
				cyl.height = 0.06
				base.mesh = cyl
				var paint := StandardMaterial3D.new()
				paint.albedo_color = BastionGame.PLAYER_COLORS[d.get("player", 0)].darkened(0.15)
				paint.roughness = 0.7
				base.material_override = paint
				base.position.y = 0.02
				base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.add_child(base)
		"cannon_hit":
			_fx.explosion(Vector3(d["pos"].x + 0.5, LAND_H + 0.5, d["pos"].y + 0.5), 0.5)
			_shake = maxf(_shake, 0.25)
		"cannon_destroyed":
			_land_dirty = true
			_shake = maxf(_shake, 0.5)
			_fx.explosion(Vector3(d["pos"].x + 0.5, LAND_H + 0.5, d["pos"].y + 0.5), 1.6)
			_scar(Vector2(d["pos"]) + Vector2(0.5, 0.5), 1.8)
			var node: Node3D = _cannons.get(d["pos"])
			if node:
				_cannons.erase(d["pos"])
				node.queue_free()
		"player_out":
			_land_dirty = true
		"wall_placed", "castle_claimed", "enclosed":
			_land_dirty = true
			if kind == "enclosed":
				var who: int = d.get("player", 0)
				if d["cells"] > _last_cells.get(who, 0) + 2:
					_zone_pulse = 1.0  # a new area closed: flash it
				_last_cells[who] = d["cells"]
			if kind == "wall_placed":
				for c in d["cells"]:
					_fx.dust(Vector3(c.x, LAND_H + 0.3, c.y), 5)
		"shot":
			var from: Vector2 = d["from"]
			var out: Vector2 = (Vector2(d["to"]) - from).normalized() * (0.75 if d["ours"] else 0.4)
			_fx.muzzle(Vector3(from.x + out.x, LAND_H + (0.62 if d["ours"] else 0.0), from.y + out.y), d["ours"], Vector3(out.x, 0.0, out.y).normalized())
			if d["ours"]:
				_shake = maxf(_shake, 0.15)
				recoil(from)
		"impact":
			var at: Vector2 = d["at"]
			var water: bool = e.map.at(roundi(at.x), roundi(at.y)) == CoastMap.Terrain.WATER
			_fx.impact(Vector3(at.x, (0.1 if water else LAND_H + 0.2), at.y), water)
			if not water:
				_scar(at, 0.85)
		"wall_destroyed":
			_land_dirty = true
			_shake = maxf(_shake, 0.35)
			_fx.explosion(Vector3(d["at"].x, LAND_H + 0.4, d["at"].y), 0.7)
			_scar(d["at"], 1.2)
		"ship_hit":
			_fx.explosion(Vector3(d["at"].x, 0.5, d["at"].y), 0.6)
		"ship_sunk":
			_fx.explosion(Vector3(d["at"].x, 0.5, d["at"].y), 1.4)
			var node: Node3D = _ships.get(d["id"])
			if node:
				_ships.erase(d["id"])
				_sinking.append([node, 0.0])
		"island_held":
			finale = SiegeFinale.new(self)
			add_child(finale)
			game.finale_seconds = SiegeFinale.length()
			_lens = CameraAttributesPractical.new()
			_lens.dof_blur_amount = 0.07
			_lens.dof_blur_far_enabled = true
			_lens.dof_blur_near_enabled = true
			_lens.dof_blur_near_transition = 1.0
		"phase":
			_land_dirty = true
			if d["phase"] == BastionEngine.Phase.BUILD:
				for k in _ships:
					_sinking.append([_ships[k], 0.0])
				_ships.clear()


func _process(delta: float) -> void:
	var e := game.engine
	if e == null:
		return
	_time += delta
	if _land_dirty:
		_rebuild_board(e)
		_land_dirty = false
	_zone_pulse = maxf(0.0, _zone_pulse - delta * 0.8)
	_ground_mat.set_shader_parameter("pulse", _zone_pulse)
	_blocked_t -= delta
	if _blocked_t <= 0.0:
		_blocked_cache = e.blocked()
		for pl in e.players:
			_blocked_p[pl.index] = e.blocked(pl.index)
		_blocked_t = 0.25
	_update_holes(e)
	_update_ships(e, delta)
	_update_balls(e)
	_update_cursor(e)
	_update_cannons(e)
	for c in e.map.castles.size():
		var home := c == e.home_castle
		_castles[c].rotation.y = 0.0 if home else PI * 0.5 * float([1, 3, 0, 2][c % 4])  # not four times the same picture
		var enclosed := e.enclosed_castles.has(c)
		if e.versus:
			home = false
			enclosed = false
			for pl in e.players:
				home = home or (pl.home_castle == c and pl.alive)
				enclosed = enclosed or pl.enclosed_castles.has(c)
		var fl := _castles[c].find_child("flag", true, false) as Node3D  # a castle whose walls hold flies its flag
		if fl:
			var up := 1.0 if enclosed or e.phase == BastionEngine.Phase.CHOOSE else 0.0
			var k := move_toward(fl.get_meta("up", up), up, delta * 0.8)
			if finale and home:
				k = finale.flag()
			fl.set_meta("up", k)
			fl.visible = k > 0.02
			fl.position.y = _flag_y - (1.0 - k) * 0.35
			fl.scale = Vector3.ONE * (1.35 if home else 1.0) * lerpf(0.4, 1.0, k)
	# camera: steeper while placing, a slow drift around the board (calmer while placing), shake on impacts
	if e.versus:
		for pl in e.players:
			var m := _marks[pl.index]
			m.visible = pl.home_castle >= 0 and pl.alive
			if m.visible:
				var cp := e.map.castles[pl.home_castle]
				m.position = Vector3(cp.x + 0.5, LAND_H + 0.04, cp.y + 0.5)
				m.scale = Vector3(1, 0.4, 1) * (1.0 + 0.04 * sin(_time * 3.0 + pl.index))
	_update_camera_arc(e, delta)
	_shake = maxf(0.0, _shake - delta * 1.5)
	var drift := Vector3(sin(_time * 0.05) * 1.5, 0, cos(_time * 0.04) * 0.8) * (1.0 - 0.7 * _top)
	var jitter := Vector3(sin(_time * 61.0), sin(_time * 53.0), 0) * _shake * _shake * (0.6 if Settings.camera_shake else 0.0)
	_camera.position = _cam_base + drift + jitter
	_camera.look_at(_cam_look + drift * 0.3)
	_camera.fov = FOV
	_tufts.visible = get_viewport().get_camera_3d().global_position.y < 9.0  # single blades: only seen from near
	if finale:
		var s := finale.shot(_camera.transform, FOV)
		_camera.look_at_from_position(s[0], s[1])
		_camera.fov = s[2]
		_lens.dof_blur_far_distance = s[3] * 1.35 + 0.5
		_lens.dof_blur_far_transition = s[3] * 1.2
		_lens.dof_blur_near_distance = maxf(0.3, s[3] * 0.5)
		_camera.attributes = _lens if finale.t > 0.8 else null


func _end_finale() -> void:
	if finale:
		finale.queue_free()
		finale = null
	_camera.attributes = null


func _rebuild_board(e: BastionEngine) -> void:
	var tops := 0
	var faces := [0, 0, 0]
	var heaps := [0, 0]
	var corners := 0
	for y in e.map.h:
		for x in e.map.w:
			var who: int = e.territory[y * e.map.w + x] - 1
			var c := e.cell(x, y)
			if who < 0 and c == BastionEngine.Cell.WALL and e.enclosed_near(x, y):
				who = maxi(0, e.owner_at(x, y))  # the yard's paving runs in under its walls
			_zone_img.set_pixel(x, y, Color(BastionGame.PLAYER_COLORS[who], 1.0) if who >= 0 else Color(0, 0, 0, 0))
			if c == BastionEngine.Cell.WALL:
				var tint := Color.WHITE
				if e.versus:  # the owner's colour, washed over the stone
					var team: Color = BastionGame.PLAYER_COLORS[e.owner_at(x, y)]
					tint = Color.WHITE.lerp(team, 0.78) * 1.3
					if team.b > team.r:  # the stone is warm: blue takes more paint
						tint *= Color(0.72, 0.95, 1.5)
				var own := float((x * 37 + y * 91 + x * y * 13) % 17) / 16.0  # each stretch of wall weathered a little otherwise
				tint *= Color(0.84 + 0.22 * own, 0.84 + 0.2 * own, 0.86 + 0.15 * own)
				_tops.multimesh.set_instance_transform(tops, Transform3D(Basis(Vector3.UP, PI * 0.5 * ((x * 7 + y * 3) % 4)), Vector3(x, LAND_H, y)))
				_tops.multimesh.set_instance_color(tops, tint)
				tops += 1
				for d in 4:
					var n: Vector2i = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)][d]
					if e.cell(x + n.x, y + n.y) == BastionEngine.Cell.WALL:
						continue
					var v := absi(x * 5 + y * 11 + d) % 3
					_faces[v].multimesh.set_instance_transform(faces[v], Transform3D(Basis(Vector3.UP, PI * 0.5 * d), Vector3(x, LAND_H, y)))
					_faces[v].multimesh.set_instance_color(faces[v], tint)
					faces[v] += 1
					var side := Vector2i(n.y, -n.x)  # a corner: the next side round is open too
					if e.cell(x + side.x, y + side.y) != BastionEngine.Cell.WALL and corners < _quoins.multimesh.instance_count:
						_quoins.multimesh.set_instance_transform(corners, Transform3D(Basis(Vector3.UP, PI * 0.5 * d), Vector3(x, LAND_H, y)))
						_quoins.multimesh.set_instance_color(corners, tint)
						corners += 1
			elif c == BastionEngine.Cell.RUBBLE:
				var v := (x + y) % 2
				_rubble[v].multimesh.set_instance_transform(heaps[v], Transform3D(Basis(Vector3.UP, float(x * 7 + y)), Vector3(x, LAND_H, y)))
				heaps[v] += 1
	_tops.multimesh.visible_instance_count = tops
	_quoins.multimesh.visible_instance_count = corners
	for v in 3:
		_faces[v].multimesh.visible_instance_count = faces[v]
	for v in 2:
		_rubble[v].multimesh.visible_instance_count = heaps[v]
	_zone_tex.update(_zone_img)
	_place_decor(e)


## Burns the ground where a shot has landed (four texels a cell).
func _scar(at: Vector2, r: float) -> void:
	var c := (at + Vector2(0.5, 0.5)) * 4.0
	var k := int(ceilf(r * 4.0))
	for y in range(int(c.y) - k, int(c.y) + k + 1):
		for x in range(int(c.x) - k, int(c.x) + k + 1):
			if x < 0 or y < 0 or x >= _scar_img.get_width() or y >= _scar_img.get_height():
				continue
			var v := 0.9 * smoothstep(r * 4.0, 0.0, Vector2(x + 0.5, y + 0.5).distance_to(c))
			_scar_img.set_pixel(x, y, Color.WHITE * maxf(_scar_img.get_pixel(x, y).r, v))
	_scar_tex.update(_scar_img)


## The gun that has just fired jumps back on its carriage.
func recoil(from: Vector2) -> void:
	var best: Node3D = null
	for k in _cannons:
		if (Vector2(k) + Vector2(0.5, 0.5)).distance_to(from) < 0.8:
			best = _cannons[k]
	if best == null:
		return
	var car := best.find_child("carriage", true, false) as Node3D
	var tw := create_tween()
	var back := -car.basis.z * 0.2
	tw.tween_property(car, "position", Vector3(back.x, 0, back.z), 0.05).set_ease(Tween.EASE_OUT)
	tw.tween_property(car, "position", Vector3.ZERO, 0.55).set_trans(Tween.TRANS_SINE)


## Trees and boulders on free land, from a fixed pattern (hidden under anything built); crags on the map's rocks.
func _place_decor(e: BastionEngine) -> void:
	var counts := {}
	var tufts := 0
	var rng := RandomNumberGenerator.new()
	for y in e.map.h:
		for x in e.map.w:
			if not e.map.is_land(x, y) or e.map.castle_at(x, y) >= 0 or e.cell(x, y) != BastionEngine.Cell.EMPTY or e.territory[y * e.map.w + x] > 0:
				continue
			rng.seed = x * 7919 + y * 104729
			for i in _lots:
				var p := Vector3(x + rng.randf_range(-0.5, 0.5), LAND_H - 0.01, y + rng.randf_range(-0.5, 0.5))
				var bare := maxf(_way_at(p), 0.0)
				if bare > 0.4:
					continue
				var s := rng.randf_range(0.6, 1.25)
				_tufts.multimesh.set_instance_transform(tufts, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.2), s)), p))
				tufts += 1
	_tufts.multimesh.visible_instance_count = tufts
	for k in _decor:
		counts[k] = 0
	for y in e.map.h:
		for x in e.map.w:
			var h := absi((x * 73856093) ^ (y * 19349663)) % 1000
			var prop := ""
			var size := 0.3 + float(h % 7) * 0.022
			if e.map.at(x, y) == CoastMap.Terrain.ROCK:
				prop = "boulder_a" if h % 2 else "boulder_b"
				size = 0.62 + float(h % 5) * 0.09
			elif not e.map.is_land(x, y) or e.map.castle_at(x, y) >= 0 or e.cell(x, y) != BastionEngine.Cell.EMPTY or e.territory[y * e.map.w + x] > 0:
				continue
			else:
				var wood := sin(x * 0.55 + 1.3) * sin(y * 0.62 + x * 0.21) # they stand in copses
				if h < 45 + int(230.0 * smoothstep(0.35, 0.95, wood)):
					prop = "tree_fir" if (h + int(wood * 9.0)) % 3 == 0 else "tree_broad"
				elif h > 965:
					prop = "boulder_a" if h % 2 else "boulder_b"
					size = 0.12 + float(h % 5) * 0.03
			if prop == "":
				continue
			var off := Vector3(float(h % 7) / 7.0 - 0.45, -0.02, float(h % 11) / 11.0 - 0.45) * 0.5
			var xf := Transform3D(Basis(Vector3.UP, float(h)).scaled(Vector3.ONE * size), Vector3(x, LAND_H, y) + off)
			for inst in _decor[prop]:
				inst.multimesh.set_instance_transform(counts[prop], xf)
				inst.multimesh.set_instance_color(counts[prop], Color.WHITE)
			counts[prop] += 1
	rng.seed = 4711  # fallen rocks along the shore
	for i in 2600:
		var at := Vector2(rng.randf() * e.map.w, rng.randf() * e.map.h) - Vector2(0.5, 0.5)
		var size := 0.07 + 0.2 * pow(rng.randf(), 3.0)
		var turn := rng.randf() * TAU
		var land := _field.get_pixel(clampi(int((at.x + 0.5) * K), 0, _field.get_width() - 1), clampi(int((at.y + 0.5) * K), 0, _field.get_height() - 1)).r
		if land < 0.05 or land > 0.17 or sin(at.x * 1.1) + sin(at.y * 1.4 + at.x * 0.3) < -0.2:
			continue
		var prop := "boulder_a" if i % 2 else "boulder_b"
		if counts[prop] >= _decor[prop][0].multimesh.instance_count:
			break
		for inst in _decor[prop]:
			inst.multimesh.set_instance_transform(counts[prop], Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(1.0, 0.8, 1.0) * size), Vector3(at.x, 0.0, at.y)))
			inst.multimesh.set_instance_color(counts[prop], Color(0.75, 0.75, 0.75))
		counts[prop] += 1
	for k in _decor:
		for inst in _decor[k]:
			inst.multimesh.visible_instance_count = counts[k]


func _update_ships(e: BastionEngine, delta: float) -> void:
	for s in e.ships:
		var node: Node3D = _ships.get(s["id"])
		if node == null:
			node = SiegePhoto.model(["ship_small", "ship_medium", "ship_large"][s["size"] - 1])
			node.scale = Vector3.ONE * 1.25
			node.add_child(wash(s["size"]))
			add_child(node)
			_ships[s["id"]] = node
		var pos := Vector3(s["pos"].x, 0.03 * sin(_time * 1.6 + s["id"]), s["pos"].y)
		var heading: Vector2 = s["target"] - s["pos"]
		if heading.length() > 0.05:
			var want := atan2(heading.x, heading.y)  # ships face +Z (Blender's -Y)
			node.rotation.y = lerp_angle(node.rotation.y, want, 1.0 - exp(-delta * 3.0))
		node.rotation.z = 0.045 * sin(_time * 1.7 + s["id"])
		node.position = pos
		var wake: CPUParticles3D = _wakes.get(s["id"])
		if wake == null:
			wake = _make_wake()
			_wakes[s["id"]] = wake
		wake.position = pos - node.global_transform.basis.z * -0.6 * float(s["size"])
		wake.emitting = heading.length() > 0.2
	for id in _wakes.keys():
		if not _ships.has(id):  # ship gone: let its wake fade out, then free it
			var w: CPUParticles3D = _wakes[id]
			_wakes.erase(id)
			w.emitting = false
			get_tree().create_timer(2.5).timeout.connect(w.queue_free)
	for entry in _sinking.duplicate():
		var node: Node3D = entry[0]
		entry[1] += delta
		node.position.y -= delta * 0.5
		node.rotation.x += delta * 0.4
		node.visible = node.position.y > -0.9  # gone once under the surface (no glow through the water)
		if entry[1] > 3.0:
			node.queue_free()
			_sinking.erase(entry)


## Pulsing red markers on the cells that still need a wall to seal a castle (not when it is wide open).
func _update_holes(e: BastionEngine) -> void:
	var n := 0
	var show := e.phase == BastionEngine.Phase.BUILD or e.phase == BastionEngine.Phase.CANNONS
	if show and e.versus:  # versus: the gaps in each player's home ring
		var pulse := 0.55 + 0.45 * sin(_time * 7.0)
		for pl in e.players:
			var holes: Array = pl.castle_holes.get(pl.home_castle, [])
			if not pl.alive or holes.size() > BastionEngine.HOLE_LIMIT:
				continue
			for h in holes:
				if n >= 64:
					break
				_gap(n, h, pulse)
				n += 1
	elif show:
		var pulse := 0.55 + 0.45 * sin(_time * 7.0)
		for c in e.castle_holes:
			var holes: Array = e.castle_holes[c]
			# beacons for the home castle, and for other castles only once they are close to sealed
			if holes.size() > BastionEngine.HOLE_LIMIT or (c != e.home_castle and holes.size() > 6):
				continue
			for h in holes:
				if n >= 64:
					break
				_gap(n, h, pulse)
				n += 1
	_holes.multimesh.visible_instance_count = n
	_pegs.multimesh.visible_instance_count = n


func _gap(n: int, at: Vector2i, pulse: float) -> void:
	_holes.multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * (0.85 + 0.25 * pulse)), Vector3(at.x, LAND_H + 0.12, at.y)))
	_holes.multimesh.set_instance_color(n, Color(1.0, 0.12, 0.06, 0.35 + 0.5 * pulse))
	_pegs.multimesh.set_instance_transform(n, Transform3D(Basis(Vector3.UP, 0.15 * sin(_time * 3.0 + at.x)), Vector3(at.x, LAND_H, at.y)))


## The water about a hull of `size` (1-3).
static func wash(size: int) -> MeshInstance3D:
	var L: float = [1.35, 1.8, 2.35][size - 1]
	var q := PlaneMesh.new()
	q.size = Vector2(L * 0.29 + 0.7, L + 0.6)
	var m := ShaderMaterial.new()
	m.shader = load(SiegePhoto.SH + "siege_wash.gdshader")
	m.set_shader_parameter("cloud", load(SiegePhoto.T + "cloud.jpg"))
	m.set_shader_parameter("hull", Vector2(L * 0.13 + 0.03, L * 0.47))
	m.set_shader_parameter("half_size", q.size * 0.5)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position.y = 0.05
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_wake() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 2.2
	p.local_coords = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 30.0
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.2
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.667
	p.scale_amount_max = 1.33
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	q.orientation = PlaneMesh.FACE_Y
	p.mesh = q
	p.material_override = Fx.material("flat", Color(1, 1, 1, 0.7))
	p.scale_amount_curve = Fx.size_curve(true)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.8))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	add_child(p)
	return p


func _update_balls(e: BastionEngine) -> void:
	var i := 0
	for b in e.balls:
		var k: float = clampf(b["t"] / b["dur"], 0.0, 1.0)
		var p: Vector2 = b["from"].lerp(b["to"], k)
		var arc: float = 4.0 * k * (1.0 - k) * (1.5 + b["dur"] * 1.5)
		_balls.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(p.x, LAND_H + 0.6 + arc, p.y)))
		i += 1
		if i >= 64:
			break
	_balls.multimesh.visible_instance_count = i


func _update_cursor(e: BastionEngine) -> void:
	if e.versus:
		_cross.visible = false
		_update_cursors_versus(e)
		return
	var n := 0
	_cross.visible = finale == null and e.phase == BastionEngine.Phase.BATTLE and not game.demo
	var pulse := 0.6 + 0.4 * sin(_time * 8.0)
	match e.phase:
		BastionEngine.Phase.BUILD:
			var at := Vector2i(e.cursor.round())
			var ok := e.can_place_piece(at)
			var grey := _blocked_cache == "piece"
			for c in e.piece_cells_at(at):
				_ghost.multimesh.set_instance_transform(n, Transform3D(Basis(), Vector3(c.x, LAND_H + 0.35, c.y)))
				var gc := Color(0.5, 0.5, 0.5) if grey else (Color(0.3, 1.0, 0.4) if ok else Color(1.0, 0.25, 0.2))
				_ghost.multimesh.set_instance_color(n, gc * Color(1, 1, 1, 0.55 * pulse))
				n += 1
		BastionEngine.Phase.CANNONS:
			if e.cannons_to_place > 0:
				var at := Vector2i(e.cursor.round())
				var ok := e.can_place_cannon(at)
				for dy in 2:
					for dx in 2:
						_ghost.multimesh.set_instance_transform(n, Transform3D(Basis(), Vector3(at.x + dx, LAND_H + 0.3, at.y + dy)))
						_ghost.multimesh.set_instance_color(n, (Color(0.3, 0.7, 1.0) if ok else Color(1.0, 0.25, 0.2)) * Color(1, 1, 1, 0.5 * pulse))
						n += 1
		BastionEngine.Phase.CHOOSE:
			var c := e.map.castle_at(roundi(e.cursor.x), roundi(e.cursor.y))
			if c < 0:
				c = e._nearest_castle(e.cursor)
			var p := e.map.castles[c]
			for y in range(p.y - 1, p.y + 3):
				for x in range(p.x - 1, p.x + 3):
					if x == p.x - 1 or x == p.x + 2 or y == p.y - 1 or y == p.y + 2:
						_ghost.multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(1, 0.3, 1)), Vector3(x, LAND_H + 0.1, y)))
						_ghost.multimesh.set_instance_color(n, Color(1.0, 0.85, 0.3, 0.6 * pulse))
						n += 1
		BastionEngine.Phase.BATTLE:
			_cross.position = Vector3(e.cursor.x, LAND_H + 0.5, e.cursor.y)
			_cross.rotation.y = _time * 2.0
	_ghost.multimesh.visible_instance_count = n


## Versus: every player's ghost piece, cannon spot, castle choice or aiming ring, in their colour (a red tint
## where it cannot go, grey when the piece fits nowhere).
func _update_cursors_versus(e: BastionEngine) -> void:
	var n := 0
	var pulse := 0.6 + 0.4 * sin(_time * 8.0)
	for pl in e.players:
		var p := pl.index
		var col: Color = BastionGame.PLAYER_COLORS[p]
		var bad := col.lerp(Color(1.0, 0.1, 0.1), 0.7) * Color(0.8, 0.8, 0.8)
		var ring := _crosses[p]
		ring.visible = pl.alive and e.phase == BastionEngine.Phase.BATTLE
		if not pl.alive:
			continue
		match e.phase:
			BastionEngine.Phase.BUILD:
				var at := Vector2i(pl.cursor.round())
				var ok := e.can_place_piece(at, p)
				var grey := _blocked_p[p] == "piece"
				for c in e.piece_cells_at(at, p):
					_ghost.multimesh.set_instance_transform(n, Transform3D(Basis(), Vector3(c.x, LAND_H + 0.35, c.y)))
					var gc := Color(0.5, 0.5, 0.5) if grey else (col.lightened(0.25) if ok else bad)
					_ghost.multimesh.set_instance_color(n, gc * Color(1, 1, 1, 0.6 * pulse))
					n += 1
			BastionEngine.Phase.CANNONS:
				if pl.cannons_to_place > 0:
					var at := Vector2i(pl.cursor.round())
					var ok := e.can_place_cannon(at, p)
					for dy in 2:
						for dx in 2:
							_ghost.multimesh.set_instance_transform(n, Transform3D(Basis(), Vector3(at.x + dx, LAND_H + 0.3, at.y + dy)))
							_ghost.multimesh.set_instance_color(n, (col.lightened(0.25) if ok else bad) * Color(1, 1, 1, 0.55 * pulse))
							n += 1
			BastionEngine.Phase.CHOOSE:
				var c := pl.home_castle
				if c < 0:
					c = e.map.castle_at(roundi(pl.cursor.x), roundi(pl.cursor.y))
					if c < 0 or e.map.region_of(e.map.castles[c].x, e.map.castles[c].y) != p:
						c = e._nearest_castle(pl.cursor, p)
				var cp := e.map.castles[c]
				var a := 0.9 if pl.home_castle >= 0 else 0.6 * pulse
				for y in range(cp.y - 1, cp.y + 3):
					for x in range(cp.x - 1, cp.x + 3):
						if x == cp.x - 1 or x == cp.x + 2 or y == cp.y - 1 or y == cp.y + 2:
							_ghost.multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(1, 0.3, 1)), Vector3(x, LAND_H + 0.1, y)))
							_ghost.multimesh.set_instance_color(n, Color(col.lightened(0.2), a))
							n += 1
			BastionEngine.Phase.BATTLE:
				ring.position = Vector3(pl.cursor.x, LAND_H + 0.5, pl.cursor.y)
				ring.rotation.y = _time * 2.0 + p
	_ghost.multimesh.visible_instance_count = n


func _update_cannons(e: BastionEngine) -> void:
	for c in e.cannons:
		var node: Node3D = _cannons.get(c["pos"])
		if node == null:
			continue
		var car := node.find_child("carriage", true, false) as Node3D
		if e.phase == BastionEngine.Phase.BATTLE and c["active"]:
			var aim: Vector2 = e.cursor - (Vector2(c["pos"]) + Vector2(0.5, 0.5))
			if e.versus:
				aim = e.players[c["player"]].cursor - (Vector2(c["pos"]) + Vector2(0.5, 0.5))
			elif game.demo and not e.ships.is_empty():
				aim = e.ships[0]["pos"] - (Vector2(c["pos"]) + Vector2(0.5, 0.5))
			# the models face +Z (Blender's -Y)
			car.rotation.y = lerp_angle(car.rotation.y, atan2(aim.x, aim.y), 0.15)
		var gun := node.find_child("gun", true, false) as Node3D  # out of the walls: nobody serves it, its muzzle drops
		gun.rotation.x = lerpf(gun.rotation.x, 0.0 if c["active"] else 0.3, 0.1)
		if node.get_meta("on", true) != c["active"]:
			node.set_meta("on", c["active"])
			for mi in node.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).set_instance_shader_parameter("tone", 1.0 if c["active"] else 0.5)
