class_name TorchStone
extends Node3D
## The dungeon's masonry, laid stone by stone: walls in courses that cross from one to the next, so every corner is bonded,
## flagstones of four sizes each a little out of true, coping along the tops, and the rock behind sinking into the dark.
## Plain dark bodies stand behind the stones: they are the mortar, and throw the shadows. Tile (x, y) as in the view.

const E = preload("res://games/fourtorches/engine/torch_engine.gd")
const STONES := "res://games/fourtorches/art/models/stones.glb"
const COURSE := 0.34
const COURSES := 3           ## low enough that nobody is lost behind a wall
const COPE := 0.15
const TOP := COURSE * COURSES + COPE
const NEAR := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]
const PART := 11             ## the stones are cut into parts this many tiles wide: only those in sight are drawn

static var _meshes := {}
static var _mats := {}

var _lists := {}              ## "kind@mesh@part" -> the stones' places, as a MultiMesh wants them (PackedFloat32Array)
var _bed := []
var _body := []
var _rock := []
var _task := -1
var _rng := RandomNumberGenerator.new()


static func mesh(n: String) -> Mesh:
	if _meshes.is_empty():
		var s := (load(STONES) as PackedScene).instantiate()
		for c in s.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(c.name)] = (c as MeshInstance3D).mesh
		s.free()
	return _meshes[n]


static func material(kind: String) -> ShaderMaterial:
	if _mats.is_empty():
		for k: Array in [["wall", "stone", Color(0.47, 0.47, 0.47), 0.42, 0.0], ["cope", "stone", Color(0.56, 0.56, 0.57), 0.5, 0.0], ["floor", "rock", Color(0.5, 0.48, 0.46), 0.55, 0.8],
				["weak", "stone", Color(1.0, 0.76, 0.5), 0.6, 0.0]]:
			var m := ShaderMaterial.new()
			m.shader = preload("res://games/fourtorches/view3d/shaders/stone.gdshader")
			for t in ["col", "nrm", "rgh"]:
				m.set_shader_parameter("t_" + t, load(TorchPhoto.T + k[1] + "_" + t + ".jpg"))
			m.set_shader_parameter("tint", k[2])
			m.set_shader_parameter("scale", k[3])
			m.set_shader_parameter("damp", k[4])
			_mats[k[0]] = m
	return _mats[kind]


## Works the stones out on a thread (a third of a second) while the screen is dark, then shows them all at once.
func build(e: TorchEngine) -> void:
	mesh("block_0")
	material("wall")
	_task = WorkerThreadPool.add_task(_lay.bind(e))


func _process(_delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_show()
		set_process(false)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _lay(e: TorchEngine) -> void:
	_rng.seed = e.level * 71 + 3
	var gens := {}
	for g in e.gens:
		gens[g["cell"]] = true
	var taken := {}
	for y in range(-12, E.H + 12):
		for x in range(-16, E.W + 16):
			var c := Vector2i(x, y)
			if e.tile(c) != 0 or gens.has(c):
				if e.tile(c) != 3:
					_bed.append(Transform3D(Basis(), Vector3(x + 0.5, -0.07, y + 0.5)))
					_flag(e, c, gens, taken)
				continue
			var beside := false
			for d: Vector2i in NEAR:
				beside = beside or e.tile(c + d) != 0 or gens.has(c + d)
			if beside:
				_body.append(Transform3D(Basis().scaled(Vector3(0.94, TOP - 0.06, 0.94)), Vector3(x + 0.5, (TOP - 0.06) * 0.5, y + 0.5)))
				_wall(c)
			else:
				_rock.append(Transform3D(Basis(), Vector3(x + 0.5, TOP - 0.12, y + 0.5)))
				var far := _far(e, c, gens)        # the rock behind shows for two more rows, each darker
				if far <= 3:
					_cope(c, 0.6 if far == 2 else 0.86)


func _show() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.035, 0.03, 0.027)
	dark.roughness = 1.0
	dark.metallic_specular = 0.1
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	_plain(pm, dark, _bed)
	_plain(BoxMesh.new(), dark, _body)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.006, 0.005, 0.006)
	_plain(pm, black, _rock)
	for k: String in _lists:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh(k.get_slice("@", 1))
		mm.instance_count = (_lists[k] as PackedFloat32Array).size() / 16
		mm.buffer = _lists[k]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = material(k.get_slice("@", 0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_lists.clear()


## How many tiles from the nearest floor, 2 or 3; 9 when further.
func _far(e: TorchEngine, c: Vector2i, gens: Dictionary) -> int:
	for r in [2, 3]:
		for d in range(-r, r + 1):
			for o: Vector2i in [c + Vector2i(d, -r), c + Vector2i(d, r), c + Vector2i(-r, d), c + Vector2i(r, d)]:
				if e.tile(o) != 0 or gens.has(o):
					return r
	return 9


func _plain(m: Mesh, mat: Material, xs: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	add_child(mi)


func _put(kind: String, name_: String, at: Vector3, turn: float, tone := 1.0, deep := 0.0, lean := 0.006) -> void:
	var k := "%s@%s@%d_%d" % [kind, name_, floori(at.x / PART), floori(at.z / PART)]
	if not _lists.has(k):
		_lists[k] = PackedFloat32Array()
	var b := Basis.from_euler(Vector3(_rng.randf_range(-lean, lean), turn + _rng.randf_range(-lean, lean) * 1.5 + (PI if _rng.randf() < 0.5 else 0.0), _rng.randf_range(-lean, lean)))
	_lists[k].append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z,
		tone * _rng.randf_range(0.74, 1.14), _rng.randf(), deep, 0.0]))


func _wall(c: Vector2i) -> void:
	for k in COURSES:
		var along := (k + c.x + c.y) % 2 == 0
		for s in [-0.25, 0.25]:
			var off := Vector3(0, 0, s) if along else Vector3(s, 0, 0)
			off += Vector3(_rng.randf_range(-0.012, 0.012), 0, _rng.randf_range(-0.012, 0.012))
			_put("wall", "block_%d" % _rng.randi_range(0, 3), Vector3(c.x + 0.5, k * COURSE, c.y + 0.5) + off, 0.0 if along else PI * 0.5, 0.85 + 0.05 * k)
	_cope(c, 0.0)


func _cope(c: Vector2i, deep: float) -> void:
	var across := (c.x + c.y) % 2 == 0
	for s in [-0.25, 0.25]:
		var off := Vector3(0, 0, s) if across else Vector3(s, 0, 0)
		_put("cope", "cope_%d" % _rng.randi_range(0, 2), Vector3(c.x + 0.5, COURSE * COURSES, c.y + 0.5) + off, 0.0 if across else PI * 0.5, 1.0, deep)


## The flagstones of a cell: part of a slab two cells long, one large, two halves or four small ones.
func _flag(e: TorchEngine, c: Vector2i, gens: Dictionary, taken: Dictionary) -> void:
	if taken.has(c):
		return
	taken[c] = true
	var at := Vector3(c.x + 0.5, -0.12, c.y + 0.5)
	var v := _rng.randi_range(0, 2)
	var pick := _rng.randf()
	var side := Vector2i(1, 0) if _rng.randf() < 0.5 else Vector2i(0, 1)
	var o := c + side
	if pick < 0.3 and not taken.has(o) and e.tile(o) not in [0, 3] and not gens.has(o):
		taken[o] = true
		_put("floor", "flag_l_%d" % v, at + Vector3(side.x, 0, side.y) * 0.5 + Vector3(0, _sink(), 0), 0.0 if side.x else PI * 0.5)
	elif pick < 0.5:
		_put("floor", "flag_q_%d" % v, at + Vector3(0, _sink(), 0), 0.0)
	elif pick < 0.82:
		for s in [-0.25, 0.25]:
			_put("floor", "flag_h_%d" % _rng.randi_range(0, 2), at + (Vector3(0, 0, s) if side.x else Vector3(s, 0, 0)) + Vector3(0, _sink(), 0), 0.0 if side.x else PI * 0.5)
	else:
		for sx in [-0.25, 0.25]:
			for sz in [-0.25, 0.25]:
				_put("floor", "flag_s_%d" % _rng.randi_range(0, 2), at + Vector3(sx, _sink(), sz), 0.0)


func _sink() -> float:
	return -_rng.randf_range(0.0, 0.018)


static func single(kind: String, name_: String, tone := 1.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh(name_)
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D())
	mm.set_instance_custom_data(0, Color(tone, randf(), 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material(kind)
	return mi


## A wall about to fall: paler stones, loose and out of line, with gaps between them.
static func weak() -> Node3D:
	var n := Node3D.new()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for k in 4:
		for i in 6:
			var s := single("weak", "chunk_%d" % r.randi_range(0, 3), r.randf_range(0.7, 1.1))
			s.position = Vector3(-0.32 + 0.32 * (i % 3) + r.randf_range(-0.05, 0.05), k * 0.27, (-0.2 if i < 3 else 0.2) + r.randf_range(-0.05, 0.05))
			s.rotation = Vector3(r.randf_range(-0.15, 0.15), r.randf_range(-0.5, 0.5), r.randf_range(-0.15, 0.15))
			n.add_child(s)
	return n


## The side a way down is entered from: an open one, the camera's side if it can be.
static func entry(e: TorchEngine, c: Vector2i) -> Vector3:
	for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
		if e.tile(c + d) != 0:
			return Vector3(d.x, 0, d.y)
	return Vector3(0, 0, 1)


## The way down: steps sinking away from the camera, with the next level's light coming up.
static func stairs(glow: Color) -> Node3D:
	var n := Node3D.new()
	for k in 4:
		var s := single("cope", "flag_h_%d" % (k % 3), 1.1 - 0.12 * k)
		s.scale = Vector3(1, 2.4, 0.66)
		s.position = Vector3(0, -0.3 - 0.2 * k, 0.37 - 0.25 * k)
		n.add_child(s)
	for side in [[Vector3(-0.53, -0.5, 0), Vector3(0.08, 1.0, 1.1)], [Vector3(0.53, -0.5, 0), Vector3(0.08, 1.0, 1.1)], [Vector3(0, -0.5, -0.53), Vector3(1.1, 1.0, 0.08)]]:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = side[1]
		b.mesh = bm
		b.material_override = TorchPhoto.photo().material("stone")
		b.position = side[0]
		n.add_child(b)
	# a shaft of light standing over it: seen from across the hall
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.62
	cm.bottom_radius = 0.42
	cm.height = 2.2
	cm.cap_top = false
	cm.cap_bottom = false
	shaft.mesh = cm
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.position.y = 0.7
	var m := ShaderMaterial.new()
	m.shader = preload("res://games/fourtorches/view3d/shaders/shaft.gdshader")
	m.set_shader_parameter("tint", glow)
	shaft.material_override = m
	n.add_child(shaft)
	return n
