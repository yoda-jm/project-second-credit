class_name KnucklesEffects
extends Bursts
## Neon Knuckles effects: flashes and thrown rain on a blow (bigger for heavy ones), splashes when someone hits the ground, stars on a KO,
## splinters from a broken bat.


func _init() -> void:
	# sizes in this game's own unit (its median burst about 0.4 m across, a little more at birth)
	size_unit = 7.41


## A blow: a flash, sparks of rain and sweat thrown the way it goes; a heavy one lights the street.
func hit(pos: Vector3, heavy: bool, way := 1.0) -> void:
	burst(pos, Color(1.0, 0.95, 0.85), 1, 0.0, 0.07, 1.1 if heavy else 0.6, 1.0, 0.0, 1.0, "glow")
	burst(pos + Vector3(way * 0.15, 0.1, 0), Color(0.75, 0.85, 1.0, 0.9), 26 if heavy else 12, 4.5 if heavy else 2.8, 0.45, 0.05, 1.0, -9.0, 0.8, "glow")
	burst(pos + Vector3(way * 0.35, 0.15, 0), Color(0.8, 0.85, 0.95, 0.35), 7 if heavy else 3, 1.6, 0.35, 0.35, 0.0, -1.0, 0.5, "smoke")
	if heavy:
		burst(pos, Color(1.0, 0.75, 0.4), 12, 6.0, 0.2, 0.09, 1.0, 0.0, 1.0, "glow")
		flash(pos, Color(1.0, 0.82, 0.62), 2.5)


## Somebody lands in the wet: water thrown up all round.
func splash(pos: Vector3, heavy: bool) -> void:
	burst(pos, Color(0.7, 0.8, 1.0, 0.85), 46 if heavy else 26, 3.4 if heavy else 2.4, 0.55, 0.05, 1.0, -9.5, 0.9, "glow")
	burst(pos, Color(0.6, 0.65, 0.78, 0.35), 12, 1.6, 0.6, 0.7, 0.0, -0.6, 0.35, "smoke")


func ko(pos: Vector3) -> void:
	burst(pos, Color(1.0, 0.8, 0.45), 10, 1.6, 0.8, 0.035, 1.0, 1.0, 1.0, "glow")
	burst(pos, Color(0.6, 0.65, 0.78, 0.25), 8, 0.8, 1.0, 0.6, 0.0, 0.3, 0.4, "smoke")


func splinters(pos: Vector3) -> void:
	burst(pos, Color(0.7, 0.5, 0.3), 22, 5.0, 0.8, 0.12, 0.0, -9.0, 1.0, "soft")
