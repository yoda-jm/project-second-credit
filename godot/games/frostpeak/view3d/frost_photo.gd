class_name FrostPhoto
extends RefCounted
## Frostpeak's photographed materials: snow, the winter sky and the spruces (tools/art_frostpeak_textures.py,
## tools/blender/frostpeak_trees.py). Made once, shared by every venue.

const T := "res://games/frostpeak/art/textures/"
const SH := "res://games/frostpeak/shaders/"
const M := "res://games/frostpeak/art/models/"
const TREES := ["a", "b", "c", "d"]
const NEAR := 45.0  ## nearer than this a tree is a full model, further its photograph
const CELL := 48.0  ## the woods are cut into squares this wide, each culled on its own
const TREE_SCALE := 0.58  ## the woods were laid out for trees 6.4 units high; these stand 11

static var _cache := {}


static func snow(params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + "snow.gdshader")
	m.set_shader_parameter("t_fresh", load(T + "snow_fresh_nrm.jpg"))
	m.set_shader_parameter("t_wind", load(T + "snow_wind_nrm.jpg"))
	m.set_shader_parameter("t_packed", load(T + "snow_packed_nrm.jpg"))
	m.set_shader_parameter("t_cloud", load(T + "cloud.jpg"))
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


static func sky() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + "sky.gdshader")
	m.set_shader_parameter("photo", load(T + "sky.hdr"))
	return m


static func _far_material(near_cut: float) -> ShaderMaterial:
	var key := "far%d" % int(near_cut)
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(SH + "spruce_far.gdshader")
		m.set_shader_parameter("t_col", load(T + "spruces_col.webp"))
		m.set_shader_parameter("t_nrm", load(T + "spruces_nrm.jpg"))
		m.set_shader_parameter("near_cut", near_cut)
		_cache[key] = m
	return _cache[key]


static func _near_mesh(kind: int) -> Mesh:
	var key := "near%d" % kind
	if not _cache.has(key):
		var root: Node = (load(M + "spruce_%s.glb" % TREES[kind]) as PackedScene).instantiate()
		var mesh: Mesh = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate()
		root.free()
		for i in mesh.get_surface_count():
			var bark: bool = mesh.surface_get_material(i).resource_name.contains("trunk")
			var m := ShaderMaterial.new()
			m.shader = load(SH + "spruce_near.gdshader")
			m.set_shader_parameter("t_col", load(T + ("bark_col.jpg" if bark else "boughs_col.webp")))
			m.set_shader_parameter("t_nrm", load(T + ("detail.jpg" if bark else "boughs_nrm.jpg")))
			m.set_shader_parameter("far_cut", NEAR)
			m.set_shader_parameter("bark", bark)
			mesh.surface_set_material(i, m)
		_cache[key] = mesh
	return _cache[key]


## A wood under `into`: photographs for all, full trees for those near the camera when `close`.
static func forest(into: Node3D, xforms: Array[Transform3D], seed: int, close: bool, shadows: bool, vis_end := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var cells := {}
	for x in xforms:
		var side := CELL if close else CELL * 4.0
		var key := Vector2i(floori(x.origin.x / side), floori(x.origin.z / side))
		if not cells.has(key):
			cells[key] = []
		var r := rng.randf()
		var kind := 0 if r < 0.36 else (1 if r < 0.62 else (2 if r < 0.76 else 3))
		var b := x.basis.scaled(Vector3(TREE_SCALE, TREE_SCALE * rng.randf_range(0.9, 1.15), TREE_SCALE))
		cells[key].append([kind, Transform3D(b, x.origin)])
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _far_material(NEAR if close else 0.0)
	for key in cells:
		var all: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = quad
		mm.instance_count = all.size()
		var box := AABB()
		for i in all.size():
			var t: Transform3D = all[i][1]
			mm.set_instance_transform(i, t)
			mm.set_instance_custom_data(i, Color((all[i][0] + 0.5) / 4.0, 0, 0))
			var k := t.basis.y.length() * 14.0
			var one := AABB(t.origin - Vector3(k * 0.4, 1.0, k * 0.4), Vector3(k * 0.8, k + 1.0, k * 0.8))
			box = one if i == 0 else box.merge(one)
		var far := MultiMeshInstance3D.new()
		far.multimesh = mm
		far.custom_aabb = box
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis_end > 0.0:
			far.visibility_range_end = vis_end
		into.add_child(far)
		if not close:
			continue
		for kind in 4:
			var own: Array = all.filter(func(e: Array) -> bool: return e[0] == kind)
			if own.is_empty():
				continue
			var nm := MultiMesh.new()
			nm.transform_format = MultiMesh.TRANSFORM_3D
			nm.mesh = _near_mesh(kind)
			nm.instance_count = own.size()
			for i in own.size():
				nm.set_instance_transform(i, own[i][1])
			var inst := MultiMeshInstance3D.new()
			inst.multimesh = nm
			inst.custom_aabb = box
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # its photograph casts the shadow
			inst.visibility_range_end = NEAR + 5.0 + box.size.length() * 0.5
			into.add_child(inst)


# ------------------------------------------------------------------ the athletes

const KINDS := {"skater": 0, "jumper": 1, "biathlete": 2, "bobber": 3}
static var _worn := {}


## Dresses an athlete (tools/blender/frostpeak_dress.py) in its nation's two colours, with its number and a face.
static func wear(n: Node3D, col: Color, accent: Color, number: int, face: int) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var kind: int = KINDS.get(str(mi.name), KINDS.get(str(mi.mesh.resource_name).get_slice("_", 0), 0))
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			var m := _wear_material(str(mat.resource_name) if mat else "", kind, col, accent, number, face)
			if m:
				mi.set_surface_override_material(i, m)


static func _wear_material(part: String, kind: int, col: Color, accent: Color, number: int, face: int) -> Material:
	var key := "%s %d %s %s %d %d" % [part, kind, col, accent, number, face]
	if _worn.has(key):
		return _worn[key]
	var m: Material = null
	match part:
		"suit", "suit_accent", "bib":
			var s := _shader("suit")
			s.set_shader_parameter("base", col)
			s.set_shader_parameter("accent", accent)
			s.set_shader_parameter("number", float(number))
			s.set_shader_parameter("kind", {"bib": 4, "suit_accent": 5}.get(part, kind))
			s.set_shader_parameter("sheen", 0.15 if part == "bib" else [0.8, 0.3, 0.5, 0.75][kind])
			s.set_shader_parameter("bulk", 0.9 if part == "bib" else [0.35, 1.5, 0.6, 0.45][kind])
			s.set_shader_parameter("t_marks", load(T + "suit_marks.png"))
			s.set_shader_parameter("t_folds", load(T + "folds.jpg"))
			m = s
		"helmet", "ski":
			var s := _shader("gear")
			s.set_shader_parameter("base", col)
			s.set_shader_parameter("accent", accent)
			s.set_shader_parameter("kind", 0 if part == "helmet" else 1)
			s.set_shader_parameter("t_marks", load(T + "suit_marks.png"))
			m = s
		"skin":
			var s := _shader("skin")
			s.set_shader_parameter("t_skin", load(T + "skin_%d.jpg" % (face % 4)))
			m = s
		"goggles":   # a mirrored lens
			m = _plain([Color(0.5, 0.36, 0.2), Color(0.55, 0.28, 0.12), Color(0.2, 0.36, 0.5), Color(0.12, 0.13, 0.15)][kind], 0.05, 1.0)
		"hat":
			m = _cloth(col.darkened(0.25), 0.95, 7.0)
		"gloves":
			m = _cloth(Color(0.035, 0.036, 0.042), 0.65, 5.0)
		"athlete_boot":
			m = _cloth([Color(0.03, 0.03, 0.034), Color(0.5, 0.51, 0.53), Color(0.04, 0.045, 0.06), Color(0.55, 0.56, 0.58)][kind], 0.42, 2.0)
		"blade", "ski_edge", "spikes":
			m = _plain(Color(0.68, 0.7, 0.72), 0.22, 1.0)
		"blade_holder", "binding":
			m = _plain(Color(0.2, 0.2, 0.22), 0.38, 0.8)
	_worn[key] = m
	return m


static func _shader(name: String) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load(SH + name + ".gdshader")
	s.set_shader_parameter("t_detail", load(T + "detail.jpg"))
	return s


static func _plain(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func _cloth(c: Color, rough: float, folds: float) -> StandardMaterial3D:
	var m := _plain(c, rough)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * folds
	m.normal_enabled = true
	m.normal_texture = load(T + "folds.jpg")
	m.normal_scale = 0.8
	return m
