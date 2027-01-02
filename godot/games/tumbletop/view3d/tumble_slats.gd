class_name TumbleSlats
extends Node3D
## The pyramid: 28 painted boxes, each with six three-sided slats in its top that turn to show its colour (shaders/slat.gdshader).
## Everything is drawn by two MultiMeshes; only the cubes that move are written again.

const N := 6
const PITCH := 0.15
const IN := 0.0433                ## from a slat's axis to its faces
const TURN := 0.24                ## seconds a slat takes
const WAVE := 0.035               ## and the next one begins this much later

signal clicked(at: Vector3)       ## a cube's slats have all turned

var _boxes: MultiMesh
var _slats: MultiMesh
var _mat: ShaderMaterial
var _cubes := {}                  ## cell -> {i, face, from, to, t, flip, dip, gleam, busy}


func _ready() -> void:
	var src := (load("res://games/tumbletop/art/models/cube.glb") as PackedScene).instantiate()
	var mi := src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mesh := mi.mesh.duplicate() as ArrayMesh
	for s in mesh.get_surface_count():
		var kind := TumblePhoto.photo().kind_of(mi.mesh.surface_get_material(s).resource_name)
		mesh.surface_set_material(s, TumblePhoto.photo().material(kind, "cube"))
	src.free()
	_boxes = _multi(mesh, 28, false)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://games/tumbletop/shaders/slat.gdshader")
	for t in [["t_wood", "maple_col"], ["t_nrm", "maple_nrm"], ["t_detail", "detail"]]:
		_mat.set_shader_parameter(t[0], load(TumblePhoto.T + t[1] + ".jpg"))
	var prism := _prism()
	prism.surface_set_material(0, _mat)
	_slats = _multi(prism, 28 * N, true)
	var i := 0
	for c in TumbleEngine.cells():
		_cubes[c] = {"i": i, "face": 0, "from": 0.0, "to": 0.0, "t": 9.0, "flip": false, "dip": 0.0, "gleam": 0.0, "busy": false}
		i += 1


func _multi(mesh: Mesh, n: int, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = n
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.custom_aabb = AABB(Vector3(-2, -8, -2), Vector3(11, 10, 11))
	add_child(node)
	return mm


## One slat along x: three faces, each with its number in UV2 and its place (along, across) in UV, and two ends.
static func _prism() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := 0.404
	var hw := PITCH * 0.5 - 0.004
	for k in 3:
		var a := -TAU / 3.0 * k
		var nrm := Vector3(0, cos(a), sin(a))
		var tan := Vector3(0, -sin(a), cos(a))
		for v in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
			st.set_normal((nrm + tan * 0.12 * v[1]).normalized())
			st.set_tangent(Plane(Vector3(1, 0, 0), -1.0))
			st.set_uv(Vector2(hx * v[0], hw * v[1]))
			st.set_uv2(Vector2(k, 0))
			st.add_vertex(Vector3(hx * v[0], 0, 0) + nrm * IN + tan * hw * v[1])
	return st.commit()


## The colours of a level and the picture every cube shows at once.
func paint(c0: Color, c1: Color, c2: Color) -> void:
	_mat.set_shader_parameter("c0", c0)
	_mat.set_shader_parameter("c1", c1)
	_mat.set_shader_parameter("c2", c2)


func reset(faces: Dictionary) -> void:
	for c in _cubes:
		var d: Dictionary = _cubes[c]
		d["face"] = faces[c]
		d["from"] = TAU / 3.0 * faces[c]
		d["to"] = d["from"]
		d["t"] = 9.0
		d["dip"] = 0.0
		d["gleam"] = 0.0
		_write(c)


func show_face(c: Vector2i, face: int, away: bool) -> void:
	var d: Dictionary = _cubes[c]
	var step := posmod(face - int(d["face"]), 3)
	if step == 0:
		return
	d["from"] = d["to"]
	d["to"] += TAU / 3.0 * (step if step == 1 or away else step - 3)
	d["face"] = face
	d["t"] = 0.0
	d["flip"] = away
	d["busy"] = true


## All six turn right round, and round again: the finale.
func spin(c: Vector2i, turns: int, wait: float) -> void:
	var d: Dictionary = _cubes[c]
	d["from"] = d["to"]
	d["to"] += TAU * turns
	d["t"] = -wait
	d["busy"] = false


func dip(c: Vector2i) -> void:
	_cubes[c]["dip"] = 1.0


func gleam(c: Vector2i, v := 1.0) -> void:
	_cubes[c]["gleam"] = v


func dip_of(c: Vector2i) -> float:
	return -sin(_cubes[c]["dip"] * PI) * 0.06 if _cubes.has(c) else 0.0


func step(delta: float) -> void:
	for c in _cubes:
		var d: Dictionary = _cubes[c]
		var span := TURN * maxf(1.0, absf(d["to"] - d["from"]) / 3.0)
		if d["t"] > span + WAVE * N + 0.1 and d["dip"] <= 0.0 and d["gleam"] <= 0.0:
			continue
		d["t"] += delta
		d["dip"] = maxf(0.0, d["dip"] - delta * 5.0)
		d["gleam"] = maxf(0.0, d["gleam"] - delta * 2.2)
		if d["busy"] and d["t"] > TURN + WAVE * N:
			d["busy"] = false
			clicked.emit(TumbleEngine.cube3(c))
		_write(c)


func _write(c: Vector2i) -> void:
	var d: Dictionary = _cubes[c]
	var at := TumbleEngine.cube3(c) + Vector3(0, dip_of(c), 0)
	# twins differ: the boxes stand a hair askew, as if set by hand
	var h := float(hash(c) % 1000) / 1000.0
	_boxes.set_instance_transform(d["i"], Transform3D(Basis(Vector3.UP, (h - 0.5) * 0.012), at))
	var span := TURN * maxf(1.0, absf(d["to"] - d["from"]) / 3.0)
	for k in N:
		var z := (k - (N - 1) * 0.5) * PITCH * 0.955
		var late := WAVE * (N - 1 - k if d["flip"] else k)
		var u := clampf((d["t"] - late) / span, 0.0, 1.0)
		var e := 1.0 + 2.1 * pow(u - 1.0, 3.0) + 1.1 * pow(u - 1.0, 2.0)      # a little past, and back into its notch
		var n: int = d["i"] * N + k
		_slats.set_instance_transform(n, Transform3D(Basis(), at + Vector3(0, 0.5 - IN - 0.006, z)))
		_slats.set_instance_custom_data(n, Color(lerpf(d["from"], d["to"], e), d["gleam"], z, h + k * 0.137))
