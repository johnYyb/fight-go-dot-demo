class_name AnimationData
extends Resource

@export var texture: Texture2D
@export_range(1, 16384) var columns := 1
@export_range(1, 16384) var rows := 1
## 0 表示使用图集的全部格子。
@export_range(0, 16384, 1, "or_greater") var frame_count := 0
## 每帧秒数。留空时使用等间隔播放。
@export var frame_durations: Array[float] = []
@export var loop := false
@export var offset := Vector2.ZERO
@export var scale := 1.0
@export var flip_h := false

func count() -> int:
	return columns * rows if frame_count == 0 else frame_count

func valid() -> bool:
	if not texture or columns < 1 or rows < 1 or scale <= 0 or not is_finite(scale) or not offset.is_finite():
		return false
	if texture.get_width() % columns != 0 or texture.get_height() % rows != 0:
		return false
	if count() < 1 or count() > columns * rows:
		return false
	if not frame_durations.is_empty() and frame_durations.size() != count():
		return false
	for seconds in frame_durations:
		if seconds <= 0 or not is_finite(seconds):
			return false
	return true

func frame_at(seconds: float, uniform_seconds: float, repeat_uniform := false) -> int:
	if frame_durations.is_empty():
		var index := int(seconds / uniform_seconds)
		return index % count() if loop or repeat_uniform else mini(index, count() - 1)
	if loop:
		var period := 0.0
		for duration in frame_durations:
			period += duration
		seconds = fposmod(seconds, period)
	var boundary := 0.0
	for i in frame_durations.size():
		boundary += frame_durations[i]
		if seconds < boundary:
			return i
	return count() - 1

func apply(sprite: Sprite2D, index: int, center: Vector2, facing: int, zoom := 1.0) -> void:
	sprite.texture = texture
	sprite.hframes = columns
	sprite.vframes = rows
	sprite.frame = mini(index, count() - 1)
	sprite.flip_h = (facing < 0) != flip_h
	sprite.position = center + Vector2(offset.x * facing, offset.y) * zoom
	sprite.scale = Vector2.ONE * scale * zoom
