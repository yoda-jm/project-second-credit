class_name BioHive
extends Node3D
## The hive the way leads through. The walls are a map of two numbers per metre that the shaders look up, so one strip of wall,
## one field of columns and one floor, moved along with the camera, make the whole of it, however long. Islands are blocks of their
## own, a reactor on each.

const B = preload("res://games/biosurge/engine/bio_engine.gd")
const AHEAD := 58.0
const BEHIND := 14.0
const ACROSS := Vector2(-13.0, 29.0)
const STEP := 0.80                     ## between the columns
## out from the edge, height
const PROFILE := [[0.0, -26.0], [0.0, -14.0], [0.0, -7.0], [0.0, -3.0], [0.0, -0.06], [0.05, 0.08], [0.17, 0.10], [0.30, 0.06], [1.25, 0.06], [1.30, -0.10], [32.0, -0.12]]

var mats: Array[ShaderMaterial] = []   ## all that must know the walls
var _strip: MeshInstance3D
var _columns: MultiMeshInstance3D
var _floor: MeshInstance3D
var _sky: MeshInstance3D
var _islands: Array[Node3D] = []
var _hive: ShaderMaterial
var _isle: ShaderMaterial


func _init() -> void:
	var cliff := BioLook.shader("cliff")
	_isle = BioLook.shader("cliff")
	_isle.set_shader_parameter("island", 1.0)
	_hive = BioLook.shader("hive")
	var abyss := BioLook.shader("abyss")
	var sky := BioLook.shader("sky")
	mats = [cliff, _isle, _hive, abyss, sky]
	var drum := CylinderMesh.new()
	drum.top_radius = 62.0
	drum.bottom_radius = 62.0
	drum.height = 120.0
	drum.cap_bottom = false
	drum.radial_segments = 48
	_sky = _show(drum, sky)
	_strip = _show(_strip_mesh(), cliff)
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 110)
	_floor = _show(plane, abyss)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _column()
	var rows := int((AHEAD + BEHIND) / (STEP * 0.866))
	var cols := int((ACROSS.y - ACROSS.x) / STEP)
	mm.instance_count = rows * cols
	for r in rows:
		for c in cols:
			mm.set_instance_transform(r * cols + c, Transform3D(Basis(), Vector3(ACROSS.x + (c + 0.5 * (r % 2)) * STEP, 0, BEHIND - r * STEP * 0.866)))
	_columns = MultiMeshInstance3D.new()
	_columns.multimesh = mm
	_columns.material_override = _hive
	_columns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_columns.custom_aabb = AABB(Vector3(-14, -3, -AHEAD - 2), Vector3(44, 9, AHEAD + BEHIND + 4))
	add_child(_columns)


func _show(mesh: Mesh, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-40, -30, -AHEAD - 40), Vector3(100, 40, AHEAD + BEHIND + 80))
	add_child(n)
	return n


## A six-sided column, its top at 0, its edge bevelled; the shader sets how high it stands.
func _column() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var tri := func(a: Vector3, b: Vector3, c: Vector3, m: Vector3) -> void:
		if (b - a).cross(c - a).dot(m) > 0.0:             # clockwise is the front
			var t := b
			b = c
			c = t
		v.append_array([a, b, c])
		n.append_array([m, m, m])
	var rim := func(r: float, y: float, k: int) -> Vector3:
		return Vector3(cos(TAU * (k + 0.5) / 6.0) * r, y, sin(TAU * (k + 0.5) / 6.0) * r)
	for k in 6:
		var side := Vector3(cos(TAU * (k + 1.0) / 6.0), 0, sin(TAU * (k + 1.0) / 6.0))
		tri.call(Vector3.ZERO, rim.call(0.405, 0.0, k), rim.call(0.405, 0.0, k + 1), Vector3.UP)
		var slant := (side + Vector3.UP).normalized()
		tri.call(rim.call(0.405, 0.0, k), rim.call(0.445, -0.05, k), rim.call(0.445, -0.05, k + 1), slant)
		tri.call(rim.call(0.405, 0.0, k), rim.call(0.445, -0.05, k + 1), rim.call(0.405, 0.0, k + 1), slant)
		tri.call(rim.call(0.445, -0.05, k), rim.call(0.445, -1.0, k), rim.call(0.445, -1.0, k + 1), side)
		tri.call(rim.call(0.445, -0.05, k), rim.call(0.445, -1.0, k + 1), rim.call(0.445, -0.05, k + 1), side)
	return _made(v, n, PackedVector2Array())


func _made(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	if not uv.is_empty():
		a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Both walls, flat: x is how far out, the shader puts it at the edge.
func _strip_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var row := 0.5
	for side in 2:
		for r in int((AHEAD + BEHIND) / row):
			var z0 := BEHIND - r * row
			var z1 := z0 - row
			for k in PROFILE.size() - 1:
				var a: Array = PROFILE[k]
				var b: Array = PROFILE[k + 1]
				var m := Vector2(b[1] - a[1], -(b[0] - a[0])).normalized()        # x: towards the way, y: up (as the shader wants it)
				var nn := Vector3(m.x, absf(m.y), 0)
				for q in [[a, z0], [b, z0], [b, z1], [a, z0], [b, z1], [a, z1]]:
					v.append(Vector3(q[0][0], q[0][1], q[1]))
					n.append(nn)
					uv.append(Vector2(side, 0))
	return _made(v, n, uv)


## A block with cut corners, its sides going down out of sight.
func _island(r: Rect2) -> Node3D:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	var loop := func(inset: float) -> Array:
		var c := 0.30
		var x := hx - inset
		var z := hz - inset
		c = maxf(0.05, c - inset * 0.3)
		return [Vector2(x, -z + c), Vector2(x, z - c), Vector2(x - c, z), Vector2(-x + c, z), Vector2(-x, z - c), Vector2(-x, -z + c), Vector2(-x + c, -z), Vector2(x - c, -z)]
	var steps := [[0.0, -26.0], [0.0, -12.0], [0.0, -5.0], [0.0, -0.06], [0.05, 0.08], [0.17, 0.10], [0.30, 0.06], [minf(hx, hz) - 0.05, 0.06]]
	for k in steps.size() - 1:
		var a: Array = loop.call(steps[k][0])
		var b: Array = loop.call(steps[k + 1][0])
		var along := 0.0
		for i in 8:
			var j := (i + 1) % 8
			var len := (a[j] as Vector2).distance_to(a[i])
			var o := ((a[i] + a[j]) as Vector2).normalized()
			if i % 2 == 0:                                       # a long side: straight out
				o = Vector2(signf(o.x), 0) if i % 4 == 0 else Vector2(0, signf(o.y))
			var up := absf(steps[k + 1][0] - steps[k][0])
			var rise := absf(steps[k + 1][1] - steps[k][1])
			var m := Vector2(rise, up).normalized()
			var nn := Vector3(o.x * m.x, m.y, o.y * m.x)
			for q in [[a, i, k, 0.0], [a, j, k, len], [b, j, k + 1, len], [a, i, k, 0.0], [b, j, k + 1, len], [b, i, k + 1, 0.0]]:
				var p: Vector2 = q[0][q[1]]
				v.append(Vector3(p.x, steps[q[2]][1], p.y))
				n.append(nn)
				uv.append(Vector2(along + q[3], steps[q[2]][0]))
			along += len
	var node := MeshInstance3D.new()
	node.mesh = _made(v, n, uv)
	node.material_override = _isle
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = Vector3(r.get_center().x, 0, -r.get_center().y)
	var core := (load("res://games/biosurge/art/models/core.glb") as PackedScene).instantiate() as Node3D
	BioLook.dress(core)
	core.scale = Vector3.ONE * minf(1.4, minf(hx, hz) * 0.85)
	core.position.y = 0.05
	node.add_child(core)
	return node


func build(e: BioEngine, shape: Vector4) -> void:
	for n in _islands:
		n.queue_free()
	_islands.clear()
	for r in e.islands:
		var n := _island(r)
		add_child(n)
		_islands.append(n)
	_hive.set_shader_parameter("shape", shape)


## The map of the walls, for every material.
static func chart(e: BioEngine) -> ImageTexture:
	var a := PackedFloat32Array()
	for i in e.left.size():
		a.append(e.left[i])
		a.append(e.right[i])
	return ImageTexture.create_from_image(Image.create_from_data(e.left.size(), 1, false, Image.FORMAT_RGF, a.to_byte_array()))


## z: where the lower edge of the picture is, more or less.
func follow(z: float, delta: float) -> void:
	_strip.position.z = snappedf(z, 1.0)
	_columns.position.z = snappedf(z, STEP * 0.866 * 2.0)
	_sky.position = Vector3(8, 0, z - 4.0)
	_floor.position = Vector3(8, -5.0, z - 40.0)
	for n in _islands:
		n.visible = n.position.z > z - AHEAD and n.position.z < z + BEHIND
		if n.visible:
			(n.find_child("spin", true, false) as Node3D).rotation.y += delta * 1.5
