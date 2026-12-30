class_name InkLook
extends RefCounted
## Inkstorm's materials: metal, light and ink, all from its own shaders, which share what stands on the board
## (shaders/ink.gdshaderinc).

const SH := "res://games/inkstorm/shaders/"
const METALS := {"hull_dark": [Vector3(0.10, 0.115, 0.155), 0.40], "hull_light": [Vector3(0.40, 0.44, 0.52), 0.28], "hull": [Vector3(0.30, 0.33, 0.40), 0.30],
	"hull_plate": [Vector3(0.62, 0.66, 0.74), 0.22]}
const LIGHTS := {"glow_w": Vector3(0.85, 0.94, 1.0), "glow_s": Vector3(1.0, 0.22, 0.03), "glow_p": Vector3(1.0, 0.62, 0.18), "glow_a": Vector3(1, 1, 1), "glow_b": Vector3(1, 1, 1)}

static var _cache := {}


static func shader(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + name + ".gdshader")
	m.set_shader_parameter("t_detail", load("res://games/inkstorm/art/textures/detail.jpg"))
	return m


static func of(id: String) -> ShaderMaterial:
	if _cache.has(id):
		return _cache[id]
	var m: ShaderMaterial
	if METALS.has(id):
		m = shader("hull")
		m.set_shader_parameter("metal", METALS[id][0])
		m.set_shader_parameter("rough", METALS[id][1])
	else:
		m = shader("light")
		m.set_shader_parameter("col", LIGHTS.get(id, Vector3.ONE))
		m.set_shader_parameter("neon", {"glow_a": 1.0, "glow_b": 2.0}.get(id, 0.0))
	_cache[id] = m
	return m


static func all() -> Array:
	return _cache.values()


## Gives a model its materials by their names: in the game and in the menu.
static func dress(root: Node, _name := "", _tint := Color(0, 0, 0, 0)) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, of(src.resource_name if src else "hull"))
