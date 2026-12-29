class_name DriftPlace
extends Node3D
## Where a course stands: six real places, one a theme (a workshop, a drawing room, a garden terrace, a bar at night, a
## foundry, a snowy park at dusk). The course is a toy, one cell 27 mm across, on posts above the bench, the parquet or the
## snow, among scanned things of their true size. Which thing lies where is drawn by lot (seeded by the course), never
## through the course nor between it and the camera.

const M := "res://games/marbledrift/art/models/"
const GROUND := -9.0          ## how far below the course's lowest level the ground lies
const KEY_AZ := 250.0         ## where the main light comes from: behind and to the side of what the camera sees

## az: where the photograph's own main light stands; el: its height here, raised a little so that the course's shadow falls in
## view. The surroundings are turned to bring it to KEY_AZ
const PLACES := [
	{"name": "workshop", "hdr": "workshop", "az": 163.0, "el": 66.0, "env_energy": 1.0, "sun": Color(1.0, 0.93, 0.82), "sun_energy": 1.9, "amb": Color(0.62, 0.58, 0.55),
		"pale": Color(0.97, 0.9, 0.8), "dark": Color(0.62, 0.42, 0.29), "glass_col": Color(0.62, 0.86, 1.0),
		"ground": {"scan": "bench", "mean": Color(0.5, 0.33, 0.18), "scale": 0.0155, "tint": Color(0.8, 0.78, 0.74), "contrast": 1.1, "saturation": 0.8, "bump": 1.4, "rough_lo": 0.45, "rough_hi": 0.85, "scratches": 0.8, "detail_scale": 0.03},
		"things": [["plane", 1], ["saw", 1], ["mallet", 1, "flat"], ["tape", 1], ["drill", 1, "flat"], ["screwdriver", 2, "flat"], ["shaving_0", 22], ["shaving_1", 34], ["shaving_2", 22]]},
	{"name": "salon", "hdr": "salon", "az": 227.0, "el": 60.0, "env_energy": 0.75, "sun": Color(1.0, 0.95, 0.88), "sun_energy": 1.7, "amb": Color(0.85, 0.75, 0.62),
		"pale": Color(0.97, 0.9, 0.8), "dark": Color(0.3, 0.42, 0.62), "glass_col": Color(0.65, 1.0, 0.8),
		"ground": {"scan": "parquet", "mean": Color(0.572, 0.439, 0.302), "scale": 0.0115, "tint": Color(0.72, 0.6, 0.48), "rough_lo": 0.25, "rough_hi": 0.55, "scratches": 0.5, "detail_scale": 0.03, "coat": 0.4, "coat_rough": 0.2},
		"things": [["tea", 1], ["chess", 1], ["duck", 1], ["clock", 1], ["sungka", 1], ["spectacles", 1], ["watch", 1, "flat"]]},
	{"name": "garden", "hdr": "garden", "az": 216.0, "el": 58.0, "env_energy": 0.8, "sun": Color(1.0, 0.95, 0.86), "sun_energy": 2.6, "amb": Color(0.66, 0.72, 0.8),
		"pale": Color(0.97, 0.9, 0.8), "dark": Color(0.36, 0.5, 0.3), "glass_col": Color(1.0, 0.86, 0.6),
		"ground": {"scan": "stone", "mean": Color(0.467, 0.399, 0.285), "scale": 0.0105, "bump": 1.5, "tint": Color(0.95, 0.95, 0.98), "saturation": 0.8, "rough_lo": 0.7, "rough_hi": 1.0, "specular": 0.3},
		"things": [["potted", 2], ["pot", 2], ["watering", 1], ["gnome", 1], ["trowel", 1], ["gloves", 1], ["apple", 5], ["stone", 6], ["bark", 1]]},
	{"name": "bar", "hdr": "bar", "az": 298.0, "el": 64.0, "env_energy": 0.5, "sun": Color(1.0, 0.86, 0.68), "sun_energy": 1.6, "amb": Color(0.85, 0.68, 0.5),
		"pale": Color(0.98, 0.9, 0.78), "dark": Color(0.55, 0.13, 0.09), "glass_col": Color(1.0, 0.55, 0.45),
		"ground": {"scan": "bar", "mean": Color(0.243, 0.099, 0.041), "scale": 0.1, "tint": Color(1.2, 1.3, 1.35), "contrast": 0.8, "saturation": 0.75, "rough_lo": 0.3, "rough_hi": 0.55, "scratches": 0.7, "detail_scale": 0.05, "coat": 0.25, "coat_rough": 0.2},
		"things": [["goblets", 2], ["lemon", 4], ["lighter", 1], ["candle", 1], ["watch", 1, "flat"], ["bowl", 1]]},
	{"name": "foundry", "hdr": "foundry", "az": 79.0, "el": 66.0, "env_energy": 0.8, "sun": Color(0.93, 0.96, 1.0), "sun_energy": 1.7, "amb": Color(0.7, 0.71, 0.72),
		"pale": Color(0.95, 0.9, 0.82), "dark": Color(0.2, 0.19, 0.19), "glass_col": Color(1.0, 0.8, 0.4),
		"ground": {"scan": "plate", "mean": Color(0.334, 0.283, 0.243), "scale": 0.02, "tint": Color(0.95, 0.95, 0.96), "metallic": 0.55, "rough_lo": 0.35, "rough_hi": 0.8, "scratches": 0.9, "detail_scale": 0.03},
		"things": [["wrench", 1, "flat"], ["spanner", 2], ["vice", 1], ["pipe_wrench", 1, "flat"], ["hammer", 1, "flat"], ["oil", 1], ["screwdriver", 1, "flat"], ["hexnut", 34]]},
	{"name": "winter", "hdr": "winter", "az": 251.0, "el": 50.0, "env_energy": 0.42, "sun": Color(0.62, 0.74, 1.0), "sun_energy": 0.8, "amb": Color(0.62, 0.76, 1.0),
		"pale": Color(0.95, 0.92, 0.88), "dark": Color(0.2, 0.36, 0.42), "glass_col": Color(0.75, 0.8, 1.0),
		"ground": {"scan": "snow", "mean": Color(0.614, 0.606, 0.585), "scale": 0.014, "tint": Color(1.2, 1.22, 1.26), "saturation": 0.4, "contrast": 0.75, "rough_lo": 0.6, "rough_hi": 0.95, "bump": 1.3},
		"things": [["lantern", 3], ["branches", 1], ["bucket", 1], ["stone", 6], ["bark", 1], ["shaving_0", 0]]},
]

var place: Dictionary
var ground_y := GROUND


static func of(theme: int) -> Dictionary:
	var p: Dictionary = PLACES[posmod(theme, PLACES.size())].duplicate()
	p["turn"] = fposmod(p["az"] - KEY_AZ, 360.0)
	return p


## Towards the main light.
static func sun_dir(p: Dictionary) -> Vector3:
	var a := deg_to_rad(KEY_AZ)
	var e := deg_to_rad(p["el"])
	return Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))


func environment() -> Environment:
	var env := Photo.environment(DriftPhoto.T + place["hdr"] + ".hdr", place["env_energy"], 1.0, place["turn"])
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.8
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 1.06
	env.ssao_radius = 0.7
	env.ssao_intensity = 2.0
	return env


func light(sun: DirectionalLight3D) -> void:
	sun.look_at_from_position(Vector3.ZERO, -sun_dir(place), Vector3.UP)
	sun.light_color = place["sun"]
	sun.light_energy = place["sun_energy"]
	sun.light_angular_distance = 3.5
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.3
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.42
	sun.directional_shadow_max_distance = 95.0


func build(theme: int, c: DriftCourse) -> void:
	place = of(theme)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 260)
	g.mesh = pm
	g.position = Vector3(c.w * 0.5, ground_y, c.h * 0.5)
	var k: Dictionary = place["ground"].duplicate()
	k["level"] = true
	k["edge"] = 0.0
	k["dirt"] = 0.0
	g.material_override = Photo.new(DriftPhoto.T, {"ground": k}).material("ground")
	add_child(g)
	_shade(c)
	_posts(c)
	_things(theme, c)


func _model(name: String) -> Node3D:
	var n: Node3D = (load(M + name + ".glb") as PackedScene).instantiate()
	DriftPhoto.dress(n, name)
	return n


## The broad shade the course throws on the ground from all of the sky but the sun.
func _shade(c: DriftCourse) -> void:
	var pad := 14
	var img := Image.create(c.w + pad * 2, c.h + pad * 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for z in c.h:
		for x in c.w:
			if c.kind(x, z) != "_":
				var up := c.vertex(x, z) - ground_y
				img.set_pixel(x + pad, z + pad, Color(0, 0, 0, clampf(1.25 - up * 0.028, 0.35, 1.0) * (0.35 if c.kind(x, z) == "=" else 1.0)))
	var w := img.get_width()
	var h := img.get_height()
	for i in 2:                                    # down and up again: a soft blur
		img.resize(maxi(w / 7, 2), maxi(h / 7, 2), Image.INTERPOLATE_LANCZOS)
		img.resize(w, h, Image.INTERPOLATE_CUBIC)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = Color(1, 1, 1, 0.8)
	var q := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, h)
	q.mesh = pm
	q.material_override = m
	q.position = Vector3(c.w * 0.5, ground_y + 0.02, c.h * 0.5)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)


## The posts: a corbel under the course, a dowel, a turned foot. Not under glass, nor where a lower part of the course runs.
func _posts(c: DriftCourse) -> void:
	var tops: Array[Vector3] = []
	for z in range(1, c.h - 1):
		for x in range(1, c.w - 1):
			if c.kind(x, z) in ["_", "="] or c.kind(x - 1, z) in ["_", "="] or c.kind(x, z - 1) in ["_", "="]:
				continue
			var p := Vector3(x, c.vertex(x, z), z)
			var free := true
			for t in tops:
				if Vector2(t.x - p.x, t.z - p.z).length() < 6.5:
					free = false
					break
			if free:
				tops.append(p)
	var rod := CylinderMesh.new()
	rod.top_radius = 0.15
	rod.bottom_radius = 0.15
	rod.height = 1.0
	rod.radial_segments = 24
	rod.rings = 1
	# rails between neighbours, low down, where the posts are long
	for i in tops.size():
		for j in range(i + 1, tops.size()):
			var a := tops[i]
			var b := tops[j]
			var flat := Vector2(a.x - b.x, a.z - b.z)
			if flat.length() < 8.5 and minf(a.y, b.y) - ground_y > 11.0:
				var rail := MeshInstance3D.new()
				rail.mesh = rod
				rail.material_override = DriftPhoto.photo().material(["dowel", "dowel_b", "dowel_c"][(i * 5 + j) % 3])
				var y := ground_y + 3.2 + float((i * 7 + j) % 3) * 0.9
				var from := Vector3(a.x, y, a.z)
				var to := Vector3(b.x, y, b.z)
				rail.position = (from + to) * 0.5
				var dir := (to - from).normalized()
				rail.basis = Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(0.62, from.distance_to(to), 0.62))
				add_child(rail)
	for t in tops:
		var low := INF
		for z in range(int(t.z) - 1, int(t.z) + 1):       # a slope: the corbel meets the lowest side
			for x in range(int(t.x) - 1, int(t.x) + 1):
				low = minf(low, minf(minf(c.vertex(x, z), c.vertex(x + 1, z)), minf(c.vertex(x, z + 1), c.vertex(x + 1, z + 1))))
		var y := minf(t.y, low + 0.35) - 1.15
		var h := _model("post_head")
		h.position = Vector3(t.x, y + 0.02, t.z)
		add_child(h)
		var f := _model("post_foot")
		f.position = Vector3(t.x, ground_y, t.z)
		add_child(f)
		var r := MeshInstance3D.new()
		r.mesh = rod
		r.material_override = DriftPhoto.photo().material(["dowel", "dowel_c", "dowel_b"][int(t.x * 3 + t.z) % 3])
		var a := ground_y + 0.45
		var b := y - 0.58
		r.position = Vector3(t.x, (a + b) * 0.5, t.z)
		r.scale = Vector3(1, b - a, 1)
		add_child(r)


func _things(theme: int, c: DriftCourse) -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 77 + theme * 13
	var taken: Array[Vector3] = []          # x, z, radius
	for t in place["things"]:
		var small: bool = t[1] > 8
		for i in int(t[1]):
			var name: String = t[0]
			var n := _potted() if name == "potted" else _model(name if name.begins_with("shaving") or name == "hexnut" else "set_" + name)
			var box := AABB()
			for m in n.find_children("*", "MeshInstance3D", true, false):
				var b: AABB = _within(m, n) * (m as MeshInstance3D).get_aabb()
				box = box.merge(b) if box.size != Vector3.ZERO else b
			var lay := Basis.IDENTITY
			if t.size() > 2:
				lay = Basis(Vector3.RIGHT, PI * 0.5)
			elif name == "hexnut" and rnd.randf() < 0.2:
				lay = Basis(Vector3.RIGHT, PI * 0.5)
			var lying := Transform3D(lay, Vector3.ZERO) * box
			var rad := Vector2(lying.size.x, lying.size.z).length() * 0.5 * (0.8 if not small else 1.0)
			var best := Vector2.INF
			var score := -INF
			for k in 60:
				var p := Vector2(rnd.randf_range(-13, c.w + 13), rnd.randf_range(-6, c.h + 9))
				var s := _room(c, p, rad, ground_y + lying.size.y, taken, small)
				if s > -INF:
					s += rnd.randf() * 6.0
				if s > score:
					score = s
					best = p
			if best == Vector2.INF:
				n.free()
				continue
			taken.append(Vector3(best.x, best.y, rad))
			var turn := Basis(Vector3.UP, rnd.randf() * TAU)
			if name.begins_with("shaving"):         # each its own size, and lying as it fell
				turn = turn * Basis(Vector3.RIGHT, rnd.randf_range(-0.3, 0.3)).scaled(Vector3(rnd.randf_range(0.7, 1.3), rnd.randf_range(0.6, 1.0), rnd.randf_range(0.7, 1.4)) * rnd.randf_range(0.45, 1.1))
			n.basis = turn * lay
			var mid := lying.get_center()
			n.position = Vector3(best.x, ground_y - lying.position.y, best.y) - turn * Vector3(mid.x, 0, mid.z)
			if place["name"] == "winter" and name != "lantern":         # sunk into the snow
				n.position.y -= lying.size.y * (0.22 if name != "bucket" else 0.05)
			add_child(n)
			if name == "lantern" or name == "candle":
				var l := OmniLight3D.new()
				l.light_color = Color(1.0, 0.7, 0.34)
				l.light_energy = 42.0 if name == "lantern" else 14.0
				l.omni_range = 20.0
				l.omni_attenuation = 1.4
				l.position = Vector3(best.x, ground_y + lying.size.y * (0.42 if name == "lantern" else 1.05), best.y)
				l.shadow_enabled = false
				add_child(l)
				if name == "lantern":
					var fl := MeshInstance3D.new()
					var cm := SphereMesh.new()
					cm.radius = 0.32
					cm.height = 1.5
					fl.mesh = cm
					var fm := StandardMaterial3D.new()
					fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					fm.albedo_color = Color(6.0, 3.0, 0.9)
					fl.material_override = fm
					fl.position = l.position
					fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(fl)


func _within(n: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while n != root:
		t = n.transform * t
		n = n.get_parent()
	return t


## A plant in a clay pot.
func _potted() -> Node3D:
	var root := Node3D.new()
	root.add_child(_model("set_pot"))
	var soil := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.9
	cm.bottom_radius = 3.6
	cm.height = 0.6
	soil.mesh = cm
	soil.position.y = 6.6
	soil.material_override = Photo.new(DriftPhoto.T, {"soil": {"scan": "cork", "mean": Color(0.758, 0.511, 0.288), "tint": Color(0.1, 0.075, 0.055), "scale": 0.16, "contrast": 2.0, "bump": 2.0, "rough_lo": 0.9, "rough_hi": 1.0, "edge": 0.0, "dirt": 0.0}}).material("soil")
	root.add_child(soil)
	var f := _model("set_fern")
	f.scale = Vector3.ONE * 0.62
	f.position.y = 6.7
	root.add_child(f)
	return root


## Is there room at p for something this wide whose top reaches `top`? -INF, or the better the nearer to the course.
func _room(c: DriftCourse, p: Vector2, rad: float, top: float, taken: Array[Vector3], small: bool) -> float:
	for t in taken:
		if Vector2(t.x, t.y).distance_to(p) < t.z + rad + (0.2 if small else 1.0):
			return -INF
	var near := INF
	for z in c.h:
		for x in c.w:
			if c.kind(x, z) == "_":
				continue
			var q := Vector2(x + 0.5, z + 0.5)
			var y := c.vertex(x, z)
			var d := q.distance_to(p)
			near = minf(near, d - rad)
			if d < rad + 1.2 and top > y - 2.4:
				return -INF
			# the camera looks from +x +z, 48 degrees down: what it sees of the course must stay clear
			var w := p - q
			var along := (w.x + w.y) * 0.7071
			var across := absf(w.x - w.y) * 0.7071
			if along > 0.0 and across < rad + 2.0 and top > y + maxf(0.0, along - rad) * 0.9:
				return -INF
	return -absf(near - 2.0)
