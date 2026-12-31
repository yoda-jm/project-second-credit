class_name InkPhoto
extends RefCounted
## Inkstorm's photographic materials: walnut, brass, steel, painted boxwood and paper from scans, worn by each model's baked mask
## (core/art/photo.gd), and the shaders of the map and the ink (shaders/map.gdshaderinc).

const T := "res://games/inkstorm/art/textures/"
const SH := "res://games/inkstorm/shaders/"
const M := "res://games/inkstorm/art/models/"
const WOOD_MEAN := Color(0.42, 0.19, 0.11)

const BRASS := {"scan": "brass", "mean": Color(0.80, 0.62, 0.32), "metallic": 1.0, "scale": 0.8, "tint": Color(1.02, 1.02, 0.98), "saturation": 0.85, "contrast": 0.4, "rough_lo": 0.10, "rough_hi": 0.75, "bump": 0.4,
	"edge": 0.35, "edge_col": Color(0.92, 0.79, 0.52), "edge_rough": 0.18, "dirt": 0.85, "tarnish": 0.5, "tarnish_col": Color(0.52, 0.42, 0.32), "scratches": 0.2, "fingers": 0.2}
const WOOD := {"scan": "wood", "mean": WOOD_MEAN, "by_uv2": true, "bump": 0.9, "edge": 0.3, "edge_metal": 0.0, "edge_col": Color(0.42, 0.27, 0.15), "edge_rough": 0.55, "dirt": 0.9, "scratches": 0.4,
	"fingers": 0.2, "rough_lo": 0.25, "rough_hi": 0.85, "specular": 0.45}
## the small pieces: turned wood under a thin old paint, rubbed off along the edges
const PIECE := {"scan": "wood", "mean": WOOD_MEAN, "scale": 3.0, "saturation": 0.0, "contrast": 0.6, "bump": 0.35, "edge": 0.55, "edge_metal": 0.0, "edge_col": Color(0.62, 0.46, 0.28), "edge_rough": 0.5, "dirt": 0.75,
	"rough_lo": 0.3, "rough_hi": 0.6, "coat": 0.4, "coat_rough": 0.25, "detail_scale": 2.0, "scratches": 0.3}

const KINDS := {
	"plank": {"tint": Color(0.62, 0.60, 0.50), "contrast": 0.9, "saturation": 0.85, "contact": 0.8, "_": "wood"},
	"walnut": {"tint": Color(0.92, 1.0, 0.86), "contrast": 0.85, "saturation": 0.85, "coat": 0.35, "coat_rough": 0.2, "rough_hi": 0.65, "_": "wood"},
	"lacquer": {"tint": Color(1.5, 0.22, 0.16), "contrast": 0.5, "saturation": 0.2, "coat": 1.0, "coat_rough": 0.14, "edge": 0.0, "_": "wood"},
	"brass": {"_": "brass"},
	"steel": {"scan": "steel", "mean": Color(0.58, 0.59, 0.61), "metallic": 1.0, "scale": 1.0, "contrast": 0.8, "rough_lo": 0.15, "rough_hi": 0.5, "bump": 0.4, "edge": 0.4, "edge_col": Color(0.85, 0.85, 0.84), "dirt": 0.8, "scratches": 0.5},
	"iron": {"scan": "", "tint": Color(0.035, 0.028, 0.022), "rough_lo": 0.5, "rough_hi": 0.5, "edge": 0.0, "dirt": 0.0},
	"card": {"scan": "", "by_uv2": true, "rough_lo": 0.7, "rough_hi": 0.7, "bump": 0.0, "edge": 0.0, "dirt": 0.0, "specular": 0.2, "_card": true},
	"paper": {"scan": "paper", "mean": Color(0.96, 0.96, 0.95), "scale": 0.5, "tint": Color(0.80, 0.66, 0.43), "rough_lo": 0.7, "rough_hi": 1.0, "bump": 0.3, "edge": 0.3, "edge_metal": 0.0, "edge_col": Color(0.45, 0.31, 0.17),
		"edge_rough": 0.9, "dirt": 0.8, "specular": 0.25},
	"ribbon": {"scan": "", "tint": Color(0.38, 0.03, 0.03), "rough_lo": 0.55, "rough_hi": 0.55, "edge": 0.0, "dirt": 0.6},
	"inkglass": {"scan": "", "tint": Color(0.010, 0.018, 0.040), "rough_lo": 0.14, "rough_hi": 0.14, "edge": 0.0, "dirt": 0.0, "fingers": 0.3, "specular": 0.45},
	"ink": {"scan": "", "tint": Color(0.006, 0.006, 0.012), "rough_lo": 0.04, "rough_hi": 0.04, "edge": 0.0, "dirt": 0.0, "specular": 0.6},
	"quill": {"scan": "", "tint": Color(0.80, 0.72, 0.52), "rough_lo": 0.4, "rough_hi": 0.4, "edge": 0.0, "dirt": 0.0},
	"feather": {"scan": "paper", "mean": Color(0.96, 0.96, 0.95), "by_uv2": true, "tint": Color(0.88, 0.85, 0.77), "rough_lo": 0.8, "rough_hi": 1.0, "bump": 0.8, "edge": 0.0, "dirt": 0.35},
	"boxwood": {"tint": Color(2.3, 1.75, 1.05), "_": "piece"},
	"ivory": {"tint": Color(3.6, 3.25, 2.55), "contrast": 0.35, "_": "piece"},
	"green": {"tint": Color(0.60, 0.98, 0.42), "_": "piece"},
	"red": {"tint": Color(1.55, 0.30, 0.20), "_": "piece"},
	"pewter": {"scan": "steel", "mean": Color(0.58, 0.59, 0.61), "metallic": 0.7, "tint": Color(0.75, 0.74, 0.72), "rough_lo": 0.4, "rough_hi": 0.7, "edge": 0.3, "dirt": 0.9},
}
const NAMES := {"inkglass": "inkglass", "boxwood_dark": "walnut_piece", "paper_sail": "sail", "walnut_handle": "walnut"}

static var _photo: Photo
static var _ember: StandardMaterial3D


static func photo() -> Photo:
	if _photo == null:
		var kinds := {}
		for k in KINDS:
			kinds[k] = KINDS[k].duplicate()
			var base: Dictionary = {"wood": WOOD, "brass": BRASS, "piece": PIECE}.get(kinds[k].get("_", ""), {})
			kinds[k].erase("_")
			kinds[k].erase("_card")
			kinds[k].merge(base)
		kinds["walnut_piece"] = PIECE.duplicate()
		kinds["walnut_piece"].merge({"tint": Color(1.0, 0.68, 0.42)}, true)
		kinds["sail"] = kinds["paper"].duplicate()
		kinds["sail"].merge({"tint": Color(0.94, 0.88, 0.74), "edge": 0.0, "dirt": 0.3}, true)
		_photo = Photo.new(T, kinds, NAMES)
		_photo.many = true
	return _photo


static func shader(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + name + ".gdshader")
	return m


static func ember() -> StandardMaterial3D:
	if _ember == null:
		_ember = StandardMaterial3D.new()
		_ember.albedo_color = Color(0.1, 0.02, 0.0)
		_ember.emission_enabled = true
		_ember.emission = Color(1.0, 0.30, 0.06)
		_ember.emission_energy_multiplier = 5.0
	return _ember


static func of(id: String, mask := "") -> Material:
	if id.begins_with("glow"):
		return ember()
	var p := photo()
	var kind := p.kind_of(id)
	if kind == "":
		return null
	var m := p.material(kind, mask)
	if kind == "card":
		m.set_shader_parameter("t_col", load(T + "card.jpg"))
		m.set_shader_parameter("has_scan", true)
	return m


## Gives a model its materials by their names: in the game and in the menu.
static func dress(root: Node, name := "") -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var m := of(src.resource_name if src else "", name)
			if m:
				mi.set_surface_override_material(i, m)


## A model's one mesh, its surfaces dressed: for what is drawn many times.
static func mesh(name: String) -> Mesh:
	var s: Node = (load(M + name + ".glb") as PackedScene).instantiate()
	var mi := s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var out: Mesh = mi.mesh.duplicate()
	for i in out.get_surface_count():
		var m := of(mi.mesh.surface_get_material(i).resource_name, name)
		if m is ShaderMaterial and not Look.compat():
			m.set_shader_parameter("by_place", true)
		out.surface_set_material(i, m)
	s.free()
	return out
