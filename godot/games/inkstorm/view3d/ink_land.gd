class_name InkLand
extends Node3D
## The map under the ink. It is made for the whole board at the start of a stage (its heights, its shores, where the pieces will
## stand); a tile of it rises for every cell that is claimed, low at the rim of the land and in full relief the further in it lies,
## so that nothing ever hides the line of play. The shader does the rising: it is only told when each cell was claimed and how
## high it may stand. Small carved pieces (houses, trees, mills, ships) are set down on it as soon as there is room for them.

const E = preload("res://games/inkstorm/engine/ink_engine.gd")
const RAIL := 0.09                ## the height of the rim, which the pen and the sparks run on
const N := E.W * E.H
const HW := 256
const HH := 192
const SEA_Y := 0.075
const KINDS := {"tree": 150, "pine": 90, "house": 70, "tower": 10, "mill": 8, "mill_sails": 8, "ship": 12, "stone": 40}

var material: ShaderMaterial
var sea := 0.42
var _state := PackedFloat32Array()
var _high := PackedFloat32Array()
var _state_tex: ImageTexture
var _high_tex: ImageTexture
var _told: Array[ShaderMaterial] = []
var _jobs: Array[Dictionary] = []
var _job := {}
var _task := -1
var _mm := {}
var _draft := {}
var _draft_task := -1
var _pieces: Array[Dictionary] = []       ## {kind, slot, cell, at, turn, size, up (when it is set down, -1: not yet), done}


func _init() -> void:
	_state.resize(N * 4)
	_high.resize(HW * HH)
	_state_tex = ImageTexture.create_from_image(_image(_state))
	_high_tex = ImageTexture.create_from_image(_heights())
	material = InkPhoto.shader("land")
	material.set_shader_parameter("state", _state_tex)
	tell(material)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _tile()
	mm.instance_count = N
	for i in N:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3((i % E.W + 0.5) * 0.1 - 6.4, 0, (i / E.W + 0.5) * 0.1 - 4.8)))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = material
	n.custom_aabb = AABB(Vector3(-6.5, -1, -4.9), Vector3(13, 3, 9.8))
	add_child(n)
	for k in KINDS:
		var pm := MultiMesh.new()
		pm.transform_format = MultiMesh.TRANSFORM_3D
		pm.mesh = InkPhoto.mesh(k)
		pm.instance_count = KINDS[k]
		var pn := MultiMeshInstance3D.new()
		pn.multimesh = pm
		pn.custom_aabb = n.custom_aabb
		add_child(pn)
		_mm[k] = pm


## One cell of the map: its top, and four sides down into the ink.
func _tile() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(p: Vector3, n: Vector3, side: float, foot: float) -> void:
		st.set_color(Color(side, 0, 0))
		st.set_normal(n)
		st.set_uv(Vector2(0, foot))
		st.add_vertex(p)
	var a := Vector3(-0.05, 0, -0.05)
	var c := Vector3(0.05, 0, 0.05)
	for p in [a, Vector3(0.05, 0, -0.05), c, a, c, Vector3(-0.05, 0, 0.05)]:
		put.call(p, Vector3.UP, 0.0, 0.0)
	for k in 4:
		var turn := Basis(Vector3.UP, k * PI * 0.5)
		var l := turn * Vector3(-0.05, 0, 0.05)
		var r := turn * Vector3(0.05, 0, 0.05)
		for v in [[l, 0.0], [r, 0.0], [r, 1.0], [l, 0.0], [r, 1.0], [l, 1.0]]:
			put.call(v[0], turn * Vector3.BACK, 1.0, v[1])
	st.index()
	return st.commit()


## Lets a material know what lies under the ink.
func tell(m: ShaderMaterial) -> void:
	_told.append(m)
	m.set_shader_parameter("t_high", _high_tex)
	var pictures := {"t_paper": "paper_col.jpg", "t_paper_nrm": "paper_nrm.jpg", "t_detail": "detail.jpg", "t_rose": "rose.png"}
	for k in pictures:
		m.set_shader_parameter(k, load(InkPhoto.T + pictures[k]))


func _image(a: PackedFloat32Array) -> Image:
	return Image.create_from_data(E.W, E.H, false, Image.FORMAT_RGBAF, a.to_byte_array())


func _heights() -> Image:
	var im := Image.create_from_data(HW, HH, false, Image.FORMAT_RF, _high.to_byte_array())
	im.convert(Image.FORMAT_RH)                    # every renderer can smooth these
	return im


## The heights at a cell (or between).
func high(c: Vector2) -> float:
	return _in(_high, c)


static func _in(a: PackedFloat32Array, c: Vector2) -> float:
	return a[clampi(int(c.y * 2.0), 0, HH - 1) * HW + clampi(int(c.x * 2.0), 0, HW - 1)]


func _relief(h: float) -> float:
	return SEA_Y if h < sea else SEA_Y + 0.02 * smoothstep(0.0, 0.012, h - sea) + pow((h - sea) / (1.0 - sea), 1.25) * 0.72


## Starts on a map ahead of time (while the one before is being looked at): a fifth of a second of work.
func prepare(seed: int, land: Dictionary) -> void:
	_drop_draft()
	_draft = {"seed": seed}
	_draft_task = WorkerThreadPool.add_task(_survey.bind(_draft, seed, land))


func _drop_draft() -> void:
	if _draft_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_draft_task)
		_draft_task = -1


func plan(seed: int, land: Dictionary) -> void:
	_forget()
	_drop_draft()
	if _draft.get("seed", -1) != seed:
		_draft = {"seed": seed}
		_survey(_draft, seed, land)
	sea = land["sea"]
	_high = _draft["high"]
	_pieces.assign(_draft["pieces"])
	var rose: Vector2 = _draft["rose"]
	_draft = {}
	_high_tex.update(_heights())
	var at := InkView3D.world(rose)
	for m in _told:
		m.set_shader_parameter("sea", sea)
		m.set_shader_parameter("rose_at", Vector3(at.x, at.z, 1.0))
		for k in ["paper_col", "sea_col", "low_col", "high_col", "peak_col"]:
			m.set_shader_parameter(k, land[k])
	for k in KINDS:
		for i in KINDS[k]:
			(_mm[k] as MultiMesh).set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
	for i in N:
		_state[i * 4] = -1.0
		_state[i * 4 + 1] = RAIL
		_state[i * 4 + 2] = RAIL
		_state[i * 4 + 3] = -10.0


## Works a map out: its heights, where the wind rose goes, where its pieces stand. On a thread: it only writes to out.
static func _survey(out: Dictionary, seed: int, land: Dictionary) -> void:
	var tall := PackedFloat32Array()
	tall.resize(HW * HH)
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.014
	n.fractal_octaves = 5
	n.fractal_gain = 0.42
	var ridge := FastNoiseLite.new()
	ridge.seed = seed + 5
	ridge.frequency = 0.020
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves = 3
	for y in HH:
		for x in HW:
			var v := 0.47 + n.get_noise_2d(x, y) * 0.62
			v += maxf(0.0, v - 0.50) * (0.35 + 0.9 * ridge.get_noise_2d(x, y))
			if v > 0.75:                                      # rounded off, never cut flat
				v = 0.75 + 0.25 * (1.0 - exp((0.75 - v) / 0.25))
			tall[y * HW + x] = maxf(v, 0.0)
	# the wind rose goes where the open sea is widest
	var best := -INF
	var rose := Vector2.ZERO
	for y in range(16, E.H - 16, 5):
		for x in range(16, E.W - 16, 5):
			var most := 0.0
			for k in 12:
				var p := Vector2(x, y) + Vector2.from_angle(k * TAU / 12.0) * 9.0
				most = maxf(most, _in(tall, p))
			most = maxf(most, _in(tall, Vector2(x, y)))
			if -most > best:
				best = -most
				rose = Vector2(x, y)
	out["high"] = tall
	out["rose"] = rose
	out["pieces"] = _place(tall, land["sea"], seed, rose, land["woods"])


## Where the pieces will stand: villages by the shore, woods, pines higher up, a few mills and towers, ships at sea.
static func _place(tall: PackedFloat32Array, sea: float, seed: int, rose: Vector2, woods: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 31
	var grove := FastNoiseLite.new()
	grove.seed = seed + 9
	grove.frequency = 0.045
	var used := {}
	var taken: Array[Vector3] = []                 # x, y, how far it keeps the others off
	for i in 2600:
		var c := Vector2(rng.randf_range(4, E.W - 4), rng.randf_range(4, E.H - 4))
		var h := _in(tall, c)
		var up := (h - sea) / (1.0 - sea)
		var kind := ""
		var room := 2.6
		if h < sea - 0.035:
			if c.distance_to(rose) > 14.0:
				kind = "ship"
				room = 13.0
		elif up > 0.03:
			var g := grove.get_noise_2d(c.x, c.y)
			if up > 0.42:
				kind = "stone"
				room = 5.5
			elif g > 0.10:
				kind = "pine" if up > 0.20 or woods[rng.randi() % woods.size()] == "pine" else "tree"
				room = 1.9
			elif g < -0.12 and up < 0.26:
				var q := rng.randf()
				kind = "house" if q < 0.90 else "tower"
				room = 3.4 if kind == "house" else 6.0
			elif rng.randf() < 0.10:
				kind = "mill"
				room = 9.0
		if kind == "" or used.get(kind, 0) >= KINDS[kind] or (kind == "stone" and rng.randf() < 0.6):
			continue
		var free := true
		for t in taken:
			if Vector2(t.x, t.y).distance_to(c) < maxf(t.z, room) if kind in ["ship", "mill", "tower"] else Vector2(t.x, t.y).distance_to(c) < minf(t.z, room) + 0.6:
				free = false
				break
		if not free:
			continue
		taken.append(Vector3(c.x, c.y, room))
		var slot: int = used.get(kind, 0)
		used[kind] = slot + 1
		out.append({"kind": kind, "slot": slot, "cell": c, "turn": rng.randf() * TAU if kind not in ["mill", "house"] else rng.randf_range(-0.7, 0.7), "size": rng.randf_range(0.82, 1.12), "up": -1.0,
			"done": false, "wait": rng.randf_range(0.0, 0.4)})
	return out


## Sets down the pieces for which there is room by now.
func _settle(time: float, at_once := false) -> void:
	for p in _pieces:
		if p["up"] >= 0.0 or p["done"]:
			continue
		var c: Vector2 = p["cell"]
		var k := (int(c.y) * E.W + int(c.x)) * 4
		if _state[k] == -1.0 or _state[k + 1] < RAIL + 0.35:
			continue
		p["up"] = 0.0 if at_once else maxf(time, maxf(_state[k], _state[k + 3])) + 0.45 + p["wait"]


## What moves: pieces being set down, the mills' sails, ships on the swell.
func tick(time: float, clock: float) -> void:
	for p in _pieces:
		if p["up"] < 0.0 or time < p["up"]:
			continue
		var kind: String = p["kind"]
		var alive := kind == "mill" or kind == "ship"
		if p["done"] and not alive:
			continue
		var s: float = InkView3D.spring((time - p["up"]) / 0.5)
		if time > p["up"] + 1.5:
			p["done"] = true
		var c: Vector2 = p["cell"]
		var pos := InkView3D.world(c, height(Vector2i(c), time) if kind != "ship" else SEA_Y + 0.005)
		var b := Basis(Vector3.UP, p["turn"])
		if kind == "ship":
			var beat: float = clock * 1.3 + p["turn"] * 3.0
			b = b * Basis(Vector3.RIGHT, sin(beat) * 0.07) * Basis(Vector3.BACK, sin(beat * 0.7) * 0.05)
		b = b.scaled(Vector3.ONE * maxf(0.001, s * p["size"]))
		(_mm[kind] as MultiMesh).set_instance_transform(p["slot"], Transform3D(b, pos))
		if kind == "mill":
			(_mm["mill_sails"] as MultiMesh).set_instance_transform(p["slot"], Transform3D(b, pos) * Transform3D(Basis(Vector3.BACK, clock * 0.9 + p["turn"]), Vector3(0, 0.285, 0.118)))


## The land has changed: works out, on a thread of its own, when each new cell rises (later the further it lies from the line that
## closed it) and how high every cell may stand; then, when that is known, calls done with the delays (per cell, -1: not new).
## lines: the cells of the line; or, when the map is finished (whole), from: where the last of it starts to rise.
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
	_settle(_job["time"])
	if (_job["done"] as Callable).is_valid():
		(_job["done"] as Callable).call(_job["delays"])


func _exit_tree() -> void:
	_drop_draft()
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
	_settle(e.time, true)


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


## How high a cell stands now (as the shader has it).
func height(c: Vector2i, time: float) -> float:
	var k := (clampi(c.y, 0, E.H - 1) * E.W + clampi(c.x, 0, E.W - 1)) * 4
	if _state[k] == -1.0:
		return 0.0
	var was := _state[k + 2] - (10.0 if _state[k + 2] > 5.0 else 0.0)
	var cap := lerpf(was, _state[k + 1], smoothstep(0.0, 1.0, (time - _state[k + 3]) / 0.9))
	var h := _relief(high(Vector2(c) + Vector2(0.5, 0.5)))
	return InkView3D.spring((time - _state[k]) / 0.9) * (0.5 * (h + cap - sqrt((h - cap) * (h - cap) + 0.0012)) + 0.012)
