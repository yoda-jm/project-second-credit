class_name InkGame
extends Node
## Runs Inkstorm: stage after stage (a new land each time, the storm faster, two storms from stage 3), three lives,
## fixed 60 Hz ticks. Arrows, W A S D or a gamepad move along the edge; hold space (or the pad's A) and step off the
## edge to start a line (shift or X instead: a slow line, for double points). Once a line has started the arrows alone
## carry it on. The demo lets the autopilot play.

signal stage_started(engine: InkEngine)
signal game_over()

const E = preload("res://games/inkstorm/engine/ink_engine.gd")

const E_SHOWN := 3.5 - InkView3D.FINALE      ## the engine counts down from 3.5; the finished city is looked at for longer

var engine: InkEngine
var nearly := false         ## "--last": the first stage starts with most of the map claimed (captures of the ending)
var _enough := false        ## a key was pressed: on to the next stage
var stage := 0
var demo := false
var demo_locked := false
var over := false
var high := 0
var _acc := 0.0
var _bot: InkBot
var _seed := 1
var pen := false            ## the pen is held down: a step off the edge starts a line


func start(seed := -1) -> void:
	_seed = seed if seed >= 0 else randi()
	stage = 0
	over = false
	_new_stage(3, 0)


func _new_stage(lives: int, score: int) -> void:
	_enough = false
	engine = InkEngine.new(stage, _seed + stage * 31, lives, score)
	if nearly:
		nearly = false
		_claim_most()
	_bot = InkBot.new(_seed + stage)
	stage_started.emit(engine)


func _claim_most() -> void:
	for y in E.H:
		for x in range(40, E.W):
			engine.grid[y * E.W + x] = E.CLAIMED
			engine.claim_time[y * E.W + x] = -10.0
	engine._count()
	for i in engine.storms.size():
		engine.storms[i]["pos"] = Vector2(14 + i * 10, E.H * 0.35)
	engine.pos = engine._nearest_edge(Vector2i(40, E.H * 3 / 4))
	engine._reset_sparks()


func _process(delta: float) -> void:
	if engine == null or over:
		return
	if engine.phase == E.Phase.OVER:
		over = true
		high = maxi(high, engine.score)
		game_over.emit()
		if demo:
			get_tree().create_timer(5.0).timeout.connect(func(): start(_seed + 1))
		return
	if engine.phase == E.Phase.CLEARED and engine.phase_t <= (E_SHOWN if not _enough else 0.0):
		stage += 1
		_new_stage(engine.lives, engine.score)
		return
	_acc = minf(_acc + delta, 0.25)
	while _acc >= E.TICK:
		_acc -= E.TICK
		if demo:
			_bot.drive(engine)
		else:
			_steer()
		engine.tick()


func _steer() -> void:
	var ax := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var ay := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	var d := Vector2i.ZERO
	if Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W) or ay < -0.5: d = Vector2i(0, -1)
	elif Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S) or ay > 0.5: d = Vector2i(0, 1)
	elif Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A) or ax < -0.5: d = Vector2i(-1, 0)
	elif Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D) or ax > 0.5: d = Vector2i(1, 0)
	engine.want = d
	# the pen is down while space (or the pad's A) is held, or shift (or X) for a slow line: along the edge without it
	# the marker only moves, so a slip never starts a line; once a line has started it goes on without holding anything
	var slow := Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_X)
	pen = slow or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	var down := pen or engine.drawing()
	engine.draw_slow = down and slow
	engine.draw_fast = down and not slow


func _unhandled_input(event: InputEvent) -> void:
	if engine == null:
		return
	if demo:
		if not demo_locked and event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventJoypadButton) \
				and not event.is_action("ui_cancel"):
			demo = false
			start()
			get_viewport().set_input_as_handled()
		return
	if engine.phase == E.Phase.CLEARED and engine.phase_t < 2.5 and event.is_action_pressed("ui_accept"):
		_enough = true
	if over and event.is_action_pressed("ui_accept"):
		start()
		return

