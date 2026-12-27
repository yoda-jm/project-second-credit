class_name RelicPhoto
extends RefCounted
## Relic Run's photographic materials (core/art/photo.gd): what every named surface of the temple is made of, and the
## pictures of the scanned plants and props.

const T := "res://games/relic/art/textures/"
const STONE := Color(0.82, 0.631, 0.453)
const PLANK := Color(0.648, 0.505, 0.338)
const IRON := Color(0.362, 0.362, 0.37)
const CLOTH := Color(0.55, 0.47, 0.349)

const KINDS := {
	"block": {"scan": "stone", "mean": STONE, "scale": 0.42, "soot": 1.0, "stain": 0.42, "run_lo": 0.919, "run_soft": 0.012, "tint": Color(0.56, 0.555, 0.54), "contrast": 1.4, "saturation": 0.6, "rough_lo": 0.6,
		"rough_hi": 1.0, "bump": 1.5, "edge": 0.4, "edge_col": Color(0.62, 0.5, 0.36), "edge_metal": 0.0, "edge_rough": 0.95, "dirt": 0.9,
		"dirt_col": Color(0.055, 0.048, 0.03), "contact": 0.8, "specular": 0.3},
	"ball": {"scan": "rock", "mean": Color(0.66, 0.559, 0.413), "scale": 0.8, "tint": Color(0.52, 0.5, 0.48), "contrast": 1.5, "saturation": 0.6, "rough_lo": 0.6,
		"rough_hi": 1.0, "bump": 1.6, "edge": 0.6, "edge_col": Color(0.55, 0.47, 0.36), "edge_metal": 0.0, "edge_rough": 0.9, "dirt": 1.1,
		"dirt_col": Color(0.05, 0.042, 0.028), "contact": 0.8, "specular": 0.3},
	"wall": {"scan": "wall", "by_uv2": true, "relief": true, "relief_deep": 0.24, "scale": 0.235, "mean": Color(0.632, 0.512, 0.381), "stain": 0.55, "run_lo": 0.873, "run_soft": 0.02, "tint": Color(0.5, 0.48, 0.45), "contrast": 1.2, "saturation": 0.7, "rough_lo": 0.6,
		"rough_hi": 1.0, "bump": 1.3, "edge": 0.0, "dirt": 0.0, "specular": 0.3},
	"ground": {"scan": "ground", "world": true, "mean": Color(0.395, 0.329, 0.201), "scale": 0.3, "tint": Color(0.66, 0.62, 0.54), "contrast": 0.9,
		"saturation": 0.75, "rough_lo": 0.7, "rough_hi": 1.0, "bump": 1.1, "edge": 0.0, "dirt": 0.0, "damp": 0.35, "specular": 0.12},
	"iron": {"scan": "rust", "mean": Color(0.386, 0.225, 0.124), "metallic": 0.75, "scale": 1.7, "tint": Color(0.62, 0.55, 0.52), "contrast": 1.3, "saturation": 0.6,
		"rough_lo": 0.35, "rough_hi": 0.95, "bump": 1.3, "edge": 0.9, "edge_col": Color(0.6, 0.57, 0.53), "edge_rough": 0.28, "dirt": 0.8, "dirt_col": Color(0.05, 0.025, 0.014)},
	"steel": {"scan": "iron", "by_uv2": true, "mean": IRON, "metallic": 1.0, "tint": Color(0.4, 0.4, 0.43), "contrast": 1.2, "rough_lo": 0.25, "rough_hi": 0.7,
		"bump": 0.6, "edge": 0.7, "edge_col": Color(0.6, 0.6, 0.6), "edge_rough": 0.25, "dirt": 0.7},
	"brass": {"scan": "iron", "by_uv2": true, "mean": IRON, "metallic": 1.0, "tint": Color(1.35, 0.98, 0.5), "contrast": 1.0, "rough_lo": 0.22, "rough_hi": 0.7,
		"bump": 0.5, "edge": 0.4, "edge_col": Color(0.86, 0.7, 0.42), "edge_rough": 0.2, "dirt": 0.9, "tarnish": 0.6, "tarnish_col": Color(0.4, 0.32, 0.2)},
	"bronze": {"scan": "iron", "by_uv2": true, "mean": IRON, "metallic": 1.0, "tint": Color(1.0, 0.68, 0.38), "contrast": 1.4, "rough_lo": 0.28, "rough_hi": 0.8,
		"bump": 0.9, "edge": 0.8, "edge_col": Color(0.8, 0.56, 0.3), "edge_rough": 0.25, "dirt": 1.0, "dirt_col": Color(0.05, 0.1, 0.08), "tarnish": 0.8, "tarnish_col": Color(0.2, 0.4, 0.34)},
	"gold": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 3.0, "tint": Color(2.35, 1.65, 0.62), "contrast": 0.7, "rough_lo": 0.16, "rough_hi": 0.55,
		"bump": 0.5, "edge": 0.5, "edge_col": Color(1.0, 0.8, 0.42), "edge_rough": 0.14, "dirt": 1.0, "dirt_col": Color(0.1, 0.055, 0.02), "scratches": 0.5, "fingers": 0.3},
	"ruby": {"scan": "", "tint": Color(0.36, 0.008, 0.02), "rough_lo": 0.13, "rough_hi": 0.13, "edge": 0.0, "dirt": 0.3, "specular": 0.9, "coat": 1.0},
	"pole": {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.46, 0.42, 0.37), "contrast": 1.5, "saturation": 0.55, "rough_lo": 0.5, "rough_hi": 1.0,
		"bump": 1.4, "edge": 0.35, "edge_col": Color(0.55, 0.43, 0.29), "edge_metal": 0.0, "edge_rough": 0.7, "dirt": 1.0, "dirt_col": Color(0.04, 0.032, 0.022), "contact": 0.7, "specular": 0.3},
	"plank": {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.5, 0.46, 0.42), "contrast": 1.5, "saturation": 0.5, "rough_lo": 0.5, "rough_hi": 1.0,
		"bump": 1.4, "edge": 0.4, "edge_col": Color(0.52, 0.42, 0.3), "edge_metal": 0.0, "edge_rough": 0.85, "dirt": 1.1, "dirt_col": Color(0.04, 0.034, 0.022), "contact": 0.7, "specular": 0.3},
	"rope": {"scan": "rope", "by_uv2": true, "mean": Color(0.581, 0.472, 0.314), "tint": Color(0.62, 0.6, 0.58), "contrast": 1.0, "saturation": 0.7,
		"rough_lo": 0.75, "rough_hi": 1.0, "bump": 1.0, "edge": 0.0, "dirt": 0.8, "contact": 0.8, "specular": 0.2},
	"burnt": {"scan": "burlap", "by_uv2": true, "mean": CLOTH, "tint": Color(0.1, 0.085, 0.075), "saturation": 0.3, "contrast": 1.4, "rough_lo": 0.85, "rough_hi": 1.0,
		"bump": 1.6, "edge": 0.0, "dirt": 0.6, "contact": 0.8, "specular": 0.15},
	"redpaper": {"scan": "burlap", "by_uv2": true, "mean": CLOTH, "tint": Color(0.5, 0.075, 0.045), "saturation": 0.0, "contrast": 0.5, "rough_lo": 0.4, "rough_hi": 0.7,
		"bump": 0.35, "edge": 0.5, "edge_col": Color(0.5, 0.3, 0.2), "edge_metal": 0.0, "edge_rough": 0.8, "dirt": 0.9, "contact": 0.7, "specular": 0.4},
	"mortar": {"scan": "rock", "world": true, "mean": Color(0.66, 0.559, 0.413), "scale": 0.9, "tint": Color(0.13, 0.115, 0.1), "contrast": 1.4, "rough_lo": 0.9,
		"rough_hi": 1.0, "bump": 1.5, "edge": 0.0, "dirt": 0.0, "specular": 0.1},
	"dark": {"scan": "", "tint": Color(0.012, 0.01, 0.008), "rough_lo": 1.0, "rough_hi": 1.0, "edge": 0.0, "dirt": 0.0, "specular": 0.05},
	"khaki": {"scan": "burlap", "by_uv2": true, "mean": CLOTH, "tint": Color(1.3, 1.17, 0.92), "saturation": 0.4, "contrast": 0.8, "rough_lo": 0.8, "rough_hi": 1.0,
		"bump": 0.8, "edge": 0.3, "edge_col": Color(0.56, 0.48, 0.35), "edge_metal": 0.0, "edge_rough": 0.95, "dirt": 0.9, "contact": 0.7, "specular": 0.2},
	"olive": {"scan": "burlap", "by_uv2": true, "mean": CLOTH, "tint": Color(0.56, 0.53, 0.36), "saturation": 0.2, "contrast": 0.9, "rough_lo": 0.8, "rough_hi": 1.0,
		"bump": 0.8, "edge": 0.4, "edge_col": Color(0.38, 0.36, 0.25), "edge_metal": 0.0, "edge_rough": 0.95, "dirt": 0.9, "contact": 0.7, "specular": 0.2},
	"redcloth": {"scan": "burlap", "by_uv2": true, "mean": CLOTH, "tint": Color(0.55, 0.06, 0.045), "saturation": 0.0, "contrast": 0.8, "rough_lo": 0.8, "rough_hi": 1.0,
		"bump": 0.7, "edge": 0.0, "dirt": 0.8, "contact": 0.7, "specular": 0.2},
	"felt": {"scan": "burlap", "by_uv2": true, "mean": CLOTH, "tint": Color(1.15, 1.02, 0.78), "saturation": 0.3, "contrast": 0.6, "rough_lo": 0.7, "rough_hi": 1.0,
		"bump": 0.5, "edge": 0.3, "edge_col": Color(0.5, 0.42, 0.3), "edge_metal": 0.0, "edge_rough": 0.9, "dirt": 0.9, "contact": 0.6, "specular": 0.25},
	"leather": {"scan": "leather", "by_uv2": true, "mean": Color(0.227, 0.154, 0.129), "tint": Color(0.95, 0.72, 0.55), "contrast": 1.1, "rough_lo": 0.3,
		"rough_hi": 0.8, "bump": 1.0, "edge": 0.4, "edge_col": Color(0.36, 0.22, 0.13), "edge_metal": 0.0, "edge_rough": 0.5, "dirt": 0.8, "contact": 0.5},
	"skin": {"scan": "leather", "by_uv2": true, "mean": Color(0.227, 0.154, 0.129), "tint": Color(2.1, 1.85, 1.65), "contrast": 0.7, "saturation": 0.8, "rough_lo": 0.4,
		"rough_hi": 0.75, "bump": 0.5, "edge": 0.0, "dirt": 0.4, "dirt_col": Color(0.2, 0.08, 0.045), "contact": 0.4, "specular": 0.45},
	"hair": {"scan": "burlap", "by_uv2": true, "mean": CLOTH, "tint": Color(0.2, 0.13, 0.08), "contrast": 1.4, "rough_lo": 0.5, "rough_hi": 0.8, "bump": 1.4, "edge": 0.0, "dirt": 0.5},
	"bone": {"scan": "rock", "by_uv2": true, "mean": Color(0.66, 0.559, 0.413), "tint": Color(0.86, 0.84, 0.8), "contrast": 0.9, "saturation": 0.65, "rough_lo": 0.4,
		"rough_hi": 0.85, "bump": 0.7, "edge": 0.4, "edge_col": Color(0.72, 0.65, 0.5), "edge_metal": 0.0, "edge_rough": 0.45, "dirt": 1.2, "dirt_col": Color(0.13, 0.075, 0.035), "contact": 0.8},
	"golem": {"scan": "rock", "by_uv2": true, "mean": Color(0.66, 0.559, 0.413), "tint": Color(0.62, 0.58, 0.52), "contrast": 1.1, "saturation": 0.7, "rough_lo": 0.6,
		"rough_hi": 1.0, "bump": 1.4, "edge": 0.6, "edge_col": Color(0.55, 0.48, 0.38), "edge_metal": 0.0, "edge_rough": 0.9, "dirt": 1.1, "dirt_col": Color(0.05, 0.045, 0.028), "contact": 0.8, "specular": 0.3},
	"pelt": {"scan": "burlap", "by_uv2": true, "mean": CLOTH, "tint": Color(0.3, 0.22, 0.17), "saturation": 0.3, "contrast": 1.6, "rough_lo": 0.7, "rough_hi": 1.0,
		"bump": 1.6, "edge": 0.0, "dirt": 0.5, "contact": 0.6, "specular": 0.25},
	"membrane": {"scan": "leather", "by_uv2": true, "mean": Color(0.227, 0.154, 0.129), "tint": Color(0.6, 0.42, 0.36), "contrast": 1.2, "rough_lo": 0.35,
		"rough_hi": 0.75, "bump": 1.0, "edge": 0.0, "dirt": 0.6, "contact": 0.4},
}

const NAMES := {"block_stone": "block", "ball_stone": "ball", "wall_stone": "wall", "spike_iron": "iron", "nail_iron": "iron", "pole_wood": "pole", "plank_wood": "plank",
	"rope_lay": "rope", "burnt_cloth": "burnt", "gold_cast": "gold", "ruby_glass": "ruby", "stick_paper": "redpaper", "feather_quill": "redcloth", "gap_dark": "dark",
	"explorer_skin": "skin", "explorer_cheek": "skin", "explorer_stubble": "skin", "explorer_lips": "skin", "explorer_hair": "hair", "explorer_shirt": "khaki",
	"explorer_shirt_dark": "khaki", "explorer_trousers": "olive", "explorer_boots": "leather", "explorer_sole": "dark", "explorer_leather": "leather",
	"explorer_leather_dark": "leather", "explorer_brass": "brass", "explorer_helmet": "felt", "explorer_helmet_band": "leather", "explorer_scarf": "redcloth",
	"explorer_pistol": "steel", "explorer_pistol_grip": "leather",
	"automaton_stone": "golem", "automaton_stone_dark": "golem", "automaton_bronze": "bronze", "automaton_verdigris": "bronze", "automaton_moss": "olive",
	"skeleton_bone": "bone", "skeleton_bone_shade": "bone", "skeleton_socket": "dark", "skeleton_helmet": "bronze", "skeleton_rust": "bronze", "skeleton_cloth": "redcloth", "skeleton_blade": "steel",
	"bat_fur": "pelt", "bat_face": "pelt", "bat_wing": "membrane", "bat_finger": "membrane", "bat_ear": "membrane", "bat_fang": "bone"}

## Scanned models carry their own pictures: material name -> [picture, cut-out leaf]
const SCANS := {"scan_fern_02": ["leaf_fern", true], "scan_calathea_orbifolia_01": ["leaf_calathea", true], "scan_rock_moss_set_02": ["scan_mossrock", false],
	"scan_ammo_box": ["scan_tin", false], "scan_old_military_crate": ["scan_crate", false], "scan_brass_vase_03": ["scan_vase", false]}

static var _photo: Photo
static var _scans := {}


static func photo() -> Photo:
	if _photo == null:
		_photo = Photo.new(T, KINDS, NAMES)
	return _photo


static func scan_material(name: String) -> StandardMaterial3D:
	if _scans.has(name):
		return _scans[name]
	var d: Array = SCANS[name]
	var f: String = T + d[0]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(f + (".png" if d[1] else "_col.jpg"))
	m.normal_enabled = true
	m.normal_texture = load(f + "_nrm.jpg")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if d[1]:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.75
		m.metallic_specular = 0.2
		m.albedo_color = Color(0.85, 0.85, 0.8)
		m.backlight_enabled = true
		m.backlight = Color(0.12, 0.16, 0.04)
	elif ResourceLoader.exists(f + "_orm.jpg"):
		var orm := load(f + "_orm.jpg")
		m.ao_enabled = true
		m.ao_texture = orm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic = 1.0
		m.metallic_texture = orm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	else:
		m.roughness = 0.9
		m.albedo_color = Color(0.8, 0.78, 0.74)
	_scans[name] = m
	return m


## Dresses a model, ours or scanned.
static func dress(root: Node, mask := "") -> void:
	photo().dress(root, mask)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src and SCANS.has(src.resource_name):
				mi.set_surface_override_material(i, scan_material(src.resource_name))
