class_name BioLook
extends RefCounted
## Biosurge's materials: machined metal and light, all from its own shaders (shaders/bio.gdshaderinc holds the light they share).

const SH := "res://games/biosurge/shaders/"
const METALS := {"hull_dark": [Vector3(0.10, 0.115, 0.155), 0.40], "hull_light": [Vector3(0.40, 0.44, 0.52), 0.28], "hull": [Vector3(0.28, 0.31, 0.38), 0.30],
	"hull_plate": [Vector3(0.62, 0.66, 0.74), 0.22], "hull_gold": [Vector3(0.95, 0.60, 0.16), 0.25]}
const LIGHTS := {"glow_c": Vector3(0.06, 0.80, 1.0), "glow_w": Vector3(0.80, 0.95, 1.0), "glow_g": Vector3(1.0, 0.62, 0.10)}
const NEON := {"glow_a": 1.0, "glow_b": 2.0, "glow_k": 3.0, "glow_o": 4.0}

const TAME := ["ship", "pod_side", "pod_rear", "drone", "credit", "power_gun", "power_speed", "power_shield", "power_life", "core"]

static var _cache := {}


static func shader(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + name + ".gdshader")
	m.set_shader_parameter("t_detail", load("res://games/biosurge/art/textures/detail.jpg"))
	return m


## The material of a name in the models. many: drawn many times, each with its own colour. own: not shared with others.
static func of(id: String, many := false, own := "", wild := false) -> ShaderMaterial:
	var key := [id, many, own, wild]
	if _cache.has(key):
		return _cache[key]
	var m: ShaderMaterial
	if METALS.has(id):
		m = shader("hull")
		m.set_shader_parameter("metal", METALS[id][0])
		m.set_shader_parameter("rough", METALS[id][1])
		m.set_shader_parameter("many", 1.0 if many else 0.0)
		m.set_shader_parameter("wild", 1.0 if wild else 0.0)
		if wild:
			m.set_shader_parameter("metal", METALS[id][0] * 0.55)
	else:
		m = shader("light")
		m.set_shader_parameter("col", LIGHTS.get(id, Vector3.ONE))
		m.set_shader_parameter("neon", NEON.get(id, 0.0))
	_cache[key] = m
	return m


static func glow(kind: int, col: Vector3, power: float) -> ShaderMaterial:
	var m := shader("glow")
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("power", power)
	return m


static func all() -> Array:
	return _cache.values()


## The materials made for this owner alone.
static func owned(own: String) -> Array:
	return _cache.keys().filter(func(k): return k[2] == own).map(func(k): return _cache[k])


static func mesh(model: String, node: String, many := false) -> Mesh:
	var s: Node = (load("res://games/biosurge/art/models/" + model + ".glb") as PackedScene).instantiate()
	var mi := s.find_child(node, true, false) as MeshInstance3D
	var m: Mesh = mi.mesh.duplicate()
	for i in m.get_surface_count():
		m.surface_set_material(i, of(mi.mesh.surface_get_material(i).resource_name, many))
	s.free()
	return m


## Gives a model its materials by their names: in the game and in the menu.
static func dress(root: Node, name := "ship", _tint := Color(0, 0, 0, 0)) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, of(src.resource_name if src else "hull", false, name if name.begins_with("boss") else "", name not in TAME))
