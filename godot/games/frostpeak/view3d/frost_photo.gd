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
