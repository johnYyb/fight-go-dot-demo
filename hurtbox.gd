class_name Hurtbox
extends Node2D

enum Tier { NORMAL, HEAVY, ULTIMATE }
signal control_changed(active: bool)

## 脚底中心；英雄造成的伤害还会携带可选的 HitEffectData。
const GROUP := &"hurtboxes"

@export var size := Vector2(36, 85)
@export var team := 0
var receiver: Object
var controlled := false:
	set(value):
		if controlled != value:
			controlled = value
			control_changed.emit(value)

func _enter_tree() -> void:
	add_to_group(GROUP)

func _exit_tree() -> void:
	controlled = false

func rect() -> Rect2:
	return Rect2(global_position + Vector2(-size.x / 2, -size.y), size)

static func opponents(tree: SceneTree, own_team: int) -> Array[Hurtbox]:
	var result: Array[Hurtbox] = []
	for node in tree.get_nodes_in_group(GROUP):
		var box := node as Hurtbox
		if box and box.team != own_team and is_instance_valid(box.receiver):
			result.append(box)
	return result
