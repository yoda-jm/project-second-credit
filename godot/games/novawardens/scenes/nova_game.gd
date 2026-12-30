class_name NovaGame
extends Node
## Runs Nova Wardens: wave after wave (the engine carries on by itself), three lives, 60 Hz ticks. Arrows (or A and
## D, or a gamepad) move the cannon; space, Z, up or the pad's A fires (held, it fires again as soon as the shot is
## free). "--level=N" (user argument) starts at a wave.

signal game_started(engine: NovaEngine)
signal game_over()

const N = preload("res://games/novawardens/engine/nova_engine.gd")

var engine: NovaEngine
var demo := false
var demo_locked := false
var over := false
var high := 0
var last := 0                ## "--last=N": leave only N invaders (captures)
var pace := 1.0             ## how fast time runs: less than 1 as the last shot goes home, and when the cannon is lost
var doom_pos := Vector2.ZERO
var _doom := -1             ## ticks until the shot in the air clears the wave (-1: it does not, as far as is known)
var _asked := false         ## whether that has been worked out for this shot
var _slow := 0.0            ## seconds of slow motion left
var _before := {}
var _acc := 0.0
var _bot: NovaBot
var _games := 0


func start(at := 0) -> void:
	over = false
	_games += 1
	engine = NovaEngine.new(maxi(0, at), 3, 0, _games)
	_thin()
	pace = 1.0
	_slow = 0.0
	_doom = -1
	engine.event.connect(_on_event)
	_bot = NovaBot.new()
	game_started.emit(engine)


func _thin() -> void:
	if last > 0:
		for i in engine.alive.size():
			engine.alive[i] = 1 if i % 11 == 5 and i / 11 < last else 0


func _on_event(kind: String, _d: Dictionary) -> void:
	match kind:
		"die": _slow = 0.7
		"cleared": _slow = 1.4
		"shot":
			_asked = false
			_doom = -1
		"wave":
			_doom = -1
			_thin()


## Whether the camera should be beside the last invader: its end is near, or has just come.
func closing() -> bool:
	return (_doom >= 0 and _doom < 20) or (engine.phase == N.Phase.CLEARED and _doom >= 0 and _slow > 0.0)


## Plays a copy of the rules ahead to see whether the shot in the air takes the last invader.
func _foresee() -> void:
	_asked = true
	var e := NovaEngine.new(engine.wave, engine.lives, engine.score)
	for v in engine.get_script().get_script_property_list():
		if v["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and v["name"] != "rng":
			var x: Variant = engine.get(v["name"])
			e.set(v["name"], x.duplicate(true) if x is Array or x is Dictionary else x.duplicate() if x is PackedByteArray else x)
	e.rng.seed = engine.rng.seed
	e.rng.state = engine.rng.state
	e.event.connect(func(kind, d):
		if kind == "hit":
			doom_pos = d["pos"])
	for i in 80:
		e.tick()
		if e.phase == N.Phase.CLEARED:
			_doom = i + 1
			return
		if e.shot.is_empty() or e.phase != N.Phase.PLAY:
			return


func _remember() -> void:
	_before = {"cannon": Vector2(engine.cannon_x, 0)}
	if not engine.shot.is_empty():
		_before["shot"] = engine.shot["pos"]
	if not engine.ufo.is_empty():
		_before["ufo"] = Vector2(engine.ufo["x"] + 8.0, N.UFO_Y + 4)
	for i in engine.bombs.size():
		_before["bomb%d" % i] = engine.bombs[i]["pos"]
	for i in engine.alive.size():
		if engine.alive[i] == 1:
			_before[i] = engine.invader_pos(i)


## Where a thing is to be seen at pos: between two ticks of the rules it is drawn on its way.
func seen(what: Variant, pos: Vector2) -> Vector2:
	if not _before.has(what) or pos.distance_to(_before[what]) > 10.0:
		return pos
	return (_before[what] as Vector2).lerp(pos, clampf(_acc / N.TICK, 0.0, 1.0))


func _process(delta: float) -> void:
	if engine == null or over:
		return
	if engine.phase == N.Phase.OVER and engine.phase_t <= 0.0:
		over = true
		high = maxi(high, engine.score)
		game_over.emit()
		if demo:
			get_tree().create_timer(5.0).timeout.connect(func(): start(0))
		return
	if not _asked and not engine.shot.is_empty() and engine.invaders_left() == 1 and engine.phase == N.Phase.PLAY:
		_foresee()
	var want := 1.0
	if _doom >= 0 and _doom < 20 and engine.phase == N.Phase.PLAY:
		want = 0.12
	elif _slow > 0.0:
		_slow -= delta
		want = 0.12 if engine.phase == N.Phase.CLEARED and _doom >= 0 else 0.35
	pace = move_toward(pace, want, delta * (5.0 if want < pace else 1.6))
	_acc = minf(_acc + delta * pace, 0.25)
	while _acc >= N.TICK:
		_acc -= N.TICK
		_remember()
		if _doom >= 0 and engine.phase == N.Phase.PLAY:
			_doom = _doom - 1 if _doom > 0 and not engine.shot.is_empty() else -1       # it went otherwise: back to full speed
		if demo:
			_bot.drive(engine)
		else:
			_steer()
		engine.tick()


func _steer() -> void:
	var ax := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var x := 0.0
	if Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A) or ax < -0.4: x -= 1.0
	if Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D) or ax > 0.4: x += 1.0
	engine.move_x = x
	engine.fire_pressed = Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_Z) \
		or Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)


func _unhandled_input(event: InputEvent) -> void:
	if engine == null:
		return
	if demo:
		if not demo_locked and event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventJoypadButton) \
				and not event.is_action("ui_cancel"):
			demo = false
			start(0)
			get_viewport().set_input_as_handled()
		return
	if over and event.is_action_pressed("ui_accept"):
		start(0)
