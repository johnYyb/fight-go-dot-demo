class_name StageData
extends Resource

const Wave = preload("res://wave_data.gd")

@export var id := ""
@export var title := ""
@export var backdrop: Texture2D
## 背景每 640 像素重复一次，相邻两张左右镜像以保证衔接。
@export var length := 2400.0
@export var spawn_x := 160.0
@export_range(1, 6) var max_attackers := 2
@export var waves: Array[Wave] = []

func valid() -> bool:
	if id.is_empty() or title.is_empty() or not backdrop or length < 960 or waves.is_empty() or max_attackers < 1:
		return false
	var last := spawn_x
	for wave in waves:
		if not wave or not wave.valid() or wave.trigger_x <= last or wave.trigger_x > length - 320:
			return false
		last = wave.trigger_x
	return spawn_x >= 44 and spawn_x < length
