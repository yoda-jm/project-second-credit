class_name PrismPhoto
extends RefCounted
## Prism Breaker's photographic materials: walnut, brass, steel and enamel (core/art/photo.gd), what is scanned on the bench, and
## the glass, the stone and the ball, which share one map of the bricks and one sun (shaders/bench.gdshaderinc).

const T := "res://games/prism/art/textures/"
const SH := "res://games/prism/shaders/"
const IRON := Color(0.362, 0.362, 0.37)
const WALNUT := Color(0.535, 0.494, 0.447)
const PAINT := {"rough_lo": 0.12, "rough_hi": 0.3, "edge": 0.5, "edge_col": Color(0.45, 0.33, 0.2), "edge_metal": 0.0, "edge_rough": 0.6, "dirt": 0.8, "dirt_col": Color(0.05, 0.04, 0.03), "contact": 0.3, "scratches": 0.5, "coat": 0.6}
const KINDS := {
	"walnut_fine": {"scan": "walnut", "mean": WALNUT, "tint": Color(0.36, 0.20, 0.115), "contrast": 1.5, "scale": 0.8, "rough_lo": 0.2, "rough_hi": 0.42, "bump": 0.4, "edge": 0.4, "edge_col": Color(0.42, 0.27, 0.16), "edge_metal": 0.0,
		"edge_rough": 0.4, "dirt": 0.8, "contact": 0.4, "coat": 0.5, "coat_rough": 0.15, "scratches": 0.4, "fingers": 0.4},
	"walnut": {"scan": "walnut", "by_uv2": true, "mean": WALNUT, "tint": Color(0.33, 0.185, 0.105), "contrast": 1.6, "scale": 0.16, "rough_lo": 0.25, "rough_hi": 0.5, "bump": 0.5, "edge": 0.45, "edge_col": Color(0.45, 0.29, 0.17), "edge_metal": 0.0,
		"edge_rough": 0.45, "dirt": 0.9, "contact": 0.5, "coat": 0.45, "coat_rough": 0.16, "scratches": 0.5, "fingers": 0.4, "detail_scale": 0.35},
	"brass_fit": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 0.9, "tint": Color(1.5, 1.14, 0.58), "contrast": 0.7, "rough_lo": 0.16, "rough_hi": 0.46, "bump": 0.3, "edge": 0.5, "edge_col": Color(0.95, 0.76, 0.42), "edge_rough": 0.18,
		"dirt": 0.8, "dirt_col": Color(0.06, 0.04, 0.018), "tarnish": 0.15, "tarnish_col": Color(0.42, 0.3, 0.17), "scratches": 0.5, "fingers": 0.4, "detail_scale": 0.9},
	"brass_strip": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 0.35, "tint": Color(1.5, 1.12, 0.56), "contrast": 0.35, "rough_lo": 0.2, "rough_hi": 0.4, "bump": 0.15, "edge": 0.5, "edge_col": Color(0.95, 0.76, 0.42), "edge_rough": 0.18,
		"dirt": 0.15, "dirt_col": Color(0.10, 0.065, 0.025), "tarnish": 0.0, "tarnish_col": Color(0.5, 0.36, 0.2), "scratches": 0.7, "fingers": 0.5, "detail_scale": 0.3},
	"steel_part": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 1.0, "tint": Color(1.45, 1.45, 1.48), "contrast": 0.7, "rough_lo": 0.18, "rough_hi": 0.42, "bump": 0.3, "edge": 0.4, "edge_col": Color(0.85, 0.85, 0.85), "edge_rough": 0.2,
		"dirt": 0.9, "scratches": 0.6, "fingers": 0.4, "detail_scale": 1.0},
	"rubber": {"tint": Color(0.035, 0.035, 0.037), "rough_lo": 0.5, "rough_hi": 0.75, "edge": 0.0, "dirt": 0.5, "dirt_col": Color(0.12, 0.11, 0.1)},
	"baize": {"tint": Color(0.03, 0.10, 0.06), "rough_lo": 0.9, "rough_hi": 1.0, "edge": 0.0, "dirt": 0.4, "contact": 0.7, "specular": 0.1},
	"maple_turned": {"scan": "walnut", "mean": WALNUT, "saturation": 0.6, "tint": Color(0.86, 0.66, 0.42), "contrast": 0.7, "scale": 1.6, "rough_lo": 0.25, "rough_hi": 0.5, "edge": 0.0, "dirt": 0.7, "contact": 0.3, "coat": 0.5},
	"paint_red": {"tint": Color(0.60, 0.035, 0.03)}, "paint_blue": {"tint": Color(0.03, 0.12, 0.42)}, "paint_green": {"tint": Color(0.03, 0.27, 0.13)}, "paint_yellow": {"tint": Color(0.80, 0.46, 0.05)},
	"enamel_white": {"tint": Color(0.92, 0.90, 0.84), "rough_lo": 0.08, "rough_hi": 0.2, "edge": 0.0, "dirt": 0.5, "coat": 0.8},
	"enamel_band": {"tint": Color(0.1, 0.1, 0.1), "rough_lo": 0.08, "rough_hi": 0.2, "edge": 0.3, "edge_col": Color(0.1, 0.09, 0.08), "edge_metal": 0.0, "dirt": 0.7, "coat": 0.9, "scratches": 0.4},
}
## what is left of white light after one brick's length of each glass (linear), the hard one and the two metals last
const GLASS := {"a": Vector3(0.78, 0.012, 0.022), "b": Vector3(0.95, 0.23, 0.010), "c": Vector3(0.96, 0.68, 0.030), "d": Vector3(0.035, 0.56, 0.17), "e": Vector3(0.020, 0.17, 0.84),
	"f": Vector3(0.36, 0.035, 0.68), "H": Vector3(0.74, 0.90, 0.84), "S": Vector3(0.55, 0.55, 0.57), "G": Vector3(0.70, 0.47, 0.19)}
const BANDS := {"wide": Color(0.02, 0.10, 0.42), "laser": Color(0.52, 0.02, 0.02), "catch": Color(0.02, 0.24, 0.09), "slow": Color(0.72, 0.27, 0.02), "multi": Color(0.02, 0.30, 0.36), "life": Color(0.16, 0.16, 0.18), "break": Color(0.36, 0.03, 0.26)}

static var _photo: Photo
static var _cache := {}


static func photo() -> Photo:
	if _photo == null:
		var kinds := {}
		for k in KINDS:
			kinds[k] = KINDS[k].duplicate()
			if k.begins_with("paint"):
				kinds[k].merge(PAINT)
		_photo = Photo.new(T, kinds)
		_photo.many = true
	return _photo


static func tex(name: String) -> Texture2D:
	return load(T + name)


static func shader(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + name + ".gdshader")
	m.set_shader_parameter("t_env", tex("room.hdr"))
	m.set_shader_parameter("t_detail", tex("detail.jpg"))
	m.set_shader_parameter("t_bench", tex("bench_col.jpg"))
	m.set_shader_parameter("t_stone", tex("carrara_col.jpg"))
	return m


static func dress(root: Node, mask := "") -> void:
	photo().dress(root, mask)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			var id := src.resource_name
			if id.begins_with("scan_"):
				mi.set_surface_override_material(i, scan(id))
			elif id == "ball_glass":                     # alone, in the menu
				mi.set_surface_override_material(i, _alone("steel", {"alone": 1.0}))
			elif id == "bearing_steel":
				mi.set_surface_override_material(i, _bearing())
			elif id == "brick_glass":
				mi.set_surface_override_material(i, _alone("glass", {"tint": GLASS["e"]}))


static func _alone(name: String, set: Dictionary) -> ShaderMaterial:
	if not _cache.has(name):
		_cache[name] = shader(name)
		for k in set:
			_cache[name].set_shader_parameter(k, set[k])
	return _cache[name]


static func _bearing() -> StandardMaterial3D:
	if not _cache.has("bearing"):
		var m := StandardMaterial3D.new()
		m.metallic = 1.0
		m.roughness = 0.1
		m.albedo_color = Color(0.72, 0.72, 0.72)
		_cache["bearing"] = m
	return _cache["bearing"]


static func scan(id: String) -> StandardMaterial3D:
	if _cache.has(id):
		return _cache[id]
	var m := StandardMaterial3D.new()
	_cache[id] = m
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if id.contains("glass") and not ResourceLoader.exists(T + id + "_col.jpg"):
		m.albedo_color = Color(0.8, 0.85, 0.85, 0.12)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.04
		return m
	m.albedo_texture = tex(id + "_col.jpg")
	if ResourceLoader.exists(T + id + "_nrm.jpg"):
		m.normal_enabled = true
		m.normal_texture = tex(id + "_nrm.jpg")
	if ResourceLoader.exists(T + id + "_arm.jpg"):
		var arm := tex(id + "_arm.jpg")
		m.ao_enabled = true
		m.ao_texture = arm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.ao_light_affect = 0.4
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic = 1.0
		m.metallic_texture = arm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	return m
