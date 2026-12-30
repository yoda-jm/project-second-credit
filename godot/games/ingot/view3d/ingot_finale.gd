class_name IngotFinale
extends Node3D
## The end of an Ingot Run level: up the brass ladder, out through the roof into the evening, a few steps, and a bar of the
## gold held up to the light, close by and slowly, with the town behind.

const LONG := 8.5           ## seconds from the last rung to the next level
const CLIMB := 1.7
const WALK := 0.75
const ROOF := 1.5           ## the height of the roof

var t := -1.0
var at := Vector3.ZERO      ## where the ladder comes out
var side := 1.0             ## which way it goes from there
var _bar: Node3D
var _sk: Skeleton3D
var _hand := 0
var _key: DirectionalLight3D
var _env: Environment
var _was: Array
var _glow: OmniLight3D
var _eye := Vector3.ZERO
var _aim := Vector3.ZERO
var _fov := 34.0
var _lights: Array[Light3D] = []


func begin(runner: Dictionary, camera: Camera3D, lv: IngotLevel, key: DirectionalLight3D, env: Environment) -> void:
	t = 0.0
	var n: Node3D = runner["node"]
	at = Vector3(roundf(n.position.x), 0.0, n.position.z)
	side = 1.0 if at.x < lv.w * 0.5 else -1.0
	_key = key
	_env = env
	_was = [env.ambient_light_sky_contribution, env.ambient_light_color, env.ambient_light_energy]
	_glow = runner["glow"]
	_eye = camera.position
	_fov = camera.fov
	_aim = camera.position - camera.basis.z * 30.0
	_sk = n.find_children("*", "Skeleton3D", true, false)[0]
	_hand = maxi(_sk.find_bone("hand.R"), _sk.find_bone("hand_R"))
	_bar = IngotPhoto.model("ingot")
	_bar.visible = false
	add_child(_bar)
	var lens := CameraAttributesPractical.new()       # the town goes soft behind
	lens.dof_blur_far_enabled = not Look.compat()
	lens.dof_blur_far_distance = 60.0
	lens.dof_blur_far_transition = 3.0
	lens.dof_blur_amount = 0.07
	camera.attributes = lens
	_light(Vector3(at.x + side * 3.4, 2.75, 1.7), Color(1.0, 0.74, 0.48), 5.5, 6.0)      # a street lamp ahead: one warm side, one in the shade
	_light(Vector3(at.x - side * 0.4, 3.9, -1.5), Color(0.62, 0.74, 1.0), 2.0, 5.0)      # the last of the day behind


func _light(p: Vector3, c: Color, e: float, r: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = c
	l.light_energy = 0.0
	l.omni_range = r
	l.light_size = 0.2
	l.light_specular = 0.09
	l.shadow_enabled = _lights.size() < 2
	l.set_meta("full", e)
	add_child(l)
	_lights.append(l)


## Moves the runner and the camera; returns the animation to play.
func step(delta: float, runner: Dictionary, camera: Camera3D) -> String:
	t += delta
	var n: Node3D = runner["node"]
	var act := "climb"
	var up := clampf(t / CLIMB, 0.0, 1.0)
	n.position = Vector3(at.x, lerpf(-0.5, ROOF, up), at.z)
	var yaw := 0.0
	if t > CLIMB:
		var w := clampf((t - CLIMB) / WALK, 0.0, 1.0)
		n.position.x = at.x + side * 1.35 * w
		act = "run" if w < 1.0 else "show"
		yaw = side * PI * 0.5 if w < 1.0 else side * -0.30
	n.rotation.y = lerp_angle(n.rotation.y, yaw, minf(1.0, delta * 9.0))
	_bar.visible = t > CLIMB + WALK * 0.6
	if _bar.visible:         # in the fist, its stamped face to the viewer, tipping to and fro in the light
		var fist := _sk.global_transform * (_sk.get_bone_global_pose(_hand) * Vector3(0, 0.085, 0.01))
		var long := Vector3(-side * 0.86, 0.50 + 0.08 * sin(t * 1.3), 0.10).normalized()
		var face := Vector3(0.0, 0.55 + 0.22 * sin(t * 0.9), 1.0)
		face = (face - long * face.dot(long)).normalized()
		_bar.global_transform = Transform3D(Basis(long if long.x > 0.0 else -long, face, (long if long.x > 0.0 else -long).cross(face)).scaled(Vector3.ONE * 0.46), fist - face * 0.012 + long * 0.03)
	for l in _lights:
		l.light_energy = l.get_meta("full") * smoothstep(0.5, 2.2, t)
	_key.light_energy = lerpf(0.34, 0.04, smoothstep(0.4, 2.0, t))
	_glow.light_energy = lerpf(5.0, 0.0, smoothstep(0.4, 1.8, t))
	var dusk := smoothstep(0.4, 2.0, t)          # out there the shade is blue
	_env.ambient_light_sky_contribution = lerpf(_was[0], 0.25, dusk)
	_env.ambient_light_color = (_was[1] as Color).lerp(Color(0.34, 0.47, 0.80), dusk)
	_env.ambient_light_energy = lerpf(_was[2], 0.62, dusk)
	# one long move: down from the whole house to the hatch, round to the face, then a slow drift in
	var a := smoothstep(0.0, 2.5, t)
	var b := smoothstep(2.0, LONG, t)
	var hero := Vector3(at.x + side * 1.35, ROOF, at.z)
	var eye := hero + Vector3(-side * lerpf(1.7, 0.75, b), lerpf(1.05, 0.78, b), lerpf(3.4, 1.95, b))
	var aim := hero + Vector3(side * 0.10, lerpf(0.66, 0.84, b), 0.0)
	camera.position = _eye.lerp(eye, a)
	camera.fov = lerpf(_fov, 30.0, a)
	(camera.attributes as CameraAttributesPractical).dof_blur_far_distance = lerpf(60.0, camera.position.distance_to(hero) + 1.0, a)
	camera.look_at(_aim.lerp(aim, a), Vector3.UP)
	return act
