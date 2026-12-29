class_name NightNeon
extends RefCounted
## Bends the neon tubes round a maze's walls. The outline of the walls (a fixed distance from their middles, corners rounded as glass
## can be bent) is traced into closed loops; each becomes one tube that comes out of the sheet, runs all the way round and goes
## back in beside itself. Their light is laid out in a picture once: on the sheet, on the wall behind, and the tubes themselves.

const REACH := 0.26        ## from the middle of a wall to its tube
const HIGH := 0.3          ## the tube's middle above the sheet
const THICK := 0.072
const FINE := 8            ## samples a cell
const AREA := 48           ## cells across the picture of the light
const SIDES := 14

var loops: Array[PackedVector2Array] = []
var sdf: Image
var light: Image
var origin := Vector2.ZERO  ## of the light's picture
var clips: Array[Transform3D] = []
var ends: Array[Vector3] = []
var v := PackedVector3Array()          ## the mesh being built
var nn := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var col := PackedColorArray()
var idx := PackedInt32Array()


static func _to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	return p.distance_to(a + ab * clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0))


func trace(m: NightMaze) -> void:
	var gw := (m.w + 2) * FINE + 1
	var gh := (m.h + 2) * FINE + 1
	var d := PackedFloat32Array()
	d.resize(gw * gh)
	d.fill(1.0)
	var wall := func(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < m.w and y < m.h and m.walls[y * m.w + x] == 1
	# each piece of wall (from one middle to the next, or a solid square of four) writes the distance round itself
	for y in m.h:
		for x in m.w:
			if not wall.call(x, y):
				continue
			var a := Vector2(x + 0.5, y + 0.5)
			var bs: Array[Vector2] = [a]
			var solid: bool = wall.call(x + 1, y) and wall.call(x, y + 1) and wall.call(x + 1, y + 1)
			if wall.call(x + 1, y): bs.append(a + Vector2(1, 0))
			if wall.call(x, y + 1): bs.append(a + Vector2(0, 1))
			for gy in range(int((a.y + 0.2) * FINE), int((a.y + 2.8) * FINE)):
				for gx in range(int((a.x + 0.2) * FINE), int((a.x + 2.8) * FINE)):
					if gx < 0 or gy < 0 or gx >= gw or gy >= gh:
						continue
					var p := Vector2(gx, gy) / FINE - Vector2.ONE
					var v := d[gy * gw + gx]
					for b in bs:
						v = minf(v, _to_segment(p, a, b))
					if solid and p.x >= a.x and p.y >= a.y and p.x <= a.x + 1.0 and p.y <= a.y + 1.0:
						v = 0.0
					d[gy * gw + gx] = v
	sdf = Image.create_from_data(gw, gh, false, Image.FORMAT_RF, d.to_byte_array())
	# the outline, square by square
	var next := {}
	var spot := func(gx: int, gy: int, side: int) -> Array:      # a crossing on a side: its key and its place
		var q := Vector2i(gx, gy)
		var e := Vector2i(1, 0)
		match side:
			0: e = Vector2i(1, 0)
			1: q = Vector2i(gx + 1, gy); e = Vector2i(0, 1)
			2: q = Vector2i(gx, gy + 1); e = Vector2i(1, 0)
			3: e = Vector2i(0, 1)
		var v0 := d[q.y * gw + q.x]
		var v1 := d[(q.y + e.y) * gw + q.x + e.x]
		return [Vector3i(q.x, q.y, e.x), (Vector2(q) + Vector2(e) * ((REACH - v0) / (v1 - v0))) / FINE - Vector2.ONE]
	var at := {}
	for gy in gh - 1:
		for gx in gw - 1:
			var i := gy * gw + gx
			var c := int(d[i] < REACH) | int(d[i + 1] < REACH) << 1 | int(d[i + gw + 1] < REACH) << 2 | int(d[i + gw] < REACH) << 3
			var pairs: Array = [[], [[3, 0]], [[0, 1]], [[3, 1]], [[1, 2]], [[3, 0], [1, 2]], [[0, 2]], [[3, 2]], [[2, 3]], [[2, 0]], [[0, 1], [2, 3]], [[2, 1]], [[1, 3]], [[1, 0]], [[0, 3]], []][c]
			for pr in pairs:
				var a: Array = spot.call(gx, gy, pr[0])
				var b: Array = spot.call(gx, gy, pr[1])
				next[a[0]] = b[0]
				at[a[0]] = a[1]
				at[b[0]] = b[1]
	loops.clear()
	while not next.is_empty():
		var k: Vector3i = next.keys()[0]
		var pts := PackedVector2Array()
		while next.has(k):
			pts.append(at[k])
			var n: Vector3i = next[k]
			next.erase(k)
			k = n
		if pts.size() > 12:
			loops.append(_even(_soft(pts)))


func _soft(p: PackedVector2Array) -> PackedVector2Array:
	for it in 6:
		var q := p.duplicate()
		var n := p.size()
		for i in n:
			q[i] = (p[(i - 1 + n) % n] + p[i] * 2.0 + p[(i + 1) % n]) * 0.25
		p = q
	return p


func _even(p: PackedVector2Array) -> PackedVector2Array:
	var total := 0.0
	var n := p.size()
	for i in n:
		total += p[i].distance_to(p[(i + 1) % n])
	var count := int(total / 0.09)
	var step := total / count
	var out := PackedVector2Array()
	var acc := 0.0
	for i in n:
		var a := p[i]
		var b := p[(i + 1) % n]
		var l := a.distance_to(b)
		while acc <= l and out.size() < count:
			out.append(a.lerp(b, acc / maxf(l, 1e-6)))
			acc += step
		acc -= l
	return out


## One mesh of all the tubes; also finds where they are held and where they go through the sheet.
func mesh(rnd: RandomNumberGenerator) -> ArrayMesh:
	clips.clear()
	ends.clear()
	for lp in loops:
		var n := lp.size()
		# it starts in the middle of the straightest stretch
		var best := 0
		var score := -INF
		for i in n:
			var s := 0.0
			for k in [4, 8, 12]:
				s += (lp[(i + k) % n] - lp[i]).normalized().dot((lp[i] - lp[(i - k + n) % n]).normalized())
			s += rnd.randf() * 0.02
			if s > score:
				score = s
				best = i
		var path := PackedVector3Array()
		var gap := 3                                        # samples left between its two ends
		for i in range(gap, n - gap):
			var q := lp[(best + i) % n]
			path.append(Vector3(q.x, HIGH, q.y))
		var first := path[0]
		var last := path[path.size() - 1]
		var t0 := (path[1] - path[0]).normalized()
		var t1 := (last - path[path.size() - 2]).normalized()
		var down := PackedVector3Array()
		var after := PackedVector3Array()
		for k in range(13, 0, -1):                            # a bend, then straight down through the sheet
			var a := PI * 0.5 * minf(k / 10.0, 1.0)
			var deep := 0.12 * (k - 10) if k > 10 else 0.0
			down.append(first - t0 * sin(a) * 0.1 - Vector3(0, (1.0 - cos(a)) * 0.1 + deep, 0))
		for k in range(1, 14):
			var a := PI * 0.5 * minf(k / 10.0, 1.0)
			var deep := 0.12 * (k - 10) if k > 10 else 0.0
			after.append(last + t1 * sin(a) * 0.1 - Vector3(0, (1.0 - cos(a)) * 0.1 + deep, 0))
		ends.append(Vector3(down[0].x, 0, down[0].z))
		ends.append(Vector3(after[12].x, 0, after[12].z))
		path = down + path + after
		_sweep(path, rnd.randf(), true)
	return _built()


## A straight tube on its own (the gate of the spirits' house).
func bar(a: Vector3, b: Vector3, seed: float) -> ArrayMesh:
	var path := PackedVector3Array()
	for k in range(5, 0, -1):
		path.append(a - Vector3(0, 0.12 * k, 0))
	for k in 13:
		path.append(a.lerp(b, k / 12.0))
	for k in range(1, 6):
		path.append(b - Vector3(0, 0.12 * k, 0))
	_sweep(path, seed, false)
	return _built()


func _sweep(path: PackedVector3Array, seed: float, held: bool) -> void:
	var len := 0.0
	for i in path.size() - 1:
		len += path[i].distance_to(path[i + 1])
	var u := 0.0
	var side := (path[path.size() / 8 + 13] - path[0]).cross(Vector3.UP).normalized()
	var base := v.size()
	var since := 1.2
	for i in path.size():
		var tan := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		side = (side - tan * side.dot(tan)).normalized()
		var bi := tan.cross(side)
		var turn := (path[mini(i + 2, path.size() - 1)] - path[i]).normalized().dot((path[i] - path[maxi(i - 2, 0)]).normalized()) if i > 0 and i < path.size() - 1 else 1.0
		var bend := clampf((1.0 - turn) * 4.0, 0.0, 1.0)
		for k in SIDES + 1:
			var a := TAU * k / SIDES
			var nv := side * cos(a) + bi * sin(a)
			v.append(path[i] + nv * THICK * (1.0 - 0.09 * bend))
			nn.append(nv)
			uv.append(Vector2(u, float(k) / SIDES))
			uv2.append(Vector2(len, 0))
			col.append(Color(seed, bend, 0))
		if i > 0:
			var l := path[i].distance_to(path[i - 1])
			u += l
			since += l
			for k in SIDES:
				var a := base + (i - 1) * (SIDES + 1) + k
				idx.append_array([a, a + SIDES + 1, a + 1, a + 1, a + SIDES + 1, a + SIDES + 2])
			if held and since > 2.6 and u > 0.9 and u < len - 0.9 and absf(tan.x * tan.z) < 0.02:
				since = 0.0
				clips.append(Transform3D(Basis(Vector3.UP, atan2(-tan.z, tan.x)), Vector3(path[i].x, 0, path[i].z)))


func _built() -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	v = PackedVector3Array(); nn = PackedVector3Array(); uv = PackedVector2Array()
	uv2 = PackedVector2Array(); col = PackedColorArray(); idx = PackedInt32Array()
	return am


## The picture of the tubes' light: the lines, blurred by halves, and the blurs added up as light falls off.
func shine(m: NightMaze) -> void:
	var px := AREA * FINE
	origin = Vector2(m.w - AREA, m.h - AREA) * 0.5
	var raw := PackedFloat32Array()
	raw.resize(px * px)
	for lp in loops:
		for q in lp:
			var g := (q - origin) * FINE - Vector2(0.5, 0.5)
			var x := int(floor(g.x))
			var y := int(floor(g.y))
			var fx := g.x - x
			var fy := g.y - y
			raw[y * px + x] += (1.0 - fx) * (1.0 - fy)
			raw[y * px + x + 1] += fx * (1.0 - fy)
			raw[(y + 1) * px + x] += (1.0 - fx) * fy
			raw[(y + 1) * px + x + 1] += fx * fy
	var img := Image.create_from_data(px, px, false, Image.FORMAT_RF, raw.to_byte_array())
	var levels: Array[PackedFloat32Array] = [raw]
	var small := img.duplicate() as Image
	for k in 6:
		small.shrink_x2()
		var big := small.duplicate() as Image
		big.resize(px, px, Image.INTERPOLATE_CUBIC)
		levels.append(big.get_data().to_float32_array())
	var out := PackedFloat32Array()
	out.resize(px * px * 3)
	var l1 := levels[1]
	var l2 := levels[2]
	var l3 := levels[3]
	var l4 := levels[4]
	var l5 := levels[5]
	var l6 := levels[6]
	for i in px * px:
		var far := l5[i] * 0.4 + l6[i] * 0.6
		out[i * 3] = maxf(l1[i] * 0.88 + l2[i] * 1.85 + l3[i] * 1.26 + l4[i] * 0.75 + l5[i] * 0.28 + l6[i] * 0.33, 0.0)      # adds up to h² / (h² + d²), a line of light h above the sheet
		out[i * 3 + 1] = maxf(l4[i] * 0.25 + far * 0.9, 0.0)
		out[i * 3 + 2] = maxf(raw[i] * 0.7 + l1[i] * 0.9, 0.0)
	light = Image.create_from_data(px, px, false, Image.FORMAT_RGBF, out.to_byte_array())
	light.convert(Image.FORMAT_RGBH)
	light.generate_mipmaps()
