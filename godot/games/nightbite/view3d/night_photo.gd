class_name NightPhoto
extends RefCounted
## Nightbite's photographic materials: brass and porcelain (core/art/photo.gd), the scanned lamps and boxes on the wall, and the
## shaders that share the light of the sign (shaders/night.gdshaderinc).

const T := "res://games/nightbite/art/textures/"
const SH := "res://games/nightbite/shaders/"
const IRON := Color(0.362, 0.362, 0.37)
const KINDS := {
	"brass_fit": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 3.0, "tint": Color(1.5, 1.2, 0.72), "contrast": 0.8, "rough_lo": 0.2, "rough_hi": 0.55, "bump": 0.3, "edge": 0.5,
		"edge_col": Color(0.95, 0.76, 0.42), "edge_rough": 0.2, "dirt": 1.0, "dirt_col": Color(0.05, 0.03, 0.012), "tarnish": 0.4, "tarnish_col": Color(0.4, 0.3, 0.18), "scratches": 0.4},
	"nickel": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 3.0, "tint": Color(1.5, 1.4, 1.22), "rough_lo": 0.22, "rough_hi": 0.6, "bump": 0.3, "edge": 0.4, "edge_col": Color(0.85, 0.82, 0.74), "edge_rough": 0.2,
		"dirt": 1.0, "dirt_col": Color(0.05, 0.035, 0.02), "tarnish": 0.5, "tarnish_col": Color(0.42, 0.34, 0.22), "scratches": 0.4},
	"tungsten": {"tint": Color(0.06, 0.06, 0.065), "metallic": 0.6, "rough_lo": 0.4, "rough_hi": 0.6, "edge": 0.0, "dirt": 0.0},
	"porcelain": {"tint": Color(0.13, 0.062, 0.035), "rough_lo": 0.08, "rough_hi": 0.24, "edge": 0.3, "edge_col": Color(0.4, 0.26, 0.17), "edge_rough": 0.15, "dirt": 1.0, "dirt_col": Color(0.03, 0.02, 0.015), "contact": 0.6},
	"old_brass": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 1.6, "tint": Color(0.95, 0.68, 0.4), "contrast": 1.2, "rough_lo": 0.35, "rough_hi": 0.75, "bump": 0.6, "edge": 0.6,
		"edge_col": Color(0.8, 0.6, 0.35), "edge_rough": 0.3, "dirt": 1.0, "dirt_col": Color(0.03, 0.035, 0.025), "tarnish": 0.8, "tarnish_col": Color(0.16, 0.13, 0.09), "scratches": 0.5},
	"rubber": {"tint": Color(0.06, 0.06, 0.062), "rough_lo": 0.45, "rough_hi": 0.7, "edge": 0.0, "dirt": 0.6, "dirt_col": Color(0.05, 0.045, 0.04)},
	"enamel_white": {"tint": Color(0.95, 0.94, 0.9), "rough_lo": 0.06, "rough_hi": 0.16, "edge": 0.0, "dirt": 0.0},
	"enamel_black": {"tint": Color(0.012, 0.012, 0.016), "rough_lo": 0.05, "rough_hi": 0.12, "edge": 0.0, "dirt": 0.0},
	"steel": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 0.6, "tint": Color(0.9, 0.9, 0.92), "rough_lo": 0.35, "rough_hi": 0.7, "bump": 0.5, "dirt": 0.5},
}
## glass by the material's name: colour (linear), where its light is
const GLASS := {
	"hero_glass": [Vector3(1.0, 0.40, 0.045), Vector3.ZERO, 0.2, 0.43], "cherry_glass": [Vector3(0.9, 0.02, 0.03), Vector3(0, 0.2, 0.16), 0.3, 0.3], "pear_glass": [Vector3(0.62, 0.78, 0.08), Vector3(0, 0.26, 0.12), 0.2, 0.3],
	"orange_glass": [Vector3(1.0, 0.27, 0.02), Vector3(0, 0.29, 0.04), 0.2, 0.3], "plum_glass": [Vector3(0.36, 0.05, 0.72), Vector3(0, 0.27, 0.05), 0.2, 0.3], "leaf_glass": [Vector3(0.08, 0.55, 0.12), Vector3(0.1, 0.2, -0.25), 0.2, 0.3],
	"spook_glass": [Vector3(1.0, 0.1, 0.05), Vector3(0, 0.26, -0.02), 0.2, 0.4],
}

static var _photo: Photo
static var _cache := {}


static func photo() -> Photo:
	if _photo == null:
		_photo = Photo.new(T, KINDS)
		_photo.many = true
	return _photo


static func tex(name: String) -> Texture2D:
	return load(T + name)


## The surfaces of a model by its materials' names; the light of the sign must be given to the glass afterwards (NightView3D).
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
			elif id == "bulb_glass":
				var b := shader("bulb")
				b.set_shader_parameter("alone", true)
				mi.set_surface_override_material(i, b)
			elif id == "hero_glow":
				mi.set_surface_override_material(i, wire())
			elif id == "post_glass":
				mi.set_surface_override_material(i, clear())
			elif GLASS.has(id):
				mi.set_surface_override_material(i, glass(id))


static func glass(id: String) -> ShaderMaterial:
	var g: Array = GLASS[id]
	var m := shader("glass_body")
	m.set_shader_parameter("tint", g[0])
	m.set_shader_parameter("heart", g[1])
	m.set_shader_parameter("heart_r", g[2])
	m.set_shader_parameter("size", g[3])
	if id != "hero_glass":
		m.set_shader_parameter("clear", 0.55)
		m.set_shader_parameter("milk", 0.75)
		m.set_shader_parameter("tinted", 0.8)
	return m


static func wire() -> StandardMaterial3D:
	if not _cache.has("wire"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(6.0, 3.4, 1.2)
		_cache["wire"] = m
	return _cache["wire"]


static func clear() -> StandardMaterial3D:
	if not _cache.has("clear"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.8, 0.85, 0.9, 0.22)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.08
		m.metallic_specular = 0.8
		_cache["clear"] = m
	return _cache["clear"]


static func scan(id: String) -> StandardMaterial3D:
	if _cache.has(id):
		return _cache[id]
	var m := StandardMaterial3D.new()
	_cache[id] = m
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if id.contains("glass"):
		m.albedo_color = Color(0.75, 0.8, 0.78, 0.07)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.06
		if id.contains("wall_lamp"):              # it is on
			m.albedo_color.a = 0.2
			m.emission_enabled = true
			m.emission = Color(1.0, 0.55, 0.22)
			m.emission_energy_multiplier = 0.45
		return m
	if id.contains("hose"):
		m.albedo_color = Color(0.7, 0.7, 0.7)
	if ResourceLoader.exists(T + id + "_col.jpg"):
		m.albedo_texture = tex(id + "_col.jpg")
	if id.contains("bulb"):
		m.emission_enabled = true
		m.emission = Color(1.0, 0.75, 0.45)
		m.emission_energy_multiplier = 5.0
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


static func shader(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + name + ".gdshader")
	for p in [["t_env", "street.hdr"], ["t_detail", "detail.jpg"], ["t_brick", "brick_col.jpg"], ["t_brick_nrm", "brick_nrm.jpg"], ["t_brick_rgh", "brick_rgh.jpg"],
			["t_sheet", "sheet_col.jpg"], ["t_sheet_nrm", "sheet_nrm.jpg"]]:
		m.set_shader_parameter(p[0], tex(p[1]))
	return m
