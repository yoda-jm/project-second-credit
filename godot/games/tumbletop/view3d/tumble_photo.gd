class_name TumblePhoto
extends RefCounted
## Tumbletop's materials (core/art/photo.gd): worn paint on wood, brass, velvet and glass. What is painted in a level's own
## colours (the sides of the cubes, waves, clouds) is recoloured by paint().

const T := "res://games/tumbletop/art/textures/"
const MAPLE := Color(0.886, 0.828, 0.725)
const BRASS := {"scan": "brass", "mean": Color(0.80, 0.62, 0.32), "metallic": 1.0, "scale": 0.8, "tint": Color(1.0, 0.98, 0.9), "saturation": 0.9, "contrast": 0.4, "rough_lo": 0.14, "rough_hi": 0.7, "bump": 0.4,
	"edge": 0.5, "edge_col": Color(1.0, 0.82, 0.5), "dirt": 0.9, "scratches": 0.4, "tarnish": 0.25}

static var _photo: Photo
static var _glows := {}


## Gloss paint on wood: worn to the bare wood at the edges, dirty in the corners.
static func _gloss(c: Color, wear := 0.5, more := {}) -> Dictionary:
	return {"scan": "maple", "mean": MAPLE, "scale": 1.3, "tint": c, "saturation": 0.0, "contrast": 0.7, "bump": 0.5, "rough_lo": 0.22, "rough_hi": 0.5, "edge": wear, "edge_metal": 0.0,
		"edge_col": Color(0.50, 0.34, 0.2), "edge_rough": 0.6, "dirt": 0.85, "scratches": 0.35, "coat": 0.35, "coat_rough": 0.15, "contact": 0.3}.merged(more, true)


static func photo() -> Photo:
	if _photo:
		return _photo
	var flat := {"coat": 0.0, "rough_lo": 0.6, "rough_hi": 0.95, "scale": 0.5, "contrast": 1.0, "specular": 0.25}
	var kinds := {
		"side_paint": _gloss(Color(0.1, 0.13, 0.3), 0.45), "side_face": _gloss(Color(0.2, 0.25, 0.5), 0.55),
		"frame_wood": {"scan": "walnut", "mean": Color(0.535, 0.494, 0.447), "scale": 1.0, "tint": Color(0.26, 0.15, 0.085), "saturation": 0.6, "contrast": 1.2, "bump": 0.9, "rough_lo": 0.25, "rough_hi": 0.6,
			"edge": 0.35, "edge_metal": 0.0, "edge_col": Color(0.42, 0.26, 0.14), "edge_rough": 0.5, "dirt": 0.9, "scratches": 0.4, "coat": 0.3, "coat_rough": 0.2},
		"brass": BRASS, "fringe": BRASS.merged({"rough_lo": 0.4, "rough_hi": 0.9, "scale": 3.0, "edge": 0.0, "dirt": 0.0, "tint": Color(0.8, 0.66, 0.42)}, true),
		"steel": {"scan": "steel", "mean": Color(0.58, 0.59, 0.61), "metallic": 1.0, "scale": 1.0, "contrast": 0.8, "rough_lo": 0.15, "rough_hi": 0.5, "bump": 0.4, "edge": 0.4, "edge_col": Color(0.85, 0.85, 0.84), "dirt": 0.8},
		"iron": {"scan": "steel", "mean": Color(0.58, 0.59, 0.61), "metallic": 1.0, "scale": 0.8, "tint": Color(0.2, 0.19, 0.19), "rough_lo": 0.35, "rough_hi": 0.75, "bump": 0.6, "edge": 0.5, "edge_col": Color(0.6, 0.58, 0.55), "dirt": 0.9},
		"pip_orange": _gloss(Color(0.86, 0.21, 0.015), 0.25), "pip_cheek": _gloss(Color(0.6, 0.03, 0.02), 0.2),
		"cream": _gloss(Color(0.78, 0.63, 0.38), 0.3), "red": _gloss(Color(0.62, 0.012, 0.01), 0.25), "imp_green": _gloss(Color(0.09, 0.36, 0.03), 0.3),
		"snake_purple": _gloss(Color(0.24, 0.035, 0.42), 0.3),
		"felt": {"scan": "velvet", "mean": Color(0.681, 0.176, 0.279), "scale": 2.4, "tint": Color(0.36, 0.012, 0.02), "saturation": 0.0, "contrast": 0.8, "rough_lo": 0.85, "rough_hi": 1.0, "bump": 0.8, "edge": 0.0, "dirt": 0.5, "specular": 0.2},
		"velvet": {"scan": "velvet", "mean": Color(0.681, 0.176, 0.279), "scale": 0.45, "tint": Color(0.36, 0.009, 0.014), "saturation": 0.0, "contrast": 0.9, "rough_lo": 0.75, "rough_hi": 1.0, "bump": 0.8, "edge": 0.0, "dirt": 0.0, "specular": 0.25},
		"eye_white": {"scan": "", "tint": Color(0.86, 0.82, 0.72), "rough_lo": 0.12, "rough_hi": 0.12, "coat": 1.0, "edge": 0.0, "dirt": 0.5},
		"eye_iris": {"scan": "", "tint": Color(0.03, 0.22, 0.42), "rough_lo": 0.12, "rough_hi": 0.12, "coat": 1.0, "edge": 0.0, "dirt": 0.0},
		"eye_gold": {"scan": "", "tint": Color(0.95, 0.5, 0.02), "rough_lo": 0.12, "rough_hi": 0.12, "coat": 1.0, "edge": 0.0, "dirt": 0.0},
		"eye_black": {"scan": "", "tint": Color(0.008, 0.008, 0.01), "rough_lo": 0.1, "rough_hi": 0.1, "coat": 1.0, "edge": 0.0, "dirt": 0.0},
		"dark": {"scan": "", "tint": Color(0.012, 0.01, 0.01), "rough_lo": 0.9, "rough_hi": 0.9, "specular": 0.1, "edge": 0.0, "dirt": 0.0},
		"wave_paint": _gloss(Color(0.05, 0.25, 0.4), 0.0, flat.merged({"dirt": 0.0})), "wave_foam": _gloss(Color(0.8, 0.78, 0.66), 0.0, {"dirt": 0.0}),
		"cloud_paint": _gloss(Color(0.5, 0.4, 0.4), 0.5, flat), "cloud_light": _gloss(Color(0.9, 0.85, 0.75), 0.5, flat),
		"sun_ray": _gloss(Color(0.7, 0.16, 0.03), 0.5), "sun_ink": _gloss(Color(0.05, 0.02, 0.01), 0.2), "post_paint": _gloss(Color(0.28, 0.012, 0.018), 0.0, {"dirt": 0.0, "scale": 0.6}),
		"sun_gold": BRASS.merged({"tint": Color(1.1, 0.95, 0.66)}, true), "moon_silver": BRASS.merged({"saturation": 0.05, "tint": Color(0.9, 0.95, 1.05)}, true),
	}
	_photo = Photo.new(T, kinds, {"pip_cream": "cream", "ball_cream": "cream", "snake_cream": "cream", "imp_cream": "cream", "ball_red": "red", "sun_cheek": "pip_cheek", "pip_felt": "felt", "velvet_red": "velvet"})
	return _photo


## Dresses a model. What glows gets a colour of its own, never burnt white.
static func dress(root: Node, model := "", _tint := Color(0, 0, 0, 0)) -> Node:
	photo().dress(root, model)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m and m.emission_enabled:
				mi.set_surface_override_material(i, glow(m.resource_name, m.emission))
	return root


## The one material of a lamp: a dim glass whose light the game turns up and down.
static func glow(name: String, col := Color(1.0, 0.6, 0.25)) -> StandardMaterial3D:
	if not _glows.has(name):
		var g := StandardMaterial3D.new()
		g.albedo_color = Color(col.r, col.g, col.b) * 0.4
		g.roughness = 0.12
		g.emission_enabled = true
		g.emission = col
		g.emission_energy_multiplier = 1.5
		_glows[name] = g
	return _glows[name]


static func paint(kind: String, model: String, col: Color) -> void:
	photo().material(kind, model).set_shader_parameter("tint", col)
