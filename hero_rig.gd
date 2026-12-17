@abstract
class_name HeroRig
extends Skeleton2D

## 大厅预览与实战共用当前招式的时间轴。
var current_skill: SkillData
var echo_color := Color("ff4674")

## 返回 0 表示未实现该防御动作。已实现的动作由 combat 采样。
func defense_duration(_key: StringName) -> float:
	return 0.0

## travel 为本次物理帧在地面移动的逻辑像素数。
@abstract func locomotion(dt: float, travel: float, altitude: float) -> void
@abstract func combat(dt: float, key: StringName, t: float, elapsed: float, altitude: float, contact: float) -> void
@abstract func echo() -> void
