class_name PrismLook
extends RefCounted
## Prism Breaker's materials: metal, light and crystal, all from its own shaders, which share one map of the bricks and the
## balls' light (shaders/arena.gdshaderinc).

const SH := "res://games/prism/shaders/"
const T := "res://games/prism/art/textures/"
## what each crystal lets by, and the colour it glows in (linear); the hard one and the two metals last
const TINTS := {"a": Vector3(1.0, 0.035, 0.07), "b": Vector3(1.0, 0.26, 0.015), "c": Vector3(1.0, 0.70, 0.03), "d": Vector3(0.04, 0.90, 0.22), "e": Vector3(0.03, 0.30, 1.0),
	"f": Vector3(0.46, 0.06, 1.0), "H": Vector3(0.62, 0.90, 1.0), "S": Vector3(0.42, 0.46, 0.54), "G": Vector3(0.90, 0.55, 0.14)}
const METALS := {"hull_dark": [Vector3(0.085, 0.10, 0.14), 0.40], "hull_light": [Vector3(0.36, 0.40, 0.48), 0.28], "hull": [Vector3(0.40, 0.44, 0.52), 0.30], "hull_plate": [Vector3(0.60, 0.64, 0.72), 0.22]}
const LIGHTS := {"glow_a": Vector3(0.05, 0.55, 1.0), "glow_b": Vector3(1.0, 0.08, 0.55), "glow_w": Vector3(0.75, 0.90, 1.0), "glow_r": Vector3(1.0, 0.05, 0.05), "glow_o": Vector3(1.0, 0.36, 0.04),
	"glow_v": Vector3(0.55, 0.12, 1.0), "glow_seam": Vector3(0.6, 0.8, 1.0), "cell": Vector3(1.0, 1.0, 1.0)}

static var _cache := {}


static func shader(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + name + ".gdshader")
	m.set_shader_parameter("t_detail", load(T + "detail.jpg"))
	return m


static func metal(name: String, tint := Vector3.ONE) -> ShaderMaterial:
	var key := [name, tint]
	if not _cache.has(key):
		var m := shader("hull")
		m.set_shader_parameter("metal", METALS[name][0] * tint)
		m.set_shader_parameter("rough", METALS[name][1])
		_cache[key] = m
	return _cache[key]


static func light(name: String, power := 2.2) -> ShaderMaterial:
	if not _cache.has(name):
		var m := shader("light")
		m.set_shader_parameter("col", LIGHTS[name])
		m.set_shader_parameter("power", power)
		_cache[name] = m
	return _cache[name]


static func crystal(kind: String) -> ShaderMaterial:
	var key := "crystal_" + kind
	if not _cache.has(key):
		var m := shader("crystal")
		m.set_shader_parameter("tint", TINTS[kind])
		m.set_shader_parameter("hard", 1.0 if kind == "H" else 0.0)
		_cache[key] = m
	return _cache[key]


static func plasma() -> ShaderMaterial:
	if not _cache.has("plasma"):
		_cache["plasma"] = shader("plasma")
	return _cache["plasma"]


## Every material that knows the map, the balls and the wall's colours.
static func shared() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for k in _cache:
		var m: ShaderMaterial = _cache[k]
		if m.shader.resource_path.get_file() in ["hull.gdshader", "crystal.gdshader"]:
			out.append(m)
	return out


## Gives a model its materials by their names. alone: away from the arena, in the menu.
static func dress(root: Node, _name := "", _tint := Color(0, 0, 0, 0), alone := true) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var id := src.resource_name if src else ""
			if METALS.has(id):
				mi.set_surface_override_material(i, metal(id))
			elif LIGHTS.has(id):
				mi.set_surface_override_material(i, light(id))
			elif id == "plasma":
				mi.set_surface_override_material(i, plasma())
			elif id == "brick_glass":
				mi.set_surface_override_material(i, crystal("e"))
		if alone:
			mi.set_instance_shader_parameter("alone", 1.0)
