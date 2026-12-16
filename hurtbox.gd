class_name Hurtbox
extends Node2D

## 受击框：节点位置为脚底中心，receiver 需实现 take_hit(amount, push, source) -> bool。
const GROUP := &"hurtboxes"

@export var size := Vector2(36, 85)
@export var team := 0
var receiver: Object

func _enter_tree() -> void:
	add_to_group(GROUP)

func rect() -> Rect2:
	return Rect2(global_position + Vector2(-size.x / 2, -size.y), size)

static func opponents(tree: SceneTree, own_team: int) -> Array[Hurtbox]:
	var result: Array[Hurtbox] = []
	for node in tree.get_nodes_in_group(GROUP):
		var box := node as Hurtbox
		if box and box.team != own_team and is_instance_valid(box.receiver):
			result.append(box)
	return result
