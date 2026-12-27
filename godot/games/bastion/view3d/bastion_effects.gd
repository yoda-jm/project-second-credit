class_name BastionEffects
extends Bursts
## Bastion Coast effects: muzzle smoke, splashes, dirt, fire, dust.


func _init() -> void:
	# sizes in this game's own unit (its median burst about 0.4 m across, a little more at birth)
	size_unit = 0.975


func dust(pos: Vector3, amount: int) -> void:
	burst(pos, Color(0.78, 0.7, 0.58, 0.7), amount, 1.6, 0.8, 1.6, 0.0, -1.5, 1.0, "smoke")


## The report of a gun at `pos`: a tongue of fire and one plume driven out along `dir`, thinning as it goes.
func muzzle(pos: Vector3, ours: bool, dir := Vector3.ZERO) -> void:
	for k in 5:
		var at := pos + dir * (0.1 + 0.2 * k)
		burst(at, Color(0.82, 0.81, 0.78, 0.7 - 0.09 * k), 11 - k, 0.5 + 0.12 * k, 1.5 + 0.2 * k, 1.5 + 0.45 * k, 0.0, 0.45, 1.0, "smoke")
	burst(pos + dir * 0.12, Color(1.0, 0.86, 0.6), 7, 1.2, 0.1, 0.8, 1.0, 0.0, 1.0, "glow")
	burst(pos + dir * 0.3, Color(1.0, 0.55, 0.2), 10, 2.6, 0.16, 0.5, 1.0, 0.0, 1.0, "glow")
	if ours:  # our cannons stand on land: a brief warm glow around them (never on the sea)
		flash(pos, Color(1.0, 0.7, 0.4), 1.6)


func impact(pos: Vector3, water: bool) -> void:
	if water:  # a column of spray: soft droplets thrown up, then a low mist
		burst(pos, Color(0.9, 0.95, 1.0, 0.9), 70, 6.0, 1.0, 0.5, 0.0, -11.0, 1.0, "soft")
		burst(pos, Color(0.92, 0.96, 1.0, 0.45), 16, 1.0, 1.6, 2.2, 0.0, -0.5, 1.0, "smoke")
	else:
		burst(pos, Color(0.45, 0.36, 0.28), 30, 4.5, 0.9, 0.9, 0.0, -9.0, 1.0, "soft")
		burst(pos, Color(0.6, 0.52, 0.42, 0.7), 10, 1.2, 1.5, 2.4, 0.0, 0.3, 1.0, "smoke")


func explosion(pos: Vector3, scale: float) -> void:
	burst(pos, Color(1.0, 0.6, 0.2), int(24 * scale), 2.5 * scale, 0.5, 3.0 * scale, 1.0, 0.5, 1.0, "glow")   # fireball
	burst(pos, Color(1.0, 0.8, 0.4), int(40 * scale), 8.0 * scale, 0.7, 0.5, 1.0, -6.0, 1.0, "glow")         # sparks
	burst(pos, Color(0.22, 0.2, 0.19, 0.85), int(22 * scale), 1.8, 2.6, 3.8 * scale, 0.0, 1.0, 1.0, "smoke") # smoke
	flash(pos, Color(1.0, 0.55, 0.2), 3.0 * scale)
