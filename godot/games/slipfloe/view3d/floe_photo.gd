class_name FloePhoto
extends RefCounted
## Slipfloe's photographic materials: ice and snow, which share one map of the blocks and one sun (shaders/lake.gdshaderinc), the
## otter's fur, the crabs' shell, and what is scanned round the lake.

const T := "res://games/slipfloe/art/textures/"
const M := "res://games/slipfloe/art/models/"
const SH := "res://games/slipfloe/shaders/"
const KINDS := {
	"pine_handle": {"scan": "pine", "mean": Color(0.408, 0.223, 0.028), "tint": Color(0.50, 0.34, 0.19), "contrast": 1.0, "saturation": 0.6, "scale": 1.6, "rough_lo": 0.45, "rough_hi": 0.75, "bump": 0.6, "edge": 0.0, "dirt": 0.7, "contact": 0.3},
	"iron_blade": {"scan": "iron", "mean": Color(0.362, 0.362, 0.37), "metallic": 1.0, "scale": 1.2, "tint": Color(1.2, 1.2, 1.22), "contrast": 1.0, "rough_lo": 0.25, "rough_hi": 0.5, "bump": 0.4, "edge": 0.0, "dirt": 0.5},
	"iron_tool": {"scan": "iron", "mean": Color(0.362, 0.362, 0.37), "metallic": 0.8, "scale": 1.5, "tint": Color(0.30, 0.25, 0.22), "contrast": 1.2, "rough_lo": 0.45, "rough_hi": 0.75, "bump": 0.8, "edge": 0.0, "dirt": 0.6},
}
const SHELLS := 12
## how dull or bright each scan is taken
const TINTS := {"scan_barrel": Color(0.85, 0.80, 0.76), "scan_stump": Color(0.62, 0.60, 0.60)}

## how much snow lies on each
const SNOWED := {"scan_stump": 1.0, "scan_barrel": 0.72, "scan_crate": 0.55, "scan_sled_0": 0.62, "scan_sled_1": 0.6, "scan_lifebuoy": 0.5, "scan_lamp_0": 0.2, "scan_lamp2_0": 0.2, "scan_lamp2_1": 0.2}

static var _photo: Photo
static var _cache := {}


static func photo() -> Photo:
	if _photo == null:
		_photo = Photo.new(T, KINDS)
		_photo.many = true
	return _photo


static func tex(name: String) -> Texture2D:
	return load(T + name)


static func shader(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + name + ".gdshader")
	m.set_shader_parameter("t_env", tex("lake.hdr"))
	m.set_shader_parameter("t_detail", tex("clouds.png"))
	m.set_shader_parameter("t_ice", tex("ice_col.jpg"))
	if name == "ice":
		m.set_shader_parameter("t_crab", tex("crab_in_ice.png"))
	elif name in ["lake", "snow"]:
		m.set_shader_parameter("t_snow_nrm", tex("snow_nrm.jpg"))
		m.set_shader_parameter("t_worn_nrm", tex("snow_worn_nrm.jpg"))
	return m


static func mesh_of(name: String) -> Mesh:
	var n: Node3D = (load(M + name + ".glb") as PackedScene).instantiate()
	var mesh: Mesh = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	n.free()
	return mesh


static func scene(name: String) -> Node3D:
	var n: Node3D = (load(M + name + ".glb") as PackedScene).instantiate()
	dress(n)
	return n


static func dress(root: Node, _id := "") -> void:
	photo().dress(root, "")
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			var id := src.resource_name
			if id.begins_with("scan_"):
				mi.set_surface_override_material(i, scan(id))
			elif id == "otter_fur_vc":
				mi.set_surface_override_material(i, fur(0.017, 21.0, 0.13))
			elif id == "skin_vc":
				if not _cache.has(id):
					var bare := StandardMaterial3D.new()
					bare.albedo_color = Color(0.19, 0.15, 0.13)
					bare.roughness = 0.5
					_cache[id] = bare
				mi.set_surface_override_material(i, _cache[id])
			elif id in ["eye_vc", "nose_vc"]:
				if not _cache.has(id):
					var m := StandardMaterial3D.new()
					m.vertex_color_use_as_albedo = true
					m.albedo_color = Color(0.45, 0.42, 0.40) if id == "eye_vc" else Color(0.5, 0.5, 0.52)
					m.roughness = 0.10 if id == "eye_vc" else 0.6
					m.metallic_specular = 0.35 if id == "eye_vc" else 0.3
					_cache[id] = m
				mi.set_surface_override_material(i, _cache[id])
			elif id == "crab_shell":
				mi.set_surface_override_material(i, crab())
			elif id == "ice":                                # alone, in the menu
				if not _cache.has("alone"):
					_cache["alone"] = shader("ice")
				mi.set_surface_override_material(i, _cache["alone"])
				mi.set_instance_shader_parameter("seed", 0.37)
				mi.set_instance_shader_parameter("kind", 1.0)
			elif id == "snow":
				if not _cache.has("alone_snow"):
					_cache["alone_snow"] = shader("snow")
				mi.set_surface_override_material(i, _cache["alone_snow"])


## Fur over the skinned otter: shells drawn as next passes, so they follow its skeleton. length in the model's metres.
static func fur(length: float, density: float, leg_top: float) -> Material:
	if _cache.has("fur"):
		return _cache["fur"]
	var next: ShaderMaterial = null
	var n := 8 if Look.compat() else SHELLS
	for i in range(n, -1, -1):
		var m := ShaderMaterial.new()
		m.shader = load(SH + "fur.gdshader")
		m.set_shader_parameter("shell", float(i) / n)
		m.set_shader_parameter("len", length)
		m.set_shader_parameter("density", density)
		m.set_shader_parameter("leg_top", leg_top)
		m.set_shader_parameter("clump", 0.8)
		m.set_shader_parameter("root", 0.6)
		m.set_shader_parameter("blush", 0.0)
		m.set_shader_parameter("t_strand", tex("strands.png"))
		m.next_pass = next
		next = m
	_cache["fur"] = next
	return next


## The light all round, to every shell of the coat.
static func fur_fill(fill: Vector3) -> void:
	var m: ShaderMaterial = _cache.get("fur")
	while m:
		m.set_shader_parameter("fill", fill)
		m = m.next_pass


## In play the crabs are redder than life, with a light of their own: 1 in play, 0 in close-ups.
static func crab_glow(k: float) -> void:
	var m := crab()
	m.albedo_color = Color.WHITE.lerp(Color(1.0, 0.50, 0.40), k)
	m.emission_energy_multiplier = 0.55 * k


static func crab() -> StandardMaterial3D:
	if not _cache.has("crab"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex("crab_col.jpg")
		m.normal_enabled = true
		m.normal_texture = tex("crab_nrm.jpg")
		m.normal_scale = 0.45
		m.clearcoat_enabled = true
		m.clearcoat = 0.5
		m.clearcoat_roughness = 0.18
		m.roughness = 0.42
		m.metallic_specular = 0.5
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission = Color(1.0, 0.24, 0.10)
		m.emission_energy_multiplier = 0.0
		_cache["crab"] = m
	return _cache["crab"]


static func scan(id: String) -> Material:
	if _cache.has(id):
		return _cache[id]
	var m := StandardMaterial3D.new()
	_cache[id] = m
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if not ResourceLoader.exists(T + id + "_col.jpg"):       # the glass of a lamp
		m.albedo_color = Color(0.9, 0.85, 0.75, 0.22)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.06
		m.emission_enabled = true
		m.emission = Color(1.0, 0.55, 0.2)
		m.emission_energy_multiplier = 1.2
		return m
	var s := ShaderMaterial.new()
	_cache[id] = s
	s.shader = load(SH + "scan.gdshader")
	for k in ["col", "nrm", "arm"]:
		if ResourceLoader.exists(T + id + "_" + k + ".jpg"):
			s.set_shader_parameter("t_" + k, tex(id + "_" + k + ".jpg"))
	s.set_shader_parameter("t_detail", tex("clouds.png"))
	s.set_shader_parameter("tint", TINTS.get(id, Color.WHITE))
	s.set_shader_parameter("snow", SNOWED.get(id, 0.55))
	return s


static func spruce(kind: String) -> Mesh:
	var key := "spruce_" + kind
	if not _cache.has(key):
		var mesh: Mesh = mesh_of(key).duplicate()
		for i in mesh.get_surface_count():
			var bark: bool = mesh.surface_get_material(i).resource_name.contains("trunk")
			var m := ShaderMaterial.new()
			m.shader = load(SH + "spruce.gdshader")
			m.set_shader_parameter("t_col", tex("bark_col.jpg" if bark else "boughs_col.webp"))
			m.set_shader_parameter("t_nrm", tex("detail.jpg" if bark else "boughs_nrm.jpg"))
			m.set_shader_parameter("far_cut", 900.0)
			m.set_shader_parameter("bark", bark)
			mesh.surface_set_material(i, m)
		_cache[key] = mesh
	return _cache[key]
