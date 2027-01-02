class_name TorchPhoto
extends RefCounted
## Four Torches' photographic materials (core/art/photo.gd): worn steel, leather, cloth, bone and oak for the heroes, the
## monsters and what lies about; flames and eyes keep their own light, held low enough to keep its colour.

const T := "res://games/fourtorches/art/textures/"
const ROCK := Color(0.66, 0.559, 0.413)
const IRON := Color(0.362, 0.362, 0.37)
const CLOTH := Color(0.55, 0.47, 0.349)
const HIDE := Color(0.227, 0.154, 0.129)
const PLANK := Color(0.648, 0.505, 0.338)
const DULL := {"edge": 0.0, "dirt": 0.0}

static var _photo: Photo
static var _worn: Photo          ## the same, laid by UV2: stays put on a body that moves (the heroes, fourtorches_heroes.py)
static var _glows := {}
static var _fires := {}


static func _cloth(c: Color) -> Dictionary:
	return {"scan": "burlap", "mean": CLOTH, "scale": 6.5, "tint": c, "saturation": 0.0, "contrast": 1.1, "rough_lo": 0.75, "rough_hi": 1.0, "bump": 0.9, "specular": 0.25}.merged(DULL)


static func _metal(c: Color, lo := 0.24, hi := 0.6) -> Dictionary:
	return {"scan": "iron", "mean": IRON, "scale": 2.2, "metallic": 1.0, "tint": c, "contrast": 1.3, "rough_lo": lo, "rough_hi": hi, "bump": 0.6, "scratches": 0.6}.merged(DULL)


static func _hide(c: Color) -> Dictionary:
	return {"scan": "leather", "mean": HIDE, "scale": 2.4, "tint": c, "contrast": 1.1, "saturation": 0.8, "rough_lo": 0.4, "rough_hi": 0.85, "bump": 0.9}.merged(DULL)


static func _stone(c: Color) -> Dictionary:
	return {"scan": "rock", "mean": ROCK, "scale": 1.1, "tint": c, "contrast": 1.4, "saturation": 0.5, "rough_lo": 0.6, "rough_hi": 1.0, "bump": 1.4, "specular": 0.3}.merged(DULL)


static func _wood(c: Color) -> Dictionary:
	return {"scan": "plank", "mean": PLANK, "scale": 0.9, "tint": c, "contrast": 1.4, "saturation": 0.7, "rough_lo": 0.45, "rough_hi": 0.95, "bump": 1.2, "specular": 0.3}.merged(DULL)


static func photo() -> Photo:
	if _photo:
		return _photo
	var kinds := {
		"steel": _metal(Color(1.7, 1.72, 1.8)), "iron": _metal(Color(0.75, 0.75, 0.78), 0.35, 0.8), "mail": _metal(Color(1.0, 1.0, 1.05), 0.4, 0.8),
		"gold": _metal(Color(2.5, 1.75, 0.7), 0.18, 0.5), "rust": _metal(Color(0.9, 0.55, 0.36), 0.45, 0.95),
		"leather": _hide(Color(1.3, 0.95, 0.7)), "bone": _stone(Color(1.05, 1.0, 0.88)), "stone_dark": _stone(Color(0.42, 0.41, 0.42)), "stone": _stone(Color(0.66, 0.64, 0.62)),
		"wood_dark": _wood(Color(0.4, 0.34, 0.3)), "wood": _wood(Color(0.66, 0.54, 0.44)),
		"rag": _cloth(Color(0.42, 0.33, 0.26)), "cream": _cloth(Color(1.4, 1.3, 1.1)), "fur": _cloth(Color(0.9, 0.8, 0.66)), "beard": _cloth(Color(1.6, 1.58, 1.5)),
		"red": _cloth(Color(1.0, 0.07, 0.045)), "blue": _cloth(Color(0.07, 0.24, 0.95)), "yellow": _cloth(Color(1.15, 0.95, 0.12)), "green": _cloth(Color(0.1, 0.62, 0.13)),
		"robe": _cloth(Color(0.42, 0.13, 0.62)), "shroud": _cloth(Color(0.075, 0.06, 0.085)), "ogre": _hide(Color(1.15, 1.9, 0.75)), "devil": _hide(Color(3.0, 0.62, 0.36)),
		"skin": _hide(Color(2.5, 2.0, 1.75)),
		"elixir": {"scan": "", "tint": Color(0.03, 0.2, 0.95), "rough_lo": 0.13, "rough_hi": 0.13, "specular": 0.8, "coat": 1.0}.merged(DULL),
	}
	var names := {
		"knight_team": "red", "shieldmaiden_team": "blue", "mage_team": "yellow", "ranger_team": "green", "banner_team": "red",
		"knight_lining": "rag", "ranger_lining": "rag", "ranger_cloth": "cream", "shieldmaiden_legging": "rag", "mage_trim": "cream", "mage_slipper": "leather",
		"ranger_brass": "gold", "banner_trim": "gold", "banner_emblem": "gold", "sorcerer_robe": "robe", "sorcerer_trim": "gold", "deathshade_robe": "shroud",
		"grunt_skin": "ogre", "shieldmaiden_lip": "skin", "grunt_belly": "ogre", "grunt_hide": "leather", "grunt_cloth": "rag", "grunt_tusk": "bone", "imp_skin": "devil", "imp_belly": "devil", "imp_wing": "devil",
		"imp_horn": "bone", "gen_bones_horn": "bone", "gen_brazier_horn": "bone", "gen_bones_wax": "cream", "gen_bones_stone": "stone", "gen_bones_stone_dark": "stone_dark", "gen_bones_dark": "stone_dark", "bones_decor_rust": "rag", "grunt_leather": "leather", "gen_hut_hide": "leather", "gen_hut_thatch": "rag", "gen_hut_rope": "rag",
		"gen_brazier_coal": "stone_dark", "rubble_dust": "stone_dark", "bones_decor_dark": "stone_dark", "pillar_moss": "stone_dark", "throw_sword_grip": "leather", "potion_glass": "elixir", "food_ham_plate": "steel", "food_bowl_clay": "leather", "food_cider_clay": "leather"}
	_photo = Photo.new(T, kinds, names)
	var worn := {}
	for k: String in kinds:
		worn[k] = (kinds[k] as Dictionary).merged({"by_uv2": true}, true)
	worn["eye"] = {"scan": "", "tint": Color(0.13, 0.1, 0.085), "rough_lo": 0.13, "rough_hi": 0.13}.merged(DULL)
	worn["dark"] = {"scan": "", "tint": Color(0.01, 0.01, 0.01), "rough_lo": 1.0, "rough_hi": 1.0, "specular": 0.05}.merged(DULL)
	_worn = Photo.new(T, worn, names.merged({"knight_slit": "dark", "ranger_lining": "rag", "shieldmaiden_white": "cream", "shieldmaiden_hair": "hair",
		"ranger_leather_hair": "hair", "ghost_hollow": "dark", "sorcerer_hood_dark": "dark", "deathshade_dark": "dark"}, true))
	worn["hair"] = _cloth(Color(0.75, 0.42, 0.14)).merged({"by_uv2": true}, true)
	return _photo


## Dresses a model; what glows keeps its colour instead of burning white.
static func dress(root: Node, _name := "", _tint := Color(0, 0, 0, 0)) -> Node:
	photo()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var worn := ((mi.mesh as ArrayMesh).surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV2) != 0
		(_worn if worn else _photo).dress(mi)
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			var burn := _burning(m.resource_name) if m else ""
			if burn != "":
				mi.set_surface_override_material(i, fire(burn))
			elif m and m.emission_enabled:
				if not _glows.has(m):
					var g := m.duplicate() as BaseMaterial3D
					var hot: bool = m.resource_name.contains("core") or m.resource_name.contains("flame")
					g.emission_energy_multiplier = minf(m.emission_energy_multiplier, 2.2 if hot else 1.1)
					_glows[m] = g
				mi.set_surface_override_material(i, _glows[m])
	return root


## What burns, and how: "fire", "ember" (the hot heart of it), "mist" (ghosts), or "" for what only shines.
static func _burning(n: String) -> String:
	if n.contains("torch_glow") or n.contains("flame_glow") or n in ["torch_wall_glow", "gen_brazier_glow", "imp_fire_glow", "fireball_glow"]:
		return "fire"
	if n.contains("torch_core_glow") or n in ["torch_wall_core_glow", "gen_brazier_core_glow", "imp_fire_core_glow", "fireball_core_glow"]:
		return "ember"
	if n == "gen_hut_glow":
		return "hearth"
	if n in ["ghost_glow", "ghost_wisp_glow"]:
		return "mist"
	return ""


static func fire(kind: String) -> ShaderMaterial:
	if not _fires.has(kind):
		var m := ShaderMaterial.new()
		m.shader = preload("res://games/fourtorches/view3d/shaders/flame.gdshader")
		m.set_shader_parameter("t_cloud", load(T + "cloud.jpg"))
		match kind:
			"ember":
				m.set_shader_parameter("hot", Color(1.0, 0.85, 0.55))
				m.set_shader_parameter("cool", Color(1.0, 0.45, 0.08))
				m.set_shader_parameter("torn", 0.4)
			"hearth":
				m.set_shader_parameter("hot", Color(1.0, 0.42, 0.1))
				m.set_shader_parameter("cool", Color(0.6, 0.06, 0.01))
				m.set_shader_parameter("sway", 0.0)
			"mist":
				m.set_shader_parameter("hot", Color(0.75, 0.92, 1.0))
				m.set_shader_parameter("cool", Color(0.12, 0.4, 0.75))
				m.set_shader_parameter("rim", 0.8)
				m.set_shader_parameter("rise", 0.25)
				m.set_shader_parameter("torn", 0.5)
				m.set_shader_parameter("sway", 0.02)
				m.set_shader_parameter("strength", 1.0)
		_fires[kind] = m
	return _fires[kind]
