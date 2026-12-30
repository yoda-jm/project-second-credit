class_name NovaBay
extends Node3D
## The bay behind the field: a city along its shores, the gate standing in the water, traffic, searchlights; all that is solid is
## there twice, the second time head down under the water (shaders/water.gdshader looks through at it).

const LEVEL := 0.0
const EYE := 4.0                       ## the camera's height and distance, for which it is laid out
const FAR := 18.8
const GATE_Z := -70.0

var sky := ShaderMaterial.new()
var water: ShaderMaterial
var _own: Array[ShaderMaterial] = []
var _skin: ShaderMaterial
var _beams: Array[MeshInstance3D] = []
var _time := 0.0
var _surge := 0.0


func _init() -> void:
	sky.shader = load(NovaLook.SH + "sky.gdshader")
	sky.set_shader_parameter("t_detail", load(NovaLook.DETAIL))
	var up := Node3D.new()
	add_child(up)
	var towers := _city()
	up.add_child(towers)
	var gate := (load("res://games/novawardens/art/models/gate.glb") as PackedScene).instantiate() as Node3D
	NovaLook.dress(gate, "gate", Color(0, 0, 0, 0), 0.34)
	gate.position = _behind(5.6, 7.0, GATE_Z)
	gate.scale = Vector3.ONE * 5.5 * _wider(GATE_Z)
	up.add_child(gate)
	var rail := (load("res://games/novawardens/art/models/rail.glb") as PackedScene).instantiate() as Node3D
	NovaLook.dress(rail)
	up.add_child(rail)
	var down := up.duplicate() as Node3D
	down.scale = Vector3(1, -1, 1)
	add_child(down)
	# the skin across the gate
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_skin = NovaLook.shader("gate")
	_own.append(_skin)
	var skin := _show(q, _skin)
	skin.position = gate.position
	skin.scale = gate.scale
	# the water
	var plane := PlaneMesh.new()
	plane.size = Vector2(2400, 1240)
	water = NovaLook.shader("water")
	water.render_priority = -20
	_own.append(water)
	var w := _show(plane, water)
	w.position = Vector3(5.6, LEVEL, -600)
	_traffic()
	for k in 4:
		var b := QuadMesh.new()
		b.size = Vector2(9, 90)
		b.center_offset = Vector3(0, 45, 0)
		var m := NovaLook.glow(3, Vector3(0.55, 0.75, 1.0), 0.16)
		var mi := _show(b, m)
		mi.position = _behind([-6.5, -3.4, 15.2, 17.6][k], 4.2, -80.0)
		_beams.append(mi)


func _show(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


static func _wider(z: float) -> float:
	return (FAR - z) / FAR


## The point at depth z that is seen at (x, y) of the field.
static func _behind(x: float, y: float, z: float) -> Vector3:
	var k := _wider(z)
	return Vector3(5.6 + (x - 5.6) * k, EYE + (y - EYE) * k, z)


func _city() -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1978
	var at: Array[Transform3D] = []
	var own: Array[Color] = []
	var z := -20.0
	while z > -215.0:
		var k := _wider(z)
		var step := 3.0 + absf(z) * 0.030
		var x := -15.0 * k
		while x < 15.0 * k:
			var wide := rng.randf_range(0.75, 1.5) * step
			var ax := absf(x / k)
			x += wide * rng.randf_range(1.04, 1.5)
			# the bay opens in the middle: there the shore is far away
			if -z < lerpf(150.0, 16.0, smoothstep(3.2, 8.2, ax)) * rng.randf_range(0.92, 1.08) or rng.randf() < 0.12:
				continue
			var most := lerpf(4.9, 10.5, smoothstep(5.0, 11.0, ax))
			var tall := most if rng.randf() < 0.3 else lerpf(4.1, most, rng.randf_range(0.15, 0.75))
			var h := EYE + (tall - EYE) * k
			var s := Vector2(wide, wide * rng.randf_range(0.7, 1.2))
			var tone := Color(rng.randf(), 1.0 if rng.randf() < 0.42 else 0.0, 1.0 if rng.randf() < 0.13 else 0.0, 0)
			var steps := 1 + (rng.randi_range(0, 2) if h > 9.0 else 0)
			var foot := LEVEL
			for i in steps:
				var part := h * (0.64 if i == 0 and steps > 1 else 0.36 / maxi(steps - 1, 1) if steps > 1 else 1.0)
				at.append(Transform3D(Basis.from_scale(Vector3(s.x, part, s.y)), Vector3(5.6 + x - wide * 0.5, foot + part * 0.5, z + rng.randf_range(-0.3, 0.3) * step)))
				own.append(tone)
				foot += part
				s *= 0.70
		z -= step * 1.5
	var m := NovaLook.shader("city")
	_own.append(m)
	return _many(BoxMesh.new(), at, own, m)


func _many(mesh: Mesh, at: Array[Transform3D], own: Array[Color], m: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
		mm.set_instance_custom_data(i, own[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _traffic() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var at: Array[Transform3D] = []
	var own: Array[Color] = []
	for lane in 7:
		var z := rng.randf_range(-150.0, -35.0)
		var k := _wider(z)
		var y := rng.randf_range(4.5, 6.6)
		var way := 1.0 if lane % 2 else -1.0
		for i in 9:
			var t := Transform3D(Basis.from_scale(Vector3.ONE * (0.28 + 0.06 * k)), _behind(5.6, y, z) + Vector3(0, rng.randf_range(-0.2, 0.2), 0))
			at.append(t)
			own.append(Color(34.0 * k / t.basis.x.x, way * rng.randf_range(5.0, 9.0) / t.basis.x.x, rng.randf(), rng.randf()))
	var q := QuadMesh.new()
	q.size = Vector2(3.0, 0.8)
	var m := NovaLook.shader("traffic")
	_own.append(m)
	var n := _many(q, at, own, m)
	n.custom_aabb = AABB(Vector3(-400, 0, -300), Vector3(800, 60, 300))
	add_child(n)


func materials() -> Array[ShaderMaterial]:
	return _own


## The gate lets a fleet through, or takes a blow.
func surge() -> void:
	_surge = 1.0


func tick(delta: float, alarm: float) -> void:
	_time += delta
	_surge = maxf(0.0, _surge - delta * 0.5)
	_skin.set_shader_parameter("surge", _surge)
	for i in _beams.size():
		_beams[i].rotation.z = sin(_time * (0.16 + 0.05 * i) + i * 2.1) * (0.30 + 0.25 * alarm)
