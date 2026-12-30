class_name IngotRooms
extends Node3D
## What is in the building besides its bricks: the far wall with its windows and the vault's door, lamps hung from the
## ceilings, ladders, pipes to hang from, granite, and the things people left along the walls. All of it from the level's grid.

const T = IngotLevel.T
const BACK := IngotWalls.BACK
const K := 0.62             ## a metre, in cells
## What may stand along the wall: how wide and high it is (metres), and what goes on top.
const THINGS := {"rack": [0.92, 1.9], "crate": [0.82, 0.35], "case": [1.24, 0.46], "drum": [0.56, 0.88], "tools": [0.69, 0.65], "bin": [1.78, 0.91], "bucket": [0.61, 0.35], "desk": [2.0, 1.4],
	"trolley": [1.61, 1.38], "truck": [0.59, 1.4], "suitcase": [1.61, 0.57], "safe": [1.26, 1.7]}

var level: IngotLevel
var lamps: Array[Vector2] = []
var exits: Array[MultiMeshInstance3D] = []
var _rng := RandomNumberGenerator.new()
var _taken := {}            ## cells of the far wall already hung with something


func build(lv: IngotLevel, chimneys: Array[int]) -> void:
	level = lv
	_rng.seed = lv.w * 31 + lv.gold.size() * 7 + lv.guards.size() * 3 + hash(lv.name) % 1000
	_wall()
	_climbing()
	_granite()
	_vault_door()
	_windows()
	_lamps()
	_steel()
	_furnish()
	_drains()
	for x in chimneys:
		for i in 2:
			_put("pot", Vector3(x - 0.22 + 0.44 * i, 3.49, -0.05 - 0.2 * i), 0.95 + 0.1 * i)


func at(x: int, y: int) -> int:
	if x < 0 or x >= level.w or y >= level.h:
		return T.SOLID
	return T.EMPTY if y < 0 else level.tiles[y * level.w + x]


func solid(x: int, y: int) -> bool:
	return at(x, y) in [T.BRICK, T.SOLID, T.TRAP] or (y == -1 and at(x, 0) != T.HIDDEN_LADDER)


func _many(mesh: String, places: Array, hidden := false) -> MultiMeshInstance3D:
	if places.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = IngotPhoto.mesh(mesh)
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.visible = not hidden
	add_child(mi)
	return mi


func _wall() -> void:
	var q := QuadMesh.new()          # in parts, each with the lamps near it (see IngotWalls)
	q.size = Vector2((level.w + 2.0) / 5, (level.h + 0.6) / 3)
	for i in 15:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.position = Vector3(level.w * 0.5 - 0.5 + (i % 5 - 2) * q.size.x, -level.h * 0.5 + 0.7 + (floorf(i / 5.0) - 1.0) * q.size.y, BACK)
		mi.material_override = IngotPhoto.plaster()
		add_child(mi)
	# the roof's low wall at the back, its coping
	for part in [[0.62, 0.0, 0.20], [0.09, 0.355, 0.32]]:
		var w := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(level.w + 2.0, part[0], part[2])
		w.mesh = bx
		w.position = Vector3(level.w * 0.5 - 0.5, 1.5 + 0.31 + part[1], BACK - 0.12)
		w.material_override = IngotPhoto.masonry() if part[1] == 0.0 else IngotPhoto.worn("granite")
		add_child(w)
	# the neighbours, lower and in the dark, their coping and their few lit windows
	for side in [-1, 1]:
		var tall := 2.9 if side < 0 else 2.3
		for part in [[Vector3(16, level.h, 0.4), -tall], [Vector3(16.3, 0.16, 0.62), -tall + 0.08]]:
			var w := MeshInstance3D.new()
			var bx := BoxMesh.new()
			bx.size = part[0]
			w.mesh = bx
			w.position = Vector3(level.w * 0.5 - 0.5 + side * (level.w * 0.5 + 9.4), part[1] - (level.h * 0.5 if part[0].y > 1.0 else 0.0), -2.6)
			w.material_override = IngotPhoto.masonry() if part[0].y > 1.0 else IngotPhoto.worn("granite")
			add_child(w)
		var o := OmniLight3D.new()           # a street lamp down there
		o.position = Vector3(level.w * 0.5 - 0.5 + side * (level.w * 0.5 + 2.6), -level.h + 3.4, -0.9)
		o.light_color = Color(1.0, 0.72, 0.42)
		o.light_energy = 0.3
		o.omni_range = 7.0
		add_child(o)
	# the evening over the town, seen past the walls and from the roof
	var sky := MeshInstance3D.new()
	var s := QuadMesh.new()
	s.size = Vector2(74, 55.8)
	sky.mesh = s
	sky.position = Vector3(level.w * 0.5, -0.7, -16.0)
	sky.material_override = IngotPhoto.own("night", {"t_sky": "night.jpg"})
	var x := 0
	while x < level.w - 1 and at(x, 0) != T.HIDDEN_LADDER:
		x += 1
	IngotPhoto.own("night", {}).set_shader_parameter("ahead", 0.80 - (x - level.w * 0.5 + 37.0) / 28.76 + 4.0)
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)


func _climbing() -> void:
	var wood: Array = []
	var way_out: Array = []
	var pipes: Array = []
	var rings: Array[Vector3] = []
	var clamps: Array = []
	for y in level.h:
		for x in level.w:
			var t := at(x, y)
			var p := Vector3(x, -y, 0)
			if t == T.LADDER:
				wood.append(Transform3D(Basis(Vector3.UP, PI if (x + y) % 2 else 0.0), p + Vector3(0, 0, -0.06)))
			elif t == T.HIDDEN_LADDER:
				way_out.append(Transform3D(Basis(), p + Vector3(0, 0, -0.06)))
				if y == 0:
					for up in [1, 2]:
						way_out.append(Transform3D(Basis(), p + Vector3(0, up, -0.06)))
			elif t == T.BAR:
				pipes.append(Transform3D(Basis.from_scale(Vector3(1, 1.35, 1.35)), p + Vector3(0, 0.40, 0.1)))
				rings.append(p + Vector3(0, 0.40, 0.1))
				if at(x - 1, y) != T.BAR or at(x + 1, y) != T.BAR or x % 4 == 0:
					clamps.append(Transform3D(Basis.from_scale(Vector3(1, 1, (0.1 - BACK) / 1.19)), p + Vector3(-0.44 if at(x - 1, y) != T.BAR else 0.44 if at(x + 1, y) != T.BAR else 0.0, 0.40, 0.1)))
	_many("ladder", wood)
	var rail := _many("pipe", pipes)
	if rail:
		rail.material_override = IngotPhoto.bar()
		_rings(rings)
	_many("clamp", clamps)
	var e := _many("ladder_exit", way_out, true)
	if e:
		exits.append(e)


## Straps with a ring at the end, as in an old tram, one a cell: here one can hold on.
func _rings(places: Array[Vector3]) -> void:
	var loop := TorusMesh.new()
	loop.inner_radius = 0.062
	loop.outer_radius = 0.095
	loop.rings = 28
	loop.ring_segments = 10
	var strap := BoxMesh.new()
	strap.size = Vector3(0.045, 0.13, 0.075)
	for part in [[loop, Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.175, 0)], [strap, Basis(), Vector3(0, -0.035, 0)]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = places.size()
		for i in places.size():
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.BACK, sin(places[i].x * 5.1) * 0.07) * (part[1] as Basis), places[i] + part[2]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = IngotPhoto.ring()
		add_child(mi)


func _granite() -> void:
	var a: Array = [[], []]
	for y in range(0, level.h + 1):
		for x in range(-1, level.w + 1):
			if (y == level.h) or (x >= 0 and x < level.w and at(x, y) == T.SOLID):
				a[_rng.randi_range(0, 1)].append(Transform3D(Basis(Vector3.BACK, PI * 0.5 * _rng.randi_range(0, 3)), Vector3(x, -y, 0)))
	_many("block_0", a[0])
	_many("block_1", a[1])
	var body := MeshInstance3D.new()          # what is behind them, and the ground the building stands in
	var b := BoxMesh.new()
	b.size = Vector3(level.w + 40.0, 6.0, 3.0)
	body.mesh = b
	body.position = Vector3(level.w * 0.5, -level.h - 3.5, -1.1)
	body.material_override = IngotPhoto.worn("granite")
	add_child(body)
	for y in level.h:
		if at(0, y) == T.SOLID and at(level.w - 1, y) == T.SOLID and at(level.w / 2, y) == T.SOLID:
			var s := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(level.w + 2.0, 0.985, 1.1)
			s.mesh = bb
			s.position = Vector3(level.w * 0.5 - 0.5, -y, -1.0)
			s.material_override = IngotPhoto.worn("granite")
			add_child(s)


## An open stretch of far wall, w by h cells, its lower left cell first; (-1, -1) if there is none.
func _bare(w: int, h: int, footing: bool, tries := 60) -> Vector2i:
	for i in tries:
		var c := Vector2i(_rng.randi_range(0, level.w - w), _rng.randi_range(h - 1, level.h - 2))
		var good := true
		for x in range(c.x, c.x + w):
			for y in range(c.y - h + 1, c.y + 1):
				if solid(x, y) or _taken.has(Vector2i(x, y)) or at(x, y) in [T.LADDER, T.HIDDEN_LADDER]:
					good = false
			if footing and not solid(x, c.y + 1):
				good = false
		if good:
			for x in range(c.x, c.x + w):
				for y in range(c.y - h + 1, c.y + 1):
					_taken[Vector2i(x, y)] = true
			return c
	return Vector2i(-1, -1)


func _put(n: String, at_: Vector3, scale_ := 1.0, yaw := 0.0) -> Node3D:
	var it := IngotPhoto.model(n)
	it.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_), at_)
	add_child(it)
	return it


func _vault_door() -> void:
	var c := _bare(4, 3, true, 200)
	if c.x >= 0:
		_put("vault", Vector3(c.x + 1.5, -c.y + 0.92, BACK), 0.93)


func _windows() -> void:
	for i in 5:
		var c := _bare(3, 3, false)
		if c.x < 0:
			continue
		_put("window", Vector3(c.x + 1.0, -c.y + 0.75, BACK + 0.03), 0.95)
		var l := OmniLight3D.new()
		l.position = Vector3(c.x + 1.0, -c.y + 1.2, BACK + 0.8)
		l.light_color = Color(0.45, 0.62, 1.0)
		l.light_energy = 0.5
		l.omni_range = 3.0
		add_child(l)


func _lamps() -> void:
	var places: Array[Vector2i] = []
	for y in range(0, level.h - 1):
		for x in range(1, level.w - 1):
			if solid(x, y - 1) and not solid(x, y) and not solid(x, y + 1) and at(x, y) == T.EMPTY and at(x, y + 1) == T.EMPTY:
				places.append(Vector2i(x, y))
	for i in range(places.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t := places[i]
		places[i] = places[j]
		places[j] = t
	for p in places:
		if lamps.size() >= 13:
			break
		if lamps.any(func(l): return Vector2(l.x - p.x, (-l.y - p.y) * 1.5).length() < 5.6):
			continue
		_lamp(p)
	var spots := PackedVector4Array()
	for i in 24:
		spots.append(Vector4(lamps[i].x, lamps[i].y, 1.0, 0) if i < lamps.size() else Vector4(0, 100, 0, 0))
	IngotPhoto.plaster().set_shader_parameter("lamps", spots)


func _lamp(c: Vector2i) -> void:
	var top := Vector3(c.x, -c.y + 0.5, -0.72)
	var lamp := _put("set_lamp", top - Vector3(0, 1.36 * 0.55, 0), 0.55, _rng.randf_range(-0.6, 0.6))
	for m in lamp.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamps.append(Vector2(c.x, -c.y + 0.1))
	var rose := MeshInstance3D.new()           # the flex and what holds it to the ceiling
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.055
	cyl.bottom_radius = 0.07
	cyl.height = 0.035
	rose.mesh = cyl
	rose.position = top - Vector3(0, 0.02, 0)
	rose.material_override = IngotPhoto.worn("iron_paint")
	add_child(rose)
	var flex := MeshInstance3D.new()
	var thin := CylinderMesh.new()
	thin.top_radius = 0.011
	thin.bottom_radius = 0.011
	thin.height = 0.34
	flex.mesh = thin
	flex.position = top - Vector3(0, 0.17, 0)
	flex.material_override = rose.material_override
	add_child(flex)
	var bulb := top - Vector3(0, 0.66, 0)
	var s := SpotLight3D.new()
	s.position = bulb
	s.rotation_degrees = Vector3(-82, 0, 0)
	s.spot_angle = 70
	s.spot_angle_attenuation = 0.6
	s.spot_attenuation = 1.5
	s.light_specular = 0.3
	s.spot_range = 9.0
	var old := _rng.randf()             # bulbs of every age
	s.light_energy = lerpf(9.0, 15.0, old)
	s.light_color = Color(1.0, 0.62, 0.32).lerp(Color(1.0, 0.80, 0.56), old)
	s.light_size = 0.06
	s.light_color = Color(1.0, 0.74, 0.45)
	s.shadow_enabled = lamps.size() <= 9
	s.shadow_bias = 0.03
	add_child(s)
	var o := OmniLight3D.new()
	o.position = bulb + Vector3(0, -0.12, 0.25)
	o.light_specular = 0.3
	o.light_color = Color(1.0, 0.70, 0.42)
	o.light_energy = 1.7
	o.omni_range = 5.0
	o.omni_attenuation = 1.4
	add_child(o)


## The rooms' furniture, along each stretch of floor.
## What carries the floors: an angle iron under each front edge, joists going back from it to the wall.
func _steel() -> void:
	var bars: Array[Transform3D] = []
	for y in range(-1, level.h - 1):
		var x := 0
		while x < level.w:
			var n := 0
			while x + n < level.w and solid(x + n, y) and at(x + n, y) != T.SOLID and not solid(x + n, y + 1):
				n += 1
			if n > 1:
				var mid := Vector3(x + n * 0.5 - 0.5, -y - 0.5, 0)
				bars.append(Transform3D(Basis.from_scale(Vector3(n - 0.02, 0.018, 0.16)), mid + Vector3(0, -0.010, 0.445)))
				bars.append(Transform3D(Basis.from_scale(Vector3(n - 0.02, 0.075, 0.016)), mid + Vector3(0, 0.018, 0.522)))
				for i in range(1, n, 2):
					bars.append(Transform3D(Basis.from_scale(Vector3(0.075, 0.07, 1.95)), Vector3(x + i - 0.5, mid.y - 0.034, -0.55)))
			x += maxi(n, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = bars.size()
	for i in bars.size():
		mm.set_instance_transform(i, bars[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = IngotPhoto.worn("beam")
	add_child(mi)


func _furnish() -> void:
	var deck: Array = []         # dealt from a shuffled deck, so that nothing comes back too soon
	for y in level.h:
		var x := 0
		while x < level.w:
			var n := 0
			while x + n < level.w and at(x + n, y) in [T.EMPTY, T.BAR] and solid(x + n, y + 1):
				n += 1
			var here := float(x) - 0.45
			var end := here + n
			while n > 0:
				here += _rng.randf_range(0.2, 2.4)
				if deck.size() < 4:
					var more := THINGS.keys()
					for i in range(more.size() - 1, 0, -1):
						var j := _rng.randi_range(0, i)
						var keep: String = more[i]
						more[i] = more[j]
						more[j] = keep
					deck.append_array(more)
				var it: String = deck.pop_front()
				var wide: float = THINGS[it][0] * K
				var c := Vector2i(roundi(here + wide * 0.5), y)
				if here + wide > end:
					break
				var high: float = THINGS[it][1] * K
				if _taken.has(c) or (high > 0.95 and solid(c.x, y - 1)):
					deck.insert(mini(3, deck.size()), it)
					here += 0.1
					continue
				var p := Vector3(here + wide * 0.5, -y - 0.5, BACK + 0.36 + _rng.randf_range(0, 0.08))
				_stand(it, p)
				here += wide
			x += maxi(n, 1)


func _stand(it: String, p: Vector3) -> void:
	var yaw := _rng.randf_range(-0.12, 0.12)
	var c := IngotPhoto.contact(THINGS[it][0] * K * 1.35 + 0.1, 0.72)
	c.position += p
	add_child(c)
	match it:
		"safe":
			_put("safe", p, 1.0, yaw * 0.4)
		"desk":
			_put("set_desk", p, K)
			_put("set_till", p + Vector3(-0.3, 0.79 * K, 0), K * 0.85, yaw)
			_put("set_desklamp", p + Vector3(0.42, 0.79 * K, 0), K, yaw * 5.0)
		"crate":
			_put("set_crate", p, K, yaw)
			if _rng.randf() < 0.6:
				_put("set_crate", p + Vector3(0.03, 0.35 * K, 0), K * 0.95, -yaw * 2.0)
		"drum":
			_put("set_drum", p, K, _rng.randf() * TAU)
		"truck":
			_put("set_truck", p + Vector3(0, 0, 0.02), K, yaw + 0.3)
			_put("set_case", p + Vector3(0, 0.03, 0.12), K * 0.5, yaw + 0.3)
		"bucket":
			_put("set_bucket", p, K, yaw * 9.0)
			_put("set_pick", p + Vector3(0.3, 0.0, -0.18), K, yaw * 3.0)
		_:
			_put("set_" + it, p, K, yaw)


func _drains() -> void:
	var a: Array = []
	for i in 3:
		var x := roundi((i + 0.5) * level.w / 3.0 + _rng.randf_range(-3, 3)) + 0.42
		for y in range(-1, level.h):
			a.append(Transform3D(Basis(Vector3.BACK, PI * 0.5).scaled(Vector3(1.4, 1.0, 1.4)), Vector3(x, -y, BACK + 0.09)))
	_many("pipe", a)
