class_name NovaSparks
extends Node3D
## What flies when something is hit: plates of armour that tumble, hot at first, and fall into the bay; sparks drawn out along
## their way; rings; flashes that light the metal about them.

const PLATES := 44                         ## of each of the four shapes
const SPARKS := 520
const RINGS := 12

var lamps: Array[Dictionary] = []          ## {pos, power, col, life, age}
var _plates: Array[MultiMesh] = []
var _plate: Array[Dictionary] = []
var _next_plate := 0
var _spark_mm: MultiMesh
var _spark: Array[Dictionary] = []
var _next_spark := 0
var _rings: Array[Dictionary] = []
var _next_ring := 0


func _init() -> void:
	for k in 4:
		_plates.append(_pool(NovaLook.mesh("chunk_%d" % k, "chunk", true), PLATES, null))
	for i in PLATES * 4:
		_plate.append({"age": 1.0, "life": 0.0})
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := NovaLook.glow(1, Vector3.ONE, 1.0)
	m.set_shader_parameter("many", 1.0)
	_spark_mm = _pool(q, SPARKS, m)
	for i in SPARKS:
		_spark.append({"age": 1.0, "life": 0.0})
	var r := QuadMesh.new()
	r.size = Vector2(2, 2)
	for i in RINGS:
		var n := MeshInstance3D.new()
		n.mesh = r
		n.material_override = NovaLook.glow(2, Vector3.ONE, 1.0)
		n.visible = false
		add_child(n)
		NovaLook.glows.append(n.material_override)
		_rings.append({"node": n, "age": 1.0, "life": 0.0})


func _pool(mesh: Mesh, count: int, m: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -60, 0)))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-6, -4, -8), Vector3(24, 22, 26))
	add_child(n)
	return mm


func plates(p: Vector3, col: Vector3, count: int, speed: float, size := 1.0, push := Vector3(0, 1.0, 0.3)) -> void:
	for i in count:
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.8, 1), randf_range(-0.6, 0.9)).normalized()
		_plate[_next_plate] = {"pos": p + dir * 0.10, "vel": (dir + push * 0.5) * randf_range(0.3, 1.0) * speed, "axis": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(),
			"spin": randf_range(4.0, 15.0), "turn": randf() * TAU, "life": randf_range(1.5, 2.6), "age": 0.0, "size": size * randf_range(0.45, 1.15), "col": col}
		_next_plate = (_next_plate + 1) % _plate.size()


func sparks(p: Vector3, col: Vector3, count: int, speed: float, life := 0.6, size := 1.0, push := Vector3.ZERO, fall := 5.0) -> void:
	for i in count:
		var dir := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-0.7, 0.7)).normalized() + push
		_spark[_next_spark] = {"pos": p, "vel": dir * speed * pow(randf_range(0.15, 1.0), 1.4), "life": life * randf_range(0.5, 1.3), "age": 0.0, "size": size * randf_range(0.6, 1.3), "col": col, "fall": fall}
		_next_spark = (_next_spark + 1) % SPARKS


func ring(p: Vector3, col: Vector3, size: float, life := 0.5, power := 1.6, flat := false) -> void:
	var r: Dictionary = _rings[_next_ring]
	_next_ring = (_next_ring + 1) % RINGS
	var n: MeshInstance3D = r["node"]
	n.position = p
	n.rotation.x = -PI * 0.5 if flat else 0.0
	n.scale = Vector3.ONE * size
	n.visible = true
	r["age"] = 0.0
	r["life"] = life
	var m := n.material_override as ShaderMaterial
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("power", power)


func flash(p: Vector3, col: Vector3, power: float, life := 0.35) -> void:
	lamps.append({"pos": p, "col": col, "power": power, "life": life, "age": 0.0})
	if lamps.size() > 3:
		lamps.pop_front()


func tick(delta: float, eye: Vector3) -> void:
	for i in _plate.size():
		var s := _plate[i]
		if s["age"] >= s["life"]:
			continue
		s["age"] += delta
		var mm := _plates[i % 4]
		var pos: Vector3 = s["pos"]
		if s["age"] >= s["life"] or pos.y < NovaBay.LEVEL:
			s["life"] = 0.0
			mm.set_instance_transform(i / 4, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -60, 0)))
			if pos.y < NovaBay.LEVEL + 0.1:                       # into the water
				ring(Vector3(pos.x, NovaBay.LEVEL + 0.02, pos.z), Vector3(0.5, 0.7, 1.0), 0.5, 0.8, 0.35, true)
				sparks(Vector3(pos.x, NovaBay.LEVEL + 0.05, pos.z), Vector3(0.5, 0.7, 1.0), 4, 1.6, 0.4, 0.6, Vector3(0, 1, 0))
			continue
		var v: Vector3 = s["vel"]
		v.y -= 6.5 * delta
		v *= exp(-delta * 0.7)
		s["vel"] = v
		s["pos"] = pos + v * delta
		s["turn"] += s["spin"] * delta
		var fade := smoothstep(0.0, 0.3, s["life"] - s["age"])
		mm.set_instance_transform(i / 4, Transform3D(Basis(s["axis"], s["turn"]) * (s["size"] * fade), s["pos"]))
		var c: Vector3 = s["col"]
		mm.set_instance_custom_data(i / 4, Color(c.x, c.y, c.z, 1.6 * exp(-s["age"] * 2.6)))
	for i in SPARKS:
		var s := _spark[i]
		if s["age"] >= s["life"]:
			continue
		s["age"] += delta
		if s["age"] >= s["life"]:
			_spark_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -60, 0)))
			continue
		var v: Vector3 = s["vel"]
		v.y -= s["fall"] * delta
		v *= exp(-delta * 2.6)
		s["vel"] = v
		s["pos"] += v * delta
		var k: float = 1.0 - s["age"] / s["life"]
		var y := v.normalized() if v.length() > 0.01 else Vector3.UP
		var x := y.cross((eye - (s["pos"] as Vector3)).normalized()).normalized()
		var w: float = 0.030 * s["size"]
		_spark_mm.set_instance_transform(i, Transform3D(Basis(x * w, y * (w * 1.6 + v.length() * 0.035), x.cross(y)), s["pos"]))
		var c: Vector3 = s["col"]
		_spark_mm.set_instance_custom_data(i, Color(c.x, c.y, c.z, 2.6 * k * k))
	for r in _rings:
		if r["age"] >= r["life"]:
			continue
		r["age"] += delta
		var n: MeshInstance3D = r["node"]
		n.set_instance_shader_parameter("age", clampf(r["age"] / r["life"], 0.0, 1.0))
		n.visible = r["age"] < r["life"]
	for l in lamps:
		l["age"] += delta
	lamps = lamps.filter(func(l): return l["age"] < l["life"])
