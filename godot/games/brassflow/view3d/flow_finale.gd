class_name FlowFinale
extends RefCounted
## The end of a passed level: the glow winds back to the boiler, then runs the whole line again in close-up with the
## camera beside it, slows as it nears the engine, and the camera turns round the engine while its flywheel picks up
## speed. Only a show: the rules are done by then. The view asks it where the glow and the camera are.

const F = preload("res://games/brassflow/engine/flow_engine.gd")
const REWIND := 1.7
const TURN := 4.6
const GLOW_Y := 0.32

## [cell, way in] in the order the glow ran them; the boiler (way in -1) first
var steps: Array = []
var run := 6.0
var t := 0.0
var arrived := false
var _source := Vector3.ZERO
var _exit := Vector3.ZERO
var _points := PackedVector3Array()  # the glow's way, four points a step


func _init(e: FlowEngine) -> void:
	_source = _at(e.source)
	_exit = _at(e.exit_cell)
	steps = [[e.source, -1]]
	var out := e.source_dir
	var c := e.source
	for i in F.COLS * F.ROWS * 2:
		c += F.DIRS[out]
		if c == e.exit_cell or not e.grid.has(c):
			break
		var enter := F.opposite(out)
		steps.append([c, enter])
		out = F.exit_of(e.grid[c]["piece"], enter)
	for i in steps.size():
		for k in 4:
			_points.append(_on_step(e, i, k / 4.0))
	_points.append(_exit + Vector3(F.DIRS[e.exit_dir].x, 0, F.DIRS[e.exit_dir].y) * 0.5 + Vector3(0, GLOW_Y, 0))
	run = clampf(steps.size() * 0.55, 4.5, 9.5)


func length() -> float:
	return REWIND + run + TURN


static func _at(c: Vector2i) -> Vector3:
	return Vector3(c.x + 0.5, 0.0, c.y + 0.5)


func _on_step(e: FlowEngine, i: int, k: float) -> Vector3:
	var c: Vector2i = steps[i][0]
	var p := _at(c) + Vector3(0, GLOW_Y, 0)
	if i == 0:
		var d: Vector2i = F.DIRS[e.source_dir]
		return p + Vector3(d.x, 0, d.y) * 0.5 * k
	var a: Vector2i = F.DIRS[steps[i][1]]
	var b: Vector2i = F.DIRS[F.exit_of(e.grid[c]["piece"], steps[i][1])]
	return p + Vector3(a.x, 0, a.y) * 0.5 * (1.0 - k) * (1.0 - k) + Vector3(b.x, 0, b.y) * 0.5 * k * k


## How far the glow has come, in steps from the boiler.
func head() -> float:
	var n := float(steps.size())
	if t < REWIND:
		return n * (1.0 - smoothstep(0.1, REWIND - 0.3, t))
	var k := clampf((t - REWIND) / run, 0.0, 1.0)
	# away gently, quick along the middle, slow into the engine
	return n * (k + 0.11 * sin(k * PI) * cos(k * PI * 0.5) - 0.05 * sin(k * TAU))


## How full the way in `enter` through cell `c` is.
func fill(c: Vector2i, enter: int) -> float:
	for i in steps.size():
		if steps[i][0] == c and steps[i][1] == enter:
			return clampf(head() - i, 0.0, 1.0)
	return 0.0


func point(s: float) -> Vector3:
	var x := clampf(s * 4.0, 0.0, _points.size() - 1.001)
	var i := int(x)
	return _points[i].lerp(_points[i + 1], x - i)


## The way with its corners rounded off, for the camera.
func _smooth(s: float, half: float) -> Vector3:
	var p := Vector3.ZERO
	for k in 9:
		p += point(s + (k - 4) / 4.0 * half)
	return p / 9.0


## [position, what it looks at, field of view, distance in focus]
func camera() -> Array:
	var look: Vector3
	var pos: Vector3
	var fov := 34.0
	var s := head()
	if t < REWIND:
		s = 0.0
	var a := _smooth(s + 0.25, 1.0)
	var way := _smooth(s + 1.2, 1.2) - _smooth(s - 0.8, 1.2)
	# beside the glow on the player's side and a little behind it, so that corners swing the view but never spin it
	var yaw := clampf(-way.x * 0.3, -0.6, 0.6)
	var off := Vector3(sin(yaw) * 2.3, 1.45 + 0.25 * sin(t * 0.6), cos(yaw) * 2.3)
	look = a + Vector3(0, 0.02, 0)
	pos = a + off
	for tall in [_source, _exit]:  # over the boiler and the engine, not through them
		var near := Vector2(pos.x - tall.x, pos.z - tall.z).length()
		pos.y += 1.1 * (1.0 - smoothstep(0.5, 1.4, near))
	# from the boiler, whole, down to the pipe
	var b := 1.0 - smoothstep(0.0, 1.6, t - REWIND)
	look = look.lerp(_source + Vector3(0.15, 0.55, 0), b)
	pos = pos.lerp(_source + Vector3(0.9, 1.5, 3.1), b)
	# round the engine, rising a little as the wheel gathers speed
	var u := clampf((t - REWIND - run + 2.0) / (TURN + 2.0), 0.0, 1.0)
	var k := smoothstep(0.0, 0.34, u)
	var ang := lerpf(-0.75, 0.6, smoothstep(0.0, 1.0, u))
	var d := lerpf(3.7, 4.5, u)
	look = look.lerp(_exit + Vector3(0, 0.98, 0), k)
	pos = pos.lerp(_exit + Vector3(sin(ang) * d, lerpf(1.5, 2.1, u), cos(ang) * d), k)
	return [pos, look, fov, pos.distance_to(look)]
