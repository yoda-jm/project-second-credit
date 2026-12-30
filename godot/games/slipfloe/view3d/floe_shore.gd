class_name FloeShore
extends RefCounted
## The lake round the arena: one sheet of ice and drifts up to a wooded shore, the hole the blocks were sawn from, and the things
## the ice cutters left there.

const M := FloePhoto.M
const STEP := 0.25
const WEST := -27.0
const EAST := 27.0
const NORTH := -28.0
const SOUTH := 17.0
## the cells cut out of the lake
const HOLE := [[-13, -5], [-12, -5], [-11, -5], [-13, -4], [-12, -4], [-11, -4], [-10, -4], [-14, -3], [-13, -3], [-12, -3], [-11, -3], [-10, -3], [-13, -2], [-12, -2], [-11, -2]]
## model, where (x, z), turned (degrees), size
const THINGS := [
	["set_sled", Vector2(-9.4, 1.2), 68.0, 1.35], ["ice_saw", Vector2(-9.0, -3.6), 160.0, 1.15], ["pike", Vector2(-11.0, -0.75), 82.0, 1.0], ["tongs", Vector2(-8.6, -1.6), 25.0, 1.0],
	["set_barrel", Vector2(9.2, -4.4), 20.0, 1.05], ["set_barrel", Vector2(10.1, -3.8), 140.0, 1.05], ["set_crate", Vector2(9.3, -2.6), 78.0, 1.3], ["set_stump", Vector2(11.4, 2.6), 40.0, 1.0],
	["set_lifebuoy", Vector2(-9.2, -6.0), 30.0, 1.0],
]
## lamps that burn: model, where, on what
const LAMPS := [["set_lamp", Vector3(9.3, 0.60, -2.75), 30.0], ["set_lamp2", Vector3(11.3, 0.56, 2.5), -20.0], ["set_lamp", Vector3(-8.7, 0.05, 4.6), 120.0]]
## blocks already cut, waiting: x, z, on what height
const WAITING := [Vector3(-9.9, 0.0, 3.7), Vector3(-10.92, 0.0, 3.6), Vector3(-9.95, 0.0, 4.72), Vector3(-10.4, 0.9, 3.95)]
## spruces: where, size, which
const TREES := [[-15.5, -12.0, 0.62, 0], [-12.2, -14.2, 0.70, 1], [-17.6, -7.4, 0.55, 2], [-8.6, -13.8, 0.52, 3], [-3.6, -14.8, 0.60, 0], [2.4, -14.3, 0.55, 1], [7.6, -14.0, 0.66, 2], [11.6, -12.0, 0.60, 3], [15.2, -10.4, 0.70, 0],
	[13.9, -6.4, 0.48, 1], [17.2, -4.2, 0.62, 2], [15.8, 1.4, 0.56, 3], [16.6, 6.0, 0.60, 0], [-16.4, 0.6, 0.60, 1], [-15.0, 5.8, 0.50, 3], [-18.2, 4.0, 0.66, 0], [0.0, -18.0, 0.7, 2], [-7.0, -18.5, 0.72, 1], [8.5, -18.8, 0.75, 0], [-20.0, -13.0, 0.7, 3], [19.5, -9.0, 0.7, 1]]

static var _noise: FastNoiseLite


static func in_hole(x: float, z: float) -> bool:
	return [roundi(x), roundi(z)] in HOLE


## How near the hole a point is: 0 there, 1 a cell away.
static func _by_hole(x: float, z: float) -> float:
	var best := 9.0
	for c in HOLE:
		best = minf(best, Vector2(maxf(absf(x - c[0]) - 0.5, 0.0), maxf(absf(z - c[1]) - 0.5, 0.0)).length())
	return clampf(best / 1.6, 0.0, 1.0)


## The height of the snow, and how much of it there is.
static func ground(x: float, z: float) -> Vector2:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 7
		_noise.frequency = 0.16
		_noise.fractal_octaves = 4
	var d := maxf(absf(x) - 6.5, absf(z) - 7.5)
	if d < 0.0:
		return Vector2(0.0, 0.16 * smoothstep(-0.45, 0.0, d))
	var n := _noise.get_noise_2d(x, z * 1.3) * 0.5 + 0.5
	var n2 := _noise.get_noise_2d(x * 2.7 + 90.0, z * 2.7) * 0.5 + 0.5
	var shore := smoothstep(4.5, 9.5, maxf(absf(x) - 6.5, -z - 7.5))
	var foot := smoothstep(1.4, 0.3, d)
	var drift := smoothstep(0.42, 0.75, n) * smoothstep(0.6, 3.0, d)
	var much := clampf(maxf(foot * 0.8, maxf(drift, shore)), 0.0, 1.0) * _by_hole(x, z)
	var h := foot * 0.12 * n2 + drift * 0.30 * (0.6 + 0.4 * n2) + shore * (0.35 + 0.9 * n + 0.25 * n2)
	return Vector2(h * _by_hole(x, z), much * 0.75)


static func build(root: Node3D, lake: ShaderMaterial, snow: ShaderMaterial, ice: ShaderMaterial, water: ShaderMaterial) -> void:
	_sheet(root, lake)
	_open_water(root, water, ice)
	for i in WAITING.size():
		var p: Vector3 = WAITING[i]
		var b := _put(root, FloePhoto.mesh_of("ice_%d" % (i % 3)), ice, p)
		b.set_instance_shader_parameter("seed", 0.13 + i * 0.21)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i != 1:
			_put(root, FloePhoto.mesh_of("cap_%d" % (i % 4)), snow, p)
	for t in THINGS:
		var n := FloePhoto.scene(t[0])
		n.scale = Vector3.ONE * t[3]
		n.rotation.y = deg_to_rad(t[2])
		n.position = Vector3(t[1].x, ground(t[1].x, t[1].y).x - 0.015, t[1].y)
		if t[0] == "set_lifebuoy":
			n.rotation.x = -PI * 0.5
			n.position.y += 0.09
		root.add_child(n)
	for l in LAMPS:
		var n := FloePhoto.scene(l[0])
		n.position = l[1]
		n.rotation.y = deg_to_rad(l[2])
		n.scale = Vector3.ONE * 1.15
		root.add_child(n)
	for t in TREES:
		var mi := _put(root, FloePhoto.spruce("abcd"[t[3]]), null, Vector3(t[0], ground(t[0], t[1]).x - 0.1, t[1]))
		mi.scale = Vector3.ONE * t[2]
		mi.rotation.y = fmod(t[0] * 1.7 + t[1] * 2.3, TAU)


static func _put(root: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	root.add_child(mi)
	return mi


## The saw leaves a straight edge, boots and hooks do not: where the corners of the sheet stand round the hole.
static func _chipped(x: float, z: float) -> Vector2:
	var inside := 0
	for d: Vector2 in [Vector2(0.1, 0.1), Vector2(-0.1, 0.1), Vector2(0.1, -0.1), Vector2(-0.1, -0.1)]:
		inside += int(in_hole(x + d.x, z + d.y))
	if inside == 0 or inside == 4:
		return Vector2(x, z)
	return Vector2(x + _noise.get_noise_2d(x * 9.0, z * 9.0) * 0.17, z + _noise.get_noise_2d(x * 9.0 + 50.0, z * 9.0) * 0.17)


static func _sheet(root: Node3D, mat: Material) -> void:
	var w := roundi((EAST - WEST) / STEP) + 1
	var h := roundi((SOUTH - NORTH) / STEP) + 1
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var nrm := PackedVector3Array()
	pos.resize(w * h)
	col.resize(w * h)
	nrm.resize(w * h)
	for j in h:
		for i in w:
			var x := WEST + i * STEP
			var z := NORTH + j * STEP
			var g := ground(x, z)
			var e := _chipped(x, z)
			pos[j * w + i] = Vector3(e.x, g.x, e.y)
			col[j * w + i] = Color(g.y, 0, 0)
	var idx := PackedInt32Array()
	for j in h:
		for i in w:
			var k := j * w + i
			var l := pos[k - 1].y if i > 0 else pos[k].y
			var r := pos[k + 1].y if i < w - 1 else pos[k].y
			var u := pos[k - w].y if j > 0 else pos[k].y
			var d := pos[k + w].y if j < h - 1 else pos[k].y
			nrm[k] = Vector3(l - r, STEP * 2.0, u - d).normalized()
			if i < w - 1 and j < h - 1 and not in_hole(WEST + (i + 0.5) * STEP, NORTH + (j + 0.5) * STEP):
				idx.append_array([k, k + 1, k + w, k + 1, k + w + 1, k + w])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_put(root, mesh, mat, Vector3.ZERO)


static func _open_water(root: Node3D, water: ShaderMaterial, ice: ShaderMaterial) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.4, 5.4)
	_put(root, pm, water, Vector3(-12.0, -0.20, -3.5))
	for p: Vector3 in [Vector3(-12.6, -0.96, -2.75), Vector3(-10.9, -0.99, -4.1)]:       # two that got away
		var b := _put(root, FloePhoto.mesh_of("ice_1"), ice, p)
		b.rotation.y = p.x * 0.31
		b.set_instance_shader_parameter("seed", absf(p.z) * 0.13)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.set_shader_parameter("adrift", PackedVector4Array([Vector4(-12.6, -2.75, 12.6 * 0.31, 1), Vector4(-10.9, -4.1, 10.9 * 0.31, 1)]))
	var st := SurfaceTool.new()                         # the cut edge of the ice
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in HOLE:
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			if in_hole(c[0] + d.x, c[1] + d.y):
				continue
			var m := Vector3(c[0] + d.x * 0.5, 0, c[1] + d.y * 0.5)
			var s := Vector3(-d.y, 0, d.x) * 0.5
			st.set_normal(Vector3(-d.x, 0, -d.y))
			for k in 4:
				var a := _chipped((m - s).x + 2.0 * s.x * k / 4.0, (m - s).z + 2.0 * s.z * k / 4.0)
				var b := _chipped((m - s).x + 2.0 * s.x * (k + 1) / 4.0, (m - s).z + 2.0 * s.z * (k + 1) / 4.0)
				for v: Vector3 in [Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, -0.3, b.y), Vector3(a.x, 0, a.y), Vector3(b.x, -0.3, b.y), Vector3(a.x, -0.3, a.y)]:
					st.set_color(Color(1, 1, 1) if v.y > -0.1 else Color(0.10, 0.22, 0.26))
					st.add_vertex(v + Vector3(d.x, 0, d.y) * v.y * 0.25)
	var e := StandardMaterial3D.new()
	e.albedo_texture = FloePhoto.tex("ice_col.jpg")
	e.albedo_color = Color(1.25, 1.35, 1.38)
	e.vertex_color_use_as_albedo = true
	e.uv1_triplanar = true
	e.uv1_world_triplanar = true
	e.uv1_scale = Vector3(0.6, 0.6, 0.6)
	e.roughness = 0.25
	e.cull_mode = BaseMaterial3D.CULL_DISABLED
	e.emission_enabled = true
	e.emission = Color(0.015, 0.05, 0.055)
	_put(root, st.commit(), e, Vector3.ZERO)
