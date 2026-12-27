class_name CratesPhoto
extends RefCounted
## Crate Keeper's photographic materials (core/art/photo.gd): what every named surface of the models is made of.

const T := "res://games/crates/art/textures/"
const PLANK := Color(0.648, 0.505, 0.338)
const IRON := Color(0.362, 0.362, 0.37)

const KINDS := {
	"plank": {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.74, 0.735, 0.73), "contrast": 1.25, "saturation": 0.62, "rough_lo": 0.5,
		"rough_hi": 0.98, "bump": 1.2, "edge": 0.4, "edge_col": Color(0.62, 0.5, 0.36), "edge_metal": 0.0, "edge_rough": 0.85, "dirt": 1.1, "scratches": 0.3,
		"dirt_col": Color(0.045, 0.036, 0.028), "contact": 0.55, "specular": 0.4},
	"ink": {"scan": "plank", "mean": PLANK, "tint": Color(0.075, 0.07, 0.07), "saturation": 0.2, "scale": 0.5, "rough_lo": 0.6, "rough_hi": 0.95,
		"edge": 0.0, "dirt": 0.0, "bump": 0.6},
	"oak": {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.42, 0.385, 0.36), "contrast": 1.5, "saturation": 0.45, "rough_lo": 0.45,
		"rough_hi": 0.95, "bump": 1.3, "edge": 0.3, "edge_col": Color(0.36, 0.3, 0.24), "edge_metal": 0.0, "edge_rough": 0.8, "dirt": 0.55, "contact": 0.5},
	"band_red": {"scan": "rust", "mean": Color(0.386, 0.225, 0.124), "metallic": 0.75, "scale": 3.0, "tint": Color(0.95, 0.86, 0.84), "contrast": 1.9,
		"saturation": 0.55, "rough_lo": 0.22, "rough_hi": 0.95, "bump": 1.0, "edge": 0.9, "edge_col": Color(0.6, 0.55, 0.5), "edge_rough": 0.3, "dirt": 0.8},
	"band_green": {"scan": "paint", "mean": Color(0.212, 0.423, 0.895), "saturation": 0.0, "tint": Color(0.12, 0.72, 0.3), "contrast": 0.6, "scale": 1.6,
		"rough_lo": 0.35, "rough_hi": 0.75, "bump": 0.6, "edge": 1.0, "edge_col": Color(0.3, 0.2, 0.15), "edge_metal": 0.6, "edge_rough": 0.4,
		"dirt": 0.8, "scratches": 0.6, "chip": true},
	"paint": {"scan": "paint", "mean": Color(0.212, 0.423, 0.895), "saturation": 0.0, "tint": Color(0.1, 0.15, 0.125), "contrast": 0.7, "scale": 0.9,
		"rough_lo": 0.28, "rough_hi": 0.7, "bump": 1.0, "edge": 0.6, "edge_col": Color(0.3, 0.2, 0.14), "edge_metal": 0.5, "edge_rough": 0.6,
		"dirt": 0.8, "dirt_col": Color(0.09, 0.05, 0.03), "scratches": 0.3, "chip": true},
	"rust": {"scan": "rust", "mean": Color(0.386, 0.225, 0.124), "metallic": 0.6, "scale": 1.1, "tint": Color(0.6, 0.58, 0.58), "contrast": 1.2,
		"saturation": 0.75, "rough_lo": 0.5, "rough_hi": 1.0, "bump": 1.6, "edge": 0.35, "edge_col": Color(0.34, 0.25, 0.19), "edge_metal": 0.7,
		"edge_rough": 0.5, "dirt": 0.8, "dirt_col": Color(0.05, 0.025, 0.014)},
	"iron": {"scan": "iron", "mean": IRON, "metallic": 0.85, "scale": 2.4, "tint": Color(0.62, 0.58, 0.54), "contrast": 1.4, "rough_lo": 0.3,
		"rough_hi": 0.85, "bump": 0.9, "edge": 0.5, "edge_col": Color(0.52, 0.5, 0.47), "edge_rough": 0.35, "dirt": 0.85,
		"dirt_col": Color(0.1, 0.05, 0.028), "tarnish": 0.6, "tarnish_col": Color(0.42, 0.25, 0.15), "scratches": 0.6},
	"brass": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 1.6, "tint": Color(1.45, 1.06, 0.56), "contrast": 1.0, "rough_lo": 0.2, "rough_hi": 0.7,
		"bump": 0.5, "edge": 0.4, "edge_col": Color(0.86, 0.7, 0.42), "edge_rough": 0.2, "dirt": 0.9, "tarnish": 0.6, "tarnish_col": Color(0.4, 0.32, 0.2)},
	"burlap": {"scan": "burlap", "by_uv2": true, "mean": Color(0.55, 0.47, 0.349), "tint": Color(0.7, 0.67, 0.63), "contrast": 1.6, "saturation": 0.7,
		"rough_lo": 0.8, "rough_hi": 1.0, "bump": 2.4, "edge": 0.0, "dirt": 0.6, "contact": 0.8, "specular": 0.2},
	"rope": {"scan": "rope", "by_uv2": true, "mean": Color(0.581, 0.472, 0.314), "tint": Color(0.8, 0.78, 0.76), "contrast": 1.0, "saturation": 0.75,
		"rough_lo": 0.75, "rough_hi": 1.0, "bump": 1.1, "edge": 0.0, "dirt": 0.75, "contact": 0.8, "specular": 0.2},
	"tarp": {"scan": "burlap", "by_uv2": true, "mean": Color(0.55, 0.47, 0.349), "tint": Color(0.4, 0.47, 0.4), "saturation": 0.25, "contrast": 0.8,
		"rough_lo": 0.6, "rough_hi": 0.95, "bump": 0.6, "edge": 0.3, "edge_col": Color(0.42, 0.43, 0.37), "edge_metal": 0.0, "edge_rough": 0.9, "dirt": 0.8,
		"dirt_col": Color(0.07, 0.06, 0.045), "contact": 0.8, "specular": 0.3},
	"dark": {"scan": "", "tint": Color(0.012, 0.009, 0.007), "rough_lo": 1.0, "rough_hi": 1.0, "edge": 0.0, "dirt": 0.0, "specular": 0.1},
	# the place itself: laid out in the world, so nothing repeats from cell to cell
	"floor": {"scan": "floor", "world": true, "mean": Color(0.35, 0.29, 0.23), "scale": 0.384615, "level": true, "tint": Color(0.92, 0.92, 0.92), "contrast": 1.1,
		"saturation": 0.62, "rough_lo": 0.42, "rough_hi": 0.95, "bump": 1.6, "edge": 0.0, "dirt": 0.0, "scratches": 0.4, "fingers": 0.1, "detail_scale": 0.3,
		"specular": 0.4, "marks_pale": Color(0.42, 0.36, 0.29)},
	"brick": {"scan": "brick", "world": true, "mean": Color(0.664, 0.454, 0.323), "scale": 1.07, "tint": Color(0.5, 0.46, 0.46), "contrast": 1.0,
		"saturation": 0.5, "rough_lo": 0.75, "rough_hi": 1.0, "bump": 2.0, "edge": 0.0, "dirt": 0.0, "specular": 0.3},
	"cope": {"scan": "stone", "world": true, "mean": Color(0.7, 0.72, 0.64), "scale": 1.35, "tint": Color(0.47, 0.465, 0.46), "contrast": 1.7,
		"saturation": 0.25, "rough_lo": 0.6, "rough_hi": 1.0, "bump": 0.7, "edge": 0.0, "dirt": 0.0, "damp": 0.45, "specular": 0.35},
	"footing": {"scan": "stone", "world": true, "mean": Color(0.7, 0.72, 0.64), "scale": 2.2, "tint": Color(0.25, 0.235, 0.2), "contrast": 2.0,
		"saturation": 0.5, "rough_lo": 0.7, "rough_hi": 1.0, "bump": 1.8, "edge": 0.0, "dirt": 0.0, "specular": 0.25},
	"cobble": {"scan": "cobble", "world": true, "mean": Color(0.572, 0.546, 0.501), "scale": 0.36, "level": true, "tint": Color(0.52, 0.52, 0.52), "contrast": 1.3,
		"saturation": 0.6, "rough_lo": 0.55, "rough_hi": 1.0, "bump": 1.6, "edge": 0.0, "dirt": 0.0, "damp": 1.0, "specular": 0.5},
	# the keeper's clothes, by UV2 so they stay put on him as he moves
	"denim": {"scan": "burlap", "by_uv2": true, "mean": Color(0.55, 0.47, 0.349), "tint": Color(0.27, 0.33, 0.42), "saturation": 0.0, "contrast": 0.8,
		"rough_lo": 0.8, "rough_hi": 1.0, "bump": 0.7, "edge": 0.35, "edge_col": Color(0.28, 0.33, 0.4), "edge_metal": 0.0, "edge_rough": 0.95, "dirt": 0.7, "contact": 0.6, "specular": 0.2},
	"wool": {"scan": "burlap", "by_uv2": true, "mean": Color(0.55, 0.47, 0.349), "tint": Color(0.3, 0.27, 0.24), "saturation": 0.2, "contrast": 1.2,
		"rough_lo": 0.85, "rough_hi": 1.0, "bump": 0.9, "edge": 0.0, "dirt": 0.6, "contact": 0.6, "specular": 0.2},
	"canvas": {"scan": "burlap", "by_uv2": true, "mean": Color(0.55, 0.47, 0.349), "tint": Color(0.62, 0.53, 0.42), "saturation": 0.7, "contrast": 0.7,
		"rough_lo": 0.8, "rough_hi": 1.0, "bump": 0.7, "edge": 0.2, "edge_col": Color(0.5, 0.43, 0.32), "edge_metal": 0.0, "edge_rough": 0.95, "dirt": 0.8, "contact": 0.6, "specular": 0.2},
	"redcloth": {"scan": "burlap", "by_uv2": true, "mean": Color(0.55, 0.47, 0.349), "tint": Color(0.62, 0.07, 0.05), "saturation": 0.0, "contrast": 0.8,
		"rough_lo": 0.8, "rough_hi": 1.0, "bump": 0.6, "edge": 0.0, "dirt": 0.7, "contact": 0.6, "specular": 0.2},
	"leather": {"scan": "leather", "by_uv2": true, "mean": Color(0.227, 0.154, 0.129), "tint": Color(0.9, 0.75, 0.62), "contrast": 1.1, "rough_lo": 0.3,
		"rough_hi": 0.8, "bump": 1.0, "edge": 0.4, "edge_col": Color(0.33, 0.2, 0.12), "edge_metal": 0.0, "edge_rough": 0.5, "dirt": 0.8, "contact": 0.5},
	"skin": {"scan": "leather", "by_uv2": true, "mean": Color(0.227, 0.154, 0.129), "tint": Color(2.7, 2.5, 2.3), "contrast": 0.35, "saturation": 0.8, "rough_lo": 0.4,
		"rough_hi": 0.62, "bump": 0.25, "edge": 0.0, "dirt": 0.35, "dirt_col": Color(0.25, 0.09, 0.05), "contact": 0.4, "specular": 0.45},
	"hair": {"scan": "burlap", "by_uv2": true, "mean": Color(0.55, 0.47, 0.349), "tint": Color(0.2, 0.13, 0.09), "contrast": 1.4, "rough_lo": 0.5, "rough_hi": 0.8,
		"bump": 1.4, "edge": 0.0, "dirt": 0.5},
}

const NAMES := {"strap_band": "band_red", "corner_iron": "iron", "nail_iron": "iron", "plate_iron": "iron", "ring_brass": "brass", "lamp_bezel": "brass",
	"post_brass": "brass", "ink_stencil": "ink", "oak_wood": "oak", "hoop_rust": "rust", "rope_lay": "rope", "whipping_iron": "rope", 	"gap_dark": "dark", "lamp_lens": "",
	"keeper_skin": "skin", "keeper_cheek": "skin", "keeper_hair": "hair", "keeper_shirt": "denim", "keeper_trousers": "wool", "keeper_boots": "leather",
	"keeper_sole": "dark", "keeper_apron": "canvas", "keeper_pocket": "canvas", "keeper_strap": "leather", "keeper_glove": "leather", "keeper_brass": "brass", "keeper_cap": "wool",
	"keeper_cap_band": "leather", "keeper_scarf": "redcloth"}

static var _photo: Photo


static func photo() -> Photo:
	if _photo == null:
		_photo = Photo.new(T, KINDS, NAMES)
	return _photo


## Dresses a model by its file name (the launcher's floating objects).
static func dress(root: Node, name := "") -> void:
	photo().dress(root, name)
