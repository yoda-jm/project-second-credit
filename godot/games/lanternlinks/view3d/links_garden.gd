class_name LinksGarden
extends Node3D
## The lantern garden round the course: the sky dome (sun or moon, clouds, stars, far hills with a town), the lawn,
## and round each hole its dressing: lantern posts whose paper lanterns are real lights, string lights swinging
## between them, two floodlights for the night, trees, shrubs, rocks, stone lanterns, a bench, a gazebo or a
## fountain, flowers in the beds, fireflies. The round runs from golden hour (hole 1) into the night (the last
## hole): `set_time` moves the sun, the sky, the fog and the lights along that evening, smoothly.

const H = preload("res://games/lanternlinks/engine/links_hole.gd")
const C = preload("res://games/lanternlinks/view3d/links_course.gd")
const M := "res://games/lanternlinks/art/models/"
const SH := "res://games/lanternlinks/shaders/"
const LANTERN := Color(1.0, 0.66, 0.36)
const SUNWARD := Vector2(-0.77, -0.64)   ## where the sun stands at the start of the evening
const TURN := 0.0            ## which way the photographed dusk faces: its bright side where the sun goes down


var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_mat: ShaderMaterial
var _we: WorldEnvironment
var _dome: MeshInstance3D
var _dress: Node3D
var _lights: Array[OmniLight3D] = []
var _floods: Array[SpotLight3D] = []
var _glows: Array[Material] = []       ## lantern paper, bulbs, windows: brighter as night falls
var _bulbs: MultiMeshInstance3D
var _flies: CPUParticles3D
var _scenes := {}
var _tod := 0.0
var _tod_target := 0.0
var _time := 0.0
var _course: LinksCourse
var _lawn: Array[MeshInstance3D] = []


func build() -> void:
	env = Photo.environment(LinksPhoto.T + "dusk.hdr", 1.0, 1.0, -62.0)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.1, 0.15)
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.7
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.1
	env.ssao_radius = 0.3
	env.ssao_intensity = 4.0
	env.ssr_enabled = not Look.compat()
	env.ssr_max_steps = 48
	_we = WorldEnvironment.new()
	_we.environment = env
	add_child(_we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.8
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 25.0
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.rotation_degrees = Vector3(-38, 150, 0)
	add_child(moon)
	# the sky dome, drawn behind everything
	_dome = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 400.0
	sm.height = 800.0
	sm.radial_segments = 48
	sm.rings = 24
	_dome.mesh = sm
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load(SH + "links_dusk.gdshader")
	sky_mat.set_shader_parameter("view", load(LinksPhoto.T + "dusk_sky.jpg"))
	sky_mat.set_shader_parameter("turn", TURN)
	_dome.material_override = sky_mat
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dome)
	# the lawn: a disc of it close by, then a ring that melts into the photographed park
	var code: String = (load(SH + "links_lawn.gdshader") as Shader).code
	for ring in 2:
		var lawn := MeshInstance3D.new()
		if ring == 0:
			var pm := PlaneMesh.new()
			pm.size = Vector2(34, 34)
			lawn.mesh = pm
		else:
			lawn.mesh = _ring(17.0, 60.0)
		var lm := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = code.replace("//FADE", "") if ring == 1 else code
		lm.shader = sh
		for m in ["col", "nrm", "rgh"]:
			lm.set_shader_parameter("t_" + m, load(LinksPhoto.T + "lawn_" + m + ".jpg"))
		lawn.material_override = lm
		lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lawn)
		_lawn.append(lawn)
	_dress = Node3D.new()
	add_child(_dress)
	_flies = CPUParticles3D.new()
	_flies.amount = 60
	_flies.lifetime = 6.0
	_flies.preprocess = 6.0
	_flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_flies.direction = Vector3(0, 1, 0)
	_flies.spread = 180.0
	_flies.initial_velocity_min = 0.05
	_flies.initial_velocity_max = 0.2
	_flies.gravity = Vector3.ZERO
	_flies.scale_amount_min = 0.6
	_flies.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.022
	_flies.mesh = q
	_flies.material_override = Fx.material("glow", Color(0.85, 1.0, 0.45))
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.5, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.2), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	_flies.color_ramp = fade
	add_child(_flies)
	set_time(0.0, true)


## A square frame of ground from `r` out to `far` (half sizes).
func _ring(r: float, far: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for k in 4:
		var a: Vector2 = c[k]
		var b: Vector2 = c[(k + 1) % 4]
		for v: Vector2 in [a * far, b * far, b * r, a * far, b * r, a * r]:
			st.set_normal(Vector3.UP)
			st.set_uv(v)
			st.add_vertex(Vector3(v.x, 0, v.y))
	st.generate_tangents()
	return st.commit()


func _scene(name: String) -> PackedScene:
	if not _scenes.has(name):
		var path := M + name + ".glb"
		_scenes[name] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[name]


func _inst(name: String) -> Node3D:
	var s: PackedScene = _scene(name)
	if s == null:
		return null
	var n: Node3D = s.instantiate()
	LinksPhoto.dress(n, name)
	return n


## Dresses the garden round a hole (deterministic per hole).
func dress(course: LinksCourse, index: int) -> void:
	_course = course
	for c in _dress.get_children():
		c.queue_free()
	_lights.clear()
	_floods.clear()
	_glows.clear()
	var hole := course.hole
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + index * 77
	var w := hole.w * H.CELL
	var h := hole.h * H.CELL
	var centre := Vector3(w * 0.5, C.GROUND, h * 0.5)
	var box := Rect2(0, 0, w, h)
	for l in _lawn:
		l.position = centre
		(l.material_override as ShaderMaterial).set_shader_parameter("box", Vector4(0, 0, w, h))
	# lantern posts on the lawn round the course, every ~2.8 m, and string lights between them
	var ring := box.grow(1.5)
	var perim := 2.0 * (ring.size.x + ring.size.y)
	var n := maxi(6, roundi(perim / 2.8))
	var posts: Array[Vector3] = []
	for k in n:
		var t := (k + 0.5) / n * perim
		var p := _perimeter(ring, t)
		var post := _inst("lantern_post")
		var lamp_at := Vector3(p.x, C.GROUND + 1.82, p.y)
		if post:
			post.position = Vector3(p.x, C.GROUND, p.y)
			# the arm reaches towards the course
			var to := Vector2(w * 0.5, h * 0.5) - p
			post.rotation.y = -to.angle()
			_dress.add_child(post)
			_glow_of(post)
			var lan := post.find_child("lantern", true, false) as Node3D
			if lan:
				lamp_at = lan.global_position if lan.is_inside_tree() else post.position + Basis(Vector3.UP, post.rotation.y) * Vector3(0.4, 1.7, 0)
				lan.set_meta("sway", rng.randf() * TAU)
		else:
			var pole := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.04
			cm.bottom_radius = 0.05
			cm.height = 1.9
			pole.mesh = cm
			pole.position = Vector3(p.x, C.GROUND + 0.95, p.y)
			pole.material_override = Pbr.material("planks", Color(0.5, 0.35, 0.25))
			_dress.add_child(pole)
			var lan2 := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.16
			sp.height = 0.3
			lan2.mesh = sp
			var lm := StandardMaterial3D.new()
			lm.albedo_color = LANTERN
			lm.emission_enabled = true
			lm.emission = LANTERN
			lan2.material_override = lm
			_glows.append(lm)
			lan2.position = lamp_at
			_dress.add_child(lan2)
		posts.append(lamp_at - Vector3(0, 0.1, 0))
		var l := OmniLight3D.new()
		l.light_color = LANTERN
		l.omni_range = 5.5
		l.omni_attenuation = 1.4
		l.position = lamp_at - Vector3(0, 0.05, 0)
		l.shadow_enabled = k % 3 == 0 and not Look.compat()
		l.light_specular = 0.6
		_dress.add_child(l)
		_lights.append(l)
	_string_lights(posts, rng)
	# two floodlights on tall poles at opposite corners keep the course readable at night
	for corner in [Vector2(-1.6, -1.6), Vector2(w + 1.6, h + 1.6)]:
		var pole2 := MeshInstance3D.new()
		var cm2 := CylinderMesh.new()
		cm2.top_radius = 0.05
		cm2.bottom_radius = 0.07
		cm2.height = 4.2
		pole2.mesh = cm2
		pole2.material_override = LinksPhoto.photo().material("iron")
		pole2.position = Vector3(corner.x, C.GROUND + 2.1, corner.y)
		_dress.add_child(pole2)
		var s := SpotLight3D.new()
		s.position = Vector3(corner.x, C.GROUND + 4.2, corner.y)
		s.look_at_from_position(s.position, Vector3(w * 0.5, 0, h * 0.5), Vector3.UP)
		s.spot_range = 16.0
		s.spot_angle = 42.0
		s.spot_angle_attenuation = 0.8
		s.light_color = Color(1.0, 0.9, 0.78)
		s.shadow_enabled = not Look.compat()
		s.shadow_blur = 2.0
		_dress.add_child(s)
		_floods.append(s)
		# the lamp: a dark housing with a glowing lens facing the course
		var head := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.26, 0.2, 0.16)
		head.mesh = bm
		head.material_override = LinksPhoto.photo().material("iron")
		head.position = s.position
		head.rotation = s.rotation
		_dress.add_child(head)
		var lens := MeshInstance3D.new()
		var lm2 := BoxMesh.new()
		lm2.size = Vector3(0.2, 0.14, 0.01)
		lens.mesh = lm2
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color(1.0, 0.95, 0.85)
		hm.emission_enabled = true
		hm.emission = Color(1.0, 0.92, 0.8)
		lens.material_override = hm
		_glows.append(hm)
		lens.position = Vector3(0, 0, -0.085)
		head.add_child(lens)
	# trees further out, shrubs and rocks near the course, garden pieces
	var placed: Array[Vector2] = []
	for k in 16:
		var p2 := _around(box, rng, 6.4, 14.0, placed, 2.6)
		if p2.x > -1000.0:
			_put(["tree_jacaranda", "tree_oak", "tree_slim"][rng.randi() % 3], p2, rng, rng.randf_range(0.85, 1.25))
	for k in 18:
		var p3 := _around(box, rng, 0.7, 3.0, placed, 0.9)
		if p3.x > -1000.0:
			_put(["bush_round", "bush_tall", "bush_round"][rng.randi() % 3] if rng.randf() < 0.75 else ["rock_a", "rock_b", "rock_c"][rng.randi() % 3], p3, rng, rng.randf_range(0.8, 1.3))
	for name in ["stone_lantern", "stone_lantern", "bench", "gazebo" if index % 2 == 0 else "fountain"]:
		var r0 := 1.2 if name != "gazebo" and name != "fountain" else 5.0
		var p4 := _around(box, rng, r0, r0 + 2.5, placed, 1.8 if r0 < 3.0 else 3.5)
		if p4.x > -1000.0:
			var node := _put(name, p4, rng, 1.0)
			if node and name in ["bench", "gazebo"]:
				node.look_at(Vector3(centre.x, node.position.y, centre.z), Vector3.UP, true)
			if node and name == "stone_lantern":
				var sl := OmniLight3D.new()
				sl.light_color = LANTERN
				sl.omni_range = 2.2
				sl.position = node.position + Vector3(0, 0.62, 0)
				_dress.add_child(sl)
				_lights.append(sl)
	_flowers(hole, rng)
	_grass(box, hole, rng)
	if not Look.compat():
		_blades(box, rng)
	_flies.position = Vector3(w * 0.5, 0.5, h * 0.5)
	_flies.emission_box_extents = Vector3(w * 0.5 + 2.0, 0.8, h * 0.5 + 2.0)
	set_time(_tod_target, true)


func _perimeter(r: Rect2, t: float) -> Vector2:
	var a := r.size.x
	var b := r.size.y
	t = fposmod(t, 2.0 * (a + b))
	if t < a:
		return r.position + Vector2(t, 0)
	if t < a + b:
		return r.position + Vector2(a, t - a)
	if t < 2.0 * a + b:
		return r.position + Vector2(a - (t - a - b), b)
	return r.position + Vector2(0, b - (t - 2.0 * a - b))


## A random spot on the lawn between r0 and r1 from the course's rectangle, clear of what is already there.
func _around(box: Rect2, rng: RandomNumberGenerator, r0: float, r1: float, placed: Array[Vector2], gap: float) -> Vector2:
	for attempt in 24:
		var p := Vector2(rng.randf_range(box.position.x - r1, box.end.x + r1), rng.randf_range(box.position.y - r1, box.end.y + r1))
		var q := p.clamp(box.position, box.end)
		var d := p.distance_to(q)
		if d < r0 or d > r1:
			continue
		# nothing big between the evening sun and the course
		if r1 > 6.0 and (p - box.get_center()).normalized().dot(SUNWARD) > 0.8:
			continue
		if placed.any(func(o): return o.distance_to(p) < gap):
			continue
		placed.append(p)
		return p
	return Vector2(-10000, 0)


func _put(name: String, p: Vector2, rng: RandomNumberGenerator, s: float) -> Node3D:
	var n := _inst(name)
	if n == null:
		return null
	n.position = Vector3(p.x, C.GROUND, p.y)
	n.rotation.y = rng.randf() * TAU
	n.scale = Vector3.ONE * s
	_dress.add_child(n)
	_glow_of(n)
	return n


func _glow_of(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s)
			if m is StandardMaterial3D and m.resource_name.contains("glow") and not _glows.has(m):
				_glows.append(m)


## Bulbs strung between the lantern posts, sagging in catenaries; warm white with a few pastel ones.
func _string_lights(posts: Array[Vector3], rng: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sp := SphereMesh.new()
	sp.radius = 0.016
	sp.height = 0.04
	sp.radial_segments = 8
	sp.rings = 4
	mm.mesh = sp
	var pts: Array[Vector3] = []
	var cols: Array[Color] = []
	var wire := SurfaceTool.new()
	wire.begin(Mesh.PRIMITIVE_LINES)
	for k in posts.size():
		var a := posts[k]
		var b := posts[(k + 1) % posts.size()]
		var n := maxi(3, int(a.distance_to(b) / 0.32))
		var prev := a
		for s in n + 1:
			var f := float(s) / n
			var p := a.lerp(b, f) - Vector3(0, sin(f * PI) * 0.28, 0)
			wire.add_vertex(prev)
			wire.add_vertex(p)
			prev = p
			if s > 0 and s < n:
				pts.append(p - Vector3(0, 0.03, 0))
				var c := Color.WHITE * rng.randf_range(0.7, 1.0)
				cols.append(c)
	mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_transform(i, Transform3D(Basis(), pts[i]))
		mm.set_instance_color(i, cols[i])
	_bulbs = MultiMeshInstance3D.new()
	_bulbs.multimesh = mm
	var bm := StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	bm.emission_enabled = true
	bm.emission = Color(1, 1, 1)
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bulbs.material_override = bm
	_bulbs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dress.add_child(_bulbs)
	var wm := MeshInstance3D.new()
	wm.mesh = wire.commit()
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.05, 0.05, 0.05)
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.material_override = wmat
	_dress.add_child(wm)


## A crowd of one scanned plant.
func _crowd(name: String, xs: Array[Transform3D], shadows := true) -> void:
	if xs.is_empty():
		return
	var src := _inst(name)
	var list := src.find_children("*", "MeshInstance3D", true, false)
	if src is MeshInstance3D:
		list.append(src)
	var one := list[0] as MeshInstance3D
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = one.mesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = one.get_surface_override_material(0)
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dress.add_child(mi)
	src.free()


## The beds (the wall cells): ground cover with flowers coming through it, planted in drifts of one kind.
func _flowers(hole: LinksHole, rng: RandomNumberGenerator) -> void:
	var xs := {}
	for n in ["clover_a", "clover_b", "gazania_a", "gazania_b", "periwinkle_a", "periwinkle_b", "mauve_a", "grass_a", "grass_c"]:
		var a: Array[Transform3D] = []
		xs[n] = a
	var drift := FastNoiseLite.new()
	drift.seed = rng.randi() % 10000
	drift.frequency = 0.16
	for y in hole.h:
		for x in hole.w:
			if hole.kind[y * hole.w + x] != H.WALL:
				continue
			var bed := _course._bed(x, y) if _course else H.CELL
			for k in 3:
				var p := Vector2(x + 0.5 + rng.randf_range(-0.2, 0.2), y + 0.5 + rng.randf_range(-0.2, 0.2)) * H.CELL
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.32, 0.7))
				xs[["clover_a", "clover_b"][rng.randi() % 2]].append(Transform3D(b, Vector3(p.x, bed - 0.012, p.y)))
			var v := drift.get_noise_2d(x, y)
			for k in 3:
				var g := Vector2(x + rng.randf(), y + rng.randf()) * H.CELL
				xs[["grass_a", "grass_c"][k % 2]].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 1.1)), Vector3(g.x, bed - 0.006, g.y)))
			if rng.randf() < 0.16:      # a little evergreen now and then
				var low: Node3D = _inst(["bush_round", "bush_tall"][rng.randi() % 2])
				low.position = Vector3((x + 0.5) * H.CELL, bed - 0.02, (y + 0.5) * H.CELL)
				low.rotation.y = rng.randf() * TAU
				low.scale = Vector3.ONE * rng.randf_range(0.22, 0.36)
				_dress.add_child(low)
				continue
			var kinds: Array = ["gazania_a", "gazania_b"] if v < -0.08 else (["periwinkle_a", "periwinkle_b"] if v < 0.12 else ["mauve_a", "mauve_a"])
			for k in (2 if rng.randf() < 0.75 else 0):
				var p2 := Vector2(x + 0.5 + rng.randf_range(-0.22, 0.22), y + 0.5 + rng.randf_range(-0.22, 0.22)) * H.CELL
				var b2 := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.55, 1.15))
				xs[kinds[k]].append(Transform3D(b2, Vector3(p2.x, bed - 0.004, p2.y)))
	for n in xs:
		_crowd(n, xs[n], not n.begins_with("clover") and not n.begins_with("grass"))


## Short blades all over the lawn round the course: tufts in squares of 2 m, so that what the camera cannot see costs nothing.
func _blades(box: Rect2, rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 13:
		var a := rng.randf() * TAU
		var at := Vector3(cos(a), 0, sin(a)) * rng.randf() * 0.05
		var tall := rng.randf_range(0.04, 0.085)
		var lean := Vector3(cos(a * 3.1), 0, sin(a * 3.1)) * tall * rng.randf_range(0.2, 0.8)
		var side := Vector3(cos(a * 5.3), 0, sin(a * 5.3)) * 0.0036
		var u := rng.randf()
		var mid := at + lean * 0.35 + Vector3(0, tall * 0.6, 0)
		var tip := at + lean + Vector3(0, tall, 0)
		for v in [[at - side, 0.0], [at + side, 0.0], [mid + side * 0.8, 0.6], [at - side, 0.0], [mid + side * 0.8, 0.6], [mid - side * 0.8, 0.6],
				[mid - side * 0.8, 0.6], [mid + side * 0.8, 0.6], [tip, 1.0]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u, v[1]))
			st.add_vertex(v[0])
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load(SH + "links_blade.gdshader")
	for m in ["col", "nrm", "rgh"]:
		mat.set_shader_parameter("t_" + m, load(LinksPhoto.T + "lawn_" + m + ".jpg"))
	mat.set_shader_parameter("box", Vector4(box.position.x, box.position.y, box.size.x, box.size.y))
	var area := box.grow(4.5)
	var step := 2.0
	var y := area.position.y
	while y < area.end.y:
		var x := area.position.x
		while x < area.end.x:
			var mid := Vector2(x + step * 0.5, y + step * 0.5)
			var d := mid.distance_to(mid.clamp(box.position, box.end))
			var n := int(lerpf(420.0, 90.0, clampf(d / 4.5, 0.0, 1.0)))
			var xs: Array[Transform3D] = []
			for k in n:
				var p := Vector2(x, y) + Vector2(rng.randf(), rng.randf()) * step
				if box.grow(-0.35).has_point(p):
					continue
				var s := rng.randf_range(0.6, 1.25)
				xs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * 1.2, s, s * 1.2)), Vector3(p.x, C.GROUND, p.y)))
			if not xs.is_empty():
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mesh
				mm.instance_count = xs.size()
				for i in xs.size():
					mm.set_instance_transform(i, xs[i])
				var mi := MultiMeshInstance3D.new()
				mi.multimesh = mm
				mi.material_override = mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_dress.add_child(mi)
			x += step
		y += step


## Longer grass where the mower doesn't reach: thick at the foot of the plinth, thinning out over the lawn.
func _grass(box: Rect2, hole: LinksHole, rng: RandomNumberGenerator) -> void:
	var xs: Array = [[] as Array[Transform3D], [] as Array[Transform3D], [] as Array[Transform3D]]
	var put := func(p: Vector2, tall: float) -> void:
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(tall * 1.3, tall, tall * 1.3))
		xs[rng.randi() % 3].append(Transform3D(b, Vector3(p.x, C.GROUND - 0.005, p.y)))
	# along every foot of the plinth
	for y in hole.h:
		for x in hole.w:
			if hole.kind[y * hole.w + x] == H.OUT:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < hole.w and q.y < hole.h and hole.kind[q.y * hole.w + q.x] != H.OUT:
					continue
				var mid := (Vector2(x + 0.5, y + 0.5) + Vector2(d) * 0.5) * H.CELL
				for k in 5:
					var out := 0.02 + 0.3 * pow(rng.randf(), 2.0)
					put.call(mid + Vector2(-d.y, d.x) * rng.randf_range(-0.5, 0.5) * H.CELL + Vector2(d) * out, rng.randf_range(0.5, 1.0) * lerpf(1.15, 0.45, out / 0.32))
	for i in 3:
		_crowd(["grass_a", "grass_b", "grass_c"][i], xs[i], false)


## 0 = golden hour, 1 = night. `snap` jumps there; otherwise the evening moves on over a few seconds.
func set_time(t: float, snap := false) -> void:
	_tod_target = clampf(t, 0.0, 1.0)
	if snap:
		_tod = _tod_target
		_apply()


static func _k3(t: float, a, b, c):
	if t < 0.5:
		return lerp(a, b, t * 2.0)
	return lerp(b, c, (t - 0.5) * 2.0)


func _apply() -> void:
	var t := _tod
	var elev: float = _k3(t, 16.0, 3.0, -10.0)
	var az := -130.0 + t * 25.0
	sun.rotation_degrees = Vector3(-maxf(elev, 1.0), az, 0)
	sun.light_color = _k3(t, Color(1.0, 0.76, 0.5), Color(1.0, 0.5, 0.3), Color(1.0, 0.4, 0.25))
	sun.light_energy = _k3(t, 5.5, 2.2, 0.0)
	sun.visible = sun.light_energy > 0.02
	moon.light_energy = smoothstep(0.45, 1.0, t) * 0.32
	moon.visible = moon.light_energy > 0.02
	var sd := Basis.from_euler(Vector3(deg_to_rad(-elev), deg_to_rad(az), 0)) * Vector3(0, 0, 1)
	sky_mat.set_shader_parameter("sun_dir", sd)
	sky_mat.set_shader_parameter("gain", _k3(t, Vector3(1.5, 1.12, 0.86), Vector3(1.05, 0.78, 0.8), Vector3(0.022, 0.035, 0.085)))
	sky_mat.set_shader_parameter("land", _k3(t, Vector3(3.6, 2.7, 1.6), Vector3(1.7, 1.35, 1.25), Vector3(0.035, 0.045, 0.075)))
	sky_mat.set_shader_parameter("glow", _k3(t, Vector3(1.6, 0.85, 0.3), Vector3(1.3, 0.42, 0.16), Vector3(0.0, 0.0, 0.0)))
	sky_mat.set_shader_parameter("stars", smoothstep(0.6, 1.0, t))
	if _course:
		for u in ["gain", "land"]:
			_course.water_mat.set_shader_parameter(u, sky_mat.get_shader_parameter(u))
		if _course.rim_mat:
			_course.rim_mat.emission_energy_multiplier = smoothstep(0.5, 1.0, t) * 0.5
	env.ambient_light_color = _k3(t, Color(1.0, 0.86, 0.7), Color(0.75, 0.62, 0.8), Color(0.3, 0.4, 0.75))
	env.ambient_light_sky_contribution = 0.5
	env.ambient_light_energy = _k3(t, 1.7, 1.15, 0.62)
	env.background_energy_multiplier = _k3(t, 1.7, 1.1, 0.12)
	env.tonemap_exposure = _k3(t, 1.1, 1.25, 1.45)
	env.fog_light_color = _k3(t, Color(1.0, 0.72, 0.45), Color(0.5, 0.36, 0.42), Color(0.02, 0.026, 0.05))
	env.fog_density = _k3(t, 0.0012, 0.0025, 0.003) * (0.25 if Look.compat() else 1.0)
	env.fog_sun_scatter = _k3(t, 0.2, 0.25, 0.0)
	var lamp := 0.25 + 0.95 * smoothstep(0.05, 0.75, t)
	for l in _lights:
		l.light_energy = lamp * 1.4 + smoothstep(0.4, 1.0, t) * 3.2
	for s in _floods:
		s.light_energy = smoothstep(0.2, 0.8, t) * 7.0
		s.visible = s.light_energy > 0.01
	LinksPhoto.paper().set_shader_parameter("power", 0.12 + lamp * 1.15)
	for m in _glows:
		if m is StandardMaterial3D:
			(m as StandardMaterial3D).emission_energy_multiplier = lamp * 2.2
	if _bulbs:
		var b := 0.8 + lamp * 3.5
		(_bulbs.material_override as StandardMaterial3D).albedo_color = Color(b, b * 0.72, b * 0.42)
	if _course:
		for m2 in _course.glow_mats:
			m2.emission_energy_multiplier = maxf(0.0, lamp - 0.15) * 1.7
	_flies.emitting = t > 0.35
	_flies.visible = t > 0.3


func lamp_level() -> float:
	return 0.25 + 0.95 * smoothstep(0.05, 0.75, _tod)


func night() -> float:
	return _tod


func _process(delta: float) -> void:
	_time += delta
	var cam := get_viewport().get_camera_3d()
	if cam:
		_dome.global_position = cam.global_position
	if absf(_tod - _tod_target) > 0.0005:
		_tod = move_toward(_tod, _tod_target, delta * 0.12)
		_apply()
	# lanterns sway a little and flicker
	for i in _lights.size():
		var l := _lights[i]
		l.light_energy = lamp_level() * 1.4 * (0.93 + 0.07 * sin(_time * 7.0 + i * 1.7) * sin(_time * 3.1 + i))
