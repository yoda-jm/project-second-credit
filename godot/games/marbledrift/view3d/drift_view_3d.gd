class_name DriftView3D
extends Node3D
## Marble Drift in 3D: a marble run such as a cabinet maker would build, inlaid with squares of veneer and edged with brass,
## standing on turned posts in a real place (DriftPlace: a workshop, a drawing room, a garden...). The course is built from its
## height field; its shaders know the cells (a map texture), the light and the marbles, so shadows, the light a glass marble
## gathers and the reflections in the lacquer are worked out rather than faked. The camera looks down the course from the
## classic diagonal, focused on the course, what lies below out of focus; at the goal it goes down to the marble as it rolls
## to rest in slow motion under the arch.

const D = preload("res://games/marbledrift/engine/drift_engine.gd")
const SLAB := 1.6             ## how deep the course is
const PANE := 0.22            ## how thick its glass is
const YAW := deg_to_rad(45.0)
const PITCH := deg_to_rad(48.0)

@export var game: DriftGame

var camera: Camera3D
var _we: WorldEnvironment
var _sun: DirectionalLight3D
var _stage: Node3D
var _place: DriftPlace
var _marble: MeshInstance3D
var _enemy_nodes: Array[Node3D] = []
var _gates: Array[Dictionary] = []      ## each: its ring's material, its bulbs, how far they are lit, whether it is passed
var _arch: Node3D
var _debris: DriftDebris
var _fx: Bursts
var _lens: CameraAttributesPractical
var _shared: Array[ShaderMaterial] = []
var _ball_mats: Array[ShaderMaterial] = []
var _aa := []
var _time := 0.0
var _shake := 0.0
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _roll_at := Vector3.ZERO
var _roll_v := Vector3.ZERO
var _done := -1.0              ## seconds since the goal, by the wall clock; < 0: not there yet
var _from := []
var _ring := 0.0


func _ready() -> void:
	_we = WorldEnvironment.new()
	add_child(_we)
	_sun = DirectionalLight3D.new()
	add_child(_sun)
	camera = Camera3D.new()
	camera.fov = 40
	camera.near = 0.08
	camera.far = 400.0
	camera.current = true
	_lens = CameraAttributesPractical.new()
	_lens.dof_blur_far_enabled = true
	_lens.dof_blur_amount = 0.055
	camera.attributes = _lens
	add_child(camera)
	_fx = Bursts.new()
	add_child(_fx)
	_aa = Photo.smooth_view(get_viewport())
	game.course_started.connect(_on_course)
	if game.engine:
		_on_course(game.engine)


func _exit_tree() -> void:
	if get_viewport():
		Photo.restore_view(get_viewport(), _aa)


func _model(name: String, mask := "") -> Node3D:
	var n: Node3D = (load(DriftPlace.M + name + ".glb") as PackedScene).instantiate()
	DriftPhoto.dress(n, mask if mask != "" else name)
	return n


func _on_course(e: DriftEngine) -> void:
	e.event.connect(_on_event)
	if _stage:
		_stage.queue_free()
	_stage = Node3D.new()
	add_child(_stage)
	_enemy_nodes.clear()
	_gates.clear()
	_shared.clear()
	_ball_mats.clear()
	_done = -1.0
	var c := e.course
	_place = DriftPlace.new()
	_stage.add_child(_place)
	_place.build(c.theme, c)
	_we.environment = _place.environment()
	_place.light(_sun)
	var img := Image.create(c.w, c.h, false, Image.FORMAT_R8)
	for z in c.h:
		for x in c.w:
			img.set_pixel(x, z, Color(DriftCourse.KINDS.find(c.kind(x, z)) * 36.0 / 255.0, 0, 0))
	var map := ImageTexture.create_from_image(img)
	_build_course(c, map)
	_build_props(c)
	_debris = DriftDebris.new()
	_debris.course = c
	_stage.add_child(_debris)
	_debris.ready_all()
	_marble = _ball(map, false)
	_stage.add_child(_marble)
	for en in e.enemies:
		var n: Node3D
		if en["kind"] == "steelie":
			n = _ball(map, true)
		else:
			n = _model("hopper")
			var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
			if ap and ap.has_animation("hop"):
				ap.get_animation("hop").loop_mode = Animation.LOOP_LINEAR
				ap.play("hop")
				ap.seek(randf(), true)
		_stage.add_child(n)
		_enemy_nodes.append(n)
	_place_camera(1.0, true)


func _ball(map: Texture2D, steel: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = D.R
	sm.height = D.R * 2.0
	sm.radial_segments = 96
	sm.rings = 48
	mi.mesh = sm
	var m := DriftPhoto.course("marble", map, _place.place)
	m.set_shader_parameter("steel", steel)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # the course draws a marble's shadow itself
	mi.basis = Basis.from_euler(Vector3(0.5, 0.4, 0.9))
	_ball_mats.append(m)
	return mi


## The course: its tops, its glass, its flanks, each a surface with its own material.
func _build_course(c: DriftCourse, map: Texture2D) -> void:
	var st := {}
	for k in ["course_top", "course_glass", "course_side"]:
		st[k] = SurfaceTool.new()
		st[k].begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in c.h:
		for x in c.w:
			var k := c.kind(x, z)
			if k == "_":
				continue
			var lift := 1.5 if k == "#" else 0.0
			var a := Vector3(x, c.vertex(x, z) + lift, z)
			var b := Vector3(x + 1, c.vertex(x + 1, z) + lift, z)
			var cc := Vector3(x, c.vertex(x, z + 1) + lift, z + 1)
			var d := Vector3(x + 1, c.vertex(x + 1, z + 1) + lift, z + 1)
			var nn := [_corner_normal(c, x, z, x, z), _corner_normal(c, x, z, x + 1, z), _corner_normal(c, x, z, x + 1, z + 1), _corner_normal(c, x, z, x, z + 1)]
			_quad(st["course_glass" if k == "=" else "course_top"], a, b, d, cc, nn)
			for ed in [[Vector2i(0, -1), a, b], [Vector2i(1, 0), b, d], [Vector2i(0, 1), d, cc], [Vector2i(-1, 0), cc, a]]:
				var nb: Vector2i = ed[0]
				var nk := c.kind(x + nb.x, z + nb.y)
				var p0: Vector3 = ed[1]
				var p1: Vector3 = ed[2]
				if k == "=":
					if nk == "_":
						_side(st["course_glass"], p0, p1, 0.0, PANE, Color(1, 0, 0))
				elif k == "#":
					if nk != "#":
						_side(st["course_side"], p0, p1, 0.0, 1.5, Color(1, 0, 0))
						if nk in ["_", "="]:
							_side(st["course_side"], p0 - Vector3(0, 1.5, 0), p1 - Vector3(0, 1.5, 0), 0.0, SLAB, Color(0, 0, 0))
				elif nk in ["_", "="]:
					var t := Vector2i(-nb.y, nb.x)      # along the edge, from p0 to p1
					var go := func(s: Vector2i) -> float: return 1.0 if not c.kind(x + s.x, z + s.y) in ["_", "="] and c.kind(x + s.x + nb.x, z + s.y + nb.y) in ["_", "="] else 0.0
					_side(st["course_side"], p0, p1, 0.0, SLAB, Color(0, 0, 0), Vector2(go.call(-t), go.call(t)))
	for k in st:
		if k == "course_side":
			(st[k] as SurfaceTool).generate_normals()
		var mesh: ArrayMesh = st[k].commit()
		if mesh.get_surface_count() == 0:
			continue
		var m := DriftPhoto.course(k, map, _place.place)
		_shared.append(m)
		mesh.surface_set_material(0, m)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		if k == "course_glass":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(mi)


func _cell_normal(c: DriftCourse, x: int, z: int) -> Vector3:
	var g := c.gradient(Vector2(x + 0.5, z + 0.5))
	return Vector3(-g.x, 1.0, -g.y).normalized()


## The normal of cell (x, z) at the vertex (vx, vz): rounded with the neighbours that go on nearly level with it, but a real
## fold stays a fold.
func _corner_normal(c: DriftCourse, x: int, z: int, vx: int, vz: int) -> Vector3:
	var me := _cell_normal(c, x, z)
	var sum := me
	for q in [Vector2i(vx - 1, vz - 1), Vector2i(vx, vz - 1), Vector2i(vx - 1, vz), Vector2i(vx, vz)]:
		if (q.x == x and q.y == z) or c.kind(q.x, q.y) in ["_", "#"]:
			continue
		var n := _cell_normal(c, q.x, q.y)
		if n.dot(me) > 0.985:
			sum += n
	return sum.normalized()


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, d: Vector3, c: Vector3, nn: Array) -> void:
	var ns := [nn[0], nn[1], nn[2], nn[0], nn[2], nn[3]]
	var i := -1
	for p in [a, b, d, a, d, c]:
		i += 1
		st.set_normal(ns[i])
		st.set_color(Color(0, 0, 0))
		st.set_uv(Vector2(p.x, p.z))
		st.set_uv2(Vector2.ZERO)
		st.add_vertex(p)


func _side(st: SurfaceTool, p0: Vector3, p1: Vector3, top: float, deep: float, col: Color, ends := Vector2(1, 1)) -> void:
	var u0 := p0.x + p0.z                 # runs on from cell to cell
	var u1 := p1.x + p1.z
	for q in [[p0, u0, top], [p1, u1, deep], [p1, u1, top], [p0, u0, top], [p0, u0, deep], [p1, u1, deep]]:
		var first: bool = q[1] == u0       # how far it is to a corner at either end
		st.set_color(Color(col.r, (0.0 if first else 1.0) if ends.x < 0.5 else 1.0, (1.0 if first else 0.0) if ends.y < 0.5 else 1.0))
		st.set_uv(Vector2(q[1], q[0].y - q[2]))
		st.set_uv2(Vector2(q[2], 0))
		st.add_vertex(q[0] - Vector3(0, q[2], 0))


## The checkpoints (a brass ring let into the floor, a lamp on either side) and the arch at the goal.
func _build_props(c: DriftCourse) -> void:
	for i in c.gates():
		var r: Vector2 = c.route[i]
		var before: Vector2 = c.route[i - 1] if i > 0 else c.start
		var dir := (c.route[i + 1] - before).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var ring := MeshInstance3D.new()
		ring.mesh = _ring_mesh(c, r)
		var rm: ShaderMaterial = DriftPhoto.photo().material("brass_fit")
		ring.material_override = rm
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(ring)
		var glow := MeshInstance3D.new()       # what lights up when it is passed: a thread of light in the brass
		glow.mesh = _ring_mesh(c, r, 0.013, 0.012)
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.albedo_color = Color(0.05, 0.03, 0.015)
		glow.material_override = gm
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stage.add_child(glow)
		var gate := {"ring": gm, "bulbs": [], "lights": [], "on": 0.12, "passed": false, "pos": Vector3(r.x, c.height_at(r), r.y)}
		for sgn in [-1.0, 1.0]:
			var at := Vector2.INF
			for i2 in 12:                     # as far out as there is level floor for its whole foot
				var q: Vector2 = r + perp * sgn * (D.GATE_R + 0.2 - i2 * 0.12)
				if _level(c, q, 0.24) and absf(c.height_at(q) - c.height_at(r)) < 1.2:
					at = q
					break
			if at == Vector2.INF:
				continue
			var n := _model("beacon")
			n.position = Vector3(at.x, c.height_at(at) - 0.01, at.y)
			_stage.add_child(n)
			var fm := StandardMaterial3D.new()
			fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			(n.find_child("filament", true, false) as MeshInstance3D).set_surface_override_material(0, fm)
			for m in n.find_children("*", "MeshInstance3D", true, false):
				for s in (m as MeshInstance3D).mesh.get_surface_count():
					if (m as MeshInstance3D).mesh.surface_get_material(s).resource_name == "beacon_glow":
						(m as MeshInstance3D).set_surface_override_material(s, fm)
			gate["bulbs"].append(fm)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.68, 0.36)
			l.omni_range = 2.6
			l.light_energy = 0.0
			l.position = Vector3(0, 0.95, 0)
			n.add_child(l)
			gate["lights"].append(l)
		_gates.append(gate)
	_light_gates(0.0)
	# the arch stands across the way in, where the route first meets the goal, facing the marble's approach
	_arch = null
	var last: Vector2 = c.route[c.route.size() - 1] if not c.route.is_empty() else c.start
	var from: Vector2 = c.route[c.route.size() - 2] if c.route.size() > 1 else c.start
	var gdir := (last - from).normalized()
	var entry := Vector2.INF
	var q := from
	for k in int(from.distance_to(last) / 0.1) + 40:
		if c.kind(int(floor(q.x)), int(floor(q.y))) == "G":
			entry = q
			break
		q += gdir * 0.1
	if entry == Vector2.INF:
		return
	var gperp := Vector2(-gdir.y, gdir.x)
	var span := [0.0, 0.0]
	for side in 2:
		var sg := 1.0 if side == 0 else -1.0
		var t := 0.0
		while t < 8.0 and c.kind(int(floor(entry.x + gperp.x * sg * (t + 0.1))), int(floor(entry.y + gperp.y * sg * (t + 0.1)))) == "G":
			t += 0.1
		span[side] = t
	var mid: Vector2 = entry + gperp * (span[0] - span[1]) * 0.5
	var width: float = span[0] + span[1]
	_arch = _model("goal_arch", "goal")
	_arch.position = Vector3(mid.x, c.height_at(mid + gdir * 0.3), mid.y) + Vector3(gdir.x, 0, gdir.y) * 0.3
	_arch.rotation.y = atan2(-gdir.x, -gdir.y)   # its front (+Z) towards the coming marble
	var k := clampf((width - 0.3) / 3.0, 0.8, 1.6)
	_arch.scale = Vector3(k, k, k)
	_stage.add_child(_arch)


## Is the floor whole and flat (sloping or not) under a foot this wide?
func _level(c: DriftCourse, at: Vector2, rad: float) -> bool:
	var g := c.gradient(at)
	for i in 8:
		var p := at + Vector2.from_angle(TAU * i / 8.0) * rad
		if c.kind(int(floor(p.x)), int(floor(p.y))) in ["_", "#", "~"] or absf(c.height_at(p) - c.height_at(at) - g.dot(p - at)) > 0.05:
			return false
	return true


## A flat brass ring that follows the floor.
func _ring_mesh(c: DriftCourse, at: Vector2, wide := 0.05, up := 0.006) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 72
	var r := D.GATE_R - 0.1
	var g := c.gradient(at)
	for i in n:                   # nobody would bend a ring over a fold: there the lamps do alone
		var p := at + Vector2(cos(TAU * i / n), sin(TAU * i / n)) * r
		if absf(c.height_at(p) - c.height_at(at) - g.dot(p - at)) > 0.12:
			return ArrayMesh.new()
	var pts := []
	for i in n + 1:
		var a := TAU * i / n
		var row := []
		for w in [-wide, wide]:
			var p: Vector2 = at + Vector2(cos(a), sin(a)) * (r + float(w))
			var y := c.height_at(p)
			row.append(Vector3(p.x, y + up, p.y) if y > -INF and c.kind(int(floor(p.x)), int(floor(p.y))) != "#" else Vector3.INF)
		pts.append(row)
	for i in n:
		var q := [pts[i][0], pts[i][1], pts[i + 1][1], pts[i + 1][0]]
		if q.any(func(v): return v == Vector3.INF) or absf(pts[i][0].y - pts[i + 1][0].y) > 0.35 or absf(pts[i][0].y - pts[i][1].y) > 0.2:
			continue
		for j in [0, 1, 2, 0, 2, 3]:
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(0.5, 0.5))
			st.add_vertex(q[j])
	st.generate_normals()
	return st.commit()


func _light_gates(delta: float) -> void:
	for g in _gates:
		var want := 1.0 if g["passed"] else 0.12
		g["on"] = move_toward(g["on"], want, delta * 2.2)
		var v: float = g["on"] * g["on"]
		for m in g["bulbs"]:
			m.albedo_color = Color(0.5 + 9.0 * v, 0.2 + 4.6 * v, 0.06 + 1.5 * v)
		for l in g["lights"]:
			l.light_energy = 2.0 * v
			l.visible = v > 0.05
		g["ring"].albedo_color = Color(0.06 + 1.25 * v, 0.035 + 0.72 * v, 0.018 + 0.3 * v)


func _on_event(kind: String, d: Dictionary) -> void:
	var e := game.engine
	var g: Color = _place.place["glass_col"]
	match kind:
		"shatter":
			var p: Vector3 = d["pos"] + Vector3(0, D.R, 0)
			_debris.burst("shard", p, e.ball["vel"] * Vector3(1, 0, 1), 60, 4.5, 2.2, [Color(g, 0.45), Color(1, 1, 1, 0.35), Color(0.1, 0.3, 0.8, 0.8), Color(0.95, 0.75, 0.15, 0.8)])
			_shake = 0.6
		"acid":
			var p: Vector3 = d["pos"]
			_fx.burst(p, Color(0.3, 0.55, 0.12), 26, 1.6, 0.8, 0.07, 0.3, -6.0, 1.0, "glow")
			_fx.burst(p, Color(0.62, 0.68, 0.55, 0.5), 14, 0.6, 1.8, 0.35, 0.0, 1.2, 1.0, "smoke")
		"land":
			_shake = maxf(_shake, clampf(d["drop"] * 0.08, 0.0, 0.3))
		"bump":
			_shake = maxf(_shake, clampf(d["speed"] * 0.02, 0.0, 0.2))
		"knock":
			_shake = maxf(_shake, 0.2)
		"checkpoint":
			var i: int = d["n"] - 1
			if i >= 0 and i < _gates.size():
				_gates[i]["passed"] = true
		"finish":
			_done = 0.0
			_ring = 1.0
			_roll_at = e.ball["pos"]
			_roll_v = e.ball["vel"] * Vector3(1, 0, 1)
			_from = [_cam_pos, _cam_look, camera.fov]
			_debris.burst("paper", _roll_at + Vector3(0, 2.6, 0), Vector3.ZERO, 130, 0.8, 7.0,
				[Color(0.75, 0.12, 0.08), Color(0.85, 0.65, 0.2), Color(0.88, 0.84, 0.74), Color(0.15, 0.32, 0.4), Color(0.82, 0.78, 0.66)])


func _process(delta: float) -> void:
	_time += delta
	var e := game.engine
	if e == null or _marble == null:
		return
	if e.phase == D.Phase.FINISHED and _done >= 0.0:
		_done += delta
	var slow := 1.0
	if _done >= 0.0:
		slow = lerpf(1.0, 0.3, smoothstep(0.0, 0.5, _done)) if _done < 3.4 else lerpf(0.3, 0.8, smoothstep(3.4, 5.0, _done))
	var b: Dictionary = e.ball
	var broken := e.phase == D.Phase.DYING and e.death in ["shatter", "acid"]
	var v: Vector3 = b["vel"]
	var at: Vector3 = b["pos"]
	if _done >= 0.0:
		at = _coast(delta * slow)
		v = _roll_v * slow
	_marble.visible = not broken and at.y > _place.ground_y
	_marble.position = at + Vector3(0, D.R, 0)
	_spin(_marble, v, delta)
	var list: Array[Vector4] = [Vector4(_marble.position.x, _marble.position.y, _marble.position.z, 1.0 if _marble.visible else 0.0)]
	for i in e.enemies.size():
		var en: Dictionary = e.enemies[i]
		var n := _enemy_nodes[i]
		n.visible = en["gone"] <= 0.0
		if en["kind"] == "steelie":
			if en.has("b"):
				n.position = en["b"]["pos"] + Vector3(0, D.R, 0)
				_spin(n, en["b"]["vel"], delta)
			else:
				var p: Vector2 = en["pos"]
				n.position = Vector3(p.x, e.course.height_at(p) + D.R, p.y)
			n.visible = n.visible and n.position.y > _place.ground_y
			if list.size() < 4:
				list.append(Vector4(n.position.x, n.position.y, n.position.z, 2.0 if n.visible else 0.0))
		else:
			var p: Vector2 = en["pos"]
			var was := n.position
			n.position = Vector3(p.x, e.course.height_at(p), p.y)
			var go := n.position - was
			if go.length() > 0.001 and go.length() < 0.5:
				n.rotation.y = lerp_angle(n.rotation.y, atan2(go.x, go.z), minf(1.0, delta * 6.0))
	while list.size() < 4:
		list.append(Vector4.ZERO)
	for m in _shared:
		m.set_shader_parameter("balls", list)
	for m in _ball_mats:
		m.set_shader_parameter("balls", list)
	_ball_mats[0].set_shader_parameter("floor_y", _floor_under(at))
	var si := 1
	for i in e.enemies.size():
		if e.enemies[i]["kind"] == "steelie" and si < _ball_mats.size():
			_ball_mats[si].set_shader_parameter("floor_y", _floor_under(_enemy_nodes[i].position - Vector3(0, D.R, 0)))
			si += 1
	_light_gates(delta)
	_debris.step(delta * slow)
	if _arch:
		_ring = maxf(0.0, _ring - delta * 0.16)
		var bell := _arch.find_child("bell", true, false) as Node3D
		if bell:
			bell.rotation.x = sin(_time * 7.5 * (0.6 if _done >= 0.0 else 1.0)) * 0.5 * _ring * _ring
		var banner := _arch.find_child("banner", true, false) as Node3D
		if banner:
			banner.rotation.x = sin(_time * 1.3) * 0.025 + sin(_time * 3.1) * 0.05 * _ring
	_shake = maxf(0.0, _shake - delta * 1.8)
	_place_camera(delta)


func _floor_under(at: Vector3) -> float:
	var g := game.engine.course.height_at(Vector2(at.x, at.z))
	return g if g > -INF and g < at.y + 0.3 else -1000.0


func _spin(n: Node3D, v: Vector3, delta: float) -> void:
	var hv := Vector2(v.x, v.z)
	if hv.length() > 0.01:
		n.rotate(Vector3(hv.y, 0, -hv.x).normalized(), hv.length() * delta / D.R)
		n.basis = n.basis.orthonormalized()


## Past the line the rules stop; the marble rolls on by itself and comes to rest on the goal's squares.
func _coast(dt: float) -> Vector3:
	var c := game.engine.course
	_roll_v *= exp(-dt * 2.6)
	var nx := _roll_at + _roll_v * dt
	for axis in [0, 2]:
		var probe := _roll_at
		probe[axis] = nx[axis] + signf(_roll_v[axis]) * 0.45
		if c.kind(int(floor(probe.x)), int(floor(probe.z))) != "G":
			_roll_v[axis] *= -0.35
			nx[axis] = _roll_at[axis]
	nx.y = c.height_at(Vector2(nx.x, nx.z))
	_roll_at = nx
	return nx


## The classic diagonal view, following the marble with a little lead along its motion, pulled back at speed, staying up to
## watch a fall; at the goal it comes down to the marble.
func _place_camera(delta: float, snap := false) -> void:
	var e := game.engine
	var p: Vector3 = e.ball["pos"]
	var v: Vector3 = e.ball["vel"]
	if _done >= 0.0:
		_finale_camera()
		return
	var lead := Vector3(v.x, 0, v.z) * 0.4 + Vector3(0, 0, 2.0)
	var look := p + lead
	if e.ball["air"] or e.phase == D.Phase.DYING:
		look.y = maxf(look.y, e.ball.get("fall_from", p.y) - 2.0)
	var dist := 16.5 + clampf(Vector2(v.x, v.z).length() * 0.4, 0.0, 4.5)
	var off := Vector3(sin(YAW) * cos(PITCH), sin(PITCH), cos(YAW) * cos(PITCH)) * dist
	var k := 1.0 if snap else minf(1.0, delta * 4.0)
	_cam_pos = _cam_pos.lerp(look + off, k)
	_cam_look = _cam_look.lerp(look, k)
	var j := Vector3(sin(_time * 47.0), cos(_time * 41.0), 0) * _shake * _shake * (0.3 if Settings.camera_shake else 0.0)
	camera.position = _cam_pos + j
	camera.look_at(_cam_look, Vector3.UP)
	camera.fov = 40.0
	_lens.dof_blur_far_distance = dist + 5.0
	_lens.dof_blur_far_transition = 18.0
	_lens.dof_blur_near_enabled = false
	_lens.dof_blur_amount = 0.055


func _finale_camera() -> void:
	var m := _roll_at + Vector3(0, D.R, 0)
	var k := smoothstep(0.0, 1.0, clampf(_done / 1.9, 0.0, 1.0))
	# down on the far side of the marble's light, so that it glows, then slowly round it
	var yaw := YAW + 0.25 - k * 0.55 - maxf(0.0, _done - 1.2) * 0.085
	var dist := lerpf(19.0, 2.7 - minf(_done, 5.0) * 0.12, pow(k, 0.55))
	var pitch := lerpf(PITCH, deg_to_rad(17.0), k)
	var pos := m + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	var look := m + Vector3(0, 0.12, 0) * k
	var w := smoothstep(0.0, 1.0, clampf(_done / 0.8, 0.0, 1.0))
	_cam_pos = (_from[0] as Vector3).lerp(pos, w)
	_cam_look = (_from[1] as Vector3).lerp(look, w)
	camera.position = _cam_pos
	camera.look_at(_cam_look, Vector3.UP)
	camera.fov = lerpf(40.0, 34.0, k)
	var d := _cam_pos.distance_to(m)
	_lens.dof_blur_far_distance = lerpf(22.0, d + 0.2, k)
	_lens.dof_blur_far_transition = lerpf(20.0, 3.2, k)
	_lens.dof_blur_near_enabled = k > 0.6
	_lens.dof_blur_near_distance = d * 0.62
	_lens.dof_blur_near_transition = d * 0.35
	_lens.dof_blur_amount = lerpf(0.055, 0.09, k)
