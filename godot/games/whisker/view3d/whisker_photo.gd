class_name WhiskerPhoto
extends RefCounted
## Whisker Alley's photographic materials: the scanned furniture (materials named scan_<picture> by
## tools/blender/whisker_scans.py), our own models in scanned wood, brass, velvet and cloth (core/art/photo.gd), and fur.

const T := "res://games/whisker/art/textures/"
const M := "res://games/whisker/art/models/"
const SH := "res://games/whisker/shaders/"
const SHELLS := 14

const _WOOD := {"scan": "wood", "mean": Color(0.433, 0.202, 0.069), "scale": 0.6, "tint": Color(0.5, 0.42, 0.4), "saturation": 0.8, "rough_lo": 0.25, "rough_hi": 0.6, "edge": 0.0, "dirt": 0.0,
	"coat": 0.35, "coat_rough": 0.2}
const _PAINT := {"scan": "plaster", "mean": Color(0.561, 0.534, 0.486), "scale": 0.35, "contrast": 0.22, "tint": Color(1.35, 1.32, 1.22), "saturation": 0.5, "rough_lo": 0.32, "rough_hi": 0.5, "bump": 0.1,
	"edge": 0.0, "dirt": 0.0}
const _CLOTH := {"scan": "linen", "mean": Color(0.573, 0.669, 0.809), "scale": 2.2, "saturation": 0.0, "contrast": 1.2, "rough_lo": 0.85, "rough_hi": 1.0, "bump": 1.0, "edge": 0.0, "dirt": 0.0, "specular": 0.15}
const _BRASS := {"scan": "iron", "mean": Color(0.362, 0.362, 0.37), "metallic": 1.0, "scale": 1.6, "tint": Color(1.9, 1.35, 0.68), "contrast": 0.8, "rough_lo": 0.2, "rough_hi": 0.5, "bump": 0.3, "edge": 0.0,
	"dirt": 0.0, "tarnish": 0.35, "tarnish_col": Color(0.42, 0.3, 0.17)}

static var _photo: Photo
static var _cache := {}


static func _kind(base: Dictionary, over: Dictionary) -> Dictionary:
	var d := base.duplicate()
	d.merge(over, true)
	return d


static func photo() -> Photo:
	if _photo:
		return _photo
	var brick := {"scan": "brick", "world": true, "mean": Color(0.433, 0.351, 0.322), "scale": 0.36, "tint": Color(0.78, 0.68, 0.64), "contrast": 1.25, "rough_lo": 0.6, "rough_hi": 1.0, "bump": 1.5,
		"edge": 0.0, "dirt": 0.0, "stain": 0.9, "stain_col": Color(0.2, 0.2, 0.18), "specular": 0.3}
	var kinds := {
		"wood": _WOOD,
		"dark": _kind(_WOOD, {"tint": Color(0.3, 0.25, 0.24)}),
		"paint": _PAINT,
		"ceiling": _kind(_PAINT, {"tint": Color(1.15, 1.08, 0.95), "rough_lo": 0.8, "rough_hi": 1.0}),
		"stone": _kind(_PAINT, {"world": true, "tint": Color(1.5, 1.42, 1.3), "contrast": 1.8, "bump": 1.2, "rough_lo": 0.7, "rough_hi": 1.0, "stain": 0.8, "stain_col": Color(0.2, 0.2, 0.17), "scale": 0.4}),
		"brass": _BRASS,
		"iron": _kind(_BRASS, {"metallic": 0.7, "tint": Color(0.42, 0.43, 0.45), "rough_lo": 0.35, "rough_hi": 0.75, "bump": 0.8, "tarnish_col": Color(0.4, 0.22, 0.12), "tarnish": 0.6}),
		"brick": brick,
		"brick_far": _kind(brick, {"tint": Color(0.5, 0.45, 0.45)}),
		"cobble": {"scan": "cobble", "world": true, "level": true, "mean": Color(0.586, 0.561, 0.518), "scale": 0.36, "tint": Color(0.5, 0.49, 0.5), "contrast": 1.3, "rough_lo": 0.25, "rough_hi": 0.85,
			"bump": 1.5, "edge": 0.0, "dirt": 0.0, "damp": 0.9, "specular": 0.5},
		"boards": {"scan": "boards", "world": true, "mean": Color(0.317, 0.267, 0.233), "scale": 0.4, "tint": Color(1.05, 0.92, 0.8), "contrast": 1.4, "rough_lo": 0.6, "rough_hi": 1.0, "bump": 1.5,
			"edge": 0.0, "dirt": 0.0, "stain": 0.7, "stain_col": Color(0.24, 0.26, 0.19), "specular": 0.25},
		"parquet": {"scan": "parquet", "world": true, "level": true, "mean": Color(0.58, 0.442, 0.305), "scale": 0.3, "tint": Color(0.62, 0.5, 0.42), "contrast": 1.3, "rough_lo": 0.22, "rough_hi": 0.6,
			"bump": 0.8, "edge": 0.0, "dirt": 0.0, "scratches": 0.5, "fingers": 0.3, "coat": 0.3, "coat_rough": 0.25},
		"shutter": {"scan": "shutter", "mean": Color(0.473, 0.291, 0.15), "scale": 0.8, "saturation": 0.0, "tint": Color(0.5, 0.95, 0.72), "contrast": 1.5, "rough_lo": 0.5, "rough_hi": 0.9, "bump": 1.3,
			"edge": 0.0, "dirt": 0.0, "chip": true, "chip_flat": 0.5},
		"rope": _kind(_CLOTH, {"tint": Color(1.0, 0.9, 0.72), "scale": 5.0}),
		"shirt": _kind(_CLOTH, {"tint": Color(0.72, 0.27, 0.25), "bump": 1.6}),
		"towel": _kind(_CLOTH, {"scan": "terry", "mean": Color(0.023, 0.285, 0.59), "tint": Color(2.5, 2.4, 2.2), "scale": 3.0, "bump": 1.6}),
		"dress": _kind(_CLOTH, {"tint": Color(0.85, 0.85, 0.9), "bump": 1.6}),
		"socks": _kind(_CLOTH, {"tint": Color(0.42, 0.6, 0.95), "scale": 4.0}),
		"band": _kind(_CLOTH, {"tint": Color(0.75, 0.16, 0.14), "scale": 4.0}),
		"cord": _kind(_BRASS, {"scale": 9.0, "bump": 1.5, "tint": Color(1.5, 1.05, 0.5), "rough_lo": 0.4, "rough_hi": 0.7}),
		"shade": _kind(_CLOTH, {"tint": Color(1.35, 1.15, 0.85)}),
	}
	var names := {"wood": "boards", "wood_dark": "dark", "brass": "brass", "cage_gold": "brass", "tassel": "brass", "window_paint": "paint", "window_frame": "paint", "flower_box": "dark", "shutter": "shutter",
		"cloth_shirt": "shirt", "collar": "dress", "cloth_towel": "towel", "towel_stripe": "band", "heart_cord": "cord", "cloth_dress": "dress", "cloth_socks": "socks", "sock_band": "band", "peg": "boards"}
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":   # eight lamps an object: the big wall misses most of its own
		kinds["brick"] = _kind(brick, {"tint": Color(2.3, 1.75, 1.5)})
	for k in kinds:   # nothing here varies piece by piece
		kinds[k] = _kind(kinds[k], {"by_place": false})
	_photo = Photo.new(T, kinds, names)
	_photo.many = true   # over 256 pieces: past that the Compatibility renderer draws them black
	return _photo


static func material(kind: String) -> ShaderMaterial:
	return photo().material(kind)


## Curtain velvet in a colour: the scan's pile and folds of shade, with velvet's bright rim.
static func velvet(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var lift := 2.2 if Look.compat() else 1.3   # no sheen there: the pile would drink all the light
	m.albedo_color = Color(col.r * lift, col.g * lift, col.b * lift)
	m.albedo_texture = _grey("velvet")
	m.normal_enabled = true
	m.normal_texture = load(T + "velvet_nrm.jpg")
	m.normal_scale = 1.2
	m.roughness = 0.95
	m.metallic_specular = 0.15
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 1.4
	m.rim_enabled = true
	m.rim = 0.5
	m.rim_tint = 0.75
	return m


## A scan's light and dark without its colour, about 1.
static func _grey(scan: String) -> Texture2D:
	var key := "grey " + scan
	if not _cache.has(key):
		var im := (load(T + scan + "_col.jpg") as Texture2D).get_image()
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_L8)
		im.adjust_bcs(1.0, 1.4, 1.0)
		im.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(im)
	return _cache[key]


static func paper(col: Color, along_z: bool, ceil_y: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + "paper.gdshader")
	m.set_shader_parameter("base", col)
	m.set_shader_parameter("ink", col.darkened(0.42))
	m.set_shader_parameter("t_fig", load(T + "damask_fig.jpg"))
	m.set_shader_parameter("t_nrm", load(T + "plaster_nrm.jpg"))
	m.set_shader_parameter("t_rgh", load(T + "plaster_rgh.jpg"))
	m.set_shader_parameter("t_cloud", load(T + "cloud.jpg"))
	m.set_shader_parameter("along_z", along_z)
	m.set_shader_parameter("ceiling", ceil_y)
	return m


static func rug(field: Color, border: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + "rug_woven.gdshader")
	m.set_shader_parameter("field", field)
	m.set_shader_parameter("border", border)
	m.set_shader_parameter("t_rug", load(T + "rug.png"))
	m.set_shader_parameter("t_nrm", load(T + "terry_nrm.jpg"))
	m.set_shader_parameter("t_cloud", load(T + "cloud.jpg"))
	return m


## The same thing in another colour (washing, books): its materials copied and tinted.
static func dye(n: Node3D, by: Color) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var name := src.resource_name if src else ""
			if not (name.begins_with("cloth_") or name == "shutter" or name.contains("cover")):
				continue
			var key := "dyed %s %s" % [name, by.to_html()]
			if not _cache.has(key):
				var d := mi.get_active_material(i).duplicate() as Material
				if d is ShaderMaterial:
					var t: Variant = (d as ShaderMaterial).get_shader_parameter("tint")
					var c0: Color = t if t is Color else (Color(t.x, t.y, t.z) if t is Vector3 else Color.WHITE)
					var c1 := Color(c0.r * by.r, c0.g * by.g, c0.b * by.b)
					(d as ShaderMaterial).set_shader_parameter("tint", Vector3(c1.r, c1.g, c1.b) if t is Vector3 else c1)
				elif d is BaseMaterial3D:
					var t := (d as BaseMaterial3D).albedo_color
					(d as BaseMaterial3D).albedo_color = Color(t.r * by.r * 1.2, t.g * by.g * 1.2, t.b * by.b * 1.2)
				_cache[key] = d
			mi.set_surface_override_material(i, _cache[key])


## A shader of the game's own, made once.
static func own(name: String) -> ShaderMaterial:
	var key := "own " + name
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(SH + name + ".gdshader")
		_cache[key] = m
	return _cache[key]


## Hard cheese: dense, a little see-through at the edges, oily, pitted all over.
static func cheese(part: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = {"cheese": Color(0.93, 0.76, 0.4), "cheese_hole": Color(0.86, 0.66, 0.3), "cheese_rind": Color(0.62, 0.34, 0.11)}[part]
	if part == "cheese_rind":
		m.albedo_texture = _grey("plaster")
	m.normal_enabled = true
	m.normal_texture = load(T + "plaster_nrm.jpg")
	m.normal_scale = 1.8 if part == "cheese_rind" else 0.6
	m.roughness = {"cheese": 0.5, "cheese_hole": 0.46, "cheese_rind": 0.62}[part]
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.8
	m.subsurf_scatter_enabled = part != "cheese_rind"
	m.subsurf_scatter_strength = 0.35
	m.metallic_specular = 0.4
	return m


## Another picture in the same frame: the scanned canvases, swapped, turned about and re-toned by `style` (0 .. 3).
static func repaint(frame: Node3D, style: int) -> void:
	for n in frame.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null or not src.resource_name.ends_with("_canvas"):
				continue
			var key := "canvas %s %d" % [src.resource_name, style]
			if not _cache.has(key):
				var m := _scan(src.resource_name).duplicate() as StandardMaterial3D
				if style % 2 == 1:
					m.uv1_scale = Vector3(-1, 1, 1)
					m.uv1_offset = Vector3(1, 0, 0)
				m.albedo_color = [Color(1.25, 1.2, 1.1), Color(1.35, 1.1, 0.85), Color(1.0, 1.15, 1.3), Color(1.12, 1.05, 0.85)][style]
				_cache[key] = m
			mi.set_surface_override_material(i, _cache[key])


## A scanned object's own pictures.
static func _scan(pic: String) -> StandardMaterial3D:
	if _cache.has(pic):
		return _cache[pic]
	var m := StandardMaterial3D.new()
	_cache[pic] = m
	var cut := ResourceLoader.exists(T + pic + "_col.png")
	var col := T + pic + ("_col.png" if cut else "_col.jpg")
	if ResourceLoader.exists(col):
		m.albedo_texture = load(col)
	if cut:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if ResourceLoader.exists(T + pic + "_nrm.jpg"):
		m.normal_enabled = true
		m.normal_texture = load(T + pic + "_nrm.jpg")
	if ResourceLoader.exists(T + pic + "_arm.jpg"):
		var arm: Texture2D = load(T + pic + "_arm.jpg")
		m.ao_enabled = true
		m.ao_texture = arm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.ao_light_affect = 0.5
		m.roughness = 1.0
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic = 1.0
		m.metallic_texture = arm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	for dark in ["classicconsole", "classicnightstand", "dining_chair", "ottoman"]:  # near-black scans: lift them off the shadows
		if pic.contains(dark):
			m.albedo_color = Color(2.1, 1.85, 1.6)
	if pic.contains("leaves"):
		m.backlight_enabled = true
		m.backlight = Color(0.25, 0.3, 0.1)
	elif pic.contains("bulb") or pic.contains("lamps_"):
		m.albedo_color = Color(1.0, 0.9, 0.72)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.74, 0.42)
		m.emission_energy_multiplier = 2.2
	elif pic.contains("glass"):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.86, 0.62, 0.35)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.7, 0.38)
		m.emission_energy_multiplier = 0.7
	return m


## Fur over a skinned body: shells drawn as next passes, so they follow its skeleton. length in the model's metres.
## coat: a picture of the coat (art/textures), its warm parts multiplied by dye and taken to white by bleach.
static func fur(length: float, density: float, leg_top := 0.17, clump := 0.7, root := 0.45, coat := "", dye_col := Color.WHITE, bleach := 0.0) -> Material:
	var key := "fur %f %f %s %f" % [length, density, coat, bleach]
	if _cache.has(key):
		return _cache[key]
	var next: ShaderMaterial = null
	var n := 8 if Look.compat() else SHELLS
	for i in range(n, -1, -1):
		var m := ShaderMaterial.new()
		m.shader = load(SH + "fur.gdshader")
		m.set_shader_parameter("shell", float(i) / n)
		m.set_shader_parameter("len", length)
		m.set_shader_parameter("density", density)
		m.set_shader_parameter("leg_top", leg_top)
		m.set_shader_parameter("clump", clump)
		m.set_shader_parameter("root", root)
		m.set_shader_parameter("t_strand", load(T + "strands.png"))
		if coat != "":
			m.set_shader_parameter("coated", 1.0)
			m.set_shader_parameter("t_coat", load(T + coat))
			m.set_shader_parameter("dye", Vector3(dye_col.r, dye_col.g, dye_col.b))
			m.set_shader_parameter("bleach", bleach)
		m.next_pass = next
		next = m
	_cache[key] = next
	return next


## The scanned and modelled small animals (tools/blender/whisker_menagerie.py): pet_<animal>[_fins|_eyes|_2].
static func pet(name: String) -> Material:
	if _cache.has(name):
		return _cache[name]
	var m: Material
	if name in ["pet_mouse_2", "pet_mouse_3"]:   # its eyes and its whiskers have no picture
		m = StandardMaterial3D.new()
		m.albedo_color = Color(0.012, 0.01, 0.01) if name == "pet_mouse_2" else Color(0.75, 0.72, 0.68)
		m.roughness = 0.12 if name == "pet_mouse_2" else 0.6
	else:
		m = ShaderMaterial.new()
		m.shader = load(SH + ("pet_fin.gdshader" if name.ends_with("_fins") else "pet.gdshader"))
		m.render_priority = 2 if name.ends_with("_fins") else 0
		var animal := name.split("_")[1]
		var pic := T + (name if name == "pet_eel_2" else "pet_" + animal)
		m.set_shader_parameter("t_col", load(pic + ("_col.png" if animal == "ryukin" else "_col.jpg")))
		if animal in ["ryukin", "comet"]:
			m.set_shader_parameter("t_nrm", load(pic + "_nrm.jpg"))
			m.set_shader_parameter("swim", 0.1)
			m.set_shader_parameter("speed", 6.0 if animal == "ryukin" else 9.0)
			m.set_shader_parameter("rough", 0.05 if name.ends_with("_eyes") else 0.28)
			m.set_shader_parameter("sheen", 0.0 if name.ends_with("_eyes") else 0.8)
			m.set_shader_parameter("dye", Vector3(0.95, 0.72, 0.55))
		elif animal == "eel":
			m.set_shader_parameter("swim", 0.085)
			m.set_shader_parameter("waves", 8.0)
			m.set_shader_parameter("rough", 0.22)
			m.set_shader_parameter("dye", Vector3(1.5, 1.4, 1.2))
		elif animal == "castle":
			m.set_shader_parameter("rough", 0.85)
			m.set_shader_parameter("dye", Vector3(0.85, 0.95, 0.8))
		else:
			m.set_shader_parameter("rough", 0.75)
			m.set_shader_parameter("dye", Vector3(0.72, 0.92, 0.5) if animal == "parakeet" else Vector3(1.15, 1.0, 0.85))
	_cache[name] = m
	return m


static func dress(root: Node, id := "") -> void:
	photo().dress(root, "")
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			var name := src.resource_name
			if name.begins_with("scan_"):
				mi.set_surface_override_material(i, _scan(name))
			elif name.begins_with("pet_"):
				mi.set_surface_override_material(i, pet(name))
			elif name == "cat_fur_vc":
				mi.set_surface_override_material(i, fur(0.0085, 34.0, 0.14, 0.35, 0.8, "cat_coat.jpg", Color(1.45, 1.05, 0.66)))
			elif name == "lady_cat_fur_vc":
				mi.set_surface_override_material(i, fur(0.012, 32.0, 0.14, 0.35, 0.86, "cat_coat.jpg", Color.WHITE, 1.0))
			elif name == "dog_coat_vc":
				mi.set_surface_override_material(i, fur(0.0032, 26.0, 0.27, 0.1, 0.92, "dog_coat.jpg", Color(0.95, 0.76, 0.6)))
			elif name.begins_with("cheese"):
				mi.set_surface_override_material(i, cheese(name))
			elif name == "fish_vc":
				mi.set_surface_override_material(i, own("fish"))
			elif name == "fin_vc":
				mi.set_surface_override_material(i, own("fin"))
			elif name == "heart_velvet":
				mi.set_surface_override_material(i, velvet(Color(0.62, 0.07, 0.16)))
			elif name in ["bow", "lady_collar"]:
				mi.set_surface_override_material(i, velvet(Color(0.6, 0.1, 0.22)))
			elif name == "weed_vc":
				var m := StandardMaterial3D.new()
				m.vertex_color_use_as_albedo = true
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.backlight_enabled = true
				m.backlight = Color(0.12, 0.22, 0.05)
				m.roughness = 0.4
				mi.set_surface_override_material(i, m)
			elif name == "dog_bowl":  # glazed earthenware
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(0.36, 0.07, 0.05)
				m.normal_enabled = true
				m.normal_texture = load(T + "plaster_nrm.jpg")
				m.normal_scale = 0.12
				m.uv1_triplanar = true
				m.roughness = 0.36
				mi.set_surface_override_material(i, m)
			elif name in ["fish_eye", "fish_gold"]:
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(0.01, 0.01, 0.01) if name == "fish_eye" else Color(0.95, 0.72, 0.36)
				m.roughness = 0.13
				mi.set_surface_override_material(i, m)
			elif name == "mouse_fur_vc":
				var f := fur(0.006, 14.0, 0.0, 0.4, 0.55)
				var layer := f as ShaderMaterial
				while layer:   # it faces another way than the cats
					layer.set_shader_parameter("back", Vector3(1.0, -0.2, 0.0))
					layer = layer.next_pass as ShaderMaterial
				mi.set_surface_override_material(i, f)
			elif name in ["bird_vc", "feather_vc", "beak"]:
				var m := StandardMaterial3D.new()
				m.vertex_color_use_as_albedo = name != "beak"
				m.albedo_color = Color(0.62, 0.36, 0.22) if name == "beak" else Color.WHITE
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.roughness = 0.4 if name == "beak" else 0.75
				m.backlight_enabled = name == "feather_vc"
				m.backlight = Color(0.2, 0.16, 0.04)
				mi.set_surface_override_material(i, m)
			elif name == "eye_vc":
				mi.set_surface_override_material(i, own("eye"))
			elif name in ["skin_vc", "nose_vc"]:
				var m := StandardMaterial3D.new()
				m.vertex_color_use_as_albedo = true
				m.roughness = 0.5 if name == "skin_vc" else 0.34
				m.metallic_specular = 0.4
				if name == "nose_vc":
					m.normal_enabled = true
					m.normal_texture = load(T + "plaster_nrm.jpg")
					m.normal_scale = 0.5
					m.uv1_triplanar = true
					m.uv1_scale = Vector3.ONE * 9.0
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(i, m)
			elif src is BaseMaterial3D and name.ends_with("_vc"):
				(src as BaseMaterial3D).vertex_color_use_as_albedo = true
