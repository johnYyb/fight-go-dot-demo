class_name EnemyAttack
extends Resource

@export var title := ""
## 抬手预警时间，玩家用来防反或闪避。
@export_range(0.1, 3.0, 0.05) var windup := 0.55
@export_range(0.1, 3.0, 0.05) var recover := 0.6
## 正常收招期间向出招反方向移动的距离，被打断则停止。
@export_range(0, 120, 1) var retreat_distance := 0.0
@export var damage := 60
@export_range(1, 12) var hit_count := 1
## 相邻两次命中的间隔，包含上一段的挥击时间。
@export_range(0.2, 3.0, 0.01) var hit_interval := 0.4
## 判定距离，从敌人中心向前计算。
@export var reach := 54.0
@export var attack_box: AttackBox
@export var push := 14
## 仅大招能打断重击。与能否格挡相互独立。
@export var heavy := false
## 无法被防御或防反，只能闪避或跳跃躲开。
@export var unblockable := false
## 多个攻击之间的随机权重。
@export_range(0.0, 10.0, 0.1) var weight := 1.0
@export_range(0.1, 10, 0.1) var phase_two_weight_scale := 1.0

func valid() -> bool:
	if not (0 <= retreat_distance and retreat_distance <= 120 and 0.1 <= phase_two_weight_scale and phase_two_weight_scale <= 10):
		return false
	if hit_count < 1 or hit_count > 12 or (hit_count > 1 and not (hit_interval >= 0.2 and hit_interval <= 3.0)):
		return false
	return windup > 0 and recover > 0 and damage > 0 and reach > 0 and weight > 0 and (not attack_box or (attack_box.valid() and attack_box.keyframes.is_empty()))
