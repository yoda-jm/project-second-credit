class_name InkCity
extends Node3D
## The city under the ink. It is planned for the whole board at the start of a stage (houses, streets, squares); a block rises for
## every cell that is claimed, low at the rim of the land and higher the further in it lies, so that no house ever hides the line
## of play. The shaders do the rising: they are only told when each cell was claimed and how high it may stand.

const E = preload("res://games/inkstorm/engine/ink_engine.gd")
const RAIL := 0.09                ## the height of the rim, which the pen and the sparks run on
const N := E.W * E.H

var material: ShaderMaterial
var _state := PackedFloat32Array()
var _plan := PackedFloat32Array()
var _lots := PackedFloat32Array()
var _state_tex: ImageTexture
var _plan_tex: ImageTexture
var _lots_tex: ImageTexture
var _jobs: Array[Dictionary] = []
var _job := {}
var _task := -1


func _init() -> void:
	_state.resize(N * 4)
	_plan.resize(N * 4)
	_lots.resize(N * 4)
	_state_tex = ImageTexture.create_from_image(_image(_state))
	_plan_tex = ImageTexture.create_from_image(_image(_plan))
	_lots_tex = ImageTexture.create_from_image(_image(_lots))
	material = InkLook.shader("city")
	material.set_shader_parameter("lots", _lots_tex)
	tell(material)
	var box := BoxMesh.new()
	box.size = Vector3(0.1, 1.0, 0.1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = N
	for i in N:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3((i % E.W + 0.5) * 0.1 - 6.4, 0, (i / E.W + 0.5) * 0.1 - 4.8)))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = material
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-6.5, -1, -4.9), Vector3(13, 3, 9.8))
	add_child(n)


## Lets a material know what stands where.
func tell(m: ShaderMaterial) -> void:
	m.set_shader_parameter("state", _state_tex)
	m.set_shader_parameter("plan", _plan_tex)


func _image(a: PackedFloat32Array) -> Image:
	return Image.create_from_data(E.W, E.H, false, Image.FORMAT_RGBAF, a.to_byte_array())


func plan(seed: int) -> void:
	_forget()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	_plan.fill(0.0)
	_split(rng, Rect2i(0, 0, E.W, E.H), 0)
	_plan_tex.update(_image(_plan))
	_lots_tex.update(_image(_lots))
	for i in N:
		_state[i * 4] = -1.0
		_state[i * 4 + 1] = RAIL
		_state[i * 4 + 2] = RAIL
		_state[i * 4 + 3] = -10.0


func _split(rng: RandomNumberGenerator, r: Rect2i, depth: int) -> void:
	if r.size.x <= 0 or r.size.y <= 0:
		return
	var most := maxi(r.size.x, r.size.y)
	if most <= 6 or (most <= 11 and rng.randf() < 0.35):
		_house(rng, r)
		return
	var wide := 2 if depth < 3 else 1
	var along_x := r.size.y > r.size.x                       # the street that cuts it runs along x
	var len := r.size.y if along_x else r.size.x
	var cut := clampi(int(len * rng.randf_range(0.36, 0.64)), 2, len - 2 - wide)
	if along_x:
		_fill(Rect2i(r.position.x, r.position.y + cut, r.size.x, wide), 0.055, rng.randf(), 1.0)
		_split(rng, Rect2i(r.position, Vector2i(r.size.x, cut)), depth + 1)
		_split(rng, Rect2i(r.position.x, r.position.y + cut + wide, r.size.x, r.size.y - cut - wide), depth + 1)
	else:
		_fill(Rect2i(r.position.x + cut, r.position.y, wide, r.size.y), 0.055, rng.randf(), 2.0)
		_split(rng, Rect2i(r.position, Vector2i(cut, r.size.y)), depth + 1)
		_split(rng, Rect2i(r.position.x + cut + wide, r.position.y, r.size.x - cut - wide, r.size.y), depth + 1)


func _house(rng: RandomNumberGenerator, r: Rect2i) -> void:
	var least := mini(r.size.x, r.size.y)
	if least >= 4 and rng.randf() < 0.13:
		_fill(r, 0.065, rng.randf(), 4.0)
		return
	var mid := (Vector2(r.get_center()) - Vector2(E.W, E.H) * 0.5) / Vector2(E.W, E.H)
	var h := rng.randf_range(0.14, 0.40) + (rng.randf_range(0.15, 0.55) if rng.randf() < 0.30 else 0.0) * (1.2 - mid.length())
	var seed := rng.randf()
	_fill(r, h, seed, 0.0)
	while least >= 4 and h > 0.24:                            # it draws in as it goes up
		r = r.grow(-1)
		least -= 2
		h += rng.randf_range(0.08, 0.22)
		_fill(r, h, seed, 0.0)


func _fill(r: Rect2i, h: float, seed: float, kind: float) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var i := (y * E.W + x) * 4
			_plan[i] = h
			_plan[i + 1] = seed
			_plan[i + 2] = kind
			_lots[i] = r.position.x
			_lots[i + 1] = r.position.y
			_lots[i + 2] = r.size.x
			_lots[i + 3] = r.size.y


## The land has changed: works out, on a thread of its own, when each new cell rises (later the further it lies from the line that
## closed it) and how high every cell may stand; then, when that is known, calls done with the delays (per cell, -1: not new).
## lines: the cells of the line; or, when the city is finished (whole), from: where the last of it starts to rise.
func grow(e: InkEngine, lines: Array[Vector2i], slow: bool, done := Callable(), whole := false, from := Vector2.ZERO) -> void:
	var line := PackedInt32Array()
	for c in lines:
		line.append(c.y * E.W + c.x)
	_jobs.append({"grid": e.grid.duplicate(), "claim": e.claim_time.duplicate(), "time": e.time, "line": line, "slow": slow, "done": done,
		"whole": whole, "from": from})
	set_process(true)


func _process(_delta: float) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		_take()
	if _jobs.is_empty():
		set_process(false)
		return
	_job = _jobs.pop_front()
	_job["state"] = _state.duplicate()
	_task = WorkerThreadPool.add_task(_work.bind(_job))


func _take() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_state = _job["state"]
	_state_tex.update(_job["image"])
	if (_job["done"] as Callable).is_valid():
		(_job["done"] as Callable).call(_job["delays"])


func _exit_tree() -> void:
	_forget()


func _forget() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_jobs.clear()


## Shows the land as it is, at once (the start of a stage).
func show_now(e: InkEngine) -> void:
	_forget()
	var j := {"grid": e.grid, "claim": e.claim_time, "time": e.time, "line": PackedInt32Array(), "slow": false, "whole": false, "from": Vector2.ZERO,
		"state": _state.duplicate()}
	_work(j)
	_state = j["state"]
	_state_tex.update(j["image"])


static func _work(j: Dictionary) -> void:
	var grid: PackedByteArray = j["grid"]
	var claim: PackedFloat32Array = j["claim"]
	var state: PackedFloat32Array = j["state"]
	var t0: float = j["time"]
	var whole: bool = j["whole"]
	var slow: bool = j["slow"]
	var from: Vector2 = j["from"]
	var W := E.W
	# how far each new cell lies from the line
	var delays := PackedFloat32Array()
	delays.resize(N)
	delays.fill(-1.0)
	var fresh := PackedInt32Array()
	for i in N:
		if state[i * 4] == -1.0 and (whole or grid[i] == E.CLAIMED):
			fresh.append(i)
	if whole:
		for i in fresh:
			delays[i] = 0.55 + Vector2(i % W, i / W).distance_to(from) * 0.022
	elif not fresh.is_empty() and claim[fresh[0]] > -5.0:
		var steps := PackedInt32Array()
		steps.resize(N)
		steps.fill(-2)
		for i in fresh:
			steps[i] = -1
		var q := PackedInt32Array()
		for i: int in j["line"]:
			if steps[i] == -1:
				steps[i] = 0
				q.append(i)
		if q.is_empty():
			q.append(fresh[0])
			steps[fresh[0]] = 0
		var head := 0
		while head < q.size():
			var i := q[head]
			head += 1
			var d := steps[i] + 1
			if steps[i + 1] == -1:
				steps[i + 1] = d
				q.append(i + 1)
			if steps[i - 1] == -1:
				steps[i - 1] = d
				q.append(i - 1)
			if steps[i + W] == -1:
				steps[i + W] = d
				q.append(i + W)
			if steps[i - W] == -1:
				steps[i - W] = d
				q.append(i - W)
		var far := maxi(1, steps[q[q.size() - 1]])
		var span := clampf(far / 45.0, 0.45, 1.4)
		for i in fresh:
			delays[i] = 0.06 + (float(steps[i]) / far if steps[i] >= 0 else 1.0) * span
	# how deep in the land each cell lies
	var deep := PackedInt32Array()
	deep.resize(N)
	deep.fill(10)
	if not whole:
		var q := PackedInt32Array()
		for i in N:
			if grid[i] != E.CLAIMED:
				deep[i] = 0
				q.append(i)
		var head := 0
		while head < q.size():
			var i := q[head]
			head += 1
			var d := deep[i] + 1
			if d > 9:
				break                                   # they come in order
			var x := i % W
			if x < W - 1 and deep[i + 1] > d:
				deep[i + 1] = d
				q.append(i + 1)
			if x > 0 and deep[i - 1] > d:
				deep[i - 1] = d
				q.append(i - 1)
			if i + W < N and deep[i + W] > d:
				deep[i + W] = d
				q.append(i + W)
			if i >= W and deep[i - W] > d:
				deep[i - W] = d
				q.append(i - W)
	for i in fresh:
		var cap := RAIL + maxf(0.0, deep[i] - 1) * 0.12
		var when := t0 + delays[i] if delays[i] >= 0.0 else -10.0
		state[i * 4] = when
		state[i * 4 + 1] = cap
		state[i * 4 + 2] = cap + (10.0 if slow else 0.0)
		state[i * 4 + 3] = when
	for i in N:
		var k := i * 4
		if state[k] == -1.0:
			continue
		var cap := RAIL + maxf(0.0, deep[i] - 1) * 0.12
		if absf(cap - state[k + 1]) > 0.001:
			state[k + 2] = state[k + 1] + (10.0 if state[k + 2] > 5.0 else 0.0)
			state[k + 1] = cap
			state[k + 3] = t0 + (0.55 if whole else 0.35)
	j["state"] = state
	j["delays"] = delays
	j["image"] = Image.create_from_data(W, E.H, false, Image.FORMAT_RGBAF, state.to_byte_array())


## How high a cell stands now (as the shaders have it).
func height(c: Vector2i, time: float) -> float:
	var k := (clampi(c.y, 0, E.H - 1) * E.W + clampi(c.x, 0, E.W - 1)) * 4
	if _state[k] == -1.0:
		return 0.0
	var was := _state[k + 2] - (10.0 if _state[k + 2] > 5.0 else 0.0)
	var cap := lerpf(was, _state[k + 1], smoothstep(0.0, 1.0, (time - _state[k + 3]) / 0.9))
	return InkView3D.spring((time - _state[k]) / 0.9) * minf(_plan[k], cap)
