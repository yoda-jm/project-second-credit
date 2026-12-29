class_name NightView3D
extends Node3D
## Nightbite as a neon sign on a brick wall at night. The maze's walls are real tubes, bent round their outline by view3d/neon.gd
## over a painted steel sheet; the pellets are small bulbs that go out when eaten, the power orbs marquee globes; the hero is a
## blown glass ball in two halves, the spirits glass bells with a light inside. Seen from the street, a little from below.
## Cell (x, y) is centred at world (x + 0.5, 0, y + 0.5): the wall lies in x and z, y comes out of it.

const E = preload("res://games/nightbite/engine/night_engine.gd")
const M := "res://games/nightbite/art/models/"
## linear light of the gas, the ground paint, the paint under the walls
const NEON := {
	"violet": [Vector3(0.50, 0.10, 1.0), Vector3(0.030, 0.026, 0.055), Vector3(0.075, 0.035, 0.14)],
	"cyan": [Vector3(0.03, 0.46, 0.78), Vector3(0.022, 0.036, 0.050), Vector3(0.015, 0.080, 0.115)],
	"pink": [Vector3(1.0, 0.07, 0.30), Vector3(0.050, 0.026, 0.034), Vector3(0.150, 0.025, 0.055)],
	"green": [Vector3(0.05, 0.62, 0.17), Vector3(0.022, 0.044, 0.032), Vector3(0.018, 0.095, 0.045)],
}
const SPIRITS: Array[Vector3] = [Vector3(1.0, 0.035, 0.02), Vector3(1.0, 0.16, 0.42), Vector3(0.05, 0.75, 1.0), Vector3(1.0, 0.38, 0.03)]
const SCARED := Vector3(0.02, 0.06, 1.0)
const AMBER := Vector3(1.0, 0.45, 0.08)
const MARGIN := 0.75
const FINALE := 7.0        ## NightEngine.CLEARED_TIME

@export var game: NightGame

var camera: Camera3D
var _lens: CameraAttributesPractical
var _env: Environment
var _was := []
var _board: Node3D
var _fx: NightEffects
var _shared: Array[ShaderMaterial] = []    ## all that see the light of the sign
var _tubes: Array[ShaderMaterial] = []
var _pellets := {}   ## cell -> index in the multimeshes
var _bulbs: MultiMesh
var _dying: Array[Array] = []              ## bulbs cooling down: [index, lit]
var _map: Image      ## which cells hold a lit bulb
var _map_tex: ImageTexture
var _powers := {}    ## cell -> node
var _hero: Node3D
var _jaws: Array[Node3D] = []
var _hero_mats: Array[ShaderMaterial] = []
var _spirits: Array[Dictionary] = []
var _bonus: Node3D
var _bonus_mats: Array[ShaderMaterial] = []
var _neon_lights: Array[OmniLight3D] = []
var _neon := Vector3.ONE
var _age := 0.0       ## of the stage
var _sag := 0.0       ## the current dips when a globe goes
var _bite := 0.0
var _time := 0.0
var _shake := 0.0


func _ready() -> void:
	_env = Photo.environment(NightPhoto.T + "street.hdr", 0.3, 0.4 if Look.compat() else 0.07)
	_env.sky_rotation = Vector3(-PI * 0.5, 0, 0)
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color.BLACK
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.22
	_env.adjustment_contrast = 1.12
	_env.glow_enabled = true
	_env.glow_intensity = 0.45
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.0
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for k in 7:
		_env.set_glow_level(k, [0.0, 0.3, 0.6, 0.8, 0.8, 0.6, 0.4][k])
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	var street := SpotLight3D.new()              # the night sky over the street
	street.position = Vector3(-16, 22, -20)
	street.light_color = Color(0.62, 0.74, 1.0)
	street.light_energy = 2.0 if Look.compat() else 0.7
	street.spot_range = 70.0
	street.spot_angle = 40.0
	street.spot_attenuation = 0.8
	street.light_size = 0.4
	street.shadow_enabled = true
	street.shadow_blur = 1.4
	if Look.compat():
		street.shadow_bias = 0.4
		street.shadow_normal_bias = 3.0
	add_child(street)
	street.look_at(Vector3(9, 0, 9), Vector3(0, 0, -1))
	camera = Camera3D.new()
	camera.fov = 30
	camera.current = true
	add_child(camera)
	_lens = CameraAttributesPractical.new()
	camera.attributes = _lens
	_lens.dof_blur_amount = 0.07
	var film := ColorRect.new()
	film.set_anchors_preset(Control.PRESET_FULL_RECT)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film.material = ShaderMaterial.new()
	(film.material as ShaderMaterial).shader = load(NightPhoto.SH + "film.gdshader")
	var under := CanvasLayer.new()
	under.layer = -1
	under.add_child(film)
	add_child(under)
	_fx = NightEffects.new()
	add_child(_fx)
	_was = Photo.smooth_view(get_viewport())
	game.stage_started.connect(_on_stage)
	if game.engine:
		_on_stage(game.engine)


func _exit_tree() -> void:
	Photo.restore_view(get_viewport(), _was)


func _scene(name: String, mask := "") -> Node3D:
	var n: Node3D = (load(M + name + ".glb") as PackedScene).instantiate()
	NightPhoto.dress(n, mask)
	return n


## The shader materials of a model; from now on they see the sign's light.
func _join(n: Node) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var s := m.get_surface_override_material(i) as ShaderMaterial
			if s and s.shader.resource_path.begins_with(NightPhoto.SH):
				out.append(s)
				_shared.append(s)
	return out


func _surface(name: String, neon: NightNeon) -> ShaderMaterial:
	var m := NightPhoto.shader(name)
	_shared.append(m)
	return m


func _mesh(mesh: Mesh, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	_board.add_child(mi)
	return mi


func _many(model: String, mask: String, spots: Array[Transform3D]) -> void:
	var n := _scene(model, mask)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var src := mi as MeshInstance3D
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = src.mesh.duplicate()
		for i in src.mesh.get_surface_count():
			(mm.mesh as ArrayMesh).surface_set_material(i, src.get_surface_override_material(i))
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, spots[i])
		var out := MultiMeshInstance3D.new()
		out.multimesh = mm
		_board.add_child(out)
	n.free()


func _on_stage(e: NightEngine) -> void:
	if _board:
		_board.queue_free()
	_board = Node3D.new()
	add_child(_board)
	_pellets.clear()
	_powers.clear()
	_spirits.clear()
	_shared.clear()
	_tubes.clear()
	_dying.clear()
	_hero_mats.clear()
	_neon_lights.clear()
	_bonus = null
	_age = 0.0
	e.event.connect(_on_event)
	var m := e.maze
	# the mazes come round again in other gases
	var look: Array = NEON[["pink", "green"][e.stage % 2]] if e.stage % 4 > 1 else NEON.get(m.color, NEON["violet"])
	_neon = look[0]
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 7 + e.stage
	var neon := NightNeon.new()
	neon.trace(m)
	var tube := _surface("tube", neon)
	_tubes.append(tube)
	_mesh(neon.mesh(rnd), tube)
	neon.shine(m)
	var size := Vector2(m.w, m.h)
	# the sheet, a tray with its edge turned back, on the wall
	var box := BoxMesh.new()
	box.size = Vector3(m.w + MARGIN * 2.0, 0.5, m.h + MARGIN * 2.0)
	var sheet := _surface("sheet", neon)
	sheet.set_shader_parameter("board", size)
	sheet.set_shader_parameter("margin", MARGIN)
	sheet.set_shader_parameter("paint", look[1])
	sheet.set_shader_parameter("fill", look[2])
	sheet.set_shader_parameter("t_sdf", ImageTexture.create_from_image(neon.sdf))
	_mesh(box, sheet, Vector3(size.x * 0.5, -0.25, size.y * 0.5))
	var plane := PlaneMesh.new()
	plane.size = Vector2(90, 60)
	var bricks := _surface("bricks", neon)
	bricks.set_shader_parameter("board", size)
	bricks.set_shader_parameter("margin", MARGIN)
	_mesh(plane, bricks, Vector3(size.x * 0.5, NightWall.BACK, size.y * 0.5))
	NightWall.build(_board, size)
	# what holds the tubes, where they go through, what covers the ways out
	_many("clip", "clip", neon.clips)
	var holes: Array[Transform3D] = []
	for p in neon.ends:
		holes.append(Transform3D(Basis(), p))
	_many("bushing", "bushing", holes)
	var hoods: Array[Transform3D] = []
	for y in m.h:
		if not m.wall(Vector2i(0, y)):
			hoods.append(Transform3D(Basis(), Vector3(-0.72, 0, y + 0.5)))
			hoods.append(Transform3D(Basis(Vector3.UP, PI), Vector3(m.w + 0.72, 0, y + 0.5)))
	_many("hood", "hood", hoods)
	var bolts: Array[Transform3D] = []
	for k in 8:
		for s in [-1.0, 1.0]:
			var u := lerpf(-0.42, m.w + 0.42, k / 7.0)
			bolts.append(Transform3D(Basis(Vector3.UP, rnd.randf() * TAU), Vector3(u, 0, m.h * 0.5 + s * (m.h * 0.5 + 0.42))))
			if k > 0 and k < 7:
				bolts.append(Transform3D(Basis(Vector3.UP, rnd.randf() * TAU), Vector3(m.w * 0.5 + s * (m.w * 0.5 + 0.42), 0, u)))
	_many("bolt", "bolt", bolts)
	# the gate: a thin tube of its own, warm white
	var row := {}
	for c in m.gate:
		var r: Array = row.get(c.y, [c.x, c.x])
		row[c.y] = [mini(r[0], c.x), maxi(r[1], c.x)]
	var runs: Array = []
	for c in m.gate:
		if not m.gate.has(c + Vector2i(-1, 0)):
			var x1: int = c.x
			while m.gate.has(Vector2i(x1 + 1, c.y)):
				x1 += 1
			runs.append([c.x, x1, c.y])
	for r in runs:
		var g := _surface("tube", neon)
		g.set_meta("own", Vector3(1.0, 0.62, 0.42))
		_tubes.append(g)
		_mesh(neon.bar(Vector3(r[0] - 0.05, NightNeon.HIGH, r[2] + 0.5), Vector3(r[1] + 1.05, NightNeon.HIGH, r[2] + 0.5), 0.9), g)
	# the bulbs
	_map = Image.create(m.w, m.h, false, Image.FORMAT_R8)
	var spots: Array[Transform3D] = []
	for c in e.pellets:
		_pellets[c] = spots.size()
		_map.set_pixelv(c, Color(0.4, 0, 0))
		spots.append(Transform3D(Basis(Vector3.UP, rnd.randf() * TAU) * Basis(Vector3.RIGHT, rnd.randf_range(-0.12, 0.12)), Vector3(c.x + 0.5, 0, c.y + 0.5)))
	var pel := _scene("pellet", "pellet")
	for mi in pel.find_children("*", "MeshInstance3D", true, false):
		var src := mi as MeshInstance3D
		var glass: bool = src.name == "bulb"
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = glass
		mm.mesh = src.mesh
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, spots[i])
			if glass:
				mm.set_instance_custom_data(i, Color(rnd.randf_range(0.72, 1.15), 0, 0))
		var out := MultiMeshInstance3D.new()
		out.multimesh = mm
		if glass:
			_bulbs = mm
			out.material_override = _surface("bulb", neon)
			src.set_surface_override_material(0, null)      # or the server looks for it after pel is freed
			out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			out.material_override = src.get_surface_override_material(0)
		_board.add_child(out)
	pel.free()
	for c in e.powers:
		var p := _scene("power", "power")
		p.position = Vector3(c.x + 0.5, 0, c.y + 0.5)
		_board.add_child(p)
		_powers[c] = {"node": p, "mat": _join(p)[0], "lit": 1.0, "gone": false}
		_map.set_pixelv(c, Color(1.0, 0, 0))
	_map_tex = ImageTexture.create_from_image(_map)
	_hero = _scene("hero")
	_board.add_child(_hero)
	_jaws = [_hero.find_child("jaw_l", true, false), _hero.find_child("jaw_r", true, false)]
	_hero_mats = _join(_hero)
	for s in e.spirits:
		var n := _scene("spook")
		_board.add_child(n)
		var mats := _join(n)
		for k in mats:
			k.set_shader_parameter("skirt", 1.0)
			k.set_shader_parameter("seed", s["id"] * 1.7)
		var pupils: Array[Node3D] = [n.find_child("pupil_l", true, false), n.find_child("pupil_r", true, false)]
		_spirits.append({"node": n, "mats": mats, "col": SPIRITS[s["id"]], "body": n.find_child("body", true, false), "pupils": pupils,
			"rest": [pupils[0].position, pupils[1].position], "look": Vector3.ZERO})
	# the neon on what is scanned: real lights at the sheet's sides
	for q in [Vector3(-0.08, 2.6, 0.25), Vector3(-0.08, 2.6, 0.75), Vector3(1.08, 2.6, 0.25), Vector3(1.08, 2.6, 0.75)]:
		var l := OmniLight3D.new()
		l.light_color = Color(_neon.x, _neon.y, _neon.z).lightened(0.1).linear_to_srgb()
		l.omni_range = 13.0
		l.omni_attenuation = 1.2
		l.light_specular = 1.6
		l.position = Vector3(size.x * q.x, q.y, size.y * q.z)
		_board.add_child(l)
		_neon_lights.append(l)
	var light := ImageTexture.create_from_image(neon.light)
	for s in _shared:
		s.set_shader_parameter("t_light", light)
		s.set_shader_parameter("l_org", neon.origin)
		s.set_shader_parameter("l_size", float(NightNeon.AREA))
		s.set_shader_parameter("t_bulbs", _map_tex)
		s.set_shader_parameter("neon", s.get_meta("own", _neon))
	_place_camera(e, 0.0)


func _on_event(kind: String, d: Dictionary) -> void:
	var e := game.engine
	match kind:
		"pellet":
			var c: Vector2i = d["cell"]
			if _pellets.has(c):
				_dying.append([_pellets[c], 1.0])
				_pellets.erase(c)
				_put_out(c)
		"power":
			var c: Vector2i = d["cell"]
			if _powers.has(c):
				_powers[c]["gone"] = true
				_put_out(c)
			_sag = 1.0
			_shake = 0.2
		"eat_spirit":
			_fx.burst_at(Vector3(d["pos"].x, 0.5, d["pos"].y), Color(0.45, 0.65, 1.0))
			_shake = 0.25
		"bonus_show":
			_bonus = _scene("fruit_%d" % d["kind"])
			_bonus.position = Vector3(e.maze.bonus.x + 0.5, 0.12, e.maze.bonus.y + 0.5)
			_board.add_child(_bonus)
			_bonus_mats = _join(_bonus)
			for s in _bonus_mats:
				s.set_shader_parameter("t_light", _shared[0].get_shader_parameter("t_light"))
				s.set_shader_parameter("l_org", _shared[0].get_shader_parameter("l_org"))
				s.set_shader_parameter("t_bulbs", _map_tex)
				s.set_shader_parameter("neon", _neon)
		"bonus_eat":
			_fx.burst_at(Vector3(e.maze.bonus.x + 0.5, 0.4, e.maze.bonus.y + 0.5), Color(1.0, 0.8, 0.5))
			_no_bonus()
		"died":
			_sag = 1.0
			_shake = 0.5


func _no_bonus() -> void:
	if _bonus:
		for s in _bonus_mats:
			_shared.erase(s)
		_bonus.queue_free()
		_bonus = null


func _put_out(c: Vector2i) -> void:
	_map.set_pixelv(c, Color.BLACK)
	_map_tex.update(_map)


func _process(delta: float) -> void:
	_time += delta
	var e := game.engine
	if e == null or _hero == null:
		return
	_age += delta
	var clear := e.phase == E.Phase.CLEARED
	var done := FINALE - e.phase_t if clear else 0.0
	var slow := delta * (0.3 if clear and done > 0.9 else 1.0)
	_sag = maxf(0.0, _sag - delta * 1.6)
	var lit := clampf(_age / 1.9, 0.0, 1.0)
	var on := lit * lit * (1.0 - 0.55 * _sag * (0.6 + 0.4 * sin(_time * 70.0)))
	for t in _tubes:
		t.set_shader_parameter("lit", lit)
		t.set_shader_parameter("gain", on / maxf(lit * lit, 0.01))
	for l in _neon_lights:
		l.light_energy = on * (5.0 if Look.compat() else 2.4)
	# bulbs cooling down
	for b in _dying:
		b[1] = maxf(0.0, b[1] - delta * 5.0)
		_bulbs.set_instance_custom_data(b[0], Color(b[1] * b[1], 0, 0))
	_dying = _dying.filter(func(b): return b[1] > 0.0)
	for c in _powers:
		var p: Dictionary = _powers[c]
		p["lit"] = maxf(0.0, p["lit"] - delta * 3.0) if p["gone"] else 0.75 + 0.35 * sin(_time * 6.0)
		p["mat"].set_shader_parameter("lit", p["lit"])
	# the hero: two halves of glass on a hinge
	var hp: Vector2 = e.hero["pos"]
	_hero.position = Vector3(hp.x, 0.46, hp.y)
	var hd: Vector2i = e.hero["dir"]
	_hero.rotation.y = lerp_angle(_hero.rotation.y, atan2(float(hd.x), float(hd.y)), minf(1.0, delta * 20.0))
	var glow := 1.0
	var open := 0.12
	if e.phase == E.Phase.DYING:
		var k := clampf((2.0 - e.phase_t) / 1.3, 0.0, 1.0)
		open = lerpf(0.4, 2.6, k * k)
		glow = (1.0 - k) * (0.6 + 0.4 * sin(_time * 60.0))
		_hero.position.y = lerpf(0.46, 0.2, k)
	else:
		if e.hero["moving"] or clear:
			_bite += slow * 17.0
		open = 0.06 + 0.32 * (1.0 + sin(_bite))
	_jaws[0].rotation.y = -open
	_jaws[1].rotation.y = open
	for s in _hero_mats:
		s.set_shader_parameter("glow", glow)
	var at := PackedVector4Array()
	var cols := PackedVector3Array()
	at.append(Vector4(hp.x, 0.55, hp.y, glow))
	cols.append(AMBER)
	# spirits
	var ending := e.fright > 0.0 and e.fright < 2.0 and fmod(_time, 0.4) < 0.2
	for i in e.spirits.size():
		var s := e.spirits[i]
		var v := _spirits[i]
		var n: Node3D = v["node"]
		var shiver := sin(_time * 55.0 + i) * 0.02 if s["scared"] else 0.0
		n.position = Vector3(s["pos"].x + shiver, 0.16 + 0.05 * sin(_time * 4.0 + i), s["pos"].y)
		n.rotation.y = lerpf(n.rotation.y, -float(s["dir"].x) * 0.16, minf(1.0, delta * 8.0))
		v["look"] = (v["look"] as Vector3).lerp(Vector3(s["dir"].x, 0, s["dir"].y), minf(1.0, delta * 14.0))
		var to: Vector3 = v["look"]
		for k in 2:
			v["pupils"][k].position = v["rest"][k] + Vector3(to.x * 0.042, -0.006 * to.length(), to.z * 0.05)
		var col: Vector3 = v["col"]
		if s["scared"]:
			col = Vector3(0.75, 0.8, 1.0) if ending else SCARED
		for k in v["mats"]:
			k.set_shader_parameter("tint", col)
		var there: bool = s["state"] != "eyes" and s["state"] != "entering"
		v["body"].visible = there
		at.append(Vector4(n.position.x, 0.4, n.position.z, 0.8 if there else 0.0))
		cols.append(col)
	if _bonus:
		_bonus.rotation.y = sin(_time * 2.2) * 0.16
		if e.bonus_t <= 0.0:
			_no_bonus()
	at.append(Vector4(e.maze.bonus.x + 0.5, 0.5, e.maze.bonus.y + 0.5, 0.35 if _bonus else 0.0))
	cols.append(Vector3(1.0, 0.5, 0.2))
	for s in _shared:
		s.set_shader_parameter("movers", at)
		s.set_shader_parameter("mover_col", cols)
		s.set_shader_parameter("neon_on", on)
	_shake = maxf(0.0, _shake - delta * 2.0)
	for s in _hero_mats:                           # clearer glass when seen close
		s.set_shader_parameter("milk", lerpf(0.6, 0.2, smoothstep(0.3, 3.6, done)))
	_place_camera(e, done)


func _place_camera(e: NightEngine, done: float) -> void:
	var m := e.maze
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var need := maxf(m.h * 0.5 + 1.25, (m.w * 0.5 + 1.0) / aspect)
	var dist := need / tan(deg_to_rad(camera.fov * 0.5))
	var c := Vector3(m.w * 0.5, 0, m.h * 0.5 + 0.1)
	var j := Vector3(sin(_time * 50.0), 0, cos(_time * 43.0)) * _shake * _shake * (0.3 if Settings.camera_shake else 0.0)
	var from := c + Vector3(0, 0.95, 0.21).normalized() * dist
	var to := c
	var near := smoothstep(0.3, 3.6, done)
	if near > 0.0:                                 # down to the hero, among the tubes
		var h := _hero.position
		var f := Vector3(e.hero["dir"].x, 0, e.hero["dir"].y)      # from the side it bites on
		var turn := done * 0.09 - 0.3
		var side := -1.0 if h.x > m.w * 0.5 else 1.0
		var eye := h + ((f * 1.2 + Vector3(side * 0.7, 0, 1.4)).normalized() * 2.2).rotated(Vector3.UP, turn) + Vector3(0, 2.3, 0)
		from = from.lerp(eye, 1.0 - pow(1.0 - near, 2.2))
		to = to.lerp(h, smoothstep(0.0, 0.6, near))
	camera.position = from + j
	var sharp := near > 0.5 and not Look.compat()
	_lens.dof_blur_far_enabled = sharp
	_lens.dof_blur_near_enabled = sharp
	if sharp:
		var d := camera.position.distance_to(_hero.position)
		_lens.dof_blur_far_distance = d + 0.5
		_lens.dof_blur_far_transition = 3.0
		_lens.dof_blur_near_distance = d - 0.6
		_lens.dof_blur_near_transition = 1.2
	camera.look_at(to + j, Vector3(0, 0, -1) if near < 0.001 else Vector3(0, 0.0, -1.0))
