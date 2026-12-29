class_name GlimmerPhoto
extends RefCounted
## Glimmerdeep's photographic materials: the scans on its earth, bricks, stones and iron, and the cut diamond.
## `dress` is also what the launcher calls to clothe the objects floating in its menu.

const T := "res://games/glimmerdeep/art/textures/"
const S := "res://games/glimmerdeep/shaders/"
const PLANK := Color(0.648, 0.505, 0.338)

const KINDS := {
	"iron": {"scan": "rust", "mean": Color(0.36, 0.25, 0.2), "metallic": 0.7, "scale": 0.55, "tint": Color(0.68, 0.63, 0.6), "contrast": 1.15, "saturation": 0.62,
		"rough_lo": 0.4, "rough_hi": 0.95, "bump": 1.4, "edge": 0.75, "edge_col": Color(0.5, 0.47, 0.44), "edge_rough": 0.35, "dirt": 1.0,
		"dirt_col": Color(0.045, 0.028, 0.018), "contact": 0.8},
	"iron_dark": {"scan": "rust", "mean": Color(0.36, 0.25, 0.2), "metallic": 0.8, "scale": 1.3, "tint": Color(0.3, 0.28, 0.28), "contrast": 1.2, "saturation": 0.6,
		"rough_lo": 0.35, "rough_hi": 0.85, "bump": 1.2, "edge": 0.9, "edge_col": Color(0.55, 0.52, 0.5), "edge_rough": 0.3, "dirt": 0.9, "dirt_col": Color(0.04, 0.025, 0.016)},
	"timber": {"scan": "plank", "by_uv2": true, "mean": PLANK, "tint": Color(0.5, 0.44, 0.37), "contrast": 1.5, "saturation": 0.65, "rough_lo": 0.55, "rough_hi": 1.0,
		"bump": 1.5, "edge": 0.4, "edge_col": Color(0.52, 0.4, 0.27), "edge_metal": 0.0, "edge_rough": 0.8, "dirt": 1.1, "dirt_col": Color(0.035, 0.026, 0.018), "contact": 0.8, "specular": 0.3},
}

## Scanned models: what each wears (settings of scan.gdshader). Boulders are brought to a common grey, away from the soil.
const SCANS := {
	"boulder_0": {"gain": 1.55, "saturation": 0.28, "tint": Color(0.95, 0.94, 0.95), "dust": 0.45, "bump": 1.2},
	"boulder_1": {"gain": 1.7, "saturation": 0.22, "tint": Color(0.92, 0.95, 1.0), "dust": 0.42, "bump": 1.2},
	"boulder_2": {"gain": 0.72, "saturation": 0.8, "tint": Color(0.93, 0.93, 0.95), "dust": 0.45, "bump": 1.3, "grain": 0.9, "grain_scale": 0.9},
	"boulder_3": {"gain": 1.5, "saturation": 0.25, "tint": Color(0.98, 0.96, 0.94), "dust": 0.45, "bump": 1.2},
	"pebble": {"gain": 0.8, "saturation": 0.6, "dust": 0.35},
	"shovel": {"metal": 1.0}, "lantern": {"metal": 1.0, "gain": 1.1}, "trolley": {"metal": 1.0, "dust": 0.25, "gain": 1.25, "grain": 0.85, "grain_scale": 1.6}, "trolley1": {"metal": 1.0, "dust": 0.15},
	"trolley2": {"metal": 1.0, "dust": 0.15}, "helmet": {"metal": 1.0}, "helmet1": {"metal": 1.0},
}

## Cloth and leather (cloth.gdshader): scan, its mean colour, the colour wanted, tiles a metre, bump, wear, mud.
const CLOTH := {
	"denim": ["denim", Color(0.078, 0.171, 0.279), Color(0.2, 0.225, 0.28), 5.0, 1.0, 0.7, 0.75],
	"linen": ["linen", Color(0.291, 0.417, 0.62), Color(0.46, 0.41, 0.33), 4.0, 1.0, 0.25, 0.5],
	"scarf": ["linen", Color(0.291, 0.417, 0.62), Color(0.5, 0.1, 0.075), 6.0, 0.8, 0.3, 0.25],
	"lace": ["linen", Color(0.291, 0.417, 0.62), Color(0.3, 0.24, 0.16), 9.0, 0.8, 0.0, 0.4],
	"leather": ["leather", Color(0.08, 0.03, 0.012), Color(0.3, 0.19, 0.12), 4.0, 0.8, 0.45, 0.75],
	"sole": ["leather", Color(0.08, 0.03, 0.012), Color(0.1, 0.085, 0.075), 4.0, 0.8, 0.2, 0.8],
}

static var _photo: Photo
static var _made := {}


static func tex(n: String) -> Texture2D:
	return load(T + n)


static func photo() -> Photo:
	if _photo == null:
		_photo = Photo.new(T, KINDS)
		_photo.many = true
	return _photo


## A worn material of the shared shader, for pieces drawn by the hundred: each varies by where it stands.
static func worn(kind: String, mask: String) -> ShaderMaterial:
	var m := photo().material(kind, mask)
	m.set_shader_parameter("by_place", true)
	return m


static func scan(n: String) -> ShaderMaterial:
	if _made.has(n):
		return _made[n]
	var m := ShaderMaterial.new()
	_made[n] = m
	m.shader = load(S + "scan.gdshader")
	m.set_shader_parameter("t_col", tex("scan_%s_col.jpg" % n))
	m.set_shader_parameter("t_nrm", tex("scan_%s_nrm.jpg" % n))
	m.set_shader_parameter("t_arm", tex("scan_%s_arm.jpg" % n))
	m.set_shader_parameter("t_cloud", tex("cloud.jpg"))
	m.set_shader_parameter("t_grain", tex("rust_col.jpg" if n.begins_with("trolley") else "rock_col.jpg"))
	var d: Dictionary = SCANS.get(n, {})
	for k in d:
		m.set_shader_parameter(k, d[k])
	return m


static func gem(bounces := 5) -> ShaderMaterial:
	var key := "gem%d" % bounces
	if not _made.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(S + "gem.gdshader")
		m.set_shader_parameter("t_env", tex("cellar.hdr"))
		m.set_shader_parameter("bounces", bounces)
		_made[key] = m
	return _made[key]


static func brick() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(S + "brick.gdshader")
	for k in ["col", "nrm", "rgh"]:
		m.set_shader_parameter("t_" + k, tex("brick_%s.jpg" % k))
	m.set_shader_parameter("t_cloud", tex("cloud.jpg"))
	return m


static func butterfly() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(S + "insect.gdshader")
	m.set_shader_parameter("t_col", tex("scan_butterfly_col.png"))
	m.set_shader_parameter("beat", 11.0)
	m.set_shader_parameter("swing", 1.15)
	m.set_shader_parameter("swing_down", 0.35)
	m.set_shader_parameter("swap", Color(0.5, 0.12, 0.85))
	m.set_shader_parameter("glow", 0.55)
	m.set_shader_parameter("glow_col", Color(0.75, 0.4, 1.0))
	return m


static func firefly() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(S + "insect.gdshader")
	m.set_shader_parameter("t_col", tex("scan_firefly1_col.png"))
	m.set_shader_parameter("beat", 48.0)
	m.set_shader_parameter("swing", 0.5)
	m.set_shader_parameter("swing_down", 0.4)
	m.set_shader_parameter("lantern", Vector3(0.03, -0.06, -0.2))
	m.set_shader_parameter("lantern_r", 0.16)
	m.set_shader_parameter("glow_col", Color(1.0, 0.42, 0.06))
	return m


## Clothes a model by the names of its materials.
static func dress(root: Node, mask := "") -> void:
	var list := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		list.append(root)
	for n in list:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := material_for(mi.mesh.surface_get_material(i), mask)
			if m:
				mi.set_surface_override_material(i, m)


static func material_for(src: Material, mask: String) -> Material:
	var n := src.resource_name if src else ""
	if n.begins_with("scan_lantern."):      # its glass
		var g := _plain(Color(1.0, 0.86, 0.66, 0.25), 0.06, 0.0)
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		return g
	if n == "gem":
		return gem()
	if n.begins_with("scan_butterfly"):
		return butterfly()
	if n.begins_with("scan_firefly"):
		return firefly()
	if n.begins_with("scan_"):
		return scan(n.trim_prefix("scan_"))
	if CLOTH.has(n):
		return cloth(n)
	if n == "rail_top":
		return _plain(Color(0.6, 0.58, 0.56), 0.28, 1.0)
	if n == "skin":
		return simple("miner_skin", {"t_skin": tex("skin.jpg"), "t_cloud": tex("cloud.jpg")})
	if n == "beard":
		return simple("beard", {})
	if n == "eye":
		return _plain(Color(0.42, 0.38, 0.34), 0.12, 0.0)
	if n == "brass":
		return _plain(Color(0.62, 0.46, 0.22), 0.35, 1.0)
	if KINDS.has(n):
		return photo().material(n, mask)
	return null


static func simple(shader: String, values: Dictionary) -> ShaderMaterial:
	if not _made.has(shader):
		var m := ShaderMaterial.new()
		m.shader = load(S + shader + ".gdshader")
		for k in values:
			m.set_shader_parameter(k, values[k])
		_made[shader] = m
	return _made[shader]


static func cloth(n: String) -> ShaderMaterial:
	var key := "cloth_" + n
	if not _made.has(key):
		var c: Array = CLOTH[n]
		var m := ShaderMaterial.new()
		m.shader = load(S + "cloth.gdshader")
		m.set_shader_parameter("t_col", tex("cloth_%s_col.jpg" % c[0]))
		m.set_shader_parameter("t_nrm", tex("cloth_%s_nrm.jpg" % c[0]))
		m.set_shader_parameter("t_cloud", tex("cloud.jpg"))
		m.set_shader_parameter("mean", Vector3(c[1].r, c[1].g, c[1].b))
		m.set_shader_parameter("tint", c[2])
		m.set_shader_parameter("tiles", c[3])
		m.set_shader_parameter("bump", c[4])
		m.set_shader_parameter("fade", c[5])
		m.set_shader_parameter("mud", c[6])
		m.set_shader_parameter("rough", 0.6 if c[0] == "leather" else 0.95)
		m.set_shader_parameter("sheen", 0.0 if c[0] == "leather" else 0.25)
		_made[key] = m
	return _made[key]


static func _plain(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m
