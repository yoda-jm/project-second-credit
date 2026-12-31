class_name NovaLook
extends RefCounted
## Nova Wardens' materials: machined metal and light, all from its own shaders (shaders/nova.gdshaderinc holds the light over the
## arena that they share).

const SH := "res://games/novawardens/shaders/"
const DETAIL := "res://games/novawardens/art/textures/detail.jpg"
const METALS := {"hull_dark": [Vector3(0.10, 0.115, 0.155), 0.40], "hull_light": [Vector3(0.40, 0.44, 0.52), 0.28], "hull": [Vector3(0.30, 0.33, 0.40), 0.30],
	"hull_plate": [Vector3(0.62, 0.66, 0.74), 0.22]}
const LIGHTS := {"glow_c": Vector3(0.10, 1.0, 0.55), "glow_w": Vector3(0.75, 0.90, 1.0), "glow_r": Vector3(1.0, 0.05, 0.05), "glow_o": Vector3(1.0, 0.36, 0.04), "glow_y": Vector3(1.0, 0.80, 0.12),
	"glow_m": Vector3(1.0, 0.10, 0.06), "glow_a": Vector3(1, 1, 1), "glow_b": Vector3(1, 1, 1)}
## what burns in each kind of invader (linear)
const HEARTS := {"squid": Vector3(1.0, 0.07, 0.62), "crab": Vector3(0.04, 0.62, 1.0), "octopus": Vector3(0.30, 1.0, 0.06)}

## the light of each of the five rows, from the top: cool colours, for the bombs are warm
const ROWS := [Vector3(1.0, 0.05, 0.50), Vector3(0.50, 0.14, 1.0), Vector3(0.05, 0.30, 1.0), Vector3(0.02, 0.78, 0.95), Vector3(0.22, 1.0, 0.08)]

static var _cache := {}
static var glows: Array[ShaderMaterial] = []


static func shader(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + name + ".gdshader")
	m.set_shader_parameter("t_detail", load(DETAIL))
	return m


## The material of a name in the models. many: drawn many times, each with its own heart.
static func of(id: String, many := false, dim := 0.0) -> ShaderMaterial:
	var key := [id, many, dim]
	if _cache.has(key):
		return _cache[key]
	var m: ShaderMaterial
	if METALS.has(id):
		m = shader("hull")
		m.set_shader_parameter("metal", METALS[id][0])
		m.set_shader_parameter("rough", METALS[id][1])
		m.set_shader_parameter("dim", dim)
	else:
		m = shader("light")
		m.set_shader_parameter("col", LIGHTS.get(id, HEARTS["crab"]))
		m.set_shader_parameter("power", (0.32 if id == "glow_dim" else 2.6) * (1.0 - dim * 0.4))
		m.set_shader_parameter("neon", {"glow_a": 1.0, "glow_b": 2.0}.get(id, 0.0))
	m.set_shader_parameter("many", 1.0 if many else 0.0)
	_cache[key] = m
	_cache[key] = m
	return m


static func glow(kind: int, col: Vector3, power: float) -> ShaderMaterial:
	var m := shader("glow")
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("power", power)
	return m


## Every material made so far, for what they all must know (the wave's colours, the lamps).
static func all() -> Array:
	return _cache.values()


## A model's mesh by its node's name, its surfaces dressed.
static func mesh(model: String, node: String, many := false) -> Mesh:
	var key := ["mesh", model, node, many]
	if _cache.has(key):
		return _cache[key]
	var s: Node = (load("res://games/novawardens/art/models/" + model + ".glb") as PackedScene).instantiate()
	var mi := s.find_child(node, true, false) as MeshInstance3D
	var m: Mesh = mi.mesh.duplicate()
	for i in m.get_surface_count():
		var src := mi.mesh.surface_get_material(i)
		m.surface_set_material(i, of(src.resource_name if src else "hull", many))
	m.set_meta("at", mi.position)
	s.free()
	_cache[key] = m
	_cache[key] = m
	return m


## Gives a model its materials by their names: in the game and in the menu.
static func dress(root: Node, name := "", _tint := Color(0, 0, 0, 0), dim := 0.0) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var id := src.resource_name if src else "hull"
			var m := of(id, false, dim)
			if id in ["glow_k", "glow_dim"] and HEARTS.has(name):
				m = m.duplicate()
				m.set_shader_parameter("col", HEARTS[name])
			mi.set_surface_override_material(i, m)
