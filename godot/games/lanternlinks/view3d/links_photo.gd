class_name LinksPhoto
extends RefCounted
## Lantern Links' photographic materials (core/art/photo.gd): what every named surface of the garden is made of, and the
## pictures of the scanned plants.

const T := "res://games/lanternlinks/art/textures/"
const SH := "res://games/lanternlinks/shaders/"
const PLANK := Color(0.648, 0.505, 0.338)
const IRON := Color(0.362, 0.362, 0.37)
const STONE := Color(0.723, 0.71, 0.613)
const PLASTER := Color(0.716, 0.71, 0.681)
const CLOTH := Color(0.55, 0.47, 0.349)

const KINDS := {
	"timber": {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.31, 0.27, 0.205), "contrast": 1.6, "saturation": 0.5, "rough_lo": 0.4, "rough_hi": 0.95,
		"bump": 1.4, "edge": 0.4, "edge_col": Color(0.42, 0.31, 0.2), "edge_metal": 0.0, "edge_rough": 0.8, "dirt": 1.0, "dirt_col": Color(0.03, 0.026, 0.016), "contact": 0.7, "specular": 0.35},
	"rail": {"scan": "floor", "by_uv2": true, "mean": Color(0.376, 0.295, 0.224), "tint": Color(0.56, 0.51, 0.37), "contrast": 1.3, "saturation": 0.5, "rough_lo": 0.4,
		"rough_hi": 0.95, "bump": 1.3, "edge": 0.0, "dirt": 0.0, "specular": 0.35},
	"white": {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.6, 0.585, 0.54), "contrast": 0.35, "saturation": 0.15, "rough_lo": 0.35, "rough_hi": 0.75,
		"bump": 0.7, "edge": 0.6, "edge_col": Color(0.33, 0.26, 0.18), "edge_metal": 0.0, "edge_rough": 0.85, "dirt": 1.0, "dirt_col": Color(0.12, 0.1, 0.065), "contact": 0.6, "chip": true},
	"green": {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.1, 0.19, 0.145), "contrast": 0.5, "saturation": 0.1, "rough_lo": 0.3, "rough_hi": 0.7,
		"bump": 0.7, "edge": 0.6, "edge_col": Color(0.36, 0.28, 0.19), "edge_metal": 0.0, "edge_rough": 0.85, "dirt": 0.9, "contact": 0.6, "chip": true},
	"red": {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.42, 0.05, 0.035), "contrast": 0.5, "saturation": 0.1, "rough_lo": 0.25, "rough_hi": 0.6,
		"bump": 0.5, "edge": 0.7, "edge_col": Color(0.4, 0.32, 0.24), "edge_metal": 0.0, "edge_rough": 0.8, "dirt": 0.9, "contact": 0.5, "chip": true},
	"cream": {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.62, 0.55, 0.42), "contrast": 0.4, "saturation": 0.15, "rough_lo": 0.3, "rough_hi": 0.65,
		"bump": 0.5, "edge": 0.7, "edge_col": Color(0.36, 0.28, 0.2), "edge_metal": 0.0, "edge_rough": 0.8, "dirt": 0.9, "contact": 0.5, "chip": true},
	"plaster": {"scan": "plaster", "mean": PLASTER, "scale": 0.75, "tint": Color(0.68, 0.6, 0.47), "contrast": 0.55, "saturation": 0.5, "rough_lo": 0.7, "rough_hi": 1.0,
		"bump": 1.2, "edge": 0.3, "edge_col": Color(0.5, 0.44, 0.35), "edge_metal": 0.0, "edge_rough": 0.95, "dirt": 1.0, "dirt_col": Color(0.1, 0.085, 0.05), "contact": 0.8, "specular": 0.2},
	"stone": {"scan": "stone", "mean": STONE, "scale": 1.3, "tint": Color(0.36, 0.345, 0.31), "contrast": 1.7, "saturation": 0.8, "rough_lo": 0.6, "rough_hi": 1.0,
		"bump": 1.8, "edge": 0.5, "edge_col": Color(0.48, 0.45, 0.39), "edge_metal": 0.0, "edge_rough": 0.95, "dirt": 1.2, "dirt_col": Color(0.045, 0.05, 0.022), "contact": 0.9, "specular": 0.25},
	"wet": {"scan": "stone", "mean": STONE, "scale": 1.3, "tint": Color(0.15, 0.15, 0.12), "contrast": 1.7, "rough_lo": 0.13, "rough_hi": 0.5, "bump": 1.4, "edge": 0.0,
		"dirt": 1.0, "dirt_col": Color(0.03, 0.045, 0.015), "contact": 0.8},
	"clay": {"scan": "stone", "mean": STONE, "scale": 2.2, "tint": Color(0.36, 0.125, 0.065), "contrast": 2.0, "saturation": 0.5, "rough_lo": 0.55, "rough_hi": 1.0,
		"bump": 1.5, "edge": 0.4, "edge_col": Color(0.5, 0.26, 0.16), "edge_metal": 0.0, "edge_rough": 0.9, "dirt": 1.3, "dirt_col": Color(0.04, 0.035, 0.02), "contact": 0.9, "specular": 0.25},
	"shingle": {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.26, 0.25, 0.235), "contrast": 1.6, "saturation": 0.25, "rough_lo": 0.6, "rough_hi": 1.0,
		"bump": 1.6, "edge": 0.4, "edge_col": Color(0.4, 0.37, 0.32), "edge_metal": 0.0, "edge_rough": 0.95, "dirt": 1.2, "dirt_col": Color(0.03, 0.032, 0.02), "contact": 0.9, "specular": 0.2},
	"brass": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 4.0, "tint": Color(1.5, 1.08, 0.52), "contrast": 1.0, "rough_lo": 0.2, "rough_hi": 0.65, "bump": 0.4,
		"edge": 0.5, "edge_col": Color(0.9, 0.74, 0.45), "edge_rough": 0.18, "dirt": 0.9, "tarnish": 0.5, "tarnish_col": Color(0.42, 0.33, 0.2), "scratches": 0.4},
	"steel": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 4.0, "tint": Color(1.5, 1.5, 1.52), "contrast": 0.7, "rough_lo": 0.18, "rough_hi": 0.5, "bump": 0.3,
		"edge": 0.5, "edge_col": Color(0.85, 0.85, 0.85), "edge_rough": 0.15, "dirt": 0.6, "scratches": 0.7, "fingers": 0.3},
	"iron": {"scan": "rust", "mean": Color(0.386, 0.225, 0.124), "metallic": 0.7, "scale": 3.0, "tint": Color(0.3, 0.28, 0.27), "contrast": 1.2, "saturation": 0.45, "rough_lo": 0.35,
		"rough_hi": 0.9, "bump": 1.0, "edge": 0.7, "edge_col": Color(0.4, 0.38, 0.36), "edge_rough": 0.35, "dirt": 0.7},
	"rubber": {"scan": "leather", "mean": Color(0.227, 0.154, 0.129), "scale": 4.0, "tint": Color(0.5, 0.035, 0.03), "saturation": 0.0, "contrast": 0.6, "rough_lo": 0.3, "rough_hi": 0.6,
		"bump": 0.25, "edge": 0.0, "dirt": 0.8, "dirt_col": Color(0.09, 0.05, 0.04), "scratches": 0.6, "fingers": 0.5, "contact": 0.5},
	"grip": {"scan": "leather", "mean": Color(0.227, 0.154, 0.129), "scale": 5.0, "tint": Color(0.13, 0.13, 0.13), "saturation": 0.0, "rough_lo": 0.6, "rough_hi": 0.95, "bump": 0.8,
		"edge": 0.2, "edge_col": Color(0.12, 0.12, 0.12), "edge_metal": 0.0, "edge_rough": 0.8, "dirt": 0.5},
	"canvas": {"scan": "burlap", "mean": CLOTH, "scale": 4.0, "tint": Color(0.62, 0.56, 0.45), "contrast": 0.7, "saturation": 0.3, "rough_lo": 0.85, "rough_hi": 1.0, "bump": 0.8,
		"edge": 0.0, "dirt": 0.9, "dirt_col": Color(0.17, 0.14, 0.09), "contact": 0.6, "specular": 0.15},
	"moss": {"scan": "path", "mean": Color(0.568, 0.529, 0.366), "scale": 1.6, "tint": Color(0.12, 0.17, 0.05), "contrast": 1.8, "rough_lo": 0.9, "rough_hi": 1.0, "bump": 1.6, "edge": 0.0, "dirt": 0.6, "contact": 0.8, "specular": 0.1},
	"soil": {"scan": "bed", "world": true, "mean": Color(0.473, 0.423, 0.356), "scale": 0.9, "tint": Color(0.24, 0.195, 0.14), "contrast": 1.6, "rough_lo": 0.8, "rough_hi": 1.0, "bump": 1.6,
		"edge": 0.0, "dirt": 0.0, "specular": 0.15},
	"pond": {"scan": "bed", "world": true, "mean": Color(0.473, 0.423, 0.356), "scale": 0.7, "tint": Color(0.16, 0.15, 0.09), "contrast": 1.5, "rough_lo": 0.4, "rough_hi": 0.9, "bump": 1.4,
		"edge": 0.0, "dirt": 0.0},
	"brick": {"scan": "brick", "world": true, "mean": Color(0.53, 0.471, 0.367), "scale": 0.8, "tint": Color(0.4, 0.33, 0.27), "contrast": 1.3, "saturation": 0.9, "rough_lo": 0.65,
		"rough_hi": 1.0, "bump": 1.8, "edge": 0.0, "dirt": 0.0, "specular": 0.25},
	"cope": {"scan": "stone", "world": true, "mean": STONE, "scale": 1.1, "tint": Color(0.34, 0.32, 0.28), "contrast": 1.9, "saturation": 0.9, "rough_lo": 0.65, "rough_hi": 1.0,
		"bump": 1.8, "edge": 0.0, "dirt": 0.0, "specular": 0.2},
	"mat": {"scan": "burlap", "world": true, "mean": CLOTH, "scale": 3.0, "tint": Color(0.42, 0.44, 0.4), "saturation": 0.0, "contrast": 1.0, "rough_lo": 0.8, "rough_hi": 1.0, "bump": 1.5,
		"edge": 0.0, "dirt": 0.0, "specular": 0.2},
}

const NAMES := {"mill_stone": "stone", "mill_stone_dark": "stone", "mill_plaster": "plaster", "mill_sill": "plaster", "mill_timber": "timber", "mill_roof_tile": "clay",
	"mill_roof_ridge": "clay", "mill_shutter": "green", "mill_door": "green", "mill_rail": "white", "mill_brass": "brass", "mill_iron": "iron", "mill_box_wood": "timber",
	"mill_soil": "soil", "mill_pot": "clay", "mill_sail_wood": "timber", "mill_sail_canvas": "canvas", "post_wood": "timber", "post_stone": "stone", "post_iron": "iron",
	"lantern_wood": "timber", "lantern_wire": "iron", "lantern_tassel": "canvas", "stone_lantern_stone": "stone", "stone_lantern_moss": "moss", "stone_lantern_wood": "timber",
	"bumper_rubber": "rubber", "bumper_chrome": "steel", "bumper_body": "grip", "putter_steel": "steel", "putter_brass": "brass", "putter_chrome": "steel", "putter_grip": "grip",
	"spinner_brass": "brass", "spinner_paint": "red", "spinner_stripe_a": "cream", "spinner_stripe_b": "red", "flag_pole_white": "cream", "flag_pole_red": "red", "flag_gold": "brass",
	"gazebo_white": "white", "gazebo_trim": "green", "gazebo_deck": "timber", "gazebo_stone": "stone", "gazebo_shingle": "shingle", "gazebo_ridge": "shingle", "gazebo_brass": "brass",
	"gazebo_wire": "iron", "fountain_stone": "stone", "fountain_stone_wet": "wet", "fountain_brass": "brass"}

const PLANTS := {"leaf_tree_jacaranda": ["leaf_tree_jacaranda", Color(0.95, 1.0, 0.8), 0.03], "leaf_tree_oak": ["leaf_tree_oak", Color(0.95, 1.0, 0.65), 0.03],
	"leaf_tree_slim": ["leaf_tree_slim", Color(0.9, 1.0, 0.8), 0.03], "leaf_bush_round": ["leaf_tree_oak", Color(0.66, 0.82, 0.36), 0.01],
	"leaf_bush_tall": ["leaf_tree_oak", Color(0.8, 0.88, 0.34), 0.015], "scan_flower_gazania": ["leaf_gazania", Color(0.85, 0.9, 0.7), 0.006],
	"scan_periwinkle_plant": ["leaf_periwinkle", Color(1, 1, 1), 0.006], "scan_leipoldtia_schultzei": ["leaf_mauve", Color(0.7, 0.85, 0.5), 0.004],
	"scan_celandine_01": ["leaf_clover", Color(0.8, 0.9, 0.75), 0.003], "scan_grass_medium_01": ["leaf_grass", Color(0.9, 0.9, 0.9), 0.008]}
const SCANS := {"scan_painted_wooden_bench": "scan_bench", "scan_rock_moss_set_02": "scan_rock", "bark": "bark"}

static var _photo: Photo
static var _cache := {}
static var _paper: ShaderMaterial


static func photo() -> Photo:
	if _photo == null:
		_photo = Photo.new(T, KINDS, NAMES)
	return _photo


static func plant(name: String) -> ShaderMaterial:
	if not _cache.has(name):
		var d: Array = PLANTS[name]
		var m := ShaderMaterial.new()
		m.shader = load(SH + "links_leaf.gdshader")
		m.set_shader_parameter("leaf", load(T + d[0] + ".png"))
		m.set_shader_parameter("tint", d[1])
		m.set_shader_parameter("sway", d[2])
		m.set_shader_parameter("lawnlike", name == "scan_grass_medium_01")
		_cache[name] = m
	return _cache[name]


static func scan(name: String) -> StandardMaterial3D:
	if not _cache.has(name):
		var m := StandardMaterial3D.new()
		var f: String = T + SCANS[name]
		m.albedo_texture = load(f + "_col.jpg")
		m.normal_enabled = true
		m.normal_texture = load(f + "_nrm.jpg")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 0.85
		m.metallic_specular = 0.25
		if name == "bark":
			m.uv1_scale = Vector3(1, 1, 1)
			m.albedo_color = Color(0.5, 0.52, 0.52)
			m.roughness = 1.0
			m.metallic_specular = 0.05
		_cache[name] = m
	return _cache[name]


## Lit rice paper: the bulb's hot heart through it, the ribs in shadow; `power` follows the hour.
static func paper() -> ShaderMaterial:
	if _paper == null:
		_paper = ShaderMaterial.new()
		_paper.shader = load(SH + "links_paper.gdshader")
	return _paper


static func pad() -> StandardMaterial3D:
	if not _cache.has("pad"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(T + "pad_col.jpg")
		m.roughness = 0.4
		m.albedo_color = Color(0.62, 0.8, 0.4)
		m.metallic_specular = 0.4
		_cache["pad"] = m
	return _cache["pad"]


static func dress(root: Node, name := "") -> void:
	photo().dress(root, name)
	var list := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		list.append(root)
	for n in list:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			var id := src.resource_name
			if PLANTS.has(id):
				var pm := plant(id)
				if id.begins_with("leaf_") and not pm.has_meta("crown"):
					var box := mi.mesh.get_aabb()
					pm.set_meta("crown", true)
					pm.set_shader_parameter("mid", box.get_center())
					pm.set_shader_parameter("half_size", box.size * 0.5)
				mi.set_surface_override_material(i, pm)
			elif SCANS.has(id):
				mi.set_surface_override_material(i, scan(id))
			elif id == "lily_pad":
				mi.set_surface_override_material(i, pad())
			elif id == "lantern_paper_glow":
				mi.set_surface_override_material(i, paper())
