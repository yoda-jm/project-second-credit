class_name IngotPhoto
extends RefCounted
## Ingot Run's photographic materials: scans on its bricks, plaster, timber, iron and gold, and the cloth of its people.
## `dress` is also what the launcher calls to clothe the objects floating in its menu.

const T := "res://games/ingot/art/textures/"
const S := "res://games/ingot/shaders/"
const M := "res://games/ingot/art/models/"

const KINDS := {
	"gold": {"scan": "brass", "mean": Color(0.80, 0.62, 0.32), "metallic": 1.0, "scale": 0.9, "tint": Color(1.12, 0.98, 0.52), "saturation": 1.25, "contrast": 0.2, "rough_lo": 0.20, "rough_hi": 0.38,
		"bump": 0.3, "edge": 0.0, "dirt": 0.06, "dirt_col": Color(0.2, 0.09, 0.02), "scratches": 0.3, "fingers": 0.15},
	"brass": {"scan": "brass", "mean": Color(0.80, 0.62, 0.32), "metallic": 1.0, "scale": 0.8, "tint": Color(1.0, 1.05, 1.05), "saturation": 0.85, "contrast": 0.4, "rough_lo": 0.34, "rough_hi": 0.85,
		"bump": 0.5, "edge": 0.0, "dirt": 0.9, "tarnish": 0.75, "tarnish_col": Color(0.5, 0.4, 0.28), "scratches": 0.2, "fingers": 0.25},
	"timber": {"scan": "timber", "by_uv2": true, "mean": Color(0.313, 0.265, 0.230), "tint": Color(0.62, 0.48, 0.34), "contrast": 1.2, "saturation": 0.8, "rough_lo": 0.45, "rough_hi": 1.0,
		"bump": 1.3, "edge": 0.0, "dirt": 0.7, "specular": 0.35, "fingers": 0.3},
	"iron_paint": {"scan": "iron", "mean": Color(0.37, 0.37, 0.38), "metallic": 0.3, "scale": 1.2, "tint": Color(0.17, 0.19, 0.175), "contrast": 1.2, "rough_lo": 0.32, "rough_hi": 0.9, "bump": 0.8, "edge": 0.0, "dirt": 0.7},
	"beam": {"scan": "iron", "mean": Color(0.37, 0.37, 0.38), "world": true, "metallic": 0.4, "scale": 0.8, "tint": Color(0.22, 0.165, 0.13), "contrast": 1.3, "rough_lo": 0.5, "rough_hi": 0.95, "bump": 0.8, "edge": 0.0, "dirt": 0.6},
	"iron": {"scan": "iron", "mean": Color(0.37, 0.37, 0.38), "metallic": 0.85, "scale": 1.3, "tint": Color(0.44, 0.40, 0.37), "contrast": 1.3, "rough_lo": 0.28, "rough_hi": 0.8, "bump": 0.8, "edge": 0.0, "dirt": 0.7,
		"dirt_col": Color(0.13, 0.06, 0.03), "tarnish": 0.6, "tarnish_col": Color(0.30, 0.17, 0.10), "scratches": 0.5, "fingers": 0.1},
	"steel_dark": {"scan": "steel", "mean": Color(0.58, 0.59, 0.61), "metallic": 0.95, "scale": 0.45, "tint": Color(0.36, 0.37, 0.38), "contrast": 1.4, "rough_lo": 0.25, "rough_hi": 0.7, "bump": 0.7, "edge": 0.0, "dirt": 0.7,
		"tarnish": 0.4, "tarnish_col": Color(0.3, 0.22, 0.16), "scratches": 0.6},
	"steel": {"scan": "steel", "mean": Color(0.58, 0.59, 0.61), "metallic": 1.0, "scale": 0.5, "tint": Color(0.78, 0.78, 0.77), "contrast": 1.4, "rough_lo": 0.16, "rough_hi": 0.6, "bump": 0.6, "edge": 0.0, "dirt": 0.6,
		"tarnish": 0.4, "tarnish_col": Color(0.42, 0.34, 0.28), "scratches": 0.7, "fingers": 0.2},
	"enamel": {"scan": "paint", "mean": Color(0.2, 0.4, 0.85), "metallic": 0.0, "scale": 0.5, "saturation": 0.0, "tint": Color(0.13, 0.20, 0.165), "contrast": 0.8, "rough_lo": 0.2, "rough_hi": 0.55, "bump": 0.4,
		"edge": 0.0, "dirt": 0.7, "coat": 0.35, "coat_rough": 0.2, "scratches": 0.4, "fingers": 0.15, "chip": true, "chip_flat": 0.3},
	"clay": {"scan": "concrete", "mean": Color(0.360, 0.317, 0.271), "scale": 0.9, "tint": Color(0.52, 0.25, 0.15), "contrast": 1.2, "saturation": 0.6, "rough_lo": 0.6, "rough_hi": 1.0, "bump": 1.0, "edge": 0.0, "dirt": 0.8},
	"granite": {"scan": "concrete", "mean": Color(0.360, 0.317, 0.271), "world": true, "scale": 0.42, "tint": Color(0.50, 0.47, 0.43), "contrast": 1.3, "saturation": 0.6, "rough_lo": 0.6, "rough_hi": 1.0, "bump": 1.6,
		"edge": 0.0, "dirt": 0.5, "specular": 0.3},
}
## Scanned models: how each has aged (settings of scan.gdshader).
const SCANS := {
	"drum": {"tint": Color(0.75, 0.62, 0.6), "saturation": 0.6}, "tools": {"tint": Color(0.7, 0.62, 0.6), "saturation": 0.7}, "case": {"tint": Color(0.8, 0.8, 0.8), "saturation": 0.8},
	"crate": {"saturation": 0.75, "tint": Color(0.85, 0.85, 0.85)}, "sledge": {"saturation": 0.35, "tint": Color(0.75, 0.7, 0.6)}, "till": {"tint": Color(0.85, 0.8, 0.7)}, "bucket": {"saturation": 0.75},
	"lamp": {"dust": 0.25}, "pick": {"dust": 0.2}, "desklamp": {"saturation": 0.5, "tint": Color(0.6, 0.55, 0.5)},
}
## Cloth and leather (cloth.gdshader): colours, normals, the scan's mean colour, the colour wanted, tiles a metre, bump, wear, dust.
const CLOTH := {
	"shirt": ["linen", "linen", Color(0.291, 0.417, 0.62), Color(0.60, 0.56, 0.48), 4.0, 1.9, 0.2, 0.3], "trousers": ["linen", "wool", Color(0.291, 0.417, 0.62), Color(0.27, 0.24, 0.21), 6.0, 1.0, 0.3, 0.5],
	"waistcoat": ["linen", "wool", Color(0.291, 0.417, 0.62), Color(0.31, 0.125, 0.10), 7.0, 1.0, 0.25, 0.25], "cap": ["linen", "wool", Color(0.291, 0.417, 0.62), Color(0.34, 0.31, 0.27), 7.0, 1.2, 0.25, 0.3],
	"tunic": ["linen", "wool", Color(0.291, 0.417, 0.62), Color(0.115, 0.15, 0.25), 6.0, 1.0, 0.25, 0.2], "slacks": ["linen", "wool", Color(0.291, 0.417, 0.62), Color(0.10, 0.12, 0.18), 6.0, 1.0, 0.25, 0.4],
	"leather": ["leather", "leather", Color(0.08, 0.03, 0.012), Color(0.26, 0.17, 0.11), 4.0, 0.8, 0.4, 0.5], "black": ["leather", "leather", Color(0.08, 0.03, 0.012), Color(0.07, 0.065, 0.065), 4.0, 0.7, 0.3, 0.3],
	"sole": ["leather", "leather", Color(0.08, 0.03, 0.012), Color(0.1, 0.085, 0.075), 4.0, 0.8, 0.2, 0.6], "lace": ["linen", "linen", Color(0.291, 0.417, 0.62), Color(0.2, 0.17, 0.12), 9.0, 0.8, 0.0, 0.3],
	"lining": ["linen", "linen", Color(0.291, 0.417, 0.62), Color(0.50, 0.465, 0.40), 4.0, 1.5, 0.2, 0.3],
	"scarf": ["linen", "linen", Color(0.291, 0.417, 0.62), Color(0.42, 0.11, 0.08), 6.0, 0.8, 0.2, 0.1], "bag": ["linen", "linen", Color(0.291, 0.417, 0.62), Color(0.42, 0.35, 0.22), 5.0, 1.2, 0.35, 0.5],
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


static func worn(kind: String) -> ShaderMaterial:
	var m := photo().material(kind)
	if kind == "gold" and RenderingServer.get_current_rendering_method() == "gl_compatibility":
		m.set_shader_parameter("metallic", 0.45)           # the browser's reflections are too dark for gold to live on them alone
	m.set_shader_parameter("by_place", not kind in ["granite", "beam"])
	return m


## A shader of this game with its pictures, made once a name.
static func own(shader: String, pictures: Dictionary, key := "") -> ShaderMaterial:
	key = shader if key == "" else key
	if not _made.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(S + shader + ".gdshader")
		for k in pictures:
			m.set_shader_parameter(k, tex(pictures[k]) if pictures[k] is String else pictures[k])
		_made[key] = m
	return _made[key]


## Bright steel for the bars one can hang from: the lightest metal in the building.
static func bar() -> StandardMaterial3D:
	if not _made.has("bar_steel"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.86, 0.89, 0.92)
		m.metallic = 0.45
		m.roughness = 0.26
		m.emission_enabled = true
		m.emission = Color(0.62, 0.72, 0.80)
		m.emission_energy_multiplier = 0.22
		_made["bar_steel"] = m
	return _made["bar_steel"]


## The straps and rings on them: pale ash, worn by hands.
static func ring() -> StandardMaterial3D:
	if not _made.has("ring_ash"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.90, 0.78, 0.58)
		m.roughness = 0.45
		m.emission_enabled = true
		m.emission = Color(0.80, 0.62, 0.40)
		m.emission_energy_multiplier = 0.14
		_made["ring_ash"] = m
	return _made["ring_ash"]


static func brick() -> ShaderMaterial:
	return own("brick", {"t_col": "brick_col.jpg", "t_nrm": "brick_nrm.jpg", "t_rgh": "brick_rgh.jpg", "t_clouds": "clouds.png"})


static func masonry() -> ShaderMaterial:
	return own("masonry", {"t_col": "brick_col.jpg", "t_nrm": "brick_nrm.jpg", "t_clouds": "clouds.png"})


static func plaster() -> ShaderMaterial:
	return own("plaster", {"t_col": "plaster_col.jpg", "t_nrm": "plaster_nrm.jpg", "t_rgh": "plaster_rgh.jpg", "b_col": "wall_col.jpg", "b_nrm": "wall_nrm.jpg", "t_clouds": "clouds.png"})


static func scan(n: String) -> ShaderMaterial:
	var d := {"t_col": "scan_%s_col.jpg" % n, "t_nrm": "scan_%s_nrm.jpg" % n, "t_arm": "scan_%s_arm.jpg" % n, "t_clouds": "clouds.png"}
	d.merge(SCANS.get(n.get_slice("_", 0), {}))
	return own("scan", d, "scan_" + n)


static func cloth(n: String, tint := Color(0, 0, 0, 0)) -> ShaderMaterial:
	var key := "cloth_" + n + (tint.to_html() if tint.a > 0.0 else "")
	if not _made.has(key):
		var c: Array = CLOTH[n]
		var leather: bool = c[0] == "leather"
		own("cloth", {"t_col": "cloth_%s_col.jpg" % c[0], "t_nrm": "cloth_%s_nrm.jpg" % c[1], "t_clouds": "clouds.png", "mean": Vector3(c[2].r, c[2].g, c[2].b), "tint": tint if tint.a > 0.0 else c[3],
			"tiles": c[4], "bump": c[5], "fade": c[6], "mud": c[7], "tweed": 0.75 if n in ["cap", "waistcoat", "trousers"] else 0.0, "rough": 0.55 if leather else 0.95, "sheen": 0.0 if leather else 0.25}, key)
	return _made[key]


static func plain(key: String, col: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	if not _made.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		_made[key] = m
	return _made[key]


## Clothes a model by the names of its materials. tint: the colour of a guard's tunic.
static func dress(root: Node, _name := "", tint := Color(0, 0, 0, 0)) -> void:
	var list := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		list.append(root)
	for n in list:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := material_for(mi.mesh.surface_get_material(i), tint)
			if m:
				mi.set_surface_override_material(i, m)


static func material_for(src: Material, tint := Color(0, 0, 0, 0)) -> Material:
	var n := src.resource_name if src else ""
	if n.ends_with("_glass"):
		var g := plain("glass", Color(1.0, 0.9, 0.7), 0.3)
		g.emission_enabled = true
		g.emission = Color(1.0, 0.72, 0.40)
		g.emission_energy_multiplier = 2.6
		return g
	if n.begins_with("scan_"):
		return scan(n.trim_prefix("scan_"))
	if n == "brick":
		return brick()
	if n == "pane":
		return own("pane", {"t_clouds": "clouds.png", "t_sky": "night.jpg"})
	if n == "skin":
		return own("skin", {"t_skin": "skin.jpg", "t_cloud": "clouds.png"})
	if n == "hair":
		return plain("hair", Color(0.10, 0.065, 0.04), 0.75)
	if n == "eye":
		return plain("eye", Color(0.42, 0.38, 0.34), 0.05)
	if CLOTH.has(n):
		return cloth(n, tint if n == "tunic" else Color(0, 0, 0, 0))
	if KINDS.has(n):
		return worn(n)
	return null


## A soft dark spot.
static func smudge() -> Texture2D:
	if not _made.has("smudge"):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 0.78, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0.95), Color(0, 0, 0, 0.72), Color(0, 0, 0, 0.22), Color(0, 0, 0, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_made["smudge"] = t
	return _made["smudge"]


## The shade gathered where something meets the floor, w wide and d deep, just under its origin.
static func contact(w: float, d: float, dark := 0.9) -> Decal:
	var c := Decal.new()
	c.texture_albedo = smudge()
	c.size = Vector3(w, 0.30, d)
	c.cull_mask = 1             # the floor and the furniture, not the people
	c.position = Vector3(0, -0.02, 0)
	c.modulate = Color(1, 1, 1, dark)
	return c


## A model of this game, dressed.
static func model(n: String) -> Node3D:
	var it := (load(M + n + ".glb") as PackedScene).instantiate() as Node3D
	dress(it)
	return it


## The one mesh of a model, for those laid by the hundred.
static func mesh(n: String) -> Mesh:
	var it := (load(M + n + ".glb") as PackedScene).instantiate()
	var m: Mesh = (it.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	it.free()
	m = m.duplicate()
	for i in m.get_surface_count():
		var mat := material_for(m.surface_get_material(i))
		if mat:
			m.surface_set_material(i, mat)
	return m
