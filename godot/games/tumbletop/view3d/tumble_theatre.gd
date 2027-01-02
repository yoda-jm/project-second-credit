class_name TumbleTheatre
extends Node3D
## The little theatre round the pyramid, facing the camera (its own +Z): a backcloth, painted clouds on rods, a gilded sun or moon,
## boards of waves that rock, cast gears that drive it all, and in front two columns of bulbs and a red velvet curtain.

const M := "res://games/tumbletop/art/models/"
const W := "wave"

var work := 0.0                   ## the machine runs faster for a moment when a cube turns
var open := 0.0                   ## the curtain: 0 drawn, 1 open
var joy := 0.0                    ## the bulbs chase when a round is won
var _t := 0.0
var _canvas: ShaderMaterial
var _sun: Node3D
var _moon: Node3D
var _stars: Array[Node3D] = []
var _clouds: Array = []           ## [node, place, speed, phase]
var _waves: Array = []
var _gears: Array = []            ## [node, speed]
var _pleats: Array = []           ## [curtain node, side, index]
var _lamps: Array[StandardMaterial3D] = []


func _ready() -> void:
	rotation.y = PI / 4.0
	_canvas = ShaderMaterial.new()
	_canvas.shader = preload("res://games/tumbletop/shaders/canvas.gdshader")
	_canvas.set_shader_parameter("t_cloth", load(TumblePhoto.T + "burlap_col.jpg"))
	_canvas.set_shader_parameter("t_detail", load(TumblePhoto.T + "detail.jpg"))
	var back := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(46, 30)
	back.mesh = q
	back.material_override = _canvas
	back.position = Vector3(0, -5.0, -9.0)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(back)
	_sun = _place("sun", Vector3(-6.0, -1.9, -7.9), 1.5)
	_moon = _place("moon", Vector3(6.2, -1.6, -7.9), 1.45)
	for p in [Vector3(-7.6, -2.2, -7.4), Vector3(-4.6, -0.9, -7.0), Vector3(3.6, -1.0, -7.2), Vector3(8.9, -3.4, -6.8), Vector3(-9.6, -4.3, -6.6), Vector3(5.4, -4.2, -6.4)]:
		_stars.append(_place("star", p, 1.1))
	for c in [["cloud_0", Vector3(-7.4, -4.4, -6.2), 1.25], ["cloud_1", Vector3(7.2, -3.9, -6.6), 1.35], ["cloud_2", Vector3(-4.4, -2.6, -5.0), 1.1], ["cloud_0", Vector3(8.0, -5.6, -4.2), 1.1],
			["cloud_1", Vector3(-8.3, -6.0, -3.4), 1.1], ["cloud_2", Vector3(4.6, -2.3, -5.4), 1.0]]:
		_clouds.append([_place(c[0], c[1], c[2]), c[1], randf_range(0.25, 0.45), randf() * TAU])
	for i in 7:
		var n := _place(W, Vector3.ZERO, 1.0)
		if i % 2:
			n.scale = Vector3(-1, 1, 1)
		_waves.append([n, Vector3(0.5 * (i % 3), -7.35 - 0.06 * i, -4.6 + 1.45 * i), i])
	# the machine: big wheels half seen among the clouds
	for g in [["gear_2", Vector3(-7.6, -6.4, -1.9), 1.25, 1.0], ["gear_0", Vector3(-5.55, -7.05, -1.75), 1.1, -1.72], ["gear_1", Vector3(-8.2, -4.05, -1.75), 1.0, -2.5],
			["gear_2", Vector3(7.9, -6.6, -1.1), 1.2, -1.0], ["gear_0", Vector3(6.1, -5.3, -1.25), 1.0, 1.7], ["gear_1", Vector3(7.6, -4.25, -1.1), 1.05, 2.6]]:
		var n := _place(g[0], g[1], g[2])
		n.rotation.x = PI / 2.0
		_gears.append([n, g[3]])
	for s in [-1.0, 1.0]:
		_place("post", Vector3(s * 6.35, 2.6, 5.4), 0.8)
		for i in 14:
			var b := _place("bulb", Vector3(s * 6.35, 2.15 - 0.6 * i, 5.4 + 0.30), 1.5)
			b.rotation.x = PI / 2.0
			_lamp(b, i % 3)
		for k in 3:
			_pleats.append([_place("curtain", Vector3.ZERO, 1.0), s, k])
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if m.get_aabb().size.y > 5.0 and m.name.begins_with(W):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	step(0.0)


func _place(model: String, at: Vector3, size: float) -> Node3D:
	var n := (load(M + model + ".glb") as PackedScene).instantiate() as Node3D
	TumblePhoto.dress(n, model)
	n.position = at
	n.scale = Vector3.ONE * size
	add_child(n)
	return n


## A bulb takes one of three circuits.
func _lamp(b: Node3D, k: int) -> void:
	while _lamps.size() <= k:
		_lamps.append(TumblePhoto.glow("bulb_%d" % _lamps.size(), Color(1.0, 0.55, 0.2)))
	for m: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			if m.mesh.surface_get_material(i).resource_name.contains("glow"):
				m.set_surface_override_material(i, _lamps[k])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func paint(th: Dictionary, night: bool) -> void:
	for k in ["high", "low", "ray", "hill"]:
		_canvas.set_shader_parameter(k, th[k])
	_sun.visible = not night
	_moon.visible = night
	for s in _stars:
		s.visible = night
	_canvas.set_shader_parameter("sun", Vector2(6.6, 3.4) if night else Vector2(-6.4, 3.2))
	TumblePhoto.paint("wave_paint", "", th["wave"])
	for i in 3:
		TumblePhoto.paint("cloud_paint", "cloud_%d" % i, th["cloud_low"])
		TumblePhoto.paint("cloud_light", "cloud_%d" % i, th["cloud"])


func step(delta: float) -> void:
	_t += delta
	work = move_toward(work, 0.0, delta * 1.4)
	_canvas.set_shader_parameter("turn", 0.0)
	_sun.rotation.z = sin(_t * 0.5) * 0.12
	_moon.rotation.z = sin(_t * 0.45) * 0.10
	for i in _stars.size():
		_stars[i].rotation.y = sin(_t * 0.8 + i * 1.7) * 0.7
	for c in _clouds:
		(c[0] as Node3D).position = (c[1] as Vector3) + Vector3(sin(_t * c[2] + c[3]) * 0.45, sin(_t * c[2] * 1.7 + c[3]) * 0.07, 0)
	for w in _waves:
		var i: int = w[2]
		var a := _t * 0.9 + i * 1.1
		(w[0] as Node3D).position = (w[1] as Vector3) + Vector3(cos(a) * 0.35 * (1.0 if i % 2 else -1.0), sin(a) * 0.11, 0)
	for g in _gears:
		(g[0] as Node3D).rotate_object_local(Vector3.UP, g[1] * delta * (0.28 + 2.6 * work))
	for p in _pleats:
		var k := smoothstep(0.0, 1.0, open)
		var wide := lerpf(2.45, 0.5, k)                    # each length of cloth, squeezed as it is drawn aside
		var n: Node3D = p[0]
		n.scale = Vector3(wide / 4.0, 1.0, lerpf(0.9, 1.25, k))
		var edge := lerpf(0.02, 6.35, k)
		n.position = Vector3(edge + p[2] * wide if p[1] > 0.0 else -edge - (p[2] + 1) * wide, 3.4, 6.2 + sin(_t * 1.3 + p[2]) * 0.02)
	for i in _lamps.size():
		var chase := pow(0.5 + 0.5 * cos(_t * 9.0 - i * TAU / 3.0), 3.0)
		_lamps[i].emission_energy_multiplier = lerpf(0.9 + 0.15 * sin(_t * 2.0 + i * 2.1), 0.3 + 4.2 * chase, joy)
