class_name FrostPhoto
extends RefCounted
## Frostpeak's photographed materials: snow, the winter sky and the spruces (tools/art_frostpeak_textures.py,
## tools/blender/frostpeak_trees.py). Made once, shared by every venue.

const T := "res://games/frostpeak/art/textures/"
const SH := "res://games/frostpeak/shaders/"
const M := "res://games/frostpeak/art/models/"
const TREES := ["a", "b", "c", "d"]
const NEAR := 45.0  ## nearer than this a tree is a full model, further its photograph
const CELL := 48.0  ## the woods are cut into squares this wide, each culled on its own
const TREE_SCALE := 0.58  ## the woods were laid out for trees 6.4 units high; these stand 11

static var _cache := {}


static func snow(params := {}, shader := "snow") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + shader + ".gdshader")
	m.set_shader_parameter("t_fresh", load(T + "snow_fresh_nrm.jpg"))
	m.set_shader_parameter("t_wind", load(T + "snow_wind_nrm.jpg"))
	m.set_shader_parameter("t_packed", load(T + "snow_packed_nrm.jpg"))
	m.set_shader_parameter("t_cloud", load(T + "cloud.jpg"))
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


## Ice, of the rink or of the bobsled run ("ice", "bob_ice").
static func ice(name := "ice") -> ShaderMaterial:
	var m := _shader(name)
	m.set_shader_parameter("t_cloud", load(T + "cloud.jpg"))
	m.set_shader_parameter("t_packed", load(T + "snow_packed_nrm.jpg"))
	return m


static func net() -> ShaderMaterial:
	if not _made.has("net"):
		_made["net"] = _shader("net")
	return _made["net"]


static func sky() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SH + "sky.gdshader")
	m.set_shader_parameter("photo", load(T + "sky.hdr"))
	return m


static func _far_material(near_cut: float) -> ShaderMaterial:
	var key := "far%d" % int(near_cut)
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(SH + "spruce_far.gdshader")
		m.set_shader_parameter("t_col", load(T + "spruces_col.webp"))
		m.set_shader_parameter("t_nrm", load(T + "spruces_nrm.jpg"))
		m.set_shader_parameter("near_cut", near_cut)
		_cache[key] = m
	return _cache[key]


static func _near_mesh(kind: int) -> Mesh:
	var key := "near%d" % kind
	if not _cache.has(key):
		var root: Node = (load(M + "spruce_%s.glb" % TREES[kind]) as PackedScene).instantiate()
		var mesh: Mesh = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate()
		root.free()
		for i in mesh.get_surface_count():
			var bark: bool = mesh.surface_get_material(i).resource_name.contains("trunk")
			var m := ShaderMaterial.new()
			m.shader = load(SH + "spruce_near.gdshader")
			m.set_shader_parameter("t_col", load(T + ("bark_col.jpg" if bark else "boughs_col.webp")))
			m.set_shader_parameter("t_nrm", load(T + ("detail.jpg" if bark else "boughs_nrm.jpg")))
			m.set_shader_parameter("far_cut", NEAR)
			m.set_shader_parameter("bark", bark)
			mesh.surface_set_material(i, m)
		_cache[key] = mesh
	return _cache[key]


## A wood under `into`: photographs for all, full trees for those near the camera when `close`.
static func forest(into: Node3D, xforms: Array[Transform3D], seed: int, close: bool, shadows: bool, vis_end := 0.0, ground := Callable(), sun := Vector3.UP) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var cells := {}
	for x in xforms:
		var side := CELL if close else CELL * 4.0
		var key := Vector2i(floori(x.origin.x / side), floori(x.origin.z / side))
		if not cells.has(key):
			cells[key] = []
		var r := rng.randf()
		var kind := 0 if r < 0.36 else (1 if r < 0.62 else (2 if r < 0.76 else 3))
		var tall := TREE_SCALE * rng.randf_range(0.78, 1.25)
		var b := x.basis.scaled(Vector3(lerpf(TREE_SCALE, tall, 0.4), tall, lerpf(TREE_SCALE, tall, 0.4)))
		cells[key].append([kind, Transform3D(b, x.origin)])
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _far_material(NEAR if close else 0.0)
	for key in cells:
		var all: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = quad
		mm.instance_count = all.size()
		var box := AABB()
		for i in all.size():
			var t: Transform3D = all[i][1]
			mm.set_instance_transform(i, t)
			mm.set_instance_custom_data(i, Color((all[i][0] + 0.5) / 4.0, 0, 0))
			var k := t.basis.y.length() * 14.0
			var one := AABB(t.origin - Vector3(k * 0.4, 1.0, k * 0.4), Vector3(k * 0.8, k + 1.0, k * 0.8))
			box = one if i == 0 else box.merge(one)
		var far := MultiMeshInstance3D.new()
		far.multimesh = mm
		far.custom_aabb = box
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis_end > 0.0:
			far.visibility_range_end = vis_end
		into.add_child(far)
		if ground.is_valid() and not Look.compat():   # (that renderer draws them black)
			_shade(into, mm, box, ground, sun)
		if not close:
			continue
		for kind in 4:
			var own: Array = all.filter(func(e: Array) -> bool: return e[0] == kind)
			if own.is_empty():
				continue
			var nm := MultiMesh.new()
			nm.transform_format = MultiMesh.TRANSFORM_3D
			nm.mesh = _near_mesh(kind)
			nm.instance_count = own.size()
			for i in own.size():
				nm.set_instance_transform(i, own[i][1])
			var inst := MultiMeshInstance3D.new()
			inst.multimesh = nm
			inst.custom_aabb = box
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # its photograph casts the shadow
			inst.visibility_range_end = NEAR + 5.0 + box.size.length() * 0.5
			into.add_child(inst)


## The shadows of a stand of trees that the shadow map leaves out, laid over `ground` (a height for an x and a z).
static func _shade(into: Node3D, trees: MultiMesh, box: AABB, ground: Callable, sun: Vector3) -> void:
	var away := Vector3(-sun.x, 0.0, -sun.z).normalized()
	var stretch := Vector2(sun.x, sun.z).length() / sun.y
	var along := into.transform.basis.inverse() * away     # as `into` lies (the jump hill is turned)
	if not _made.has("shade"):
		var m := _shader("tree_shade")
		m.set_shader_parameter("t_col", load(T + "spruces_col.webp"))
		m.set_shader_parameter("away", away)
		m.set_shader_parameter("stretch", stretch)
		var q := PlaneMesh.new()
		q.subdivide_depth = 7
		q.material = m
		_made["shade"] = q
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = _made["shade"]
	mm.instance_count = trees.instance_count
	var crowd := {}
	for i in trees.instance_count:
		var o := trees.get_instance_transform(i).origin
		var c := Vector2i(floori(o.x / 14.0), floori(o.z / 14.0))
		crowd[c] = int(crowd.get(c, 0)) + 1
	for i in trees.instance_count:
		var t := trees.get_instance_transform(i)
		var n := int(crowd[Vector2i(floori(t.origin.x / 14.0), floori(t.origin.z / 14.0))])
		mm.set_instance_color(i, Color(1.0 / (1.0 + 0.9 * (n - 1)), 0, 0))
		var long := t.basis.y.length() * 11.5 * stretch
		var g := [0.0, 0.0, 0.0, 0.0]
		for k in 4:
			var p := t.origin + along * long * (k + 1) * 0.25
			g[k] = float(ground.call(p.x, p.z)) - t.origin.y
		if g[3] < -0.6 * long / stretch or g[1] < -0.35 * long / stretch:     # a slope turned from the sun: in shade already
			mm.set_instance_color(i, Color(0, 0, 0))
		mm.set_instance_transform(i, t)
		mm.set_instance_custom_data(i, Color(g[0], g[1], g[2], g[3]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = box.grow(60.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(mi)


# ------------------------------------------------------------------ the athletes

const KINDS := {"skater": 0, "jumper": 1, "biathlete": 2, "bobber": 3}
static var _worn := {}


## Dresses an athlete (tools/blender/frostpeak_dress.py) in its nation's two colours, with its number and a face.
static func wear(n: Node3D, col: Color, accent: Color, number: int, face: int) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if str(mi.name).begins_with("bob_") or str(mi.name).begins_with("bobsled"):
			_paint_bob(mi, col, accent, number)
			continue
		var kind: int = KINDS.get(str(mi.name), KINDS.get(str(mi.mesh.resource_name).get_slice("_", 0), 0))
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			var m := _wear_material(str(mat.resource_name) if mat else "", kind, col, accent, number, face)
			if m:
				mi.set_surface_override_material(i, m)


## A bobsled in its crew's colours: lacquer, carbon, steel.
static func _paint_bob(mi: MeshInstance3D, col: Color, accent: Color, number: int) -> void:
	for i in mi.mesh.get_surface_count():
		var mat := mi.mesh.surface_get_material(i)
		var part := str(mat.resource_name) if mat else ""
		if part == "suit":
			var s := _shader("gear")
			s.set_shader_parameter("base", col)
			s.set_shader_parameter("accent", accent)
			s.set_shader_parameter("kind", 2)
			s.set_shader_parameter("number", float(number))
			s.set_shader_parameter("t_marks", load(T + "suit_marks.png"))
			mi.set_surface_override_material(i, s)
		elif part == "runner" or part == "steel":
			mi.set_surface_override_material(i, _plain(Color(0.7, 0.71, 0.73), 0.18, 1.0))
		elif part == "dark_steel":
			mi.set_surface_override_material(i, _plain(Color(0.16, 0.165, 0.175), 0.42, 0.9))


static func _wear_material(part: String, kind: int, col: Color, accent: Color, number: int, face: int) -> Material:
	var key := "%s %d %s %s %d %d" % [part, kind, col, accent, number, face]
	if _worn.has(key):
		return _worn[key]
	var m: Material = null
	match part:
		"suit", "suit_accent", "bib":
			var s := _shader("suit")
			s.set_shader_parameter("base", col)
			s.set_shader_parameter("accent", accent)
			s.set_shader_parameter("number", float(number))
			s.set_shader_parameter("kind", {"bib": 4, "suit_accent": 5}.get(part, kind))
			s.set_shader_parameter("sheen", 0.15 if part == "bib" else [0.55, 0.15, 0.35, 0.5][kind])
			s.set_shader_parameter("bulk", 0.9 if part == "bib" else [0.35, 1.5, 0.6, 0.45][kind])
			s.set_shader_parameter("t_marks", load(T + "suit_marks.png"))
			s.set_shader_parameter("t_folds", load(T + "folds.jpg"))
			m = s
		"helmet", "ski":
			var s := _shader("gear")
			s.set_shader_parameter("base", col)
			s.set_shader_parameter("accent", accent)
			s.set_shader_parameter("kind", 0 if part == "helmet" else 1)
			s.set_shader_parameter("t_marks", load(T + "suit_marks.png"))
			m = s
		"skin":
			var s := _shader("skin")
			s.set_shader_parameter("t_skin", load(T + "skin_%d.jpg" % (face % 4)))
			m = s
		"goggles":   # a mirrored lens
			m = _plain([Color(0.5, 0.36, 0.2), Color(0.55, 0.28, 0.12), Color(0.2, 0.36, 0.5), Color(0.12, 0.13, 0.15)][kind], 0.05, 1.0)
		"hat":
			m = _cloth(col.darkened(0.25), 0.95, 7.0)
		"gloves":
			m = _cloth(Color(0.035, 0.036, 0.042), 0.65, 5.0)
		"athlete_boot":
			m = _cloth([Color(0.03, 0.03, 0.034), Color(0.5, 0.51, 0.53), Color(0.04, 0.045, 0.06), Color(0.55, 0.56, 0.58)][kind], 0.42, 2.0)
		"blade", "ski_edge", "spikes":
			m = _plain(Color(0.68, 0.7, 0.72), 0.22, 1.0)
		"blade_holder", "binding":
			m = _plain(Color(0.2, 0.2, 0.22), 0.38, 0.8)
	_worn[key] = m
	return m


static func _shader(name: String) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load(SH + name + ".gdshader")
	s.set_shader_parameter("t_detail", load(T + "detail.jpg"))
	return s


static func _plain(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func _cloth(c: Color, rough: float, folds: float) -> StandardMaterial3D:
	var m := _plain(c, rough)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * folds
	m.normal_enabled = true
	m.normal_texture = load(T + "folds.jpg")
	m.normal_scale = 0.8
	return m


# ------------------------------------------------------------------ the crowd

const FANS := 12
const FAN_NEAR := 13.0  ## nearer than this a spectator is a full model, further a photograph
const FAN_SKINS := [0, 4, 0, 4, 3, 4, 1, 4, 0, 4, 2, 0]


static func _fan_far(hop: float) -> ShaderMaterial:
	var key := "fans%.1f" % hop
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load(SH + "fan_far.gdshader")
		m.set_shader_parameter("t_col", load(T + "fans_col.webp"))
		m.set_shader_parameter("t_nrm", load(T + "fans_nrm.jpg"))
		m.set_shader_parameter("near_cut", FAN_NEAR)
		m.set_shader_parameter("hop", hop)
		_cache[key] = m
	return _cache[key]


static func _fan_mesh(who: int, hop: float) -> Mesh:
	var key := "fan%d %.1f" % [who, hop]
	if not _cache.has(key):
		var root: Node = (load(M + "fan_%d.glb" % who) as PackedScene).instantiate()
		var mesh: Mesh = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate()
		root.free()
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as StandardMaterial3D
			var part := str(mat.resource_name).get_slice(".", 0)
			var m := ShaderMaterial.new()
			m.shader = load(SH + "fan_near.gdshader")
			m.set_shader_parameter("part", {"coat": 0, "hat": 1, "skin": 2}.get(part, 3))
			m.set_shader_parameter("own", mat.albedo_color)
			m.set_shader_parameter("t_skin", load(T + "skin_%d.jpg" % FAN_SKINS[who]))
			m.set_shader_parameter("t_folds", load(T + "folds.jpg"))
			m.set_shader_parameter("far_cut", FAN_NEAR)
			m.set_shader_parameter("hop", hop)
			mesh.surface_set_material(i, m)
		_cache[key] = mesh
	return _cache[key]


## Spectators under `into`, one a transform, with their coats' and hats' colours.
static func crowd(into: Node3D, xforms: Array[Transform3D], coats: Array[Color], hats: Array[Color], seed: int, hop: float, shadows: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var cells := {}
	for i in xforms.size():
		var o := xforms[i].origin
		var key := Vector2i(floori(o.x / 40.0), floori(o.z / 40.0))
		if not cells.has(key):
			cells[key] = []
		var who := rng.randi() % FANS
		var h := hats[i]
		h.a = (who + rng.randf_range(0.03, 0.97)) / FANS
		var b := xforms[i].basis.rotated(Vector3.UP, rng.randf_range(-0.25, 0.25)) * rng.randf_range(0.95, 1.05)
		cells[key].append([who, Transform3D(b, o), coats[i], h])
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _fan_far(hop)
	for key in cells:
		var all: Array = cells[key]
		var box := AABB(all[0][1].origin, Vector3.ZERO)
		for e in all:
			box = box.expand(e[1].origin)
		box = AABB(box.position - Vector3(0.8, 0.2, 0.8), box.size + Vector3(1.6, 2.7, 1.6))
		var far := MultiMeshInstance3D.new()
		far.multimesh = _fan_multi(quad, all)
		far.custom_aabb = box
		far.visibility_range_end = 1100.0
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		into.add_child(far)
		for who in FANS:
			var own: Array = all.filter(func(e: Array) -> bool: return e[0] == who)
			if own.is_empty():
				continue
			var near := MultiMeshInstance3D.new()
			near.multimesh = _fan_multi(_fan_mesh(who, hop), own)
			near.custom_aabb = box
			near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			near.visibility_range_end = FAN_NEAR + 3.0 + box.size.length() * 0.5
			into.add_child(near)


static func _fan_multi(mesh: Mesh, all: Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = all.size()
	for i in all.size():
		mm.set_instance_transform(i, all[i][1])
		mm.set_instance_color(i, all[i][2])
		mm.set_instance_custom_data(i, all[i][3])
	return mm


# ------------------------------------------------------------------ buildings and gear

## The mean colour of each scan: a surface asks for the colour it wants and the scan is tinted to it.
const MEANS := {"plank": Color(0.65, 0.50, 0.34), "iron": Color(0.36, 0.36, 0.37), "paint": Color(0.21, 0.42, 0.89), "burlap": Color(0.55, 0.47, 0.35), "pier": Color(0.38, 0.29, 0.22), "plaster": Color(0.72, 0.71, 0.68), "stone": Color(0.72, 0.71, 0.61), "concrete": Color(0.55, 0.52, 0.44), "sheet": Color(0.35, 0.34, 0.32), "slab": Color(0.42, 0.39, 0.35), "tiles": Color(0.47, 0.48, 0.47)}
## What each kind of surface is made of: scan, tiles a metre, and how it wears.
const STUFF := {
	"concrete": {"scan": "concrete", "scale": 0.35, "rough_lo": 0.7, "rough_hi": 1.0, "stain": 0.5, "stain_col": Color(0.3, 0.31, 0.32), "specular": 0.3},
	"slab": {"scan": "slab", "scale": 0.4, "rough_lo": 0.65, "rough_hi": 1.0, "specular": 0.3},
	"timber": {"scan": "plank", "scale": 0.55, "rough_lo": 0.6, "rough_hi": 1.0, "saturation": 0.8, "specular": 0.3},
	"logs": {"scan": "pier", "scale": 0.7, "rough_lo": 0.65, "rough_hi": 1.0, "saturation": 0.85, "specular": 0.25},
	"plaster": {"scan": "plaster", "scale": 0.4, "rough_lo": 0.75, "rough_hi": 1.0, "stain": 0.35, "stain_col": Color(0.4, 0.4, 0.4), "specular": 0.25},
	"stone": {"scan": "stone", "scale": 0.45, "rough_lo": 0.7, "rough_hi": 1.0, "specular": 0.3},
	"tiles": {"scan": "tiles", "scale": 0.4, "rough_lo": 0.6, "rough_hi": 1.0, "specular": 0.3},
	"sheet": {"scan": "sheet", "scale": 0.45, "rough_lo": 0.35, "rough_hi": 0.75, "metallic": 0.35, "saturation": 0.5, "stain": 0.3},
	"steel": {"scan": "iron", "scale": 1.2, "rough_lo": 0.3, "rough_hi": 0.65, "metallic": 0.8, "scratches": 0.4, "saturation": 0.4},
	"paint": {"scan": "slab", "scale": 0.8, "bump": 0.35, "contrast": 0.35, "rough_lo": 0.32, "rough_hi": 0.7, "scratches": 0.5, "stain": 0.25, "stain_col": Color(0.35, 0.36, 0.38)},
	"plastic": {"scan": "slab", "scale": 1.6, "bump": 0.2, "contrast": 0.2, "rough_lo": 0.3, "rough_hi": 0.6, "scratches": 0.6, "fingers": 0.4},
	"vinyl": {"scan": "burlap", "scale": 3.0, "bump": 0.25, "contrast": 0.35, "rough_lo": 0.35, "rough_hi": 0.6, "scratches": 0.5, "coat": 0.15},
	"cloth": {"scan": "burlap", "scale": 2.2, "rough_lo": 0.8, "rough_hi": 1.0, "specular": 0.2, "contrast": 0.7},
}
## The props' material names, by what they are made of; the colour stays the model's unless one is given.
const NAMES := {
	"stand_concrete": ["concrete", Color(0.6, 0.6, 0.6)], "plinth": ["stone", Color(0.5, 0.5, 0.5)], "timber": ["timber", Color(0.36, 0.24, 0.15)],
	"wood": ["timber", Color(0.46, 0.33, 0.21)], "logs": ["logs", Color(0.36, 0.23, 0.14)], "roof": ["sheet", Color(0.32, 0.34, 0.37)],
	"cladding": ["sheet", Color(0.36, 0.41, 0.48)], "fascia": ["paint", Color(0.09, 0.16, 0.36)], "plaster": ["plaster", Color(0.78, 0.74, 0.66)],
	"steel": ["steel", Color(0.58, 0.6, 0.62)], "dark_steel": ["steel", Color(0.2, 0.21, 0.23)], "scaffold": ["steel", Color(0.5, 0.51, 0.52)],
	"seat_white": ["plastic", Color(0.72, 0.73, 0.75)], "seat_blue": ["plastic", Color(0.1, 0.2, 0.46)],
	"venue_white": ["paint", Color(0.76, 0.77, 0.79)], "venue_blue": ["paint", Color(0.08, 0.17, 0.42)], "venue_red": ["paint", Color(0.55, 0.08, 0.08)],
	"shutter": ["timber", Color(0.16, 0.28, 0.2)], "arch_red": ["vinyl", Color(0.6, 0.07, 0.08)], "arch_white": ["vinyl", Color(0.8, 0.81, 0.83)],
	"pylon_paint": ["paint", Color(0.4, 0.46, 0.48)], "cabin_red": ["paint", Color(0.56, 0.06, 0.07)], "lamp_hood": ["paint", Color(0.18, 0.19, 0.2)],
	"podium": ["paint", Color(0.74, 0.76, 0.79)], "stage_carpet": ["cloth", Color(0.08, 0.14, 0.34)], "tent_white": ["vinyl", Color(0.78, 0.79, 0.8)],
	"tower_skirt": ["vinyl", Color(0.09, 0.16, 0.38)], "canopy": ["vinyl", Color(0.3, 0.32, 0.35)], "crew_jacket": ["cloth", Color(0.5, 0.12, 0.08)],
	"trousers": ["cloth", Color(0.07, 0.07, 0.09)], "beanie": ["cloth", Color(0.12, 0.14, 0.2)], "belfry": ["timber", Color(0.3, 0.2, 0.13)],
	"spire": ["tiles", Color(0.26, 0.28, 0.3)], "snowcat_red": ["paint", Color(0.6, 0.09, 0.05)], "track": ["vinyl", Color(0.05, 0.05, 0.055)],
	"gate_blue": ["paint", Color(0.1, 0.2, 0.46)], "gate_bar": ["plastic", Color(0.62, 0.62, 0.64)], "cauldron": ["steel", Color(0.6, 0.42, 0.24)],
	"cauldron_rim": ["steel", Color(0.66, 0.5, 0.3)], "rifle_wood": ["timber", Color(0.32, 0.18, 0.1)], "bumper": ["vinyl", Color(0.07, 0.07, 0.075)],
}
static var _photo: Photo
static var _made := {}


## A photographed surface of `kind` in the colour asked for.
static func surface(kind: String, col: Color) -> ShaderMaterial:
	var key := kind + col.to_html(false)
	if not _made.has(key):
		if _photo == null:
			_photo = Photo.new(T, STUFF)
		var m := _photo.material(kind).duplicate() as ShaderMaterial
		var mean: Color = MEANS[STUFF[kind]["scan"]]
		var grey := mean.get_luminance()
		var sat: float = 0.35 if kind in ["paint", "plastic", "vinyl", "concrete", "cloth", "steel", "sheet"] else STUFF[kind].get("saturation", 1.0)
		m.set_shader_parameter("mean", mean)
		m.set_shader_parameter("saturation", sat)
		var base := Color(lerpf(grey, mean.r, sat), lerpf(grey, mean.g, sat), lerpf(grey, mean.b, sat)).srgb_to_linear()
		var want := col.srgb_to_linear()
		m.set_shader_parameter("tint", Color(want.r / maxf(base.r, 0.02), want.g / maxf(base.g, 0.02), want.b / maxf(base.b, 0.02)).linear_to_srgb())
		m.set_shader_parameter("world", true)
		_made[key] = m
	return _made[key]


## The material for a prop's part by its name in the model; null keeps the model's own.
static func part(name: String) -> Material:
	name = name.get_slice(".", 0)
	if name == "snow":
		return snow({"bump_scale": 1.0})
	if name in ["window", "glass"]:
		if not _made.has("window"):
			var g := _plain(Color(0.05, 0.07, 0.09), 0.06, 0.55)
			_made["window"] = g
		return _made["window"]
	if NAMES.has(name):
		return surface(NAMES[name][0], NAMES[name][1])
	return null


## The launcher's floating objects: the same surfaces, fixed to the model instead of the world, for these tumble.
static func dress(root: Node, name := "") -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if name == "bobsled":
			_paint_bob(mi, Color(0.72, 0.05, 0.06), Color(0.08, 0.16, 0.5), 7)
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var id := src.resource_name.get_slice(".", 0) if src else ""
			var m: Material = null
			if id == "snow":
				m = _plain(Color(0.86, 0.89, 0.93), 0.8)
			else:
				m = part(id)
				if NAMES.has(id):
					m = m.duplicate()
					(m as ShaderMaterial).set_shader_parameter("world", false)
			if m:
				mi.set_surface_override_material(i, m)
