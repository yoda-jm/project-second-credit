class_name NovaFleet
extends Node3D
## The fleet as it is seen: a body and two limbs for each kind, each one mesh drawn many times. The limbs swing from pose to pose
## as each machine takes its step; a blast nearby leaves it glowing for a while.

const N = preload("res://games/novawardens/engine/nova_engine.gd")
const SIZE := 0.56                         ## the models are drawn at twice their size, and shown a little larger
## how far the limbs turn in the two poses (left limb; the right one mirrors it)
const POSES := {"squid": [-0.05, 0.42], "crab": [0.38, -0.55], "octopus": [0.16, -0.22]}

var at: Array[Vector3] = []               ## where each is seen
var _parts := {}                          ## kind -> [body, left, right]
var _slot: Array[int] = []
var _pose := PackedFloat32Array()
var _heat := PackedFloat32Array()
var _time := 0.0
var _air: MultiMesh                       ## the glow about each


## mirror: where all of it is drawn once more, as the glass shows it.
func _init(mirror: Node3D = null) -> void:
	var counts := {"squid": 11, "crab": 22, "octopus": 22}
	for kind in counts:
		_parts[kind] = []
		for part in ["body", "left", "right"]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = NovaLook.mesh(kind, part, true)
			mm.instance_count = counts[kind]
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(16, 17, 4))
			add_child(n)
			if mirror:
				mirror.add_child(n.duplicate())
			_parts[kind].append(mm)
	var used := {}
	for i in N.COLS * N.ROWS:
		var kind := kind_of(i)
		_slot.append(used.get(kind, 0))
		used[kind] = _slot[i] + 1
		at.append(Vector3.INF)
	_air = MultiMesh.new()
	_air.transform_format = MultiMesh.TRANSFORM_3D
	_air.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1.15, 1.0)
	_air.mesh = q
	_air.instance_count = N.COLS * N.ROWS
	var a := MultiMeshInstance3D.new()
	a.multimesh = _air
	var m := NovaLook.glow(0, Vector3.ONE, 1.0)
	m.set_shader_parameter("many", 1.0)
	a.material_override = m
	NovaLook.glows = [m]
	a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(16, 17, 4))
	add_child(a)
	_pose.resize(N.COLS * N.ROWS)
	_heat.resize(N.COLS * N.ROWS)


static func kind_of(i: int) -> String:
	var r := i / N.COLS
	return "squid" if r == 0 else ("crab" if r < 3 else "octopus")


## All of it is put down where it stands, without gliding there.
func settle() -> void:
	for i in at.size():
		at[i] = Vector3.INF
		_heat[i] = 0.0


func scorch(p: Vector3) -> void:
	for i in at.size():
		_heat[i] = maxf(_heat[i], 1.2 - at[i].distance_to(p) * 0.9)


func show_all(game: NovaGame, delta: float, arrive: float) -> void:
	_time += delta
	var e := game.engine
	var left := e.invaders_left()
	var glide := 1.0 - exp(-delta * lerpf(90.0, 15.0, clampf(left / 40.0, 0.0, 1.0)))
	if left <= 2 or game.pace < 0.99:
		glide = 1.0
	for i in at.size():
		var kind := kind_of(i)
		var slot := _slot[i]
		var parts: Array = _parts[kind]
		if e.alive[i] == 0:
			_air.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
			for mm: MultiMesh in parts:
				mm.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
			continue
		var p := NovaView3D.world(game.seen(i, e.invader_pos(i)) + Vector2(N.INV_W, N.INV_H) * 0.5)
		var was := at[i]
		at[i] = p if was == Vector3.INF else was.lerp(p, glide)
		_heat[i] = maxf(0.0, _heat[i] - delta * 1.4)
		var stepped := e.frame if e.offsets[i] == Vector2i.ZERO else 1 - e.frame
		_pose[i] = lerpf(_pose[i], float(stepped), 1.0 - exp(-delta * 16.0))
		var lean := clampf((p.x - was.x) * 6.0, -0.25, 0.25) if was != Vector3.INF else 0.0
		var b := Basis.from_euler(Vector3(0.10 + sin(_time * 1.1 + i) * 0.05, sin(_time * 0.9 + i * 0.7) * 0.16 + lean, -lean * 0.5))
		var seen := at[i] + Vector3(0, sin(_time * 2.4 + i * 0.7) * 0.012, 0)
		if arrive > 0.0:                                           # set down over the glass, a column at a time
			var k := smoothstep(0.0, 1.0, clampf(arrive * 1.7 - (i % N.COLS) * 0.035 - (N.ROWS - 1 - i / N.COLS) * 0.06, 0.0, 1.0))
			seen += Vector3(0, 2.5, 9.0) * k * k
			b = b * Basis(Vector3.RIGHT, k * 2.0)
		var t := Transform3D(b * SIZE, seen)
		var heart: Vector3 = NovaLook.ROWS[i / N.COLS]
		var c := Color(heart.x, heart.y, heart.z, _heat[i])
		_air.set_instance_transform(i, Transform3D(Basis(), seen - Vector3(0, 0, 0.2)))
		_air.set_instance_custom_data(i, Color(heart.x, heart.y, heart.z, 0.55 + _heat[i]))
		var turn := lerpf(POSES[kind][0], POSES[kind][1], _pose[i])
		for j in 3:
			var mm: MultiMesh = parts[j]
			var foot: Vector3 = mm.mesh.get_meta("at")
			var local := Transform3D(Basis(Vector3.BACK, [0.0, -turn, turn][j]), foot)
			mm.set_instance_transform(slot, t * local)
			mm.set_instance_custom_data(slot, c)
