class_name FloeGame
extends Node
## Runs Slipfloe: stage after stage (more eggs, faster mites), three otters, fixed 60 Hz ticks. Arrows, W A S D or
## a gamepad walk; space (or the pad's A) pushes the block in front, or shakes the wall. The demo lets the autopilot
## play.

signal stage_started(engine: FloeEngine)
signal game_over()

const E = preload("res://games/slipfloe/engine/floe_engine.gd")
const CLEAR_TIME := 7.0       ## how long a cleared stage is looked at

var engine: FloeEngine
var stage := 0
var demo := false
var demo_locked := false
var over := false
var high := 0
var first := 0               ## "--stage=N": the stage to start with
var last := 0                ## "--last=N": leave only N mites and eggs (captures)
var slow_for := 0.0          ## seconds of slow motion since the last mite is sure to be crushed (0: not yet)
var _acc := 0.0
var _before := {}           ## where all that moves was a tick ago
var _bot: FloeBot
var _seed := 1


func start(seed := -1) -> void:
	_seed = seed if seed >= 0 else randi()
	stage = first
	over = false
	_new_stage(3, 0)


func _new_stage(lives: int, score: int) -> void:
	engine = FloeEngine.new(stage, _seed + stage * 13, lives, score)
	if last > 0:
		_thin(last)
	_bot = FloeBot.new(_seed + stage)
	slow_for = 0.0
	engine.event.connect(func(kind, _d):
		if kind == "cleared":
			engine.phase_t = CLEAR_TIME)
	stage_started.emit(engine)


func _thin(keep: int) -> void:
	while engine.eggs.size() + engine.mites.size() > keep:
		if not engine.eggs.is_empty():
			engine.eggs.erase(engine.eggs.keys()[0])
		else:
			engine.mites.pop_back()


## Whether the last mite is in the way of a sliding block: the moment to look closely.
func _about_to_clear() -> bool:
	if engine.phase != E.Phase.PLAY or engine.mites.size() != 1 or not engine.eggs.is_empty():
		return false
	var m: Vector2 = engine.mites[0]["pos"]
	for s in engine.slides:
		if engine.mites[0]["carried"]:
			return true
		var d := Vector2(s["dir"])
		var o: Vector2 = m - s["pos"]
		if o.dot(d) > 0.0 and o.dot(d) < 2.0 and absf(o.dot(Vector2(-d.y, d.x))) < 0.4:
			return true
	return false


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
	if engine.phase == E.Phase.CLEARED and engine.phase_t <= 0.0:
		stage += 1
		_new_stage(engine.lives, engine.score)
		return
	if engine.phase == E.Phase.PLAY and (slow_for > 0.0 or _about_to_clear()):
		slow_for += delta
		if slow_for < 3.0:
			delta *= lerpf(0.5, 0.10, smoothstep(0.0, 0.3, slow_for))
	_acc = minf(_acc + delta, 0.25)
	while _acc >= E.TICK:
		_acc -= E.TICK
		_remember()
		if demo:
			_bot.drive(engine)
		engine.tick()


func _remember() -> void:
	_before = {"otter": engine.otter["pos"]}
	for s in engine.slides:
		_before["s%d" % s["id"]] = s["pos"]
	for m in engine.mites:
		_before["m%d" % m["id"]] = m["pos"]


## Where a thing is to be seen at pos. In slow motion the rules move on only a few times a second: between two ticks it is drawn on its way.
func seen(what: String, pos: Vector2) -> Vector2:
	if slow_for <= 0.0 or not _before.has(what) or pos.distance_to(_before[what]) > 0.8:
		return pos
	return pos.lerp((_before[what] as Vector2).lerp(pos, clampf(_acc / E.TICK, 0.0, 1.0)), smoothstep(0.0, 0.12, slow_for))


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
	if over:
		if event.is_action_pressed("ui_accept"):
			start()
		return
	if event.is_echo() or not event.is_pressed():
		return
	if (event is InputEventKey and event.physical_keycode == KEY_SPACE) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A):
		if engine.phase == E.Phase.CLEARED:
			if engine.phase_t < CLEAR_TIME - 1.0:
				engine.phase_t = 0.0             # enough of the close-up
			return
		engine.push_pressed = true


func _physics_process(_delta: float) -> void:
	if engine == null or demo or over:
		return
	var ax := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var ay := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	var d := Vector2i.ZERO
	if Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W) or ay < -0.5: d = Vector2i(0, -1)
	elif Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S) or ay > 0.5: d = Vector2i(0, 1)
	elif Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A) or ax < -0.5: d = Vector2i(-1, 0)
	elif Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D) or ax > 0.5: d = Vector2i(1, 0)
	engine.want = d
