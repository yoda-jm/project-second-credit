class_name Photo
extends RefCounted
## Photographed materials for a game (core/art/shaders/photo_surface.gdshader): tiling CC0 scans in the game's own
## textures folder (<scan>_col/_nrm/_rgh.jpg, detail.jpg, paint_chip.jpg) worn by each model's baked mask
## (mask_<model>.jpg, tools/blender/photoreal.py). A game makes one with its kinds and dresses its models with it.
##   kinds: {kind: {"scan": name, "mean": Color, any uniform of the shader...}}; "chip": true for flaking paint
##   names: {material name in the .glb: kind}; else the first kind whose name the material's name contains

const SURFACE := preload("res://core/art/shaders/photo_surface.gdshader")

var _dir: String
var _kinds: Dictionary
var _names: Dictionary
var _cache := {}
## A game with hundreds of pieces: the Compatibility renderer has room for the instance uniforms of 256 only, so there
## each piece varies by its place instead. Set it before the first material.
var many := false
static var _plain: Shader


func _init(dir: String, kinds: Dictionary, names := {}) -> void:
	_dir = dir
	_kinds = kinds
	_names = names


func kind_of(mat_name: String) -> String:
	if _names.has(mat_name):
		return _names[mat_name]
	if mat_name.contains("glow") or mat_name.contains("glass"):
		return ""
	for k in _kinds:
		if mat_name.contains(k):
			return k
	return ""


## The material of a kind worn by a model's mask ("" for none); made once.
func material(kind: String, mask := "") -> ShaderMaterial:
	var key := kind + "|" + mask
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	_cache[key] = m
	m.shader = SURFACE
	if many and Look.compat():
		if _plain == null:
			_plain = Shader.new()
			_plain.code = SURFACE.code.replace("instance uniform", "uniform")
		m.shader = _plain
		m.set_shader_parameter("by_place", true)
	var d: Dictionary = _kinds[kind]
	for k in d:
		if k not in ["scan", "chip"]:
			m.set_shader_parameter(k, d[k])
	var scan: String = d.get("scan", "")
	if scan != "":
		m.set_shader_parameter("t_col", load(_dir + scan + "_col.jpg"))
		m.set_shader_parameter("t_nrm", load(_dir + scan + "_nrm.jpg"))
		m.set_shader_parameter("t_rgh", load(_dir + scan + "_rgh.jpg"))
	else:
		m.set_shader_parameter("has_scan", false)
		m.set_shader_parameter("bump", 0.0)
	if d.get("relief", false):
		m.set_shader_parameter("t_height", load(_dir + scan + "_height.jpg"))
	if d.get("chip", false):
		m.set_shader_parameter("has_chip", true)
		m.set_shader_parameter("t_chip", load(_dir + "paint_chip.jpg"))
	m.set_shader_parameter("t_detail", load(_dir + "detail.jpg"))
	var mp := _dir + "mask_" + mask + ".jpg"
	if mask != "" and ResourceLoader.exists(mp):
		m.set_shader_parameter("has_mask", true)
		m.set_shader_parameter("t_mask", load(mp))
	return m


## Dresses a model: every surface whose material has a kind; the others keep their own.
func dress(root: Node, mask := "") -> void:
	var list := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		list.append(root)
	for n in list:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var kind := kind_of(src.resource_name) if src else ""
			if kind != "":
				mi.set_surface_override_material(i, material(kind, mask))


## Moves the scans on one piece, so that twins differ.
static func seed_of(root: Node, value: float) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).set_instance_shader_parameter("seed", value)


## Fine edges crawl under multisampling: resolve them over time instead (Forward+ only). Returns what to give back to
## restore_view() when the game leaves.
static func smooth_view(v: Viewport) -> Array:
	if Look.compat():
		return []
	var was := [v.use_taa, v.msaa_3d, v.screen_space_aa]
	v.use_taa = true
	v.msaa_3d = Viewport.MSAA_DISABLED
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	return was


static func restore_view(v: Viewport, was: Array) -> void:
	if not was.is_empty():
		v.use_taa = was[0]
		v.msaa_3d = was[1]
		v.screen_space_aa = was[2]


## The photographed surroundings that light the scene and show in what shines, with the tone curve that suits them.
static func environment(hdr: String, energy: float, ambient: float, turn := 0.0) -> Environment:
	var env := Environment.new()
	var pan := PanoramaSkyMaterial.new()
	pan.panorama = load(hdr)
	pan.energy_multiplier = energy
	var sky := Sky.new()
	sky.sky_material = pan
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.sky_rotation = Vector3(0, deg_to_rad(turn), 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = ambient
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_white = 6.0
	env.ssao_enabled = not Look.compat()
	env.ssao_radius = 0.35
	env.ssao_intensity = 2.6
	return env
