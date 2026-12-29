class_name PrismBench
extends RefCounted
## What lies on the workbench round the tray: a glassmaker's things, from CC0 scans, and bricks that wait their turn.

const M := "res://games/prism/art/models/"
const FOOT := -0.6
## model, where (x, z), turned (degrees), how it lies ("up", "flat")
const THINGS := [
	["set_blowtorch", Vector2(-13.2, -5.6), 215.0, "up"], ["set_gloves", Vector2(-11.6, 5.2), 24.0, "up"], ["set_pliers", Vector2(-10.0, -0.6), 62.0, "up"],
	["set_microscope", Vector2(14.2, -5.8), -150.0, "up"], ["set_bowl", Vector2(12.4, 5.4), 0.0, "up"], ["set_pencils", Vector2(10.9, -1.2), 78.0, "up"],
	["set_lens", Vector2(-15.4, 1.0), 40.0, "flat"], ["set_mallet", Vector2(16.4, 1.6), 25.0, "flat"],
]
## glass on the bench: column and row on the field's own grid, colour
const SPARES := [[-6, 9, "a"], [-6, 10, "b"], [-6, 11, "c"], [-5, 10, "e"], [-5, 11, "d"], [-8, 27, "f"], [19, 11, "e"], [19, 12, "f"], [20, 12, "d"], [19, 13, "a"]]


static func build(root: Node3D) -> void:
	for t in THINGS:
		var n: Node3D = (load(M + t[0] + ".glb") as PackedScene).instantiate()
		PrismPhoto.dress(n)
		var turn := Basis(Vector3.UP, deg_to_rad(t[2]))
		var box := _bounds(n)
		var lift := -box.position.y
		if t[3] == "flat":
			turn = turn * Basis(Vector3.RIGHT, -PI * 0.5)
			lift = box.end.z
		n.transform = Transform3D(turn, Vector3(t[1].x, FOOT + lift, t[1].y))
		root.add_child(n)
	# bearings in the bowl
	var ball: Node3D = (load(M + "ball.glb") as PackedScene).instantiate()
	var mesh: Mesh = (ball.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	ball.free()
	var steel := StandardMaterial3D.new()
	steel.metallic = 1.0
	steel.roughness = 0.07
	steel.albedo_color = Color(0.8, 0.8, 0.79)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 5
	for i in 46:
		var a := i * 2.4
		var r := 0.30 * sqrt(float(i % 24))
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = steel
		mi.position = Vector3(12.4 + cos(a) * r, FOOT + 0.52 + r * r * 0.16 + (0.27 if i >= 24 else 0.0), 5.4 + sin(a) * r)
		root.add_child(mi)


static func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var b := (m as MeshInstance3D).transform * (m as MeshInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out
