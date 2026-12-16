class_name SpawnData
extends Resource

const Config = preload("res://enemy_data.gd")
enum Side { LEFT = -1, RIGHT = 1 }

@export var enemy: Config
@export var side := Side.RIGHT
## 波次开始后延迟多少秒出现。
@export_range(0, 30, 0.1) var delay := 0.0

func valid() -> bool:
	return enemy != null and enemy.valid() and side in Side.values() and delay >= 0
