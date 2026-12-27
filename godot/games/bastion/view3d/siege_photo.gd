class_name SiegePhoto
extends RefCounted
## Bastion Coast's photographic materials (core/art/photo.gd): limestone, slate, oak, bronze and canvas worn by the baked
## masks of tools/blender/bastion_siege.py, the scanned rocks, and the pictures of the miniature trees.

const T := "res://games/bastion/art/textures/"
const SH := "res://games/bastion/shaders/"
const M := "res://games/bastion/art/models/"
const STONE := Color(0.66, 0.559, 0.413)
const ASHLAR := Color(0.632, 0.512, 0.381)
const PLANK := Color(0.648, 0.505, 0.338)
const IRON := Color(0.362, 0.362, 0.37)
const CLOTH := Color(0.55, 0.47, 0.349)
const PAINT := Color(0.212, 0.423, 0.895)

const _LIME := {"scan": "stone", "mean": STONE, "scale": 0.9, "tint": Color(0.96, 0.93, 0.88), "saturation": 0.55, "contrast": 1.5, "rough_lo": 0.75, "rough_hi": 1.0, "bump": 1.6,
	"edge": 0.55, "edge_col": Color(0.72, 0.67, 0.57), "edge_metal": 0.0, "edge_rough": 0.9, "dirt": 1.0, "dirt_col": Color(0.13, 0.115, 0.08), "contact": 0.75, "specular": 0.2}
const _OAK := {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.5, 0.36, 0.24), "contrast": 1.5, "saturation": 0.75, "rough_lo": 0.45, "rough_hi": 0.95, "bump": 1.3,
	"edge": 0.5, "edge_col": Color(0.55, 0.41, 0.28), "edge_metal": 0.0, "edge_rough": 0.75, "dirt": 1.0, "dirt_col": Color(0.05, 0.035, 0.022), "contact": 0.6, "specular": 0.25}
const _CANVAS := {"scan": "burlap", "by_uv2": true, "mean": CLOTH, "tint": Color(0.86, 0.8, 0.68), "saturation": 0.35, "contrast": 0.5, "rough_lo": 0.8, "rough_hi": 1.0, "bump": 0.6,
	"edge": 0.0, "dirt": 0.7, "dirt_col": Color(0.3, 0.24, 0.16), "contact": 0.35, "specular": 0.15}

static var _photo: Photo
static var _cache := {}


static func _kind(base: Dictionary, over: Dictionary) -> Dictionary:
	var d := base.duplicate()
	d.merge(over, true)
	return d


static func photo() -> Photo:
	if _photo:
		return _photo
	var kinds := {
		"wall": _kind(_LIME, {"world": true, "scale": 0.7}),
		"flag": _kind(_LIME, {"world": true, "scale": 0.7, "tint": Color(0.78, 0.74, 0.68), "dirt": 1.3}),
		"burnt": _kind(_LIME, {"tint": Color(0.24, 0.22, 0.2), "edge_col": Color(0.4, 0.37, 0.33)}),
		"cut": _kind(_LIME, {"scale": 1.6, "tint": Color(1.02, 0.98, 0.9)}),
		"base": _kind(_LIME, {"scale": 1.0}),
		"ashlar": _kind(_LIME, {"scan": "ashlar", "by_uv2": true, "mean": ASHLAR, "saturation": 0.6, "contrast": 1.0, "bump": 1.9, "tint": Color(0.92, 0.9, 0.86), "edge": 0.4}),
		"yard": _kind(_LIME, {"scan": "court", "mean": Color(0.399, 0.335, 0.279), "scale": 0.8, "tint": Color(0.62, 0.55, 0.45)}),
		"slate": _kind(_LIME, {"scale": 2.2, "tint": Color(0.27, 0.31, 0.37), "saturation": 0.12, "contrast": 1.3, "bump": 0.8, "rough_lo": 0.4, "rough_hi": 0.8, "edge": 0.35,
			"edge_col": Color(0.5, 0.52, 0.54), "dirt_col": Color(0.1, 0.11, 0.07), "specular": 0.4}),
		"oak": _OAK,
		"oak3": _kind(_OAK, {"by_uv2": false, "scale": 1.4}),
		"char": _kind(_OAK, {"by_uv2": false, "scale": 1.4, "tint": Color(0.09, 0.08, 0.075), "edge_col": Color(0.2, 0.17, 0.15)}),
		"hull": _kind(_OAK, {"contrast": 0.6, "tint": Color(0.43, 0.31, 0.21), "saturation": 0.6, "rough_lo": 0.35, "rough_hi": 0.8}),
		"wale": _kind(_OAK, {"tint": Color(0.13, 0.1, 0.08), "edge_col": Color(0.3, 0.22, 0.15)}),
		"deck": _kind(_OAK, {"tint": Color(0.68, 0.57, 0.42), "saturation": 0.6}),
		"strake": {"scan": "paint", "mean": PAINT, "saturation": 0.0, "tint": Color(0.36, 0.06, 0.04), "contrast": 1.2, "scale": 2.6, "rough_lo": 0.4, "rough_hi": 0.75, "bump": 0.6,
			"edge": 0.15, "edge_col": Color(0.42, 0.3, 0.2), "edge_metal": 0.0, "edge_rough": 0.8, "dirt": 1.0, "dirt_col": Color(0.05, 0.035, 0.022), "chip": true},
		"bronze": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 1.3, "tint": Color(0.9, 0.63, 0.36), "contrast": 1.9, "rough_lo": 0.16, "rough_hi": 0.62, "bump": 0.5, "edge": 0.7,
			"edge_col": Color(0.92, 0.7, 0.4), "edge_rough": 0.2, "dirt": 1.0, "dirt_col": Color(0.1, 0.17, 0.135), "tarnish": 0.95, "tarnish_col": Color(0.2, 0.24, 0.17), "scratches": 0.4},
		"gilt": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 1.6, "tint": Color(1.5, 1.08, 0.5), "contrast": 0.9, "rough_lo": 0.25, "rough_hi": 0.6, "bump": 0.4, "edge": 0.4,
			"edge_col": Color(0.9, 0.74, 0.45), "edge_rough": 0.2, "dirt": 1.1, "tarnish": 0.4, "tarnish_col": Color(0.4, 0.3, 0.18)},
		"iron": {"scan": "iron", "mean": IRON, "metallic": 0.75, "scale": 2.2, "tint": Color(0.5, 0.46, 0.43), "contrast": 1.9, "rough_lo": 0.35, "rough_hi": 0.8, "bump": 0.7, "edge": 0.6,
			"edge_col": Color(0.55, 0.53, 0.5), "edge_rough": 0.35, "dirt": 0.9, "dirt_col": Color(0.12, 0.06, 0.03)},
		"lead": {"scan": "iron", "mean": IRON, "metallic": 0.6, "scale": 1.3, "tint": Color(0.8, 0.82, 0.85), "rough_lo": 0.4, "rough_hi": 0.7, "edge": 0.3, "dirt": 0.6},
		"rope": _kind(_CANVAS, {"by_uv2": false, "scale": 3.0, "tint": Color(0.6, 0.48, 0.32), "bump": 1.4, "contrast": 1.2}),
		"tar": _kind(_CANVAS, {"by_uv2": false, "scale": 3.0, "tint": Color(0.13, 0.1, 0.075)}),
		"canvas": _CANVAS,
		"red": _kind(_CANVAS, {"tint": Color(0.47, 0.14, 0.095), "saturation": 0.0}),
		"hole": _kind(_LIME, {"tint": Color(0.035, 0.03, 0.028), "edge": 0.0, "dirt": 0.0}),
		"pane": {"scan": "iron", "mean": IRON, "tint": Color(0.05, 0.06, 0.07), "scale": 2.0, "rough_lo": 0.13, "rough_hi": 0.3, "bump": 0.2, "edge": 0.0, "dirt": 0.5, "specular": 0.6},
		"tray": {"scan": "table", "world": true, "mean": Color(0.326, 0.185, 0.083), "scale": 0.09, "tint": Color(0.46, 0.31, 0.2), "contrast": 1.4, "saturation": 0.8, "rough_lo": 0.4, "rough_hi": 0.7,
			"bump": 0.35, "edge": 0.0, "dirt": 0.0, "scratches": 0.4, "detail_scale": 0.14, "coat": 0.3, "coat_rough": 0.3},
	}
	kinds["table"] = _kind(kinds["tray"], {"scale": 0.05, "tint": Color(0.58, 0.45, 0.33), "saturation": 0.6, "coat": 0.25, "coat_rough": 0.3})
	var names := {"stone_wall": "wall", "stone_flag": "flag", "stone_burnt": "burnt", "stone_cut": "cut", "ashlar": "ashlar", "yard": "yard", "slate": "slate", "oak_beam": "oak", "oak_door": "oak3",
		"oak_pole": "oak3", "oak_barrel": "oak3", "oak_spar": "oak3", "oak_char": "char", "hull_plank": "hull", "hull_wale": "wale", "deck_plank": "deck", "paint_strake": "strake", "bronze_gun": "bronze",
		"gilt": "gilt", "iron_band": "iron", "iron_shot": "iron", "lead": "lead", "rope": "rope", "rope_tar": "tar", "sail_cloth": "canvas", "sail_red": "red", "dark_hole": "hole", "glass_stern": "pane"}
	_photo = Photo.new(T, kinds, names)
	_photo.many = true
	return _photo


## A model in its materials, worn by its own mask. Stones of the castle and the gun platforms move with their node, so
## they take the scan by the model, not by the world.
static func model(id: String) -> Node3D:
	var n := (load(M + id + ".glb") as PackedScene).instantiate() as Node3D
	dress(n, id)
	return n


static func dress(root: Node, id: String) -> void:
	photo().dress(root, id)
	var car := root.find_child("carriage", true, false)
	if car:
		photo().dress(car, "carriage")
	var sails := root.find_child("sails", true, false)
	if sails:
		photo().dress(sails, "")  # canvas too thin to wear a mask
	for n in _meshes(root):
		for i in n.mesh.get_surface_count():
			var src: Material = n.mesh.surface_get_material(i)
			var name := src.resource_name if src else ""
			if name == "flag_enemy":
				n.set_surface_override_material(i, flag(Color(0.42, 0.075, 0.05), Color(0.8, 0.75, 0.62), 0))
			elif name == "flag_cloth":
				n.set_surface_override_material(i, flag(Color(0.055, 0.13, 0.3), Color(0.78, 0.74, 0.64), 1))
			elif name.begins_with("leaf_"):
				n.set_surface_override_material(i, leaf(name, n.mesh.get_aabb()))
			elif name == "grass_fibre":
				var m := ShaderMaterial.new()
				m.shader = load(SH + "siege_tuft.gdshader")
				m.set_shader_parameter("cloud", load(T + "cloud.jpg"))
				m.set_shader_parameter("grass_col", load(T + "grass_col.jpg"))
				n.set_surface_override_material(i, m)
			elif name == "bark" or name.begins_with("scan_"):
				n.set_surface_override_material(i, scan(name))


static func _meshes(root: Node) -> Array:
	var list := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		list.append(root)
	return list


static func flag(ground: Color, mark: Color, kind: int) -> ShaderMaterial:
	var key := "flag%s%s%d" % [ground, mark, kind]
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(SH + "siege_flag.gdshader")
		m.set_shader_parameter("weave", load(T + "burlap_col.jpg"))
		m.set_shader_parameter("ground_col", ground)
		m.set_shader_parameter("mark_col", mark)
		m.set_shader_parameter("mark", kind)
		_cache[key] = m
	return _cache[key]


static func leaf(id: String, box: AABB) -> ShaderMaterial:
	if not _cache.has(id):
		var m := ShaderMaterial.new()
		m.shader = load(SH + "siege_leaf.gdshader")
		m.set_shader_parameter("leaf", load(T + id + ".png"))
		m.set_shader_parameter("tint", Color(1.0, 0.98, 0.8))
		m.set_shader_parameter("mid", box.get_center())
		m.set_shader_parameter("half_size", box.size * 0.5)
		_cache[id] = m
	return _cache[id]


static func scan(id: String) -> StandardMaterial3D:
	if not _cache.has(id):
		var f: String = T + ("bark" if id == "bark" else "scan_" + {"scan_rock_09": "boulder_a", "scan_namaqualand_boulder_02": "boulder_b"}[id])
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(f + "_col.jpg")
		m.normal_enabled = true
		m.normal_texture = load(f + "_nrm.jpg")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 0.9
		m.metallic_specular = 0.25
		_cache[id] = m
	return _cache[id]


## The meshes of a model with their materials set on them, for MultiMeshes; `mesh` for a model that has only one.
static func meshes(id: String) -> Array[Mesh]:
	var root := model(id)
	var out: Array[Mesh] = []
	for n in _meshes(root):
		var m := (n.mesh as Mesh).duplicate() as Mesh
		for i in m.get_surface_count():
			var o: Material = n.get_surface_override_material(i)
			if o:
				m.surface_set_material(i, o)
		out.append(m)
	root.free()
	return out


static func mesh(id: String) -> Mesh:
	return meshes(id)[0]
