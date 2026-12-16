@abstract
class_name HeroRig
extends Skeleton2D

## 大厅预览与实战共用当前招式的时间轴。
var current_skill: SkillData
var echo_color := Color("ff4674")

## travel 为本次物理帧在地面移动的逻辑像素数。
@abstract func locomotion(dt: float, travel: float, altitude: float) -> void
@abstract func combat(dt: float, key: StringName, t: float, elapsed: float, altitude: float, contact: float) -> void
@abstract func echo() -> void
