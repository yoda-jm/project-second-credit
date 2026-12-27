class_name TinPhoto
extends RefCounted
## Tinplate Turbo's photographic materials (core/art/photo.gd): printed tin with its chips and scratches, rubber, straw,
## the scans the boards are laid with, and the pictures of the miniature trees.

const T := "res://games/tinplate/art/textures/"
const SH := "res://games/tinplate/shaders/"
const PLANK := Color(0.648, 0.505, 0.338)
const IRON := Color(0.362, 0.362, 0.37)
const CLOTH := Color(0.55, 0.47, 0.349)
const PAINT := Color(0.212, 0.423, 0.895)
const LEATHER := Color(0.227, 0.154, 0.129)

const KINDS := {
	"chrome": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 1.5, "tint": Color(1.7, 1.7, 1.72), "contrast": 0.5, "rough_lo": 0.13, "rough_hi": 0.42, "bump": 0.3,
		"edge": 0.3, "edge_col": Color(0.7, 0.66, 0.6), "edge_rough": 0.3, "dirt": 1.0, "dirt_col": Color(0.07, 0.05, 0.03), "scratches": 0.6, "fingers": 0.4, "detail_scale": 1.6},
	"brass": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 1.5, "tint": Color(1.5, 1.08, 0.52), "contrast": 0.9, "rough_lo": 0.18, "rough_hi": 0.6, "bump": 0.4,
		"edge": 0.5, "edge_col": Color(0.9, 0.74, 0.45), "edge_rough": 0.18, "dirt": 1.0, "tarnish": 0.5, "tarnish_col": Color(0.4, 0.3, 0.18), "scratches": 0.5, "detail_scale": 1.6},
	"steel": {"scan": "iron", "mean": IRON, "metallic": 0.9, "scale": 0.8, "tint": Color(0.95, 0.95, 0.96), "contrast": 1.1, "rough_lo": 0.25, "rough_hi": 0.7, "bump": 0.6,
		"edge": 0.6, "edge_col": Color(0.8, 0.79, 0.77), "edge_rough": 0.25, "dirt": 0.9, "dirt_col": Color(0.1, 0.055, 0.03), "tarnish": 0.4, "scratches": 0.6},
	"tyre": {"scan": "leather", "mean": LEATHER, "scale": 2.0, "tint": Color(0.13, 0.128, 0.125), "saturation": 0.0, "contrast": 0.8, "rough_lo": 0.6, "rough_hi": 0.95, "bump": 0.6,
		"edge": 0.5, "edge_col": Color(0.1, 0.095, 0.088), "edge_metal": 0.0, "edge_rough": 0.9, "dirt": 1.2, "dirt_col": Color(0.16, 0.13, 0.1), "contact": 0.4},
	"dark": {"scan": "leather", "mean": LEATHER, "scale": 1.0, "tint": Color(0.07, 0.07, 0.072), "saturation": 0.0, "rough_lo": 0.5, "rough_hi": 0.9, "bump": 0.4, "edge": 0.4,
		"edge_col": Color(0.2, 0.19, 0.18), "edge_metal": 0.5, "edge_rough": 0.5, "dirt": 0.4},
	"leather": {"scan": "leather", "mean": LEATHER, "scale": 2.5, "tint": Color(1.25, 0.85, 0.55), "contrast": 1.0, "rough_lo": 0.3, "rough_hi": 0.7, "bump": 0.8, "edge": 0.4,
		"edge_col": Color(0.33, 0.2, 0.12), "edge_metal": 0.0, "edge_rough": 0.5, "dirt": 0.8},
	"cloth": {"scan": "burlap", "mean": CLOTH, "scale": 2.2, "tint": Color(0.72, 0.69, 0.62), "saturation": 0.2, "contrast": 0.7, "rough_lo": 0.8, "rough_hi": 1.0, "bump": 0.7,
		"edge": 0.0, "dirt": 0.9, "dirt_col": Color(0.2, 0.16, 0.11), "contact": 0.5, "specular": 0.2},
	"scarf": {"scan": "burlap", "mean": CLOTH, "scale": 2.2, "tint": Color(0.75, 0.48, 0.05), "saturation": 0.0, "contrast": 0.7, "rough_lo": 0.8, "rough_hi": 1.0, "bump": 0.8,
		"edge": 0.0, "dirt": 0.8, "contact": 0.5, "specular": 0.2},
	"straw": {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.68, 0.5, 0.24), "contrast": 2.4, "saturation": 0.8, "rough_lo": 0.7, "rough_hi": 1.0, "bump": 2.4,
		"edge": 0.3, "edge_col": Color(0.75, 0.6, 0.35), "edge_metal": 0.0, "edge_rough": 0.95, "dirt": 1.2, "dirt_col": Color(0.12, 0.075, 0.025), "contact": 0.8, "specular": 0.15},
	"twine": {"scan": "burlap", "mean": CLOTH, "scale": 3.0, "tint": Color(0.4, 0.2, 0.1), "contrast": 1.2, "rough_lo": 0.8, "rough_hi": 1.0, "bump": 1.4, "edge": 0.0, "dirt": 0.6},
	"wood": {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.42, 0.29, 0.18), "contrast": 1.4, "saturation": 0.8, "rough_lo": 0.4, "rough_hi": 0.9, "bump": 1.0, "edge": 0.5,
		"edge_col": Color(0.55, 0.4, 0.26), "edge_metal": 0.0, "edge_rough": 0.7, "dirt": 0.9, "contact": 0.5},
	"frame": {"scan": "table", "world": true, "mean": Color(0.326, 0.185, 0.083), "scale": 0.09, "tint": Color(0.36, 0.22, 0.13), "contrast": 1.4, "saturation": 0.8, "rough_lo": 0.3, "rough_hi": 0.7, "bump": 0.8,
		"edge": 0.0, "dirt": 0.0, "scratches": 0.6, "detail_scale": 0.14, "coat": 0.4, "coat_rough": 0.25},
	"concrete": {"scan": "road", "world": true, "mean": Color(0.355, 0.352, 0.331), "scale": 0.2, "tint": Color(0.5, 0.48, 0.44), "contrast": 1.1, "saturation": 0.6, "rough_lo": 0.7, "rough_hi": 1.0,
		"bump": 0.8, "edge": 0.0, "dirt": 0.0, "specular": 0.25},
}

## Printed tin: the colour of each lithographed surface; a chip lets the bare metal through.
const TIN := {"car_trim": Color(0.72, 0.62, 0.42), "car_number": Color(0.76, 0.73, 0.64), "car_hub": Color(0.6, 0.6, 0.6), "cone_orange": Color(0.75, 0.2, 0.025), "cone_white": Color(0.72, 0.7, 0.63),
	"tyre_paint": Color(0.66, 0.64, 0.58), "tyre_paint_red": Color(0.3, 0.06, 0.045), "barrier_red": Color(0.5, 0.04, 0.03), "barrier_white": Color(0.7, 0.68, 0.61),
	"stand_wall": Color(0.68, 0.62, 0.5), "stand_trim": Color(0.05, 0.13, 0.34), "stand_seat": Color(0.1, 0.25, 0.42), "stand_roof_red": Color(0.5, 0.05, 0.035),
	"stand_roof_white": Color(0.7, 0.67, 0.6), "stand_board_yellow": Color(0.72, 0.48, 0.06), "stand_board_green": Color(0.06, 0.25, 0.12), "stand_flag_yellow": Color(0.7, 0.48, 0.06),
	"stand_flag_blue": Color(0.07, 0.17, 0.42), "stand_flag_green": Color(0.06, 0.27, 0.12), "gantry_red": Color(0.5, 0.045, 0.03), "gantry_white": Color(0.7, 0.68, 0.62),
	"gantry_black": Color(0.03, 0.03, 0.032), "house_wall": Color(0.68, 0.58, 0.4), "house_roof": Color(0.42, 0.085, 0.045), "house_trim": Color(0.7, 0.68, 0.62),
	"house_door": Color(0.07, 0.16, 0.34), "house_shutter": Color(0.07, 0.25, 0.13), "house_chimney": Color(0.3, 0.12, 0.075), "house_flower": Color(0.6, 0.15, 0.2),
	"windmill_body": Color(0.7, 0.66, 0.56), "windmill_band": Color(0.07, 0.16, 0.38), "windmill_roof": Color(0.45, 0.06, 0.04), "windmill_canvas": Color(0.7, 0.65, 0.53),
	"windmill_canvas_red": Color(0.5, 0.07, 0.045), "ramp_side": Color(0.05, 0.14, 0.38), "ramp_stripe": Color(0.75, 0.48, 0.03), "ramp_deck": Color(0.34, 0.35, 0.36),
	"bridge_steel": Color(0.05, 0.21, 0.15), "car_skin": Color(0.66, 0.4, 0.27), "car_cheek": Color(0.6, 0.22, 0.16), "fan_skin_0": Color(0.66, 0.42, 0.29),
	"fan_skin_1": Color(0.45, 0.26, 0.16), "fan_skin_2": Color(0.2, 0.11, 0.07), "fan_hat": Color(0.6, 0.5, 0.3), "fan_0": Color(0.5, 0.05, 0.04), "fan_1": Color(0.06, 0.16, 0.4),
	"fan_2": Color(0.7, 0.46, 0.05), "fan_3": Color(0.07, 0.27, 0.13), "fan_4": Color(0.66, 0.63, 0.55), "fan_5": Color(0.62, 0.2, 0.04), "fan_6": Color(0.27, 0.09, 0.28),
	"fan_7": Color(0.09, 0.3, 0.33), "flag_white": Color(0.7, 0.68, 0.62), "flag_black": Color(0.03, 0.03, 0.032), "verge": Color(0.55, 0.52, 0.45), "verge_night": Color(0.2, 0.2, 0.23)}

const NAMES := {"car_chrome": "chrome", "car_brass": "brass", "car_tyre": "tyre", "car_dark": "dark", "car_driver": "cloth", "car_cap": "leather", "car_goggle": "chrome", "car_scarf": "scarf",
	"cone_base": "dark", "tyre_rubber": "tyre", "hay_straw": "straw", "hay_straw_light": "straw", "hay_straw_dark": "straw", "hay_twine": "twine", "barrier_post": "steel", "barrier_bolt": "chrome",
	"stand_post": "steel", "gantry_frame": "dark", "gantry_base": "concrete", "house_knob": "brass", "windmill_door": "wood", "windmill_frame": "wood", "windmill_hub": "steel",
	"ramp_black": "dark", "ramp_bolt": "chrome", "bridge_deck": "concrete", "bridge_pillar": "concrete", "bridge_cap": "concrete", "bridge_bolt": "chrome", "wrench_metal": "chrome",
	"trophy_gold": "brass", "trophy_inside": "brass", "trophy_base": "wood", "trophy_plaque": "steel", "flag_pole": "chrome", "flag_knob": "brass", "flag_stand": "dark"}

static var _photo: Photo
static var _cache := {}


static func tin(col: Color) -> Dictionary:
	return {"scan": "paint", "mean": PAINT, "saturation": 0.0, "tint": col, "contrast": 0.28, "scale": 0.45, "rough_lo": 0.2, "rough_hi": 0.42, "bump": 0.35,
		"edge": 1.0, "edge_col": Color(0.56, 0.52, 0.46), "edge_metal": 0.9, "edge_rough": 0.35, "dirt": 1.0, "dirt_col": Color(0.07, 0.05, 0.03), "contact": 0.45,
		"scratches": 0.75, "fingers": 0.4, "detail_scale": 1.1, "coat": 0.5, "coat_rough": 0.13, "chip": true}


static func photo() -> Photo:
	if _photo == null:
		var kinds := KINDS.duplicate(true)
		var names := NAMES.duplicate()
		for n in TIN:
			kinds["tin_" + n] = tin(TIN[n])
			names[n] = "tin_" + n
		for i in TinEngine.COLOURS.size():
			var c: Color = TinEngine.COLOURS[i].srgb_to_linear()
			var k := tin(Color(c.r * 0.72 + 0.012, c.g * 0.72 + 0.012, c.b * 0.72 + 0.012).linear_to_srgb())
			k.merge({"chip_flat": 0.4, "edge_col": Color(0.62, 0.6, 0.57), "edge_rough": 0.24, "coat": 0.8}, true)
			kinds["tin_car_%d" % i] = k
		_photo = Photo.new(T, kinds, names)
		_photo.many = true
	return _photo


static func leaf(id: String, autumn := false) -> ShaderMaterial:
	var key := id + ("autumn" if autumn else "")
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(SH + "tin_leaf.gdshader")
		m.set_shader_parameter("leaf", load(T + id + ".png"))
		m.set_shader_parameter("tint", Color(1.0, 0.98, 0.8))
		m.set_shader_parameter("autumn", 1.0 if autumn else 0.0)
		_cache[key] = m
	return _cache[key]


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
		if id in ["scan_rock_09", "scan_namaqualand_boulder_02"]:      # dusted with the sand they lie in
			m.albedo_color = Color(1.0, 0.82, 0.7)
		_cache[id] = m
	return _cache[id]


## Dresses a model by its material names; `snow` whitens what the trees and roofs carry.
static func dress(root: Node, name := "", autumn := false, snow := 0.0) -> void:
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
			if id.begins_with("leaf_"):
				var m := leaf(id, autumn)
				if not m.has_meta("crown"):
					var box := mi.mesh.get_aabb()
					m.set_meta("crown", true)
					m.set_shader_parameter("mid", box.get_center())
					m.set_shader_parameter("half_size", box.size * 0.5)
				m.set_shader_parameter("snow", snow)
				mi.set_surface_override_material(i, m)
			elif id == "bark" or id.begins_with("scan_"):
				mi.set_surface_override_material(i, scan(id))


## A board's surface: one of the ground scans under the shader that breaks its repeats.
static func laid(shader: String, scan_name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + shader + ".gdshader")
	for k in ["col", "nrm", "rgh"]:
		m.set_shader_parameter("t_" + k, load(T + scan_name + "_" + k + ".jpg"))
	m.set_shader_parameter("cloud", load(T + "cloud.jpg"))
	return m
