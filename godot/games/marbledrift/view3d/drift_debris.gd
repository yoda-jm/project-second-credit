class_name DriftDebris
extends Node3D
## Small solid things that fly and fall: the splinters of a broken marble, which bounce on the course, and the paper that
## falls at the goal. One MultiMesh each, moved here.

var course: DriftCourse
var _sets := {}


func _pool(kind: String, count: int) -> Dictionary:
	if _sets.has(kind):
		return _sets[kind]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var mi := MultiMeshInstance3D.new()
	if kind == "shard":
		mm.mesh = ((load(DriftPlace.M + "shard.glb") as PackedScene).instantiate().find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.13
		m.metallic_specular = 0.9
		m.rim_enabled = true
		mi.material_override = m
	else:
		var st := SurfaceTool.new()          # a curled strip
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in 7:
			var a := (i / 6.0 - 0.5) * 2.0
			for s in [-0.03, 0.03]:
				st.set_normal(Vector3(sin(a), cos(a), 0))
				st.add_vertex(Vector3(sin(a) * 0.065, cos(a) * 0.065 - 0.05, s + a * 0.008))
		mm.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.8
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER      # none right in front of the lens
		m.distance_fade_min_distance = 1.2
		m.distance_fade_max_distance = 1.7
		mi.material_override = m
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(100, 80, 140))
	add_child(mi)
	_sets[kind] = {"mm": mm, "bits": [], "next": 0}
	return _sets[kind]


func ready_all() -> void:
	_pool("shard", 90)
	_pool("paper", 160)


func burst(kind: String, at: Vector3, vel: Vector3, amount: int, speed: float, life: float, colours: Array) -> void:
	var s := _pool(kind, 160)
	var mm: MultiMesh = s["mm"]
	for i in amount:
		var k: int = s["next"]
		s["next"] = (k + 1) % mm.instance_count
		var d := Vector3(randf_range(-1, 1), randf_range(-0.2, 1.3), randf_range(-1, 1)).normalized()
		s["bits"] = s["bits"].filter(func(b): return b["i"] != k)
		s["bits"].append({"i": k, "p": at + (d * 0.15 if kind == "shard" else Vector3(randf_range(-2.6, 2.6), randf_range(0.0, 3.2), randf_range(-2.6, 2.6))), "v": vel * 0.45 + d * speed * randf_range(0.3, 1.0), "b": Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU),
			"ax": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized(), "w": randf_range(4, 18), "t": life * randf_range(0.7, 1.0),
			"s": randf_range(0.45, 1.5) if kind == "shard" else randf_range(0.7, 1.2), "ph": randf() * TAU})
		mm.set_instance_color(k, colours[randi() % colours.size()])


func step(delta: float) -> void:
	for kind in _sets:
		var mm: MultiMesh = _sets[kind]["mm"]
		var keep := []
		for b in _sets[kind]["bits"]:
			b["t"] -= delta
			var v: Vector3 = b["v"]
			var p: Vector3 = b["p"]
			if kind == "shard":
				v.y -= 16.0 * delta
			else:
				v = v.lerp(Vector3(sin(b["ph"] + b["t"] * 3.0) * 0.7, -1.15, cos(b["ph"] * 1.7 + b["t"] * 2.3) * 0.7), minf(1.0, delta * 2.6))
			p += v * delta
			var g := course.height_at(Vector2(p.x, p.z)) if course else -INF
			if p.y < g + 0.02 and p.y > g - 0.8:
				p.y = g + 0.02
				if kind == "shard" and v.y < -0.8:
					v = Vector3(v.x * 0.6, -v.y * 0.35, v.z * 0.6)
				else:
					v = Vector3.ZERO
					b["w"] = 0.0
			b["v"] = v
			b["p"] = p
			b["b"] = (Basis(b["ax"], b["w"] * delta) * b["b"]).orthonormalized()
			var s: float = b["s"] * clampf(b["t"] * 2.5, 0.0, 1.0)
			if b["t"] <= 0.0:
				s = 0.0001
			else:
				keep.append(b)
			mm.set_instance_transform(b["i"], Transform3D((b["b"] as Basis).scaled(Vector3.ONE * maxf(s, 0.0001)), p))
		_sets[kind]["bits"] = keep
