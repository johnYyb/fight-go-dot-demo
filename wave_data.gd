class_name WaveData
extends Resource

const Spawn = preload("res://spawn_data.gd")

## 英雄走到这个世界坐标时锁定镜头并刷出敌人。
@export var trigger_x := 600.0
## 战斗开始时在屏幕上方显示的文字，留空则不显示。
@export var banner := ""
@export var spawns: Array[Spawn] = []

func valid() -> bool:
	if spawns.is_empty() or trigger_x <= 0:
		return false
	for spawn in spawns:
		if not spawn or not spawn.valid():
			return false
	return true
