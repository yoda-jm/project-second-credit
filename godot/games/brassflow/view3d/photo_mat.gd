class_name FlowPhotoMat
extends RefCounted
## Brassflow's photographic materials: gives every surface of a model, by its material's name, the scanned surface it is
## made of (shaders/photo_surface.gdshader) with the wear mask baked for that model. Materials are shared and cached.

const T := "res://games/brassflow/art/textures/"
const SURFACE := preload("res://games/brassflow/shaders/photo_surface.gdshader")
const LIQUID := preload("res://games/brassflow/shaders/glow_liquid.gdshader")
const GLASS := preload("res://games/brassflow/shaders/photo_glass.gdshader")

## The scans' mean colours, so contrast can be turned up or down about them.
const MEAN := {"brass": Color(0.80, 0.62, 0.32), "copper": Color(0.71, 0.51, 0.39), "iron": Color(0.37, 0.37, 0.38),
	"steel": Color(0.58, 0.59, 0.61), "wood": Color(0.42, 0.19, 0.11), "leather": Color(0.24, 0.14, 0.11),
	"paper": Color(0.96, 0.96, 0.95), "brick": Color(0.39, 0.33, 0.26), "paint": Color(0.2, 0.4, 0.85)}

## What things are made of. "scan" picks the texture set; the rest are the shader's uniforms.
const KINDS := {
	"brick": {"scan": "brick", "scale": 0.38, "tint": Color(0.8, 0.68, 0.6), "contrast": 0.45, "saturation": 0.62, "rough_lo": 0.45, "rough_hi": 1.0,
		"bump": 1.4, "edge": 0.0, "dirt": 0.5},
	"brass": {"scan": "brass", "metallic": 1.0, "scale": 0.8, "tint": Color(1.02, 1.08, 1.12), "saturation": 0.8, "contrast": 0.4, "rough_lo": 0.06,
		"rough_hi": 0.8, "bump": 0.4, "edge": 0.28, "edge_col": Color(0.9, 0.79, 0.54), "edge_rough": 0.16, "dirt": 0.85,
		"tarnish": 0.55, "tarnish_col": Color(0.52, 0.43, 0.34), "scratches": 0.18, "fingers": 0.18},
	"brass_dull": {"scan": "brass", "metallic": 1.0, "scale": 0.55, "tint": Color(0.86, 0.86, 0.84), "saturation": 0.72, "contrast": 0.35,
		"rough_lo": 0.2, "rough_hi": 0.85, "bump": 0.5, "edge": 0.4, "edge_col": Color(0.86, 0.73, 0.47), "edge_rough": 0.2, "dirt": 0.9,
		"tarnish": 0.45, "tarnish_col": Color(0.55, 0.45, 0.35), "scratches": 0.12, "fingers": 0.2},
	"stone": {"scan": "iron", "metallic": 0.0, "scale": 0.7, "tint": Color(0.92, 0.82, 0.7), "contrast": 1.5, "rough_lo": 0.6, "rough_hi": 1.0,
		"bump": 1.6, "edge": 0.0, "dirt": 0.6},
	"copper": {"scan": "copper", "metallic": 1.0, "scale": 0.7, "tint": Color(1.18, 1.0, 0.95), "saturation": 1.1, "contrast": 0.9,
		"rough_lo": 0.08, "rough_hi": 0.62, "bump": 0.5, "edge": 0.4, "edge_col": Color(0.95, 0.68, 0.52), "edge_rough": 0.18,
		"dirt": 0.8, "tarnish": 0.8, "tarnish_col": Color(0.52, 0.4, 0.34), "scratches": 0.18, "fingers": 0.2},
	"iron": {"scan": "iron", "metallic": 0.9, "scale": 2.6, "tint": Color(0.72, 0.7, 0.66), "contrast": 1.3, "rough_lo": 0.26,
		"rough_hi": 0.8, "bump": 0.8, "edge": 0.5, "edge_col": Color(0.55, 0.54, 0.52), "edge_rough": 0.32, "dirt": 0.7,
		"dirt_col": Color(0.09, 0.05, 0.03), "scratches": 0.6, "fingers": 0.12},
	"steel": {"scan": "steel", "metallic": 1.0, "scale": 0.7, "tint": Color(0.95, 0.94, 0.92), "contrast": 1.5, "rough_lo": 0.12,
		"rough_hi": 0.6, "bump": 0.7, "edge": 0.4, "edge_col": Color(0.85, 0.85, 0.84), "edge_rough": 0.2, "dirt": 0.8,
		"dirt_col": Color(0.12, 0.06, 0.03), "tarnish": 0.7, "tarnish_col": Color(0.42, 0.34, 0.28), "scratches": 0.8,
		"fingers": 0.2},
	"red": {"scan": "paint", "metallic": 0.0, "scale": 0.6, "saturation": 0.0, "tint": Color(1.0, 0.13, 0.09), "contrast": 0.5,
		"rough_lo": 0.25, "rough_hi": 0.6, "bump": 0.4, "edge": 0.3, "edge_col": Color(0.42, 0.4, 0.38), "edge_rough": 0.4,
		"dirt": 0.7, "coat": 0.4, "coat_rough": 0.15, "scratches": 0.4, "fingers": 0.15, "chip": true},
	"enamel": {"scan": "", "metallic": 0.0, "tint": Color(0.83, 0.81, 0.74), "rough_lo": 0.18, "rough_hi": 0.18, "bump": 0.0,
		"edge": 0.0, "dirt": 0.12, "coat": 0.5,
		"scratches": 0.3, "fingers": 0.25},
	"wood": {"scan": "wood", "by_uv2": true, "tint": Color(0.68, 0.8, 0.72), "contrast": 0.78, "saturation": 0.66, "rough_lo": 0.24,
		"rough_hi": 0.95, "bump": 1.0, "edge": 0.3, "edge_col": Color(0.42, 0.27, 0.15), "edge_metal": 0.0, "edge_rough": 0.6,
		"dirt": 0.9, "scratches": 0.5, "fingers": 0.15, "specular": 0.45},
	"crate": {"scan": "wood", "by_uv2": true, "tint": Color(1.15, 1.45, 1.25), "contrast": 1.0, "saturation": 0.55, "rough_lo": 0.45,
		"rough_hi": 1.0, "edge": 0.35, "edge_col": Color(0.55, 0.42, 0.28), "edge_metal": 0.0, "edge_rough": 0.8, "dirt": 0.8},
	"ash": {"scan": "wood", "by_uv2": true, "tint": Color(1.45, 1.8, 1.55), "contrast": 0.6, "saturation": 0.5, "rough_lo": 0.25,
		"rough_hi": 0.8, "edge": 0.2, "edge_col": Color(0.5, 0.35, 0.2), "edge_metal": 0.0, "edge_rough": 0.5, "dirt": 0.8,
		"fingers": 0.3},
	"leather": {"scan": "leather", "by_uv2": true, "saturation": 0.0, "tint": Color(0.34, 0.74, 0.5), "contrast": 0.55,
		"rough_lo": 0.25, "rough_hi": 0.75, "bump": 1.3, "edge": 0.0, "dirt": 0.18, "scratches": 0.25, "fingers": 0.2,
		"specular": 0.45},
	"coffee": {"scan": "", "tint": Color(0.05, 0.024, 0.012), "rough_lo": 0.05, "rough_hi": 0.05, "edge": 0.0, "dirt": 0.0,
		"specular": 0.5},
	"paper": {"scan": "paper", "by_uv2": true, "rough_lo": 0.75, "rough_hi": 1.0, "bump": 0.12, "edge": 0.0, "dirt": 0.4,
		"specular": 0.25},
	"dial": {"scan": "", "by_uv2": true, "rough_lo": 0.75, "rough_hi": 0.75, "bump": 0.0, "edge": 0.0, "dirt": 0.5,
		"specular": 0.2, "tint": Color(0.86, 0.82, 0.72)},
}

## material name -> kind (else by the words in it, see kind_of)
const NAMES := {"tile_plate": "iron", "tile_brass": "brass", "gauge_needle": "red", "bench_wood": "wood", "shelf_wood": "crate",
	"tool_handle": "ash", "tool_steel": "steel", "piston_steel": "steel", "mug_enamel": "enamel", "board_leather": "leather",
	"board_grid": "brass_dull", "board_brass": "brass_dull", "bench_brass": "brass_dull", "dispenser_brass": "brass_dull", "blueprint": "print", "gauge_face": "dial", "block_paint": "red", "block_bolt": "iron",
	"gear_axle": "iron", "coffee": "coffee", "tank_glow": "liquid"}

static var _cache := {}


static func kind_of(mat_name: String) -> String:
	if NAMES.has(mat_name):
		return NAMES[mat_name]
	if mat_name.contains("glow") or mat_name.begins_with("bottle"):
		return ""
	for k in ["brick", "stone", "glass", "brass", "copper", "iron", "steel", "red"]:
		if mat_name.contains(k):
			return k
	return ""


## The material for a surface, or null to keep the model's own.
static func get_material(mat_name: String, mask: String) -> Material:
	var kind := kind_of(mat_name)
	if kind == "":
		return null
	var key := (mat_name if kind in ["wood", "leather", "glass"] else kind) + "|" + mask
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	_cache[key] = m
	if kind == "glass":
		m.shader = GLASS
		m.set_shader_parameter("t_detail", load(T + "detail.jpg"))
		m.set_shader_parameter("bend", 0.006 if mat_name == "source_glass" else 0.035)
		return m
	if kind == "liquid":
		m.shader = LIQUID
		return m
	m.shader = SURFACE
	if mat_name == "bench_wood":
		m.set_shader_parameter("contact", 0.8)
		m.set_shader_parameter("has_marks", true)
		m.set_shader_parameter("t_marks", load(T + "bench_marks.jpg"))
		m.set_shader_parameter("marks_box", Vector4(-6.5, -4.4, 23.0, 14.9))
	elif mat_name == "board_leather":
		m.set_shader_parameter("has_marks", true)
		m.set_shader_parameter("t_marks", load(T + "board_marks.jpg"))
		m.set_shader_parameter("marks_box", Vector4(0.0, 0.0, 10.0, 7.0))
		m.set_shader_parameter("marks_pale", Color(0.24, 0.31, 0.25))
	var d: Dictionary = KINDS["paper" if kind == "print" else kind]
	for k in d:
		if k != "scan" and k != "chip":
			m.set_shader_parameter(k, d[k])
	var scan: String = d["scan"]
	if scan != "":
		m.set_shader_parameter("t_col", load(T + scan + "_col.jpg"))
		m.set_shader_parameter("t_nrm", load(T + scan + "_nrm.jpg"))
		m.set_shader_parameter("t_rgh", load(T + scan + "_rgh.jpg"))
		m.set_shader_parameter("mean", MEAN[scan])
	else:
		m.set_shader_parameter("has_scan", kind == "dial")
		m.set_shader_parameter("bump", 0.0)
	if kind == "print" or kind == "dial":
		m.set_shader_parameter("t_col", load(T + ("blueprint.jpg" if kind == "print" else "dial.jpg")))
	if d.get("chip", false):
		m.set_shader_parameter("has_chip", true)
		m.set_shader_parameter("t_chip", load(T + "paint_chip.jpg"))
	m.set_shader_parameter("t_detail", load(T + "detail.jpg"))
	var mp := T + "mask_" + mask + ".jpg"
	if mask != "" and ResourceLoader.exists(mp):
		m.set_shader_parameter("has_mask", true)
		m.set_shader_parameter("t_mask", load(mp))
	return m


## Dresses a whole model. The pieces' parts share the mask named after the model; the workshop's use each part's own name.
static func dress(root: Node, mask := "") -> void:
	var list := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		list.append(root)
	for n in list:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			var m := get_material(src.resource_name, mask if mask != "" else String(mi.name))
			if m:
				mi.set_surface_override_material(i, m)


## Shifts the scans on one piece, so two straights side by side don't show the same stains.
static func set_seed(root: Node, value: float) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).set_instance_shader_parameter("seed", value)
