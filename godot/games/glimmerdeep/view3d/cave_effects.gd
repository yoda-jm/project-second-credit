class_name CaveEffects
extends Node3D
## Particles and light flashes driven by the engine's events (dig dust, gem sparkles, explosions, landings).
## Emitters are pooled one-shot CPUParticles3D, which work the same with every renderer.

const E = preload("res://games/glimmerdeep/engine/cave_elements.gd")

var _pool: Array[CPUParticles3D] = []
var _next := 0
var _stones: Array[CPUParticles3D] = []
var _next_stone := 0
var soil := Color(0.5, 0.33, 0.2)      ## the colour of this cave's earth
var _flashes: Array[OmniLight3D] = []
var _next_flash := 0


func _ready() -> void:
	for i in 48:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 0.9
		p.local_coords = false
		var q := QuadMesh.new()
		q.size = Vector2(0.23, 0.23)   # x size (median 1.6): the median burst keeps its 0.2 m sprites, a little more at birth
		p.mesh = q
		add_child(p)
		_pool.append(p)
	var small := StandardMaterial3D.new()
	small.vertex_color_use_as_albedo = true
	small.albedo_texture = GlimmerPhoto.tex("grit_col.jpg")
	small.albedo_color = Color(1.5, 1.5, 1.5)
	small.roughness = 1.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(0.7, 1))
	shrink.add_point(Vector2(1, 0))
	for i in 16:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 0.92
		p.local_coords = false
		p.mesh = CaveView3D._mesh_from_scene(CaveView3D.MODELS + "pebble_%d.glb" % (i % CaveView3D.PEBBLES))
		p.material_override = small
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.3
		p.direction = Vector3(0, 0.6, 0.8)
		p.spread = 75.0
		p.gravity = Vector3(0, -9, 0)
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.particle_flag_rotate_y = true
		p.scale_amount_curve = shrink
		add_child(p)
		_stones.append(p)
	for i in 6:
		var l := OmniLight3D.new()
		l.light_energy = 0.0
		l.omni_range = 5.0
		add_child(l)
		_flashes.append(l)


func burst(pos: Vector3, color: Color, amount: int, speed: float, life: float, size: float, glow: float,
		gravity: float = -9.0, kind: String = "") -> void:
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.position = pos
	p.amount = amount
	p.lifetime = life
	p.direction = Vector3(0, 1, 0.4)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	p.material_override = Fx.material(kind if kind != "" else ("glow" if glow > 0.0 else "soft"), color)
	p.scale_amount_curve = Fx.size_curve(kind == "smoke")
	p.restart()
	p.emitting = true


## Clods of earth or chips of stone, thrown and falling: real little stones, not pictures of dust.
func clods(pos: Vector3, tone: Color, amount: int, speed: float, life: float, size: float) -> void:
	var p := _stones[_next_stone]
	_next_stone = (_next_stone + 1) % _stones.size()
	p.position = pos
	p.amount = amount
	p.lifetime = life
	p.initial_velocity_min = speed * 0.25
	p.initial_velocity_max = speed
	p.scale_amount_min = size * 0.3
	p.scale_amount_max = size
	p.color = tone
	p.restart()
	p.emitting = true


func flash(pos: Vector3, color: Color, energy: float) -> void:
	var l := _flashes[_next_flash]
	_next_flash = (_next_flash + 1) % _flashes.size()
	l.position = pos + Vector3(0, 0, 1.0)
	l.light_color = color
	l.light_energy = energy


func _process(delta: float) -> void:
	for l in _flashes:
		l.light_energy = maxf(0.0, l.light_energy - delta * 10.0)


func on_event(ev: Array, engine: CaveEngine) -> void:
	var pos := Vector3(ev[2], -ev[3], 0.3) if ev.size() >= 4 and ev[2] is int else Vector3.ZERO
	match ev[0]:
		"eat":
			var el: int = ev[1]
			if el == E.DIAMOND or el == E.FLYING_DIAMOND:
				burst(pos, Color(0.6, 0.95, 1.0), 16, 2.4, 0.5, 0.35, 2.5, -3.0, "glow")
				flash(pos, Color(0.5, 0.9, 1.0), 2.0)
			elif (E.FLAGS[el] & E.P_DIRT) != 0:
				clods(pos, soil, 22, 2.6, 0.65, 0.13)
				burst(pos, Color(soil * 0.55, 0.16), 6, 0.7, 0.9, 2.6, 0.0, -0.4, "smoke")
		"effect":
			if not ev[4]:
				return
			var el: int = ev[1]
			if el == E.STONE or el == E.STONE_F or el == E.MEGA_STONE:
				clods(pos + Vector3(0, -0.45, 0), soil * 0.9, 9, 1.8, 0.5, 0.08)
				burst(pos + Vector3(0, -0.45, 0), Color(soil * 0.6, 0.16), 5, 0.9, 0.9, 2.2, 0.0, -0.3, "smoke")
			elif el == E.DIAMOND or el == E.DIAMOND_F:
				burst(pos, Color(0.6, 0.95, 1.0), 4, 1.2, 0.35, 0.3, 2.0, -2.0)
		"explosion":
			if (E.FLAGS[ev[1]] & E.P_PLAYER) != 0:
				flash(pos, Color(1.0, 0.35, 0.12), 14.0)
			clods(pos, soil * 0.6, 60, 7.5, 1.1, 0.2)
			burst(pos, Color(1.0, 0.7, 0.3), 36, 7.0, 0.7, 0.3, 3.0, -6.0, "glow")
			burst(pos, Color(0.13, 0.115, 0.1, 0.4), 16, 1.5, 2.0, 5.0, 0.0, 0.7, "smoke")
			flash(pos, Color(1.0, 0.6, 0.25), 10.0)
		"sound":
			if ev[1] == "crack" and engine.gate_open:
				for y in engine.h:
					for x in engine.w:
						var e := engine.map[y * engine.w + x]
						if e == E.OUTBOX or e == E.PRE_OUTBOX:
							flash(Vector3(x, -y, 0.3), Color(1.0, 0.85, 0.6), 8.0)
