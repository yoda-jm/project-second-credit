class_name PrismChips
extends Node3D
## What a broken brick leaves: splinters of its own crystal, still alight, that fly, fall, bounce and slide on the floor, each with
## the light it sheds there, and go out after a while. `rate` slows them with the picture.

const MOST := 120            ## of each shape
const SHAPES := 4
const M := "res://games/prism/art/models/chip_%d.glb"
const HIDDEN := Transform3D(Basis(Vector3(0.0001, 0, 0), Vector3(0, 0.0001, 0), Vector3(0, 0, 0.0001)), Vector3(0, -50, 0))

var rate := 1.0
var beads: Array[Vector3] = []       ## balls that push them about
var glass: Array[ShaderMaterial] = []      ## one a shape: each knows its own
var light: Array[ShaderMaterial] = []
var _mm: Array[MultiMesh] = []
var _spots: Array[MultiMesh] = []
var _bits: Array = []                ## per shape: Array of {p, v, q (turn), w (spin), s, life, floor}
var _far: Array[PackedVector3Array] = []     ## per shape: the points that stick out most, any way it is turned
var _next := [0, 0, 0, 0]
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	for k in SHAPES:
		var m := PrismLook.shader("chip")
		var planes := PackedVector4Array(PrismShapes.PLANES[k])
		var balls := PackedVector4Array(PrismShapes.BALLS[k])
		m.set_shader_parameter("plane_n", planes.size())
		m.set_shader_parameter("ball_n", balls.size())
		planes.resize(7)
		balls.resize(4)
		m.set_shader_parameter("planes", planes)
		m.set_shader_parameter("balls", balls)
		glass.append(m)
		var l := PrismLook.shader("spot")
		light.append(l)


func _ready() -> void:
	_rng.seed = 11
	for k in SHAPES:
		var n: Node3D = (load(M % k) as PackedScene).instantiate()
		var mesh: Mesh = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		_far.append(_outmost(mesh))
		_mm.append(_many(mesh, glass[k]))
		_spots.append(_many(_card(), light[k]))
		n.free()
		var a: Array[Dictionary] = []
		a.resize(MOST)
		_bits.append(a)


func _card() -> Mesh:
	var p := PlaneMesh.new()
	p.size = Vector2(1, 1)
	return p


func _outmost(mesh: Mesh) -> PackedVector3Array:
	var pts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var out := PackedVector3Array()
	for i in 26:
		var h := 1.0 - (i + 0.5) / 13.0
		var d := Vector3(sqrt(1.0 - h * h) * cos(i * 2.4), h, sqrt(1.0 - h * h) * sin(i * 2.4))
		var best := pts[0]
		for p in pts:
			if p.dot(d) > best.dot(d):
				best = p
		if best not in out:
			out.append(best)
	return out


## How far below its middle a piece reaches.
func _foot(k: int, q: Quaternion, s: float) -> float:
	var down := q.inverse() * Vector3.DOWN
	var m := 0.0
	for p in _far[k]:
		m = maxf(m, p.dot(down))
	return m * s


## The turn that lays the piece on its nearest flat face.
func _lying(k: int, q: Quaternion) -> Quaternion:
	var best := Vector3.UP
	var most := -2.0
	for f: Vector4 in PrismShapes.PLANES[k]:
		if k > 1 and absf(f.y) < 0.4:
			continue                                # a flake does not stand on its edge
		var w := q * Vector3(f.x, f.y, f.z)
		if -w.y > most:
			most = -w.y
			best = w
	return Quaternion(best.normalized(), Vector3.DOWN) * q


func _many(mesh: Mesh, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = MOST
	for i in MOST:
		mm.set_instance_transform(i, HIDDEN)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-12, -2, -14), Vector3(24, 14, 28))
	add_child(mi)
	return mm


func clear() -> void:
	for k in SHAPES:
		for i in MOST:
			if not (_bits[k][i] as Dictionary).is_empty():
				_bits[k][i] = {}
				_mm[k].set_instance_transform(i, HIDDEN)
				_spots[k].set_instance_transform(i, HIDDEN)


## A brick whose foot is at pos goes to pieces, knocked along `push`.
func shatter(pos: Vector3, tint: Vector3, push := Vector3.ZERO, amount := 20, force := 1.0) -> void:
	for i in amount:
		var k := i % SHAPES
		var at := Vector3(_rng.randf_range(-0.42, 0.42), _rng.randf_range(0.08, 0.56), _rng.randf_range(-0.18, 0.18))
		var out := Vector3(at.x * 1.6, _rng.randf_range(0.2, 1.1), at.z * 3.0)
		var big := i < 8
		var dust := i >= 26
		_bits[k][_next[k]] = {"p": pos + at, "v": (out * _rng.randf_range(1.2, 3.4) + push * _rng.randf_range(0.1, 0.5)) * force,
			"q": Quaternion(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized(), _rng.randf() * TAU),
			"w": Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 14.0,
			"s": _rng.randf_range(0.22, 0.36) if big else _rng.randf_range(0.018, 0.05) if dust else _rng.randf_range(0.05, 0.16), "life": _rng.randf_range(1.6, 3.4), "rest": false}
		_bits[k][_next[k]]["whole"] = _bits[k][_next[k]]["life"]
		_bits[k][_next[k]]["c"] = tint
		_bits[k][_next[k]]["seed"] = _rng.randf() * 0.98
		_next[k] = (_next[k] + 1) % MOST


func _process(delta: float) -> void:
	delta *= rate
	for k in SHAPES:
		for i in MOST:
			var b: Dictionary = _bits[k][i]
			if b.is_empty():
				continue
			b["life"] -= delta
			if b["life"] <= 0.0:
				_bits[k][i] = {}
				_mm[k].set_instance_transform(i, HIDDEN)
				_spots[k].set_instance_transform(i, HIDDEN)
				continue
			var p: Vector3 = b["p"]
			var v: Vector3 = b["v"]
			var s: float = b["s"]
			var low := s * 0.3 if s < 0.12 or p.y > s else _foot(k, b["q"], s)
			for c in beads:
				var o := Vector3(p.x - c.x, 0, p.z - c.z)
				if p.y < 0.35 and o.length_squared() < 0.075:
					v += o.normalized() * 3.0 + Vector3(0, 0.8, 0)
					b["rest"] = false
			if not b["rest"]:
				v.y -= 13.0 * delta
				p += v * delta
				b["q"] = (Quaternion.from_euler(b["w"] * delta) * (b["q"] as Quaternion)).normalized()
				if p.y < low:
					p.y = low
					if v.y < -0.8:
						v = Vector3(v.x * 0.7, -v.y * 0.32, v.z * 0.7)
						b["w"] *= 0.6
					else:
						v = Vector3(v.x, 0, v.z).move_toward(Vector3.ZERO, 9.0 * delta)
						b["w"] = (b["w"] as Vector3).move_toward(Vector3.ZERO, 60.0 * delta)
						b["w"] = (b["w"] as Vector3) * exp(-12.0 * delta)
						var lie := _lying(k, b["q"])
						b["q"] = (b["q"] as Quaternion).slerp(lie, 1.0 - exp(-14.0 * delta)).normalized()
						p.y = _foot(k, b["q"], s)
						if v.length_squared() < 0.001 and (b["q"] as Quaternion).angle_to(lie) < 0.02:
							b["rest"] = true
				if absf(p.x) > 6.35:
					p.x = signf(p.x) * 6.35
					v.x *= -0.4
				if p.z < -8.35:
					p.z = -8.35
					v.z *= -0.4
				b["p"] = p
				b["v"] = v
			var size := s * minf(1.0, float(b["life"]) * 2.5)
			var basis := Basis(b["q"] as Quaternion)
			_mm[k].set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * size), p))
			var heat := exp(-(float(b["whole"]) - float(b["life"])) * 1.1)
			var own := Color(b["c"].x, b["c"].y, b["c"].z, floorf(heat * 99.0) + float(b["seed"]))
			_mm[k].set_instance_custom_data(i, own)
			var wide := (s * 3.0 + p.y * 1.2 + 0.12) * minf(1.0, float(b["life"]) * 2.5)
			if p.z < 8.6 and p.y < 1.6 and s > 0.05:
				_spots[k].set_instance_custom_data(i, own)
				_spots[k].set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(wide, 1, wide) * 2.0), Vector3(p.x, 0.006, p.z)))
			else:
				_spots[k].set_instance_transform(i, HIDDEN)
