class_name TempleBuilder
extends RefCounted
## The temple around a level: its solid cells laid in cut blocks of all sizes (a few carved), running on past the edges
## of the map; the inner wall in relief; packed earth, moss, plants and stones on the floors; columns against the wall.
## Everything is drawn from the level and a fixed seed, so a level always looks the same.

const M := "res://games/relic/art/models/"
const SIZES := {"a1": Vector2i(1, 1), "b1": Vector2i(1, 1), "a2": Vector2i(2, 1), "b2": Vector2i(2, 1), "a3": Vector2i(3, 1), "v2": Vector2i(1, 2), "q2": Vector2i(2, 2), "sun": Vector2i(2, 2)}
const MARGIN := 5
const WALL_Z := -0.86        ## where the inner wall's stones stand out to

var lv: RelicLevel
var root: Node3D
var _rng := RandomNumberGenerator.new()
var _nz := FastNoiseLite.new()
var _meshes := {}
var _cols: Array[Vector2i] = []
var _holes := {}             ## stone cells with a carving of their own (the dart holes)
var _busy := {}              ## floor cells with something on them: no plants in front


func _init(level: RelicLevel, parent: Node3D, busy: Dictionary, holes: Dictionary) -> void:
	lv = level
	root = parent
	_busy = busy
	_holes = holes
	_rng.seed = 77 + level.w * 31 + level.h * 7 + level.theme
	_nz.seed = 5 + level.theme
	_nz.frequency = 0.9


func build() -> void:
	_blocks()
	_core()
	_columns()
	_wall()
	_earth()
	_growth()


## Stone, also beyond the map.
func _solid(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= lv.w or y >= lv.h:
		return true
	return lv.at(x, y) == "#"


func mesh_of(name: String) -> Mesh:
	if not _meshes.has(name):
		var n := (load(M + name + ".glb") as PackedScene).instantiate()
		_meshes[name] = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		n.free()
	return _meshes[name]


func _place(name: String, at: Transform3D, mat: Material, seed := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_of(name)
	mi.material_override = mat
	mi.transform = at
	_vary(mi, "seed", seed)
	root.add_child(mi)
	return mi


## Stone deep inside the mass gets less of the light: the rooms stand out from it, and whoever is in them.
func _depth(c: Vector2i, s: Vector2i) -> float:
	var best := 5.0
	for y in range(c.y - 4, c.y + s.y + 4):
		for x in range(c.x - 4, c.x + s.x + 4):
			if not _solid(x, y):
				var dx := maxi(maxi(c.x - x, x - (c.x + s.x - 1)), 0)
				var dy := maxi(maxi(c.y - y, y - (c.y + s.y - 1)), 0)
				best = minf(best, Vector2(dx, dy).length())
	return lerpf(1.0, 0.42, smoothstep(0.8, 4.0, best))


## What makes one piece differ from the next. (The Compatibility renderer has no room for so many: see Photo.many.)
func _vary(mi: MeshInstance3D, what: String, value: Variant) -> void:
	if not Look.compat():
		mi.set_instance_shader_parameter(what, value)


func _blocks() -> void:
	var left := {}
	for y in range(-MARGIN, lv.h + MARGIN):
		for x in range(-MARGIN, lv.w + MARGIN):
			if _solid(x, y) and not _holes.has(Vector2i(x, y)):
				left[Vector2i(x, y)] = true
	var suns := 0
	for y in range(-MARGIN, lv.h + MARGIN):
		for x in range(-MARGIN, lv.w + MARGIN):
			var c := Vector2i(x, y)
			if not left.has(c):
				continue
			var r := _rng.randf()
			var want := ["a3", "a2", "b2", "b1"] if r < 0.24 else ["q2", "b2", "v2", "a1"] if r < 0.4 else ["b2", "a2", "a1"] if r < 0.62 else ["a2", "b2", "b1"] if r < 0.84 else ["v2", "a1"] if r < 0.9 else ["a1", "b1"]
			if y >= 0 and y < lv.h - 1 and x >= 0 and x < lv.w - 1 and _rng.randf() < 0.035 and suns < lv.cols * lv.rows * 2:
				want.push_front("sun")
			for k: String in want:
				var s: Vector2i = SIZES[k]
				var ok := true
				for j in s.y:
					for i in s.x:
						ok = ok and left.has(c + Vector2i(i, j))
				if not ok and k not in ["a1", "b1"]:
					continue
				if k == "sun": suns += 1
				for j in s.y:
					for i in s.x:
						left.erase(c + Vector2i(i, j))
				var flip := k != "sun" and _rng.randf() < 0.5      # half a turn: another face of the same stone
				var b := Basis(Vector3.BACK, PI) if flip else Basis()
				b = b * Basis(Vector3.UP, _rng.randf_range(-0.012, 0.012))
				var at := Vector3(x + s.x * 0.5, -(y + s.y * 0.5), _rng.randf_range(-0.02, 0.03))
				var mi := _place("block_" + k, Transform3D(b, at), RelicPhoto.photo().material("block", "block_" + k), _rng.randf_range(0.0, 9.0))
				_vary(mi, "tone", _rng.randf_range(0.66, 1.16) * _depth(c, s))
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # the core casts for them all
				break


## Darkness behind the joints: one box of shadow per run of stone.
func _core() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in range(-MARGIN, lv.h + MARGIN):
		var x := -MARGIN
		while x < lv.w + MARGIN:
			if not _solid(x, y):
				x += 1
				continue
			var e := x
			while e < lv.w + MARGIN and _solid(e, y):
				e += 1
			var box := BoxMesh.new()
			box.size = Vector3(e - x - 0.1, 0.92, 1.3)
			st.append_from(box, 0, Transform3D(Basis(), Vector3((x + e) * 0.5, -(y + 0.5), -0.25)))
			x = e
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = RelicPhoto.photo().material("mortar")
	root.add_child(mi)


## The inner wall, in stretches from column to column: each shows another part of the scan, so the joins hide behind the
## columns and no stone comes back at a glance.
func _wall() -> void:
	_cols.sort_custom(func(a, b): return a.x < b.x)
	for sy in lv.rows:
		var cuts := [-1.0]
		for c: Vector2i in _cols:
			if c.y > sy * RelicLevel.SH and c.y <= (sy + 1) * RelicLevel.SH and c.x + 0.5 - float(cuts[-1]) > 1.0:
				cuts.append(c.x + 0.5)
		cuts.append(lv.w + 1.0)
		for i in cuts.size() - 1:
			var wide: float = cuts[i + 1] - cuts[i]
			var q := PlaneMesh.new()
			q.orientation = PlaneMesh.FACE_Z
			q.size = Vector2(wide, RelicLevel.SH + (1.0 if sy == lv.rows - 1 else 0.0))
			q.subdivide_width = int(wide * 17.0)
			q.subdivide_depth = int(q.size.y * 17.0)
			var mi := MeshInstance3D.new()
			mi.mesh = q
			mi.material_override = RelicPhoto.photo().material("wall")
			mi.position = Vector3(cuts[i] + wide * 0.5, -(sy * RelicLevel.SH + q.size.y * 0.5), WALL_Z)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_vary(mi, "shift", Vector2(_rng.randf(), _rng.randf()))
			_vary(mi, "tone", _rng.randf_range(0.86, 1.06))
			root.add_child(mi)


## Columns stand where a room is high enough, well away from its edges.
func _columns() -> void:
	for y in range(0, lv.h):
		var last := -9
		for x in range(1, lv.w - 1):
			if not _floor(x, y) or x - last < 6 or posmod(x * 7 + y * 3, 5) > 1:
				continue
			var high := 0
			while y - 1 - high >= 0 and _open(x, y - 1 - high) and _open(x + 1, y - 1 - high) and _open(x - 1, y - 1 - high):
				high += 1
			if high < 4 or not _floor(x + 1, y) or not _floor(x - 1, y):
				continue
			last = x
			_cols.append(Vector2i(x, y))
			var k := clampf(high / 4.0, 1.0, 1.0)
			_place("pillar", Transform3D(Basis().scaled(Vector3(1, k, 1)), Vector3(x + 0.5, -y - 0.02, WALL_Z - 0.02)), RelicPhoto.photo().material("block", "pillar"), _rng.randf_range(0, 9))
			var up := 4
			while up < high:      # plain drums on to the ceiling
				_place("block_b1" if up % 2 else "block_a1", Transform3D(Basis().scaled(Vector3(0.82, 1.0, 0.7)), Vector3(x + 0.5, -y + up + 0.5, WALL_Z - 0.06)),
						RelicPhoto.photo().material("block", "block_b1" if up % 2 else "block_a1"), _rng.randf_range(0, 9))
				up += 1


func _open(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < lv.w and y < lv.h and lv.at(x, y) not in ["#", "B", "=", "~"]


## A floor: stone with air above.
func _floor(x: int, y: int) -> bool:
	return y > 0 and x >= 0 and x < lv.w and y < lv.h and lv.at(x, y) == "#" and _open(x, y - 1)


## Trodden earth and leaf mould over the stone floors, thin where feet pass, heaped against the wall, patchy at the lip.
func _earth() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const NX := 8
	const ROWS := [-0.95, -0.72, -0.5, -0.28, -0.05, 0.16, 0.34, 0.45, 0.505, 0.53]
	var any := false
	for y in range(1, lv.h):
		for x in range(lv.w):
			if not _floor(x, y):
				continue
			any = true
			var p := []
			for i in NX + 1:
				var row := []
				for j in ROWS.size():
					var z: float = ROWS[j]
					var wx := x + float(i) / NX
					var v := _nz.get_noise_2d(wx * 1.3, z * 1.6 + y * 9.0)
					var f := _nz.get_noise_2d(wx * 5.0 + 40.0, z * 5.0 + y * 7.0)
					var hh := 0.012 + 0.02 * v + 0.012 * f
					hh += 0.13 * smoothstep(-0.45, -0.95, z) * (0.7 + v)
					if z > 0.3:
						hh = maxf(hh, 0.012) - 0.02 * smoothstep(0.4, 0.5, z)
					if j == ROWS.size() - 1:
						hh -= 0.045 + 0.1 * maxf(0.0, v + 0.1)
					if (i == 0 and _wallish(x - 1, y - 1)) or (i == NX and _wallish(x + 1, y - 1)):
						hh += 0.05
					row.append(Vector3(wx, -y + hh, z + (0.03 * f if j > 6 else 0.0)))
				p.append(row)
			for i in NX:
				for j in ROWS.size() - 1:
					for q: Vector3 in [p[i][j], p[i + 1][j], p[i + 1][j + 1], p[i][j], p[i + 1][j + 1], p[i][j + 1]]:
						var s := 0.75 + 0.5 * _nz.get_noise_2d(q.x * 0.7 + 9.0, q.z + q.y * 3.0)
						s *= 0.6 + 0.4 * smoothstep(-0.95, -0.4, q.z)
						st.set_color(Color(s, s, s))
						st.set_smooth_group(0)
						st.add_vertex(q)
	if not any:
		return
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = RelicPhoto.photo().material("ground")
	root.add_child(mi)


func _wallish(x: int, y: int) -> bool:
	return _solid(x, y)


func _growth() -> void:
	for y in range(1, lv.h):
		for x in range(lv.w):
			if not _floor(x, y):
				continue
			var corner := _solid(x - 1, y - 1) or _solid(x + 1, y - 1)
			var side := -1.0 if _solid(x - 1, y - 1) else 1.0
			var free := not _busy.has(Vector2i(x, y - 1))
			# along the wall
			if _rng.randf() < (0.8 if corner else 0.42):
				_plant(Vector3(x + 0.5 + (side * 0.2 if corner else _rng.randf_range(-0.3, 0.3)), -y + 0.03, -0.62), _rng.randf_range(0.75, 1.15))
			if _rng.randf() < (0.6 if corner else 0.28):
				_rock(Vector3(x + _rng.randf(), -y + 0.02, _rng.randf_range(-0.72, -0.55)), _rng.randf_range(0.5, 1.0))
			# a little at the lip, clear of what matters
			if free and _rng.randf() < 0.2:
				_plant(Vector3(x + _rng.randf(), -y - 0.02, 0.43), _rng.randf_range(0.26, 0.42))
			elif free and _rng.randf() < 0.18:
				_rock(Vector3(x + _rng.randf(), -y - 0.0, 0.4), _rng.randf_range(0.14, 0.26))
	# ferns rooted in the joints of the wall, 
	for y in range(1, lv.h - 1):
		for x in range(1, lv.w - 1):
			if _open(x, y) and _open(x, y + 1) and not _busy.has(Vector2i(x, y)):
				if _rng.randf() < 0.03:
					var mi := _plant(Vector3(x + 0.5, -y - 0.5, WALL_Z + 0.03), _rng.randf_range(0.45, 0.7))
					mi.rotation.x = 1.15


func _plant(at: Vector3, size: float) -> MeshInstance3D:
	var fern: bool = _rng.randf() < 0.72
	var n: String = "fern_" + ["a", "b", "c", "d"][_rng.randi() % 4] if fern else "calathea_" + ["a", "b", "c"][_rng.randi() % 3]
	var mi := _place(n, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size), at),
			RelicPhoto.scan_material("scan_fern_02" if fern else "scan_calathea_orbifolia_01"))
	return mi


func _rock(at: Vector3, size: float) -> void:
	_place("rock_" + ["a", "b", "c", "d"][_rng.randi() % 4], Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size), at),
			RelicPhoto.scan_material("scan_rock_moss_set_02"))
