class_name SiegeFinale
extends Node3D
## An island is held: the guns fire a salute seen from the battlements, the last ship goes down offshore in slow motion,
## then the camera climbs round the keep while its flag is run up. Only a show, over the finished board: the view asks it
## where the camera is, and any key ends it (bastion_game.gd).

const SALUTE := 4.2
const WRECK := 4.4
const KEEP := 5.0

var t := 0.0
var _view: BastionView3D
var _home := Vector3.ZERO
var _guns: Array[Node3D] = []
var _fired := 0
var _ship: Node3D
var _sea := Vector3.ZERO
var _hits := 0
var _puff := 0.0
var _splashed := false


func _init(view: BastionView3D) -> void:
	_view = view
	var e := view.game.engine
	var c := e.map.castles[maxi(0, e.home_castle)]
	_home = Vector3(c.x + 0.5, BastionView3D.LAND_H, c.y + 0.5)
	for k in view._cannons:
		if view._cannons[k].position.distance_to(_home) < 6.0:
			_guns.append(view._cannons[k])
	_guns.sort_custom(func(a, b): return a.position.x < b.position.x)
	# open water for the wreck, as near the castle as it comes
	var best := INF
	for y in range(3, e.map.h - 3):
		for x in range(3, e.map.w - 3):
			var free := true
			for d in [Vector2i(0, 0), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(-2, 2), Vector2i(1, 3)]:
				free = free and e.map.at(x + d.x, y + d.y) == CoastMap.Terrain.WATER
			var far := Vector2(x, y).distance_to(Vector2(c)) - (12.0 if y > c.y + 3 else 0.0)   # rather in front, where the light falls on her
			if free and far < best:
				best = far
				_sea = Vector3(x, 0, y)


static func length() -> float:
	return SALUTE + WRECK + KEEP


func _process(delta: float) -> void:
	t += delta
	if t < SALUTE:
		while _fired < _guns.size() and t > 1.3 + _fired * 0.32:
			var g := _guns[_fired]
			var car := g.find_child("carriage", true, false) as Node3D
			var out := car.global_basis.z.normalized()
			_view._fx.muzzle(g.position + out * 0.85 + Vector3(0, 0.62, 0), true, out)
			_view.recoil(Vector2(g.position.x, g.position.z))
			_view.game.cue.emit("cannon_fire")
			_fired += 1
	elif t < SALUTE + WRECK:
		_wreck(t - SALUTE, delta)
	elif _ship:
		_ship.queue_free()
		_ship = null


## The last ship: hit twice, she heels, burns and slides under. Everything at half speed.
func _wreck(s: float, delta: float) -> void:
	if _ship == null:
		_ship = SiegePhoto.model("ship_large")
		_ship.scale = Vector3.ONE * 1.25
		_ship.rotation.y = atan2(_sea.x - _home.x, _sea.z - _home.z) + 1.15
		add_child(_ship)
		_view.game.cue.emit("ship_sunk")
	if (_hits == 0 and s > 0.25) or (_hits == 1 and s > 0.9):
		_view._fx.explosion(_sea + _ship.basis.z.normalized() * (0.5 - _hits * 0.9) + Vector3(0, 0.4, 0), 0.7)
		_hits += 1
	var k := smoothstep(0.5, WRECK + 0.6, s)
	_ship.position = _sea + Vector3(0, 0.03 * sin(s * 1.6) - k * k * 1.25, 0) + _ship.basis.z.normalized() * s * 0.09
	_ship.rotation.z = 0.05 * sin(s * 1.3) + k * 0.75
	_ship.rotation.x = k * 0.32
	_puff -= delta
	if _puff <= 0.0 and s > 0.4:
		_puff = 0.16
		_view._fx.burst(_ship.position + Vector3(0, 0.45, 0), Color(0.16, 0.15, 0.14, 0.7), 3, 0.35, 2.4, 1.1, 0.0, 0.7, 1.0, "smoke")
	if s > WRECK * 0.62 and not _splashed:
		_splashed = true
		_view._fx.impact(_ship.position * Vector3(1, 0, 1) + Vector3(0.3, 0.05, 0.2), true)


## Where the camera is and what it looks at: [position, target, field of view, focus distance]. `board` is the game's own view.
func shot(board: Transform3D, board_fov: float) -> Array:
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var fov := 34.0
	if t < SALUTE:
		var k := t / SALUTE
		var a := lerpf(2.2, 1.25, smoothstep(0.0, 1.0, k))
		from = _home + Vector3(cos(a) * 5.6, 1.75 - 0.35 * k, sin(a) * 5.6)
		to = _home + Vector3(0.3, 0.55, 0.4)
		fov = 36.0
		var far := board.origin.distance_to(_home)
		var in_ := smoothstep(0.0, 1.5, t)
		from = board.origin.lerp(from, in_)
		to = (board.origin - board.basis.z * far).lerp(to, in_)
		fov = lerpf(board_fov, fov, in_)
	elif t < SALUTE + WRECK:
		var k := (t - SALUTE) / WRECK
		var away := (_sea - _home) * Vector3(1, 0, 1)      # from the open sea, the castle standing behind her
		away = away.normalized()
		var side := away.cross(Vector3.UP)
		from = _sea + away * lerpf(4.3, 3.7, k) + side * lerpf(-1.3, 0.2, k) + Vector3(0, lerpf(0.7, 1.25, k), 0)
		to = _sea + Vector3(0, lerpf(0.95, 0.6, k), 0)
		fov = 38.0
	else:
		var k := smoothstep(0.0, 1.0, (t - SALUTE - WRECK) / KEEP)
		var a := lerpf(1.95, 0.85, k)
		var r := lerpf(2.5, 4.2, k)
		from = _home + Vector3(cos(a) * r, lerpf(1.25, 2.7, k), sin(a) * r)
		to = _home + Vector3(0.05, lerpf(0.9, 1.55, k), -0.1)
		fov = 40.0
	return [from, to, fov, from.distance_to(to)]


## How far up the home castle's flag is.
func flag() -> float:
	return smoothstep(SALUTE + WRECK + 0.8, SALUTE + WRECK + 3.6, t) if t > SALUTE + WRECK else 1.0
