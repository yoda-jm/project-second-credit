class_name DriftPhoto
extends RefCounted
## Marble Drift's photographic materials: turned and lacquered wood, brass, cloth (core/art/photo.gd), the scanned objects
## that stand round the courses, and the shaders of the course and the marbles, which all know the same map and light.

const T := "res://games/marbledrift/art/textures/"
const SH := "res://games/marbledrift/shaders/"
const IRON := Color(0.362, 0.362, 0.37)
const WALNUT := Color(0.535, 0.494, 0.447)
const OAK := Color(0.632, 0.494, 0.343)
const MAPLE := Color(0.886, 0.828, 0.725)
const FELT := Color(0.681, 0.176, 0.279)

const WOOD := {"edge": 0.3, "edge_metal": 0.0, "edge_rough": 0.45, "dirt": 0.9, "dirt_col": Color(0.05, 0.03, 0.015), "contact": 0.5, "scratches": 0.4, "fingers": 0.3, "bump": 0.6,
	"coat": 0.25, "coat_rough": 0.25, "rough_lo": 0.25, "rough_hi": 0.6, "scale": 3.2, "specular": 0.35}
const LACQUER := {"scan": "maple", "mean": MAPLE, "saturation": 0.0, "contrast": 0.6, "edge": 0.7, "edge_col": Color(0.62, 0.46, 0.3), "edge_metal": 0.0, "edge_rough": 0.6, "dirt": 0.8,
	"dirt_col": Color(0.06, 0.03, 0.02), "contact": 0.4, "scratches": 0.6, "fingers": 0.5, "coat": 1.0, "coat_rough": 0.13, "rough_lo": 0.2, "rough_hi": 0.4, "bump": 0.3, "scale": 1.6, "detail_scale": 2.0,
	"chip": true, "chip_flat": 0.25}
const CLOTH := {"scan": "felt", "mean": FELT, "saturation": 0.0, "contrast": 0.5, "scale": 1.6, "rough_lo": 0.85, "rough_hi": 1.0, "bump": 0.7, "edge": 0.0, "dirt": 0.5, "contact": 0.5, "specular": 0.2}

const KINDS := {
	"wood_dark": {"scan": "oak", "mean": OAK, "tint": Color(0.50, 0.32, 0.20), "contrast": 1.35, "scale": 1.5, "edge_col": Color(0.42, 0.27, 0.16)},
	"wood_light": {"scan": "oak", "mean": OAK, "tint": Color(0.95, 0.82, 0.66), "contrast": 1.1, "edge_col": Color(0.75, 0.58, 0.38)},
	"dowel": {"scan": "oak", "mean": OAK, "tint": Color(1.15, 0.98, 0.76), "contrast": 1.3, "world": true, "scale": 0.3, "edge": 0.0, "dirt": 0.0, "contact": 0.0},
	"dowel_b": {"scan": "oak", "mean": OAK, "tint": Color(0.92, 0.74, 0.52), "contrast": 1.5, "world": true, "scale": 0.27, "edge": 0.0, "dirt": 0.0, "contact": 0.0},
	"dowel_c": {"scan": "oak", "mean": OAK, "tint": Color(1.25, 1.12, 0.92), "contrast": 1.2, "world": true, "scale": 0.33, "edge": 0.0, "dirt": 0.0, "contact": 0.0},
	"brass_fit": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 1.5, "tint": Color(1.55, 1.2, 0.6), "contrast": 0.7, "rough_lo": 0.16, "rough_hi": 0.5, "bump": 0.3, "edge": 0.5,
		"edge_col": Color(0.95, 0.76, 0.42), "edge_rough": 0.18, "dirt": 1.0, "dirt_col": Color(0.07, 0.045, 0.02), "tarnish": 0.4, "tarnish_col": Color(0.4, 0.3, 0.18), "scratches": 0.5, "fingers": 0.4, "detail_scale": 1.6},
	"brass_ring": {"scan": "iron", "mean": IRON, "metallic": 0.6, "scale": 1.5, "tint": Color(0.95, 0.68, 0.3), "contrast": 0.8, "rough_lo": 0.5, "rough_hi": 0.75, "bump": 0.3, "edge": 0.0, "dirt": 0.0, "specular": 0.2},
	"steel_spring": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 2.0, "tint": Color(1.5, 1.5, 1.52), "contrast": 0.6, "rough_lo": 0.2, "rough_hi": 0.45, "bump": 0.3, "edge": 0.3, "dirt": 0.9},
	"steel_nut": {"scan": "iron", "mean": IRON, "metallic": 1.0, "scale": 1.2, "tint": Color(1.2, 1.2, 1.2), "contrast": 1.0, "rough_lo": 0.22, "rough_hi": 0.6, "bump": 0.5, "edge": 0.6, "edge_col": Color(0.8, 0.79, 0.77),
		"edge_rough": 0.25, "dirt": 1.0, "dirt_col": Color(0.08, 0.05, 0.03), "tarnish": 0.4, "scratches": 0.6},
	"lacquer_red": {"tint": Color(0.62, 0.045, 0.03)}, "lacquer_black": {"tint": Color(0.02, 0.02, 0.022), "edge": 0.0, "chip": false}, "lacquer_white": {"tint": Color(0.95, 0.93, 0.88), "edge": 0.0, "chip": false},
	"cloth_black": {"tint": Color(0.11, 0.105, 0.11)}, "cloth_ivory": {"tint": Color(1.5, 1.4, 1.15)}, "felt_pad": {"tint": Color(0.1, 0.22, 0.14)},
}

static var _photo: Photo
static var _cache := {}


static func photo() -> Photo:
	if _photo == null:
		var kinds := {}
		for k in KINDS:
			var base := WOOD if k.begins_with("wood") or k.begins_with("dowel") else LACQUER if k.begins_with("lacquer") else CLOTH if k.begins_with("cloth") or k == "felt_pad" else {}
			kinds[k] = KINDS[k].duplicate()
			kinds[k].merge(base)
		_photo = Photo.new(T, kinds)
		_photo.many = true
	return _photo


static func tex(name: String) -> Texture2D:
	return load(T + name)


## The materials of a scanned object, by the names tools/blender/marbledrift_scans.py gave them.
static func scan(id: String) -> StandardMaterial3D:
	if _cache.has(id):
		return _cache[id]
	var m := StandardMaterial3D.new()
	_cache[id] = m
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var cut := ResourceLoader.exists(T + id + "_col.png")
	if cut or ResourceLoader.exists(T + id + "_col.jpg"):
		m.albedo_texture = tex(id + ("_col.png" if cut else "_col.jpg"))
	if id.contains("glass") or id.contains("clearwater") or id.contains("alpha"):
		m.albedo_color = Color(0.75, 0.8, 0.78, 0.16)
		m.albedo_texture = null
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		return m
	if cut:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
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
	if id.contains("flame"):
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(4.0, 2.8, 1.6)
	if id.contains("fern"):
		m.backlight_enabled = true
		m.backlight = Color(0.12, 0.2, 0.05)
	return m


static func dress(root: Node, mask := "") -> void:
	photo().dress(root, mask)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			if src.resource_name.begins_with("scan_"):
				mi.set_surface_override_material(i, scan(src.resource_name))
			elif src.resource_name == "cats_eye":        # the marble alone, with no course under it (the launcher)
				if not _cache.has("cats_eye"):
					var none := Image.create(1, 1, false, Image.FORMAT_R8)
					none.set_pixel(0, 0, Color(72.0 / 255.0, 0, 0))
					_cache["cats_eye"] = course("marble", ImageTexture.create_from_image(none), DriftPlace.of(0))
					_cache["cats_eye"].set_shader_parameter("floor_y", -1000.0)
				mi.set_surface_override_material(i, _cache["cats_eye"])
			elif src.resource_name == "shaving":
				mi.set_surface_override_material(i, shaving())
			elif src.resource_name.ends_with("_glass"):
				mi.set_surface_override_material(i, glass())
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func shaving() -> StandardMaterial3D:
	if not _cache.has("shaving"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex("oak_col.jpg")
		m.albedo_color = Color(1.0, 0.86, 0.66)
		m.uv1_scale = Vector3(0.35, 0.16, 1.0)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.75
		m.backlight_enabled = true
		m.backlight = Color(0.42, 0.28, 0.13)
		_cache["shaving"] = m
	return _cache["shaving"]


static func glass() -> StandardMaterial3D:
	if not _cache.has("glass"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.9, 0.95, 1.0, 0.1)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.13
		m.metallic_specular = 0.7
		m.rim_enabled = true
		m.rim = 0.6
		_cache["glass"] = m
	return _cache["glass"]


## A material of the course or of a marble, with what they all share: the map, the veneers, the light of the place.
static func course(shader: String, map: Texture2D, place: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + shader + ".gdshader")
	m.set_shader_parameter("t_map", map)
	for p in [["t_pale", "maple_col.jpg"], ["t_dark", "walnut_col.jpg"], ["t_pale_nrm", "maple_nrm.jpg"], ["t_cork", "cork_col.jpg"], ["t_cork_nrm", "cork_nrm.jpg"], ["t_oak", "oak_col.jpg"],
			["t_iron", "iron_col.jpg"], ["t_detail", "detail.jpg"], ["t_env", place["hdr"] + ".hdr"]]:
		m.set_shader_parameter(p[0], tex(p[1]))
	for k in ["pale", "dark", "glass_col", "env_energy"]:
		m.set_shader_parameter(k, place[k])
	m.set_shader_parameter("env_turn", place["turn"] / 360.0)
	var d := DriftPlace.sun_dir(place)
	m.set_shader_parameter("sun_dir", d)
	var c: Color = place["sun"].srgb_to_linear() * place["sun_energy"]
	m.set_shader_parameter("sun_col", Vector3(c.r, c.g, c.b))
	var a: Color = place["amb"].srgb_to_linear() * place["env_energy"]
	m.set_shader_parameter("amb_col", Vector3(a.r, a.g, a.b))
	return m
