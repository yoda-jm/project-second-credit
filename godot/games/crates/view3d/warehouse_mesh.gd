class_name WarehouseMesh
extends RefCounted
## The warehouse built from the puzzle: brick walls no thicker than a wall needs to be, capped with coping stones; where
## a wall cell parts two aisles it is solid. Each wall cell is three by three blocks (0.4, 0.2 and 0.4 of a cell); a block
## stands when it faces a floor cell. Vertex colours carry soot, damp and the tone of each stone; the scans are laid out
## in the world by the material, so the brickwork runs on from cell to cell.

const EDGE := [-0.5, -0.1, 0.1, 0.5]
const H := 0.56          ## top of the brickwork
const CAP := 0.085       ## thickness of a coping stone
const LIP := 0.026       ## how far a coping stone overhangs

var _lv: CratesLevel
var _solid := {}         ## Vector2i block -> true (three blocks per cell)


func _init(lv: CratesLevel) -> void:
	_lv = lv
	for y in range(-1, lv.h + 1):
		for x in range(-1, lv.w + 1):
			var c := Vector2i(x, y)
			if lv.inside(c):
				continue
			for j in 3:
				for i in 3:
					if _faces_floor(c, i, j):
						_solid[Vector2i(x * 3 + i, y * 3 + j)] = true


func _faces_floor(c: Vector2i, i: int, j: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if (dx == 0 or i == dx + 1) and (dy == 0 or j == dy + 1) and _lv.inside(c + Vector2i(dx, dy)):
				return true
	# the core of a wall with floor on both sides
	var we := _lv.inside(c + Vector2i(-1, 0)) and _lv.inside(c + Vector2i(1, 0))
	var ns := _lv.inside(c + Vector2i(0, -1)) and _lv.inside(c + Vector2i(0, 1))
	return (i == 1 and we) or (j == 1 and ns)


func _x(b: int) -> float:
	return floorf(b / 3.0) + EDGE[posmod(b, 3)]


## Rectangles of blocks (Rect2i), none longer than a cell: one coping stone each.
func _stones() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var left := _solid.duplicate()
	var keys := left.keys()
	keys.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	for k: Vector2i in keys:
		if not left.has(k):
			continue
		var w := 1
		while w < 3 and left.has(k + Vector2i(w, 0)) and posmod(k.x + w, 3) != 0:
			w += 1
		var h := 1
		while h < 3 and posmod(k.y + h, 3) != 0:
			var full := true
			for i in w:
				full = full and left.has(k + Vector2i(i, h))
			if not full:
				break
			h += 1
		for j in h:
			for i in w:
				left.erase(k + Vector2i(i, j))
		out.append(Rect2i(k, Vector2i(w, h)))
	return out


func _open_side(r: Rect2i, d: Vector2i) -> bool:
	var n := r.size.y if d.x != 0 else r.size.x
	for i in n:
		var b := Vector2i(r.end.x if d.x > 0 else r.position.x - 1, r.position.y + i) if d.x != 0 \
				else Vector2i(r.position.x + i, r.end.y if d.y > 0 else r.position.y - 1)
		if _solid.has(b):
			return false
	return true


static func _quad(st: SurfaceTool, p: Array, n: Vector3, c: Array) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_color(c[i])
		st.add_vertex(p[i])


## The brickwork: one quad per exposed block side, soot under the coping and damp at the foot.
func bricks() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nz := FastNoiseLite.new()
	nz.frequency = 0.5
	var rows := [[-0.14, 0.2], [0.03, 0.42], [0.16, 0.92], [0.4, 1.0], [H - 0.06, 0.8], [H, 0.42]]
	for b: Vector2i in _solid:
		var x0 := _x(b.x)
		var x1 := _x(b.x + 1)
		var z0 := _x(b.y)
		var z1 := _x(b.y + 1)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _solid.has(b + d):
				continue
			var a := Vector3(x1, 0, z1) if d.x > 0 else Vector3(x0, 0, z0) if d.x < 0 else Vector3(x0, 0, z1) if d.y > 0 else Vector3(x1, 0, z0)
			var e := Vector3(x1, 0, z0) if d.x > 0 else Vector3(x0, 0, z1) if d.x < 0 else Vector3(x1, 0, z1) if d.y > 0 else Vector3(x0, 0, z0)
			for r in rows.size() - 1:
				var tone := []
				for at: Vector3 in [a, e]:           # damp and salts climb unevenly
					for q: Array in [rows[r], rows[r + 1]]:
						var v: float = q[1] * (1.0 + 0.45 * nz.get_noise_2d(at.x * 3.0 + q[0] * 4.0, at.z * 3.0 + q[0] * 2.0))
						tone.append(Color(v, v * 0.985, v * 0.96))
				var u0 := Vector3(0, rows[r][0], 0)
				var u1 := Vector3(0, rows[r + 1][0], 0)
				_quad(st, [a + u1, e + u1, e + u0, a + u0], Vector3(d.x, 0, d.y), [tone[1], tone[3], tone[2], tone[0]])
	return st.commit()


## Mortar, grit and moss packed against the foot of the walls, uneven all along.
func footing() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nz := FastNoiseLite.new()
	nz.frequency = 2.3
	for b: Vector2i in _solid:
		var c := Vector2(_x(b.x) + _x(b.x + 1), _x(b.y) + _x(b.y + 1)) * 0.5
		var half := Vector2(_x(b.x + 1) - _x(b.x), _x(b.y + 1) - _x(b.y)) * 0.5
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _solid.has(b + d) or _lv.inside(Vector2i(floori((b.x + d.x) / 3.0), floori((b.y + d.y) / 3.0))):
				continue
			var n := Vector3(d.x, 0, d.y)
			var along := Vector3(d.y, 0, -d.x)        # to the right, seen from outside
			var ha := absf(along.x) * half.x + absf(along.z) * half.y
			var hn := absf(n.x) * half.x + absf(n.z) * half.y
			var mid := Vector3(c.x, 0, c.y) + n * hn
			var step := Vector2i(int(along.x), int(along.z))
			var ends := [not _solid.has(b - step), not _solid.has(b + step)]   # mitred where the wall turns away
			const SEG := 5
			for i in SEG:
				var p: Array[Vector3] = []
				var tone: Array[Color] = []
				for e in 2:
					var q := mid + along * (-ha + 2.0 * ha * float(i + e) / SEG)
					var v := nz.get_noise_2d(q.x, q.z)
					p.append(q + Vector3(0, -0.062 + 0.026 * v, 0))
					var out := 0.045 + 0.04 * nz.get_noise_2d(q.x + 50.0, q.z)
					p.append(q + n * out + along * (out * (-1.0 if i + e == 0 and ends[0] else 1.0 if i + e == SEG and ends[1] else 0.0)) + Vector3(0, -0.103, 0))
					tone.append(Color(1, 1, 1).lerp(Color(0.7, 0.8, 0.55), clampf(v * 2.0, 0.0, 0.6)))
				_quad(st, [p[0], p[2], p[3], p[1]], (n + Vector3.UP).normalized(), [tone[0], tone[1], tone[1], tone[0]])
	return st.commit()


## The coping: a stone per rectangle, worn round at its rims, each of its own tone and a touch out of level.
func coping() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = _lv.w * 91 + _lv.h
	for r in _stones():
		var lo := Vector2(_x(r.position.x), _x(r.position.y))
		var hi := Vector2(_x(r.end.x), _x(r.end.y))
		const J := 0.004
		lo.x -= LIP if _open_side(r, Vector2i(-1, 0)) else -J
		hi.x += LIP if _open_side(r, Vector2i(1, 0)) else -J
		lo.y -= LIP if _open_side(r, Vector2i(0, -1)) else -J
		hi.y += LIP if _open_side(r, Vector2i(0, 1)) else -J
		_stone(st, rng, lo, hi, H + CAP, CAP)
	return st.commit()


func _stone(st: SurfaceTool, rng: RandomNumberGenerator, lo: Vector2, hi: Vector2, top_y: float, thick: float) -> void:
	var t := rng.randf_range(0.66, 1.16)
	var tone := Color(t * rng.randf_range(0.97, 1.03), t, t * rng.randf_range(0.93, 1.02))
	var top := top_y + rng.randf_range(-0.005, 0.005)
	var tilt := Vector2(rng.randf_range(-0.006, 0.006), rng.randf_range(-0.006, 0.006))
	# rings from the foot up over the rim to the middle: inset, height, brightness
	var rings := [[0.0, top_y - thick - 0.002, 0.5], [0.0, top - 0.02, 0.95], [0.004, top - 0.008, 1.12], [0.012, top - 0.002, 1.18], [0.03, top, 1.0]]
	var pts: Array[Array] = []
	const N := 13
	for q in rings:
		var ring: Array[Vector3] = []
		var a: Vector2 = lo + Vector2.ONE * float(q[0])
		var b: Vector2 = hi - Vector2.ONE * float(q[0])
		for side in 4:
			for i in N:
				var k := float(i) / N
				var p := [Vector2(lerpf(a.x, b.x, k), a.y), Vector2(b.x, lerpf(a.y, b.y, k)), Vector2(lerpf(b.x, a.x, k), b.y), Vector2(a.x, lerpf(b.y, a.y, k))][side] as Vector2
				ring.append(Vector3(p.x, q[1], p.y))
		pts.append(ring)
	# chips: the rim bitten here and there, the same bite through every ring
	var c := (lo + hi) * 0.5
	var n := N * 4
	for i in n:
		var bite := rng.randf_range(0.0, 0.0025) + (rng.randf_range(0.004, 0.012) if rng.randf() < 0.07 else 0.0)
		for q in range(1, 4):
			var v: Vector3 = pts[q][i]
			var inw := Vector3(signf(c.x - v.x) if i % (2 * N) >= N or i % N == 0 else 0.0, 0, signf(c.y - v.z) if i % (2 * N) < N else 0.0)
			pts[q][i] = v + inw * bite * (1.0 if q < 3 else 0.6) - Vector3(0, bite * (0.8 if q > 1 else 0.2), 0)
	for q in pts.size():
		for i in n:
			var v: Vector3 = pts[q][i]
			v.y += (v.x - c.x) * tilt.x + (v.z - c.y) * tilt.y if q > 0 else 0.0
			pts[q][i] = v
	for q in pts.size() - 1:
		for i in n:
			var j := (i + 1) % n
			var a: Vector3 = pts[q][i]
			var b: Vector3 = pts[q][j]
			var d: Vector3 = pts[q + 1][j]
			var e: Vector3 = pts[q + 1][i]
			var nn := (d - a).cross(e - b).normalized()
			if nn.y < 0.0 and q > 0 or (q == 0 and nn.dot(a - Vector3(c.x, a.y, c.y)) < 0.0):
				nn = -nn
			var c0 := tone * float(rings[q][2])
			var c1 := tone * float(rings[q + 1][2])
			_quad(st, [d, e, a, b], nn, [c1, c1, c0, c0])
	var mid := Vector3(c.x, top, c.y)
	for i in n:
		var j := (i + 1) % n
		for v: Vector3 in [mid, pts[-1][i], pts[-1][j]]:
			st.set_normal(Vector3.UP)
			st.set_color(tone)
			st.add_vertex(v)


## The boards of the room: one flat sheet under the inside cells (the scan shows the boards), nailed down by nails().
func floor_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in _lv.h:
		for x in _lv.w:
			if _lv.inside(Vector2i(x, y)):
				_quad(st, [Vector3(x - 0.5, 0, y - 0.5), Vector3(x + 0.5, 0, y - 0.5), Vector3(x + 0.5, 0, y + 0.5), Vector3(x - 0.5, 0, y + 0.5)],
						Vector3.UP, [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	return st.commit()


## Nail heads, in pairs, where each board crosses the joists: one joist under every seam between two columns of cells, so
## the grid can be read. The boards are five to a cell; SEAM is where the scan has its first joint.
const SEAM := 80.0 / 2048.0 * 2.6

func nails() -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(floori(-1.0 / 0.2), ceili((_lv.h + 1.0) / 0.2)):
		var z := SEAM + k * 0.2
		for x in _lv.w - 1:
			for v: float in [z + 0.05, z + 0.15]:
				if _lv.inside(Vector2i(x, roundi(v))) and _lv.inside(Vector2i(x + 1, roundi(v))):
					out.append(Vector2(x + 0.5 + 0.006 * sin(k * 5.1 + x), v))
	return out


## The stained ground round the walls: R damp and soot at their foot and under whatever stands there (x, z, radius), G pale
## grit, B dust; `area` in cells, RES_G pixels per cell.
const RES_G := 16

func ground_marks(area: Rect2, props: Array[Vector3]) -> ImageTexture:
	var w := int(area.size.x * RES_G)
	var h := int(area.size.y * RES_G)
	var im := Image.create(w, h, false, Image.FORMAT_RGB8)
	var nz := FastNoiseLite.new()
	nz.seed = 5 + _lv.w
	nz.frequency = 0.06
	nz.fractal_octaves = 4
	var walls: Array[Rect2] = []
	for r in _stones():
		walls.append(Rect2(_x(r.position.x), _x(r.position.y), _x(r.end.x) - _x(r.position.x), _x(r.end.y) - _x(r.position.y)))
	for y in h:
		for x in w:
			var p := area.position + Vector2(x + 0.5, y + 0.5) / RES_G
			var d := 9.0
			for r in walls:
				d = minf(d, p.distance_squared_to(p.clamp(r.position, r.end)))
			d = sqrt(d)
			var n := nz.get_noise_2d(x, y)
			var g := 0.8 * exp(-maxf(0.0, d - 0.03) * (6.0 + 5.0 * n))
			for q in props:
				var e := p.distance_to(Vector2(q.x, q.y)) - q.z
				if e < 0.5:
					g = maxf(g, 0.8 if e < 0.0 else 0.8 * exp(-e * 9.0))
			g = maxf(g, clampf(nz.get_noise_2d(x * 0.4 - 90.0, y * 0.4) * 1.8 - 0.42, 0.0, 0.5))
			im.set_pixel(x, y, Color(g, 0.0, clampf(nz.get_noise_2d(x * 0.5 + 200.0, y * 0.5) * 2.0 - 0.1, 0.0, 1.0)))
	return ImageTexture.create_from_image(im)


## The quay's edge: long granite kerbs from x0 to x1 along z, over a stone face that drops to the water.
func kerb(x0: float, x1: float, z: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var x := x0
	while x < x1:
		var n := x + rng.randf_range(1.1, 1.7)
		_stone(st, rng, Vector2(x + 0.006, z - 0.32), Vector2(n - 0.006, z + 0.26), -0.045, 0.3)
		for k in 3:
			var o := rng.randf_range(-0.3, 0.3)
			_stone(st, rng, Vector2(x + o + 0.008, z - 0.29), Vector2(n + o - 0.008, z + 0.2), -0.37 - k * 0.31, 0.3)
		x = n
	return st.commit()


## Wear of the floor (R grime along the walls, G scuffs down the aisles, B dust in the corners), RES pixels per cell.
const RES := 24

func floor_marks() -> ImageTexture:
	var w := _lv.w * RES
	var h := _lv.h * RES
	var im := Image.create(w, h, false, Image.FORMAT_RGB8)
	var nz := FastNoiseLite.new()
	nz.seed = _lv.w * 7 + _lv.h
	nz.frequency = 0.045
	nz.fractal_octaves = 4
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5) / RES
			var c := Vector2i(p)
			if not _lv.inside(c):
				im.set_pixel(x, y, Color(1, 0, 1))
				continue
			var f := p - Vector2(c)
			var near := 1.0
			for d in [[Vector2i(-1, 0), f.x], [Vector2i(1, 0), 1.0 - f.x], [Vector2i(0, -1), f.y], [Vector2i(0, 1), 1.0 - f.y]]:
				if not _lv.inside(c + d[0]):
					near = minf(near, d[1])
			for d in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
				if not _lv.inside(c + d):
					near = minf(near, f.distance_to(Vector2(maxi(d.x, 0), maxi(d.y, 0))))
			var n := nz.get_noise_2d(x, y)
			var grime := exp(-near * 7.0) * 0.75 + clampf(n * 1.6 - 0.35, 0.0, 0.4)
			var scuff := clampf(nz.get_noise_2d(x * 0.35 + 300.0, y * 3.0) * 2.2 - 0.25, 0.0, 1.0) * smoothstep(0.12, 0.4, near)
			im.set_pixel(x, y, Color(grime, scuff, clampf(exp(-near * 4.0) * 0.8 + n * 0.5, 0.0, 1.0)))
	return ImageTexture.create_from_image(im)
