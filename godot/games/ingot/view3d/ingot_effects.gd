class_name IngotEffects
extends Bursts
## Ingot Run effects: the zap and crumble of a dug brick, dust when a hole closes, gold sparkles.


func _init() -> void:
	# sizes in this game's own unit (its median burst about 0.4 m across, a little more at birth)
	size_unit = 15.5


func dig(pos: Vector3) -> void:
	burst(pos, Color(1.0, 0.7, 0.35), 7, 3.0, 0.3, 0.045, 1.0, -7.0, 1.0, "glow")
	burst(pos, Color(0.42, 0.30, 0.22), 26, 2.4, 0.8, 0.07, 0.0, -9.0, 1.0, "soft")
	burst(pos, Color(0.55, 0.45, 0.36, 0.5), 10, 1.0, 1.3, 0.5, 0.0, 0.3, 1.0, "smoke")


func dust(pos: Vector3) -> void:
	burst(pos, Color(0.55, 0.47, 0.39, 0.5), 10, 1.0, 1.1, 0.45, 0.0, 0.2, 1.0, "smoke")


func sparkle(pos: Vector3) -> void:
	burst(pos, Color(1.0, 0.8, 0.4), 12, 1.6, 0.5, 0.05, 1.0, -2.5, 1.0, "glow")
