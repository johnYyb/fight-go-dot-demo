class_name SkillData
extends Resource

const Event = preload("res://skill_event.gd")
const Clip = preload("res://animation_data.gd")
const Cutin = preload("res://cutin_data.gd")
enum Trail { NONE, ARC, RISING, FLAT, THRUST }

@export var title: String
@export var icon: Texture2D
## 不配置时直接播放招式。
@export var cutin: Cutin
## 留空时使用技能 ID；新技能可复用已有动画。
@export var animation: StringName
## 原生动画库在大厅的动作包围框，原点为脚底；留空使用默认预览。
@export var preview_bounds := Rect2()
@export var timeline: Array[Event] = []
@export var loop_frame_seconds := 0.0
@export_range(0.01, 10, 0.01) var duration := 0.34
@export var cooldown := 0.0
## 动作总时长的比例：起手结束、判定结束、允许取消。
@export_range(0, 1) var contact := 0.4
@export_range(0, 1) var active_end := 0.7
@export_range(0, 1) var cancel_from := 0.7
## -1 沿用通用取消点。闪避默认可立即打断非大招。
@export_range(-1, 1, 0.01) var move_cancel_from := -1.0
@export_range(-1, 1, 0.01) var jump_cancel_from := -1.0
@export_range(-1, 1, 0.01) var guard_cancel_from := -1.0
@export_range(-1, 1, 0.01) var dodge_cancel_from := -1.0
@export var ratio := 1.0
@export var reach := 76.0
@export var distance := 13.0
## 普攻蓄势时的视觉回拉距离，不改变攻击框。
@export_range(0, 16, 0.5) var windup_pixels := 5.0
@export var push := 13
@export var attack_box: AttackBox
@export var hit_effect: HitEffectData
## 整招按重击结算。多段招式可只在特定事件上标记重击。
@export var heavy := false
@export var allow_air := false
@export var hover := false
@export var dive := false
## 允许空中技能插入已有的空中追击链。
@export var preserve_follow := false
@export var speed := 0.0
## 普攻刀光形状，仅对连段动作生效。
@export var trail := Trail.ARC
## 动作全程不受伤害，例如闪避或部分大招。
@export var invulnerable := false
## 动作期间背景的调色，白色表示不变。
@export var screen_tint := Color.WHITE
@export_group("同键追击")
## 下一段的技能 ID，留空表示本段结束。窗口从本段起手开始计秒。
@export var follow_up: StringName
@export var follow_open := 0.35
@export var follow_close := 1.0

func cancel_point(command: StringName, ultimate: bool) -> float:
	match command:
		&"move":
			return move_cancel_from if move_cancel_from >= 0 else cancel_from
		&"jump":
			return jump_cancel_from if jump_cancel_from >= 0 else cancel_from
		&"guard":
			return guard_cancel_from if guard_cancel_from >= 0 else cancel_from
		&"dodge":
			if dodge_cancel_from >= 0:
				return dodge_cancel_from
			return cancel_from if ultimate else 0.0
	return cancel_from

func valid_timeline(has_disc: bool) -> bool:
	var disc_count := 0
	var last_clip := 0.0
	for event in timeline:
		if not event or not event.valid(contact, active_end, cancel_from):
			return false
		if event.kind in [Event.Kind.AREA, Event.Kind.IMPACT, Event.Kind.PROJECTILE, Event.Kind.VOLLEY, Event.Kind.RETURNING_DISC]:
			var box := event.attack_box if event.attack_box else attack_box
			if box and not box.keyframes.is_empty():
				return false
		if event.kind in [Event.Kind.PROJECTILE, Event.Kind.VOLLEY] and speed <= 0:
			return false
		var first := contact if event.start < 0 else event.start
		if event.kind == Event.Kind.VOLLEY and first * duration + (event.landings.size() - 1) * event.interval > cancel_from * duration:
			return false
		if event.kind == Event.Kind.CLIP:
			if first <= last_clip or first >= 1:
				return false
			last_clip = first
		if event.kind == Event.Kind.RETURNING_DISC:
			disc_count += 1
			if not has_disc or disc_count > 1:
				return false
	return not timeline.is_empty()

func clip_at(key: StringName, t: float) -> StringName:
	for event in timeline:
		if event.kind == Event.Kind.CLIP and t >= (contact if event.start < 0 else event.start):
			key = event.clip
	return key

func clip_range(t: float) -> Vector2:
	var first := 0.0
	var last := 1.0
	for event in timeline:
		if event.kind != Event.Kind.CLIP:
			continue
		var at := contact if event.start < 0 else event.start
		if at > t:
			last = at
			break
		first = at
	return Vector2(first, last)

func frame_at(t: float, animation_data: Clip) -> int:
	var span := clip_range(t)
	var interval := loop_frame_seconds if loop_frame_seconds > 0 else (span.y - span.x) * duration / animation_data.count()
	return animation_data.frame_at((t - span.x) * duration, interval, loop_frame_seconds > 0)
