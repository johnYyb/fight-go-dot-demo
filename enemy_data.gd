class_name EnemyData
extends Resource

const Attack = preload("res://enemy_attack.gd")

@export var id := ""
@export var title := ""
@export var max_hp := 300
@export var speed := 70.0
## 整体缩放，影响外观、血条和受击框。
@export_range(0.5, 3.0, 0.05) var body_scale := 1.0
@export var color := Color("8a4a3c")
@export var accent := Color("e0b45a")
@export var hurtbox_size := Vector2(36, 85)
## 出招期间不会被普通攻击打断，也不会被击退；完美防反仍然有效。
@export var armor := false
@export var launch_immune := false
@export var stun_time := 0.35
## 两次出招之间的最短间隔。
@export var cooldown := 1.2
@export var spawn_time := 0.35
## 在血条上方显示名称，通常用于首领。
@export var show_name := false
@export var attacks: Array[Attack] = []

func valid() -> bool:
	if id.is_empty() or title.is_empty() or max_hp <= 0 or speed <= 0 or body_scale <= 0:
		return false
	if hurtbox_size.x <= 0 or hurtbox_size.y <= 0 or stun_time < 0 or cooldown < 0 or spawn_time < 0:
		return false
	if attacks.is_empty():
		return false
	for attack in attacks:
		if not attack or not attack.valid():
			return false
	return true
