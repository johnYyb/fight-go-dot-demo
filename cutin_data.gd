class_name CutinData
extends Resource

enum Style { SLIDE_FADE, FADE, ZOOM_FADE }

@export var enabled := true
@export var portrait: Texture2D
## 留空时使用技能名称。
@export var title := ""
@export var title_color := Color("fff2c9")
@export_range(8, 48, 1) var font_size := 18
## 相对游戏画面左上角的逻辑像素坐标。
@export var position := Vector2(8, 186)
@export var portrait_center := Vector2(128, 28)
@export_range(0.01, 4, 0.01) var portrait_scale := 0.31
@export var title_offset := Vector2(147, 40)
@export var animation := Style.SLIDE_FADE
@export_range(0.05, 5, 0.05) var duration := 0.65
@export var pause_combat := true

func valid() -> bool:
	return not enabled or (portrait != null and duration > 0 and portrait_scale > 0 and font_size > 0 and animation in Style.values())
