class_name HitEffectData
extends Resource

@export var hitstop := 0.05
@export var shake_strength := 2.0
@export var shake_duration := 0.05
## 负数根据击退强度决定，0 关闭镜头推进。
@export_range(-1, 6, 0.5, "suffix:%") var zoom_percent := -1.0
@export var hit_flash := 0.11
@export var burst_size := 0.0
@export var hit_sound: AudioStream
## -1 继承原招式击退和目标默认硬直。
@export var knockback := -1
@export var hit_stun := -1.0
## 初速度，正数击飞；下砸只对已浮空的目标生效。
@export var knockup := 0.0
@export var slam := false

func valid() -> bool:
	if not (-1 <= zoom_percent and zoom_percent <= 6):
		return false
	for value: float in [hitstop, shake_strength, shake_duration, hit_flash, burst_size, knockup]:
		if not is_finite(value) or value < 0:
			return false
	return knockback >= -1 and (hit_stun == -1 or (is_finite(hit_stun) and hit_stun >= 0)) and not (slam and knockup > 0)
