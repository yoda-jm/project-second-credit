class_name IngotWalls
extends Node3D
## The brickwork of an Ingot Run level, laid brick by brick (five to a course, ten courses to a cell, the joints staggered
## from cell to cell): a dug cell comes apart and its bricks tumble out; when it closes they come back out of the wall
## behind, course upon course. Cell (x, y) is centred on (x, -y, 0); the walls are 1 deep in front and carry on to the far wall.

const COURSES := 10
const STEP := 1.0 / COURSES
const BACK := -1.5          ## where the rooms' far wall stands
const DEEP := 0.15          ## how deep a brick is
const SIZE := 0.6           ## of the modelled brick, a third of a cell long
const ACROSS := 5           ## the parts
const DOWN := 3
const ROWS := 14            ## from the front to the far wall

var level: IngotLevel
var _multi := {}            ## mesh name @ part of the wall -> {mm, list: [transform, custom]}
var _of := {}               ## cell -> Array of [mesh name, index, transform]
var _core := {}             ## cell -> [part, index in its cores, transform]
var _cores := {}            ## part -> MultiMesh
var _core_at := {}          ## part -> transforms
var _falling: Array = []    ## bricks in the air: [name, index, transform, speed, spin, age]
var _shut := {}             ## cell -> how far it has closed, 0 to 1 (absent: whole)
var _rng := RandomNumberGenerator.new()
var chimneys: Array[int] = []
var hatch := {}             ## columns where the way out goes through the roof


func build(lv: IngotLevel) -> void:
	IngotPhoto.brick().set_shader_parameter("depth", float(lv.h))
	level = lv
	_rng.seed = lv.w * 97 + lv.gold.size() * 13 + 5
	for x in lv.w:
		if lv.tiles[x] in [IngotLevel.T.HIDDEN_LADDER, IngotLevel.T.LADDER]:
			hatch[x] = true
	for x in range(2, lv.w - 2):          # chimneys, well away from the way out
		if chimneys.size() < 2 and (x - 2) % 5 == 0 and not hatch.keys().any(func(q): return absi(q - x) < 3) and not chimneys.any(func(q): return absi(q - x) < 9):
			chimneys.append(x)
	for y in range(-3, lv.h):
		for x in range(-1, lv.w + 1):
			if _brick(x, y):
				_lay(Vector2i(x, y))
	for n in _multi:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = IngotPhoto.mesh(n.get_slice("@", 0))
		var list: Array = _multi[n]["list"]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_custom_data(i, list[i][1])
		_multi[n]["mm"] = mm
		_show(mm, IngotPhoto.brick(), int(n.get_slice("@", 1)))
	for k in _core_at:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = BoxMesh.new()
		mm.instance_count = _core_at[k].size()
		for i in _core_at[k].size():
			mm.set_instance_transform(i, _core_at[k][i])
		_cores[k] = mm
		_show(mm, IngotPhoto.masonry(), k, true)


## The walls are cut into parts, each lit by the lamps near it: the web's renderer takes eight lamps an object and no more.
func _part(c: Vector2i) -> int:
	return clampi((c.x + 1) * ACROSS / (level.w + 2), 0, ACROSS - 1) + ACROSS * clampi((c.y + 1) * DOWN / (level.h + 1), 0, DOWN - 1)


func _show(mm: MultiMesh, mat: Material, part: int, shade := false) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	if not shade:          # the bodies behind them throw the shadows: the same ones, for a hundredth of the work
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var one := Vector2((level.w + 2.0) / ACROSS, (level.h + 1.0) / DOWN)
	var x := part % ACROSS
	var y := part / ACROSS
	var top := 1.5 - y * one.y if y > 0 else 4.0
	var foot := 1.5 - (y + 1) * one.y - 1.5
	mi.custom_aabb = AABB(Vector3(-1.5 + x * one.x - 0.6, foot, -2.0), Vector3(one.x + 1.2, top - foot + 0.6, 4.0))
	add_child(mi)


## Is there brickwork here: the level's own, and the building's side walls round it.
func _brick(x: int, y: int) -> bool:
	if y < -1:
		return y >= -3 and chimneys.has(x)
	if x < 0 or x >= level.w:
		return x >= -1 and x <= level.w and y >= -1 and y < level.h
	if y == -1:
		return not hatch.has(x)
	if y < 0 or y >= level.h:
		return false
	return level.tiles[y * level.w + x] in [IngotLevel.T.BRICK, IngotLevel.T.TRAP]


func _open(x: int, y: int) -> bool:
	if x < 0 or x >= level.w or y >= level.h:
		return y < -1
	if y < 0:
		return not _brick(x, y)
	return not level.tiles[y * level.w + x] in [IngotLevel.T.BRICK, IngotLevel.T.TRAP, IngotLevel.T.SOLID]


func _lay(c: Vector2i) -> void:
	var trap := c.x >= 0 and c.x < level.w and c.y >= 0 and level.tiles[c.y * level.w + c.x] == IngotLevel.T.TRAP
	var own: Array = []
	var left := _brick(c.x - 1, c.y)
	var right := _brick(c.x + 1, c.y)
	for k in COURSES:
		var y := -c.y - 0.5 + STEP * (k + 0.5)
		var rows := 1
		if (k == COURSES - 1 and _open(c.x, c.y - 1)) or (k == 0 and _open(c.x, c.y + 1)):
			rows = ROWS        # where a floor or a ceiling shows, brick behind brick to the far wall
		var ends := [_open(c.x - 1, c.y), _open(c.x + 1, c.y)]
		for row in (ROWS if ends[0] or ends[1] else rows):
			var z := 0.5 - DEEP * (row + 0.5) + 0.002 - (0.014 if row > 0 else 0.0)
			var odd := (k + row) % 2 == 1
			var at: Array = []     # [middle, whole?]
			if not odd:
				at = [[-0.4, true], [-0.2, true], [0.0, true], [0.2, true], [0.4, true]]
			else:
				at = [[-0.3, true], [-0.1, true], [0.1, true], [0.3, true]]
				at.append([0.5, true] if right else [0.45, false])
				if not left:
					at.append([-0.45, false])
			for a in at:
				if row >= rows and not ((ends[0] and a[0] < -0.3) or (ends[1] and a[0] > 0.3)):
					continue           # only the ends of these show
				var turn := Basis.from_euler(Vector3(_rng.randf_range(-0.012, 0.012), _rng.randf_range(-0.022, 0.022), _rng.randf_range(-0.018, 0.018)))
				turn = turn.scaled_local(Vector3(_rng.randf_range(0.93, 1.0), _rng.randf_range(0.90, 1.0), 1.0) * SIZE)
				var out := _rng.randf_range(-0.010, 0.010) + (0.014 if _rng.randf() < 0.05 else -0.018 if _rng.randf() < 0.04 and row == 0 and rows == 1 else 0.0)
				var sag := 0.007 * sin((c.x + a[0]) * 1.3 + c.y * 2.1) + 0.004 * sin((c.x + a[0]) * 3.7 + k)      # no course runs dead straight
				var t := Transform3D(turn, Vector3(c.x + a[0] + _rng.randf_range(-0.003, 0.003), y + sag + _rng.randf_range(-0.002, 0.002), z + (out if row == 0 else 0.0)))
				if trap:
					t.origin.y -= 0.008 + 0.012 * _rng.randf()
				var name: String = "brick_%d" % _rng.randi_range(0, 2) if a[1] else "half_%d" % _rng.randi_range(0, 1)
				if row > 0:
					name = "plain" if a[1] else "plain_half"
				var tone := _rng.randf_range(0.86, 1.10) * (0.66 if _rng.randf() < 0.06 else 1.0)
				name += "@%d" % _part(c)
				if not _multi.has(name):
					_multi[name] = {"list": []}
				if row < 7:
					own.append([name, _multi[name]["list"].size(), t])
				_multi[name]["list"].append([t, Color(_rng.randi_range(0, 31), tone, _rng.randi_range(0, 3), 1.0 if trap else 0.0)])
	if c.x >= 0 and c.x < level.w and c.y >= 0:
		_of[c] = own
	var at_part := _part(c)
	if not _core_at.has(at_part):
		_core_at[at_part] = []
	var cores: Array = _core_at[at_part]
	# the mortar and the wall's body: a front half that goes when the cell is dug, and what is behind it
	var up := 0.026 if _open(c.x, c.y - 1) else 0.0
	var low := 0.045 if _open(c.x, c.y + 1) else 0.0
	cores.append(Transform3D(Basis.from_scale(Vector3(1.0 - (0.03 if _open(c.x - 1, c.y) or _open(c.x + 1, c.y) else 0.0), 1.0 - up - low, 0.972)), Vector3(c.x, -c.y + (low - up) * 0.5, -0.014)))
	if _of.has(c):
		_core[c] = [at_part, cores.size() - 1, cores[-1]]
	cores.append(Transform3D(Basis.from_scale(Vector3(1.0 - (0.03 if _open(c.x - 1, c.y) or _open(c.x + 1, c.y) else 0.0), 1.0 - up - low, 1.0)), Vector3(c.x, -c.y + (low - up) * 0.5, BACK + 0.5)))


## The cell comes apart: its bricks fly out toward the viewer and down.
func dig(c: Vector2i, from: float) -> void:
	if not _of.has(c):
		return
	_shut[c] = 0.0
	_cores[_core[c][0]].set_instance_transform(_core[c][1], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(c.x, -c.y, -3)))
	for b in _of[c]:
		var at: Vector3 = b[2].origin
		var away := at - Vector3(c.x + from * 0.3, -c.y + 0.6, -0.4)
		var speed := Vector3(away.x * 1.6 + _rng.randf_range(-0.5, 0.5), _rng.randf_range(0.2, 1.9), 1.5 + _rng.randf_range(0.0, 1.8))
		var bit: Transform3D = b[2]
		if true:       # they break: halves, bats and corners
			bit.basis = bit.basis * Basis.from_scale(Vector3(_rng.randf_range(0.35, 1.0), _rng.randf_range(0.5, 1.0), _rng.randf_range(0.4, 1.0)))
		_falling.append([b[0], b[1], bit, speed, Vector3(_rng.randf_range(-7, 7), _rng.randf_range(-4, 4), _rng.randf_range(-7, 7)), -0.2 * (0.5 - (at.y + c.y))])


## How far a hole has closed: the bricks slide out of the wall behind, the lowest course first.
func close(c: Vector2i, k: float) -> void:
	if not _shut.has(c):
		return
	_shut[c] = k
	if k >= 1.0:
		_shut.erase(c)
		_cores[_core[c][0]].set_instance_transform(_core[c][1], _core[c][2])
	for i in range(_falling.size() - 1, -1, -1):          # whatever still falls is called back
		if _of[c].any(func(b): return b[0] == _falling[i][0] and b[1] == _falling[i][1]):
			_falling.remove_at(i)
	for b in _of[c]:
		var at: Transform3D = b[2]
		var order := (at.origin.y + c.y + 0.5) * 0.62 + fmod(absf(at.origin.x * 7.3), 0.14)
		var s := clampf((k - order * 0.8) / 0.36, 0.0, 1.0)
		s = 1.0 - pow(1.0 - s, 3.0)
		_multi[b[0]]["mm"].set_instance_transform(b[1], Transform3D(at.basis, at.origin + Vector3(0, 0, -1.05 * (1.0 - s))) if s > 0.0 else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(c.x, -c.y, -3)))


func step(delta: float) -> void:
	for i in range(_falling.size() - 1, -1, -1):
		var f: Array = _falling[i]
		f[5] += delta
		if f[5] < 0.0:
			continue
		var t: Transform3D = f[2]
		f[3].y -= 9.0 * delta
		t.origin += f[3] * delta
		t.basis = Basis.from_euler(f[4] * delta) * t.basis
		f[2] = t
		if t.origin.y < -level.h - 5.0:
			t = Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(t.origin.x, -level.h, -3))
			_falling.remove_at(i)
		_multi[f[0]]["mm"].set_instance_transform(f[1], t)
