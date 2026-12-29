class_name NightWall
extends RefCounted
## What hangs on the bricks round the sign: the box that feeds it, its cables, a drain pipe, a lamp, a camera, the hose. Scans by
## tools/blender/nightbite_scans.py. Places are from the middle of the sign, in cells; the wall's face is at BACK.

const BACK := -1.1
const M := "res://games/nightbite/art/models/"
## model, x, z (down), turn in degrees, size, off the wall
const THINGS := [
	["set_pipe_long", 18.2, -4.0, 0.0, 1.0, 0.0], ["set_pipe_long", 18.2, 28.0, 0.0, 1.0, 0.0],
	["set_power", -16.0, 1.5, 0.0, 1.0, 0.0], ["set_lamp", -15.6, -6.6, 0.0, 1.0, 0.0],
	["set_cable_long", -17.4, 10.6, 0.0, 1.0, 0.0], ["set_cable_long", -17.4, 20.0, 0.0, 1.0, 0.0],
	["set_cable_mid", -12.6, -0.6, 90.0, 1.0, 0.0], ["set_cable_mid", -16.0, -3.3, 0.0, 1.0, 0.0],
	["set_cable_switch", 14.2, 3.4, 0.0, 1.0, 0.0], ["set_cable_long", 14.2, -4.8, 0.0, 1.0, 0.0], ["set_cable_long", 14.2, 11.6, 0.0, 1.0, 0.0],
	["set_hose", -14.6, 8.9, 0.0, 0.9, 0.0],
]


static func build(root: Node3D, size: Vector2) -> void:
	for t in THINGS:
		var n: Node3D = (load(M + t[0] + ".glb") as PackedScene).instantiate()
		var b := Basis(Vector3.UP, deg_to_rad(-t[3])) * Basis(Vector3.RIGHT, -PI * 0.5)
		n.transform = Transform3D(b.scaled(Vector3.ONE * float(t[4])), Vector3(size.x * 0.5 + t[1], BACK + t[5], size.y * 0.5 + t[2]))
		root.add_child(n)
		NightPhoto.dress(n)
