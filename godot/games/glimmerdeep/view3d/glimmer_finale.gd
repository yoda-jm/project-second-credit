class_name GlimmerFinale
extends Node3D
## The last scene of a cleared cave: down the gallery, by lantern light, the gems he brought back tumble into the trolley.
## Real falling bodies, seen close and slowed down; then the camera draws back to the miner holding up his lantern.

const LASTS := 8.0
const M := "res://games/glimmerdeep/art/models/"
const FAR := Vector3(0, -400, 0)

static var _kept := {}
var gems := 12
var lamp := Color(1.0, 0.78, 0.5)
var soil := Color(0.5, 0.33, 0.2)
var _t := 0.0
var _camera: Camera3D
var _lens: CameraAttributesPractical
var _light: OmniLight3D
var _gem_mat: ShaderMaterial
var _miner: GlimmerMiner
var _rock_mat: ShaderMaterial
var _dropped := 0
var _fall: Array[RigidBody3D] = []
var _gem: Mesh
var _shape: ConvexPolygonShape3D
var _veil: ColorRect
var _rng := RandomNumberGenerator.new()


## All that stands in the scene. Called while the cave loads: done at the cut, it would hold the picture for half a second.
func build() -> void:
	position = FAR
	_rng.seed = 7
	_gallery()
	_trolley()
	_people()


func _ready() -> void:
	if _miner == null:
		build()
	_rock_mat.set_shader_parameter("soil_tint", soil)
	_light.light_color = lamp
	_camera = Camera3D.new()
	_camera.fov = 34.0
	_lens = CameraAttributesPractical.new()
	_lens.dof_blur_far_enabled = true
	_lens.dof_blur_near_enabled = true
	_lens.dof_blur_amount = 0.09
	_camera.attributes = _lens
	add_child(_camera)
	_camera.make_current()
	var layer := CanvasLayer.new()
	layer.layer = 0
	_veil = ColorRect.new()
	_veil.color = Color.BLACK
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_veil)
	add_child(layer)
	_move(0.0)


## Made while a cave loads, so that the cut to this scene does not wait for it.
static func warm() -> void:
	_rock_mesh()
	for n in ["trolley", "lantern", "helmet", "gem", "miner"]:
		if not _kept.has(n):
			_kept[n] = load(M + n + ".glb")


static func _rock_mesh() -> ArrayMesh:
	if _kept.has("rock"):
		return _kept["rock"]
	var fine := FastNoiseLite.new()
	fine.frequency = 0.9
	fine.fractal_octaves = 5
	var profile := [Vector2(3.2, 0.0), Vector2(1.2, 0.0), Vector2(-0.9, 0.02), Vector2(-1.45, 0.2), Vector2(-1.7, 1.1), Vector2(-1.5, 2.1), Vector2(-0.8, 2.75), Vector2(0.4, 2.95), Vector2(3.2, 2.9)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curve := Curve2D.new()
	for p in profile:
		curve.add_point(p)
	var slabs := FastNoiseLite.new()        # rock breaks in planes, along its cracks
	slabs.noise_type = FastNoiseLite.TYPE_CELLULAR
	slabs.frequency = 1.1
	slabs.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	slabs.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	slabs.domain_warp_enabled = true
	slabs.domain_warp_amplitude = 0.35
	slabs.domain_warp_frequency = 1.6
	var cracks := slabs.duplicate() as FastNoiseLite
	cracks.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	const NU := 280
	const NV := 150
	for j in NV + 1:
		var q := curve.sample_baked(curve.get_baked_length() * j / NV)
		for i in NU + 1:
			var x := (float(i) / NU - 0.5) * 13.0
			var p := Vector3(x, q.y, q.x)
			var up := smoothstep(0.0, 0.5, q.y)
			var n := fine.get_noise_3dv(p)
			var at := p * Vector3(1.0, 1.7, 1.0)
			var c := slabs.get_noise_3dv(at)
			var tilt := Vector3(sin(c * 40.0), cos(c * 67.0), 0.0)       # each slab leans its own way
			var gap := smoothstep(-1.0, -0.86, cracks.get_noise_3dv(at))
			n = n * 0.6 + up * (c * 0.3 + (tilt.dot(p) - floorf(tilt.dot(p))) * 0.16 - 0.16 * (1.0 - gap))
			st.set_color(Color(lerpf(1.0, gap, up), 0, 0))
			var out := Vector3(0, 1, 0).lerp(Vector3(0, 0.25 - q.y * 0.35, 1.0).normalized(), up)
			p += out * n * lerpf(0.07, 0.55, up)
			st.set_uv(Vector2(x, q.y))
			st.add_vertex(p)
	for j in NV:
		for i in NU:
			var a := j * (NU + 1) + i
			for k in [a, a + NU + 1, a + 1, a + 1, a + NU + 1, a + NU + 2]:
				st.add_index(k)
	st.generate_normals()
	_kept["rock"] = st.commit()
	return _kept["rock"]


## The gallery: rough rock over an earth floor, timber sets, rails on their sleepers.
func _gallery() -> void:
	var rock := MeshInstance3D.new()
	rock.mesh = _rock_mesh()
	var m := ShaderMaterial.new()
	m.shader = load(GlimmerPhoto.S + "gallery.gdshader")
	for k in ["rock", "soil", "grit"]:
		m.set_shader_parameter("t_" + k, GlimmerPhoto.tex(k + "_col.jpg"))
		m.set_shader_parameter("t_%s_n" % k, GlimmerPhoto.tex(k + "_nrm.jpg"))
	m.set_shader_parameter("t_cloud", GlimmerPhoto.tex("cloud.jpg"))
	_rock_mat = m
	rock.material_override = m
	add_child(rock)
	for n in 5:                              # what has come off the wall lies at its foot
		var heap := MultiMesh.new()
		heap.transform_format = MultiMesh.TRANSFORM_3D
		heap.mesh = CaveView3D._mesh_from_scene(M + "pebble_%d.glb" % n)
		heap.instance_count = 60
		for i in 60:
			var near := absf(_rng.randfn(0.0, 0.32))
			var r := _rng.randf_range(0.03, 0.1) * (1.6 if _rng.randf() < 0.12 else 1.0)
			heap.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU).scaled(Vector3.ONE * r), Vector3(_rng.randf_range(-4.5, 5.0), 0.06 + 0.16 * smoothstep(0.35, 0.0, near), -1.24 + near)))
		var stones := MultiMeshInstance3D.new()
		stones.multimesh = heap
		stones.material_override = GlimmerPhoto.scan("pebble")
		add_child(stones)
	for z in [-0.3, 0.3]:
		for x in [-3.25, 3.25]:
			_place("rail", Transform3D(Basis(), Vector3(x, 0.07, z)))
	for i in 19:
		_place("sleeper", Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.05, 0.05) + PI * (i % 2)) * Basis(Vector3.BACK, PI * (i / 2 % 2)), Vector3(-6.0 + i * 0.66 + _rng.randf() * 0.05, 0.012, 0)))
	for x in [-2.3, 2.5]:
		_place("post", Transform3D(Basis.from_euler(Vector3(0.04, 0.2 + x, 0.0)), Vector3(x, 1.25, -1.12)))
		_place("post", Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, x), Vector3(x, 2.62, 0.1)))


func _place(n: String, at: Transform3D) -> void:
	var it := (load(M + n + ".glb") as PackedScene).instantiate() as Node3D
	GlimmerPhoto.dress(it)
	add_child(it)
	it.transform = at


func _load(n: String, longest: float) -> Array:
	var it := (load(M + n + ".glb") as PackedScene).instantiate() as Node3D
	GlimmerPhoto.dress(it, n)
	var box := AABB()
	for c in it.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (c as MeshInstance3D).transform * (c as MeshInstance3D).mesh.get_aabb()
		box = b if not box.has_volume() else box.merge(b)
	var k := longest / box.get_longest_axis_size()
	it.scale = Vector3.ONE * k
	it.position = Vector3(-box.get_center().x * k, -box.position.y * k, -box.get_center().z * k)
	var hold := Node3D.new()
	hold.add_child(it)
	add_child(hold)
	return [hold, box.size * k]


## The trolley stands along the rails; its bin has walls for what falls in, and a bed of gems from earlier.
func _trolley() -> void:
	var got := _load("trolley", 1.55)
	var hold: Node3D = got[0]
	var size: Vector3 = got[1]
	hold.position.y = 0.165
	var along := size.x >= size.z
	if not along:
		hold.rotation.y = PI * 0.5
		size = Vector3(size.z, size.y, size.x)
	_bin = Vector3(size.x * 0.40, hold.position.y + size.y, size.z * 0.36)
	var body := StaticBody3D.new()
	add_child(body)
	var floor_y := _bin.y - 0.1
	for w in [[Vector3(_bin.x * 2, 0.2, _bin.z * 2), Vector3(0, floor_y - 0.1, 0)],
			[Vector3(0.1, 0.5, _bin.z * 2.4), Vector3(_bin.x + 0.05, _bin.y - 0.25, 0)], [Vector3(0.1, 0.5, _bin.z * 2.4), Vector3(-_bin.x - 0.05, _bin.y - 0.25, 0)],
			[Vector3(_bin.x * 2.4, 0.5, 0.1), Vector3(0, _bin.y - 0.25, _bin.z + 0.05)], [Vector3(_bin.x * 2.4, 0.5, 0.1), Vector3(0, _bin.y - 0.25, -_bin.z - 0.05)]]:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = w[0]
		c.shape = b
		c.position = w[1]
		body.add_child(c)
	_gem = CaveView3D._mesh_from_scene(M + "gem.glb")
	_gem_mat = GlimmerPhoto.gem(7).duplicate()
	_shape = ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for i in 10:
		var a := TAU * i / 10
		pts.append(Vector3(cos(a), 0, sin(a)) * SIZE)
		pts.append(Vector3(cos(a) * 0.56, 0.3, sin(a) * 0.56) * SIZE)
	pts.append(Vector3(0, -0.88, 0) * SIZE)
	_shape.points = pts
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _gem
	var spots: Array[Vector3] = []        # side by side, as stones settle: none through another
	var step := SIZE * 1.72
	var row := 0
	var z := -_bin.z + SIZE
	while z < _bin.z - SIZE * 0.6:
		var x := -_bin.x + SIZE + (step * 0.5 if row % 2 else 0.0)
		while x < _bin.x - SIZE * 0.6:
			spots.append(Vector3(x, floor_y + 0.012 * _rng.randf(), z))
			x += step
		z += step * 0.87
		row += 1
	mm.instance_count = spots.size()
	for i in spots.size():
		var lean := Basis(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(0.1, 0.55)) * Basis(Vector3.UP, _rng.randf() * TAU)
		if _rng.randf() < 0.25:
			lean = lean * Basis(Vector3.RIGHT, PI)
		mm.set_instance_transform(i, Transform3D(lean.scaled(Vector3.ONE * SIZE * _rng.randf_range(0.72, 1.12)), spots[i]))
		mm.set_instance_color(i, Color(_rng.randf_range(0.75, 1.0), 0.95, _rng.randf_range(0.88, 1.0), _rng.randf_range(0.4, 0.85)))      # those below get less light
	var bed := MultiMeshInstance3D.new()
	bed.multimesh = mm
	bed.material_override = _gem_mat
	var below := MeshInstance3D.new()      # more of them underneath, where no light goes
	var slab := BoxMesh.new()
	slab.size = Vector3(_bin.x * 2.1, 0.02, _bin.z * 2.1)
	below.mesh = slab
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.012, 0.03, 0.036)
	dark.roughness = 0.35
	below.material_override = dark
	below.position.y = floor_y - 0.045
	add_child(below)
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)


const SIZE := 0.062
var _bin := Vector3.ONE


func _people() -> void:
	_miner = GlimmerMiner.new()
	add_child(_miner)
	_miner.position = Vector3(-1.4, 0.075, -0.02)
	_miner.rotation.y = 1.25
	_miner.play("lamp", 0.0)
	_miner.lantern.visible = true
	_light = OmniLight3D.new()
	_light.light_color = lamp
	_light.light_energy = 1.7
	_light.omni_range = 7.0
	_light.omni_attenuation = 0.8
	_light.light_size = 0.03
	_light.shadow_enabled = true
	_light.shadow_bias = 0.05
	_light.shadow_normal_bias = 3.0
	add_child(_light)
	var back := SpotLight3D.new()       # daylight from the mouth of the gallery, far behind
	back.light_color = Color(0.62, 0.75, 1.0)
	back.light_energy = 5.0
	back.spot_range = 12.0
	back.spot_angle = 38.0
	back.shadow_enabled = true
	back.shadow_bias = 0.06
	back.shadow_normal_bias = 3.0
	back.position = Vector3(5.6, 2.3, 0.6)
	add_child(back)
	back.look_at_from_position(back.position + FAR, Vector3(0, 0.8, -0.2) + FAR)
	var glint := OmniLight3D.new()      # what the gems throw back up at his face
	glint.light_color = Color(0.7, 0.88, 1.0)
	glint.light_energy = 0.55
	glint.omni_range = 1.6
	glint.position = Vector3(-0.75, 1.32, 0.35)
	add_child(glint)
	var spare := _load("helmet", 0.34)
	(spare[0] as Node3D).position = Vector3(1.32, 0.02, 0.75)
	(spare[0] as Node3D).rotation = Vector3(0.0, -0.7, 0.12)


func _drop() -> void:
	var b := RigidBody3D.new()
	b.mass = 0.2
	b.continuous_cd = true
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.32
	pm.friction = 0.35
	b.physics_material_override = pm
	var big := _rng.randf_range(0.75, 1.2)
	var c := CollisionShape3D.new()
	var own := _shape.duplicate() as ConvexPolygonShape3D
	var pts := own.points
	for i in pts.size():
		pts[i] *= big
	own.points = pts
	c.shape = own
	b.add_child(c)
	var mi := MeshInstance3D.new()
	mi.mesh = _gem
	mi.scale = Vector3.ONE * SIZE * big
	mi.material_override = _gem_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	b.add_child(mi)
	b.position = Vector3(_rng.randf_range(-0.5, 0.3) * _bin.x, _bin.y + 0.75 + _rng.randf() * 0.2, _rng.randf_range(-0.45, 0.45) * _bin.z)
	b.rotation = Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU
	b.linear_velocity = Vector3(_rng.randf_range(0.0, 0.35), -1.0, _rng.randf_range(-0.15, 0.15))
	b.angular_velocity = Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6), _rng.randf_range(-6, 6))
	add_child(b)
	_fall.append(b)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	_t += real
	Engine.time_scale = lerpf(0.42, 1.0, smoothstep(3.6, 5.4, _t))
	var total := clampi(gems, 6, 60)
	while _dropped < total and _t > 0.15 + 3.9 * _dropped / total:
		_drop()
		_dropped += 1
	_move(_t)


func _move(t: float) -> void:
	_veil.color.a = maxf(1.0 - t / 0.35, smoothstep(LASTS - 0.45, LASTS - 0.05, t))
	var k := smoothstep(2.6, 6.6, t)
	var top := Vector3(0.0, _bin.y, 0.0)
	var near := top + Vector3(0.42 - 0.1 * t, 0.34 - 0.03 * t, 0.72)
	var wide := Vector3(0.95 - 0.1 * (t - 6.0), 2.12, 2.75)
	var look := (top + Vector3(-0.03, 0.03, 0)).lerp(Vector3(-0.42, 1.0, -0.1), k)
	_camera.position = near.lerp(wide, k)
	_camera.look_at_from_position(_camera.position + FAR, look + FAR)
	_camera.fov = lerpf(36.0, 40.0, k)
	var d := _camera.position.distance_to(look)
	_lens.dof_blur_far_distance = d + lerpf(0.18, 1.2, k)
	_lens.dof_blur_far_transition = lerpf(0.5, 3.0, k)
	_lens.dof_blur_near_distance = maxf(d - lerpf(0.22, 1.2, k), 0.05)
	_lens.dof_blur_near_transition = 0.25
	# the lantern hangs from his fist, upright, swinging a little
	var fist := _miner.hand_at("hand.L") - FAR
	var sway := Basis(Vector3.BACK, 0.05 * sin(t * 2.1)) * Basis(Vector3.RIGHT, 0.04 * sin(t * 1.7 + 1.0))
	_miner.hang_lantern(Transform3D(sway * Basis(Vector3.UP, 0.6), fist + FAR))
	_light.position = fist + sway * Vector3(0, -0.2, 0) + Vector3(0, 0, 0.09)
	_light.light_energy = 1.45 * (1.0 + 0.05 * sin(t * 17.0) + 0.04 * sin(t * 29.0 + 1.0))
	_gem_mat.set_shader_parameter("lamp_pos", _light.position + FAR)
	_gem_mat.set_shader_parameter("lamp_col", lamp)
	_gem_mat.set_shader_parameter("key_dir", Vector3(0.88, 0.45, 0.12))
	_gem_mat.set_shader_parameter("key_col", Color(0.7, 0.82, 1.0))


func _exit_tree() -> void:
	Engine.time_scale = 1.0
