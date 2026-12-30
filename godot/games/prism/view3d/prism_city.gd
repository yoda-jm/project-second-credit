class_name PrismCity
extends Node3D
## The city far below the arena: a grid of streets and some twelve hundred towers, one mesh drawn many times (shaders/city.gdshader).

const PITCH := 9.0
const LOW := -95.0

var _mats: Array[ShaderMaterial] = []


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2089
	var at: Array[Transform3D] = []
	var own: Array[Color] = []
	for x in range(-13, 13):
		for z in range(-13, 9):
			var c := Vector2(x + 0.5, z + 0.5) * PITCH
			var near := 1.0 - clampf(c.length() / 110.0, 0.0, 1.0)
			var parts := [[Vector2.ZERO, Vector2(6.0, 6.0)]]
			var cut := rng.randf()
			if cut < 0.35:
				parts = [[Vector2(-1.6, 0), Vector2(2.8, 6.0)], [Vector2(1.6, 0), Vector2(2.8, 6.0)]]
			elif cut < 0.65:
				parts = [[Vector2(-1.6, -1.6), Vector2(2.8, 2.8)], [Vector2(1.6, -1.6), Vector2(2.8, 2.8)], [Vector2(0, 1.6), Vector2(6.0, 2.8)]]
			for p in parts:
				var h := rng.randf_range(6.0, 26.0) + (rng.randf_range(10.0, 34.0) * near if rng.randf() < 0.45 else 0.0)
				var s: Vector2 = p[1] * rng.randf_range(0.82, 1.0)
				var edged := 1.0 if rng.randf() < 0.30 else 0.0
				var tone := Color(rng.randf(), edged, 0, 0)
				var steps := 1 + (rng.randi_range(0, 2) if h > 26.0 else 0)
				var foot := LOW
				for k in steps:                                  # a tall one draws in as it goes up
					var part := h * (0.62 if k == 0 and steps > 1 else 0.38 / maxi(steps - 1, 1) if steps > 1 else 1.0)
					at.append(Transform3D(Basis.from_scale(Vector3(s.x, part, s.y)), Vector3(c.x + p[0].x, foot + part * 0.5, c.y + p[0].y)))
					own.append(tone)
					foot += part
					s *= 0.68
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
		mm.set_instance_custom_data(i, own[i])
	var towers := MultiMeshInstance3D.new()
	towers.multimesh = mm
	towers.material_override = _mat(0.0)
	towers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(towers)
	var plane := PlaneMesh.new()
	plane.size = Vector2(3600, 3600)
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	ground.position = Vector3(0, LOW, 0)
	ground.material_override = _mat(1.0)
	add_child(ground)


func _mat(ground: float) -> ShaderMaterial:
	var m := PrismLook.shader("city")
	m.set_shader_parameter("ground", ground)
	m.set_shader_parameter("pitch", PITCH)
	m.set_shader_parameter("low", LOW)
	_mats.append(m)
	return m


func set_colours(a: Vector3, b: Vector3, bright: float) -> void:
	for m in _mats:
		m.set_shader_parameter("neon_a", a)
		m.set_shader_parameter("neon_b", b)
		m.set_shader_parameter("bright", bright)
