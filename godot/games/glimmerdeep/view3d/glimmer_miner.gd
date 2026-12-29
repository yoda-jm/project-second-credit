class_name GlimmerMiner
extends Node3D
## The miner (tools/blender/glimmerdeep_miner.py) with what he carries: a helmet with its lamp on his head, a shovel on his
## back or in his hands, a lantern for the last scene. Feet on y = 0, facing +Z, 1.8 m tall.

const M := "res://games/glimmerdeep/art/models/"

var anim: AnimationPlayer
var skeleton: Skeleton3D
var flame: Node3D            ## where the lamp on the helmet burns
var lantern: Node3D
var _back: Node3D
var _hand: Node3D
var _now := ""
var _lamp_box := AABB()
var _lamp_scale := 1.0


func _init() -> void:
	var root := (load(M + "miner.glb") as PackedScene).instantiate()
	GlimmerPhoto.dress(root, "miner")
	add_child(root)
	anim = root.find_children("*", "AnimationPlayer", true, false)[0]
	for n in anim.get_animation_list():
		anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	skeleton = root.find_children("*", "Skeleton3D", true, false)[0]
	var helmet := _carry("helmet", "head", Transform3D(Basis(Vector3.RIGHT, -0.07), Vector3(0, 1.768, 0.03)), 0.335)
	flame = Node3D.new()
	helmet.get_parent().add_child(flame)
	flame.transform = _bone_rest("head").affine_inverse() * Transform3D(Basis(), Vector3(0, 1.8, 0.235))
	_back = _carry("shovel", "chest", Transform3D(Basis(Vector3.BACK, 0.5) * Basis(Vector3.RIGHT, 0.04), Vector3(0.0, 1.2, -0.165)), 1.05)
	var grip := _bone_rest("hand.R")
	_hand = _carry("shovel", "hand.R", Transform3D(Basis(Vector3.RIGHT, -1.15), grip.origin + Vector3(0, -0.06, 0.25)), 1.05)
	lantern = _carry("lantern", "hand.L", Transform3D(Basis(), _bone_rest("hand.L").origin + Vector3(0, -0.28, 0.02)), 0.34)
	lantern.visible = false
	_hand.visible = false
	play("idle")


func _bone_rest(bone: String) -> Transform3D:
	return skeleton.get_bone_global_rest(skeleton.find_bone(_real(bone)))


func _real(bone: String) -> String:
	return bone if skeleton.find_bone(bone) >= 0 else bone.replace(".", "_")


## A scan fixed to a bone, given where it is when he stands at rest (its middle, and its longest side in metres).
func _carry(model: String, bone: String, at: Transform3D, size: float) -> Node3D:
	var hold := BoneAttachment3D.new()
	skeleton.add_child(hold)
	hold.bone_name = _real(bone)
	var it := (load(M + model + ".glb") as PackedScene).instantiate() as Node3D
	GlimmerPhoto.dress(it, model)
	var box := AABB()
	for n in it.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (n as MeshInstance3D).transform * (n as MeshInstance3D).mesh.get_aabb()
		box = b if not box.has_volume() else box.merge(b)
	var k := size / box.get_longest_axis_size()
	hold.add_child(it)
	if model == "lantern":
		_lamp_box = box
		_lamp_scale = k
	it.transform = _bone_rest(bone).affine_inverse() * at * Transform3D(Basis.from_scale(Vector3.ONE * k), -box.get_center() * k)
	return it


func play(n: String, blend := 0.12, speed := 1.0) -> void:
	if n == _now:
		return
	_now = n
	anim.play(n, blend, speed)
	_hand.visible = n == "dig"
	_back.visible = n != "dig"


## How long one turn of the animation playing now should last, in seconds (0: its own time).
func pace(seconds := 0.0) -> void:
	anim.speed_scale = anim.current_animation_length / seconds if seconds > 0.0 else 1.0


## The middle of a fist, in the world.
func hand_at(bone: String) -> Vector3:
	return skeleton.global_transform * (skeleton.get_bone_global_pose(skeleton.find_bone(_real(bone))) * Vector3(0, 0.075, 0))


## Hangs the lantern by its handle from a point in the world, whatever the hand does.
func hang_lantern(at: Transform3D) -> void:
	lantern.global_transform = at * Transform3D(Basis.from_scale(Vector3.ONE * _lamp_scale), Vector3(-_lamp_box.get_center().x, -_lamp_box.end.y, -_lamp_box.get_center().z) * _lamp_scale)
