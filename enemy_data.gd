class_name EnemyData
extends Resource

const Attack = preload("res://enemy_attack.gd")

@export var id := ""
@export var title := ""
@export var max_hp := 300
@export var speed := 70.0
## 相对招式距离：进入此范围后可以抬手，等待期间过近则退开。
@export_range(0.1, 1, 0.05) var approach_ratio := 0.8
@export_range(0, 1, 0.05) var backoff_ratio := 0.45
## 整体缩放，影响外观、血条和受击框。
@export_range(0.5, 3.0, 0.05) var body_scale := 1.0
## 4×4 像素动作图集，每格 128×128，朝右，脚底锚点 (56, 124)。
@export var sprite_sheet: Texture2D
@export var color := Color("8a4a3c")
@export var accent := Color("e0b45a")
@export var hurtbox_size := Vector2(36, 85)
## 抵抗打断时不后仰，显示霸体闪光。打断等级由招式决定。
@export var armor := false
@export var launch_immune := false
@export var stun_time := 0.35
## 两次出招之间的最短间隔。
@export var cooldown := 1.2
@export var spawn_time := 0.35
## 在血条上方显示名称，通常用于首领。
@export var show_name := false
@export var attacks: Array[Attack] = []
@export_group("第二阶段")
## 剩余生命比例达到此值时切换一次，0 关闭。
@export_range(0, 0.95, 0.05) var phase_two_at := 0.0
@export_range(0.1, 1, 0.05) var phase_two_cooldown_scale := 1.0
@export var phase_two_color := Color("cf3838")

func valid() -> bool:
	if id.is_empty() or title.is_empty() or max_hp <= 0 or speed <= 0 or body_scale <= 0:
		return false
	if sprite_sheet and sprite_sheet.get_size() != Vector2(512, 512):
		return false
	if not (0.1 <= approach_ratio and approach_ratio <= 1 and 0 <= backoff_ratio and backoff_ratio <= approach_ratio):
		return false
	if not (0 <= phase_two_at and phase_two_at < 1 and 0.1 <= phase_two_cooldown_scale and phase_two_cooldown_scale <= 1):
		return false
	if hurtbox_size.x <= 0 or hurtbox_size.y <= 0 or stun_time < 0 or cooldown < 0 or spawn_time < 0:
		return false
	if attacks.is_empty():
		return false
	for attack in attacks:
		if not attack or not attack.valid():
			return false
	return true
