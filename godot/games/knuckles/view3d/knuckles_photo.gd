class_name KnucklesPhoto
extends RefCounted
## Neon Knuckles' photographic materials (core/art/photo.gd): denim, leather, cotton and skin for the people (laid by UV2, so
## they stay put on a moving body), brick, painted iron and tin for the city, all wet with rain; neon as gas in a glass tube.

const T := "res://games/knuckles/art/textures/"
const S := "res://games/knuckles/shaders/"
const IRON := Color(0.362, 0.362, 0.37)
const CLOTH := Color(0.55, 0.47, 0.349)
const HIDE := Color(0.227, 0.154, 0.129)
const DENIM := Color(0.306, 0.444, 0.556)
const PAINT := Color(0.2, 0.4, 0.85)
const CONCRETE := Color(0.55, 0.53, 0.44)
const DULL := {"edge": 0.0, "dirt": 0.0}
const PEOPLE := ["hero_a", "hero_b", "thug", "knifer", "bruiser", "boss"]

static var _worn: Photo
static var _city: Photo
static var _made := {}


static func _cloth(c: Color, scale := 6.0, rough := 0.72) -> Dictionary:
	return {"scan": "burlap", "mean": CLOTH, "scale": scale, "tint": c, "saturation": 0.0, "contrast": 0.35, "rough_lo": rough, "rough_hi": 1.0, "bump": 0.6, "specular": 0.3}.merged(DULL)


static func _jean(c: Color) -> Dictionary:
	return {"scan": "denim", "mean": DENIM, "scale": 0.55, "tint": c, "saturation": 0.35, "contrast": 1.25, "rough_lo": 0.6, "rough_hi": 0.95, "bump": 1.1, "specular": 0.3}.merged(DULL)


static func _hide(c: Color, lo := 0.36, hi := 0.75) -> Dictionary:
	return {"scan": "leather", "mean": HIDE, "scale": 1.5, "tint": Color(c.r * 3.2, c.g * 3.2, c.b * 3.2), "contrast": 0.7, "saturation": 0.3, "rough_lo": lo, "rough_hi": hi, "bump": 0.8, "specular": 0.6, "coat": 0.08, "coat_rough": 0.3}.merged(DULL)


static func _metal(c: Color, lo := 0.18, hi := 0.5) -> Dictionary:
	return {"scan": "iron", "mean": IRON, "scale": 2.0, "metallic": 1.0, "tint": c, "contrast": 1.2, "rough_lo": lo, "rough_hi": hi, "bump": 0.5, "scratches": 0.4}.merged(DULL)


static func _flat(c: Color, rough: float, spec := 0.5) -> Dictionary:
	return {"scan": "", "tint": c, "rough_lo": rough, "rough_hi": rough, "specular": spec}.merged(DULL)


static func people() -> Photo:
	if _worn == null:
		var k := {
			"denim_blue": _jean(Color(0.22, 0.44, 0.9)), "denim_dark": _jean(Color(0.30, 0.38, 0.56)), "denim_black": _jean(Color(0.19, 0.19, 0.22)), "camo": _jean(Color(0.42, 0.45, 0.29)), "work": _jean(Color(0.52, 0.45, 0.34)),
			"cotton_white": _cloth(Color(1.25, 1.23, 1.18), 15.0), "cotton_black": _cloth(Color(0.13, 0.13, 0.145), 15.0), "fleece": _cloth(Color(0.40, 0.50, 0.33), 11.0), "rib": _cloth(Color(0.07, 0.07, 0.075), 3.0), "gauze": _cloth(Color(0.75, 0.7, 0.6), 4.0),
			"suit": _cloth(Color(0.07, 0.07, 0.085), 9.0), "red_cloth": _cloth(Color(0.72, 0.045, 0.04)), "red_cap": _cloth(Color(0.66, 0.05, 0.04)), "red_scarf": _cloth(Color(0.5, 0.05, 0.05)), "red_silk": _cloth(Color(0.55, 0.02, 0.03), 9.0, 0.3),
			"red_leather": _hide(Color(0.72, 0.05, 0.045)), "leather_brown": _hide(Color(0.27, 0.16, 0.10)), "leather_black": _hide(Color(0.055, 0.053, 0.06), 0.30, 0.65), "leather_dark": _hide(Color(0.10, 0.08, 0.07)),
			"rubber_white": _flat(Color(0.75, 0.74, 0.70), 0.5), "red_trainer": _hide(Color(0.65, 0.06, 0.05)), "white": _hide(Color(0.82, 0.81, 0.78), 0.35, 0.7), "sole": _flat(Color(0.05, 0.05, 0.05), 0.7), "lace": _cloth(Color(0.7, 0.7, 0.68)),
			"steel": _metal(Color(1.5, 1.5, 1.55)), "gold": _metal(Color(2.5, 1.75, 0.7)), "shades": _flat(Color(0.008, 0.008, 0.01), 0.04, 0.9),
			"hair_brown": _cloth(Color(0.20, 0.105, 0.055), 9.0, 0.38), "hair_black": _cloth(Color(0.028, 0.025, 0.028), 9.0, 0.32), "hair_dark": _cloth(Color(0.075, 0.05, 0.04), 9.0, 0.45), "hair_grey": _cloth(Color(0.15, 0.15, 0.16), 9.0, 0.3),
			"eye": _flat(Color(0.16, 0.12, 0.10), 0.1)}
		for n: String in k:
			k[n]["by_uv2"] = true
			if n.begins_with("hair"):
				k[n]["contrast"] = 1.6
				k[n]["bump"] = 1.6
		_worn = Photo.new(T, k, {"hero_b_red_trainer": "red_trainer"})
	return _worn


static func city() -> Photo:
	if _city == null:
		var painted := func(c: Color, lo := 0.2, hi := 0.6) -> Dictionary:
			return {"scan": "paint", "mean": PAINT, "world": true, "scale": 0.5, "saturation": 0.0, "tint": c, "contrast": 0.7, "rough_lo": lo, "rough_hi": hi, "bump": 0.5, "coat": 0.3, "coat_rough": 0.2, "scratches": 0.4}.merged(DULL)
		var brick := func(scan: String, mean: Color, c: Color) -> Dictionary:
			return {"scan": scan, "mean": mean, "world": true, "scale": 0.42, "tint": c, "contrast": 1.1, "saturation": 0.9, "rough_lo": 0.32, "rough_hi": 0.85, "bump": 1.5, "specular": 0.5}.merged(DULL)
		var stone := func(c: Color, lo := 0.35) -> Dictionary:
			return {"scan": "concrete", "mean": CONCRETE, "world": true, "scale": 0.6, "tint": c, "contrast": 1.3, "saturation": 0.3, "rough_lo": lo, "rough_hi": 0.95, "bump": 1.2}.merged(DULL)
		var iron := func(c: Color, lo := 0.25) -> Dictionary:
			return {"scan": "iron", "mean": IRON, "world": true, "scale": 0.9, "metallic": 0.75, "tint": c, "contrast": 1.3, "rough_lo": lo, "rough_hi": 0.75, "bump": 0.7, "scratches": 0.4}.merged(DULL)
		var tin := func(c: Color) -> Dictionary:
			return {"scan": "container", "mean": Color(0.365, 0.535, 0.316), "world": true, "scale": 0.33, "saturation": 0.0, "tint": Color(c.r * 2.4, c.g * 2.4, c.b * 2.4), "contrast": 1.3, "rough_lo": 0.25, "rough_hi": 0.7, "bump": 0.8, "scratches": 0.5, "dirt": 0.0, "edge": 0.0, "specular": 0.5}
		_city = Photo.new(T, {
			"container_dark_0": tin.call(Color(0.20, 0.05, 0.035)), "container_dark_1": tin.call(Color(0.035, 0.09, 0.16)), "container_dark_2": tin.call(Color(0.05, 0.13, 0.085)), "container_dark_3": tin.call(Color(0.25, 0.17, 0.04)),
			"container_0": tin.call(Color(0.40, 0.09, 0.06)), "container_1": tin.call(Color(0.06, 0.17, 0.32)), "container_2": tin.call(Color(0.09, 0.25, 0.15)), "container_3": tin.call(Color(0.48, 0.33, 0.07)), "dish": tin.call(Color(0.4, 0.4, 0.39)),
			"brick_red": brick.call("brick", Color(0.557, 0.403, 0.316), Color(0.46, 0.25, 0.18)), "brick_dark": brick.call("brickdark", Color(0.327, 0.278, 0.224), Color(0.22, 0.18, 0.16)), "brick_grey": brick.call("brick", Color(0.557, 0.403, 0.316), Color(0.34, 0.33, 0.34)),
			"trim_cream": painted.call(Color(0.52, 0.49, 0.41)), "trim_dark": painted.call(Color(0.06, 0.065, 0.075)), "trim": painted.call(Color(0.10, 0.19, 0.17)), "hut_door": painted.call(Color(0.35, 0.07, 0.06)), "sign_board": painted.call(Color(0.022, 0.022, 0.028), 0.1, 0.4),
			"stone": stone.call(Color(0.42, 0.40, 0.37)), "concrete": stone.call(Color(0.33, 0.33, 0.33)), "curb": stone.call(Color(0.34, 0.33, 0.32)), "tar": stone.call(Color(0.1, 0.1, 0.105), 0.2), "tile": painted.call(Color(0.03, 0.09, 0.08), 0.08, 0.3),
			"shutter": iron.call(Color(0.5, 0.5, 0.52)), "lamp_iron": iron.call(Color(0.10, 0.11, 0.12)), "tank_iron": iron.call(Color(0.14, 0.14, 0.15)), "iron": iron.call(Color(0.10, 0.10, 0.11)), "pipe": iron.call(Color(0.18, 0.2, 0.19)), "ac_": iron.call(Color(0.5, 0.51, 0.5)), "vent": iron.call(Color(0.5, 0.52, 0.55)), "antenna": iron.call(Color(0.35, 0.35, 0.37)),
			"meter_head": iron.call(Color(0.35, 0.37, 0.4)), "meter_pole": iron.call(Color(0.2, 0.2, 0.22)), "dumpster": painted.call(Color(0.07, 0.2, 0.14)), "bollard": iron.call(Color(0.08, 0.08, 0.09)), "casting": iron.call(Color(0.14, 0.14, 0.14)),
			"tank_wood": {"scan": "plank", "mean": Color(0.648, 0.505, 0.338), "world": true, "scale": 0.7, "tint": Color(0.25, 0.18, 0.13), "contrast": 1.5, "saturation": 0.6, "rough_lo": 0.35, "rough_hi": 0.9, "bump": 1.4}.merged(DULL),
			"tank_roof": iron.call(Color(0.22, 0.2, 0.19)), "crane": painted.call(Color(0.6, 0.32, 0.07)), "hull_red": painted.call(Color(0.35, 0.05, 0.04)), "hull": painted.call(Color(0.05, 0.055, 0.075)), "ship_white": painted.call(Color(0.6, 0.6, 0.58)),
			"rope": _cloth(Color(0.4, 0.33, 0.22), 3.0).merged({"world": true}), "rust": iron.call(Color(0.3, 0.15, 0.07), 0.5)}, {"deck_0": "container_dark_0", "deck_1": "container_dark_1", "deck_2": "container_dark_2", "deck_3": "container_dark_3", "deck_4": "shutter"})
	return _city


static func own(shader: String, pictures: Dictionary, key := "") -> ShaderMaterial:
	key = shader if key == "" else key
	if not _made.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(S + shader + ".gdshader")
		for k in pictures:
			m.set_shader_parameter(k, load(T + pictures[k]) if pictures[k] is String else pictures[k])
		_made[key] = m
	return _made[key]


## A scanned thing keeps its own pictures; rain darkens it and makes it shine.
static func scan(pic: String, wet := 1.0) -> StandardMaterial3D:
	pic = pic.get_slice(".", 0)
	var key := "%s%.1f" % [pic, wet]
	if not _made.has(key):
		var m := StandardMaterial3D.new()
		if ResourceLoader.exists(T + pic + "_col.jpg"):
			m.albedo_texture = load(T + pic + "_col.jpg")
			m.albedo_color = Color.WHITE.darkened(0.3 * wet)
		else:                                        # a lens
			m.albedo_color = Color(0.01, 0.01, 0.015)
			m.roughness = 0.05
		if ResourceLoader.exists(T + pic + "_nrm.jpg"):
			m.normal_enabled = true
			m.normal_texture = load(T + pic + "_nrm.jpg")
		if ResourceLoader.exists(T + pic + "_arm.jpg"):
			m.roughness_texture = load(T + pic + "_arm.jpg")
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.roughness = 1.0 - 0.45 * wet
			m.metallic_texture = load(T + pic + "_arm.jpg")
			m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
			m.metallic = 1.0
		_made[key] = m
	return _made[key]


## Dresses a model: people by UV2, scans with their pictures, the city's parts by their names. The launcher calls it too.
static func dress(root: Node, name := "", _tint := Color(0, 0, 0, 0)) -> Node:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			var at := src.resource_name
			var who := ""
			for p: String in PEOPLE:
				if at.begins_with(p + "_"):
					who = p
			if at.begins_with("scan_"):
				mi.set_surface_override_material(i, scan(at))
			elif who != "":
				if at.ends_with("_skin"):
					mi.set_surface_override_material(i, own("skin", {"t_skin": "skin.jpg", "t_cloud": "clouds.png"}))
				else:
					var kind := people().kind_of(at.trim_prefix(who + "_"))
					if kind != "":
						mi.set_surface_override_material(i, people().material(kind))
			else:
				var kind := city().kind_of(at)
				if kind != "":
					mi.set_surface_override_material(i, city().material(kind))
	return root
