class_name IngotEffects
extends Bursts
## Ingot Run effects: the grit and dust of a dug brick, dust when a hole closes, gold sparkles.


func _init() -> void:
	# sizes in this game's own unit (its median burst about 0.4 m across, a little more at birth)
	size_unit = 15.5


func dig(pos: Vector3) -> void:
	burst(pos, Color(1.0, 0.7, 0.35), 6, 3.0, 0.25, 0.018, 1.0, -7.0, 1.0, "glow")
	burst(pos, Color(0.42, 0.30, 0.22), 44, 2.6, 0.9, 0.035, 0.0, -9.0, 1.0, "soft")
	burst(pos, Color(0.50, 0.44, 0.38, 0.28), 14, 1.0, 1.4, 0.38, 0.0, 0.3, 1.0, "smoke")


func dust(pos: Vector3) -> void:
	burst(pos, Color(0.50, 0.45, 0.39, 0.28), 10, 1.0, 1.1, 0.45, 0.0, 0.2, 1.0, "smoke")


func sparkle(pos: Vector3) -> void:
	burst(pos, Color(1.0, 0.8, 0.4), 9, 1.6, 0.45, 0.018, 1.0, -2.5, 1.0, "glow")
