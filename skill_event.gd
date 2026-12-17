class_name SkillEvent
extends Resource

enum Kind { DASH, MELEE, PROJECTILE, AREA, RETURNING_DISC, STEER, OFFSET, VOLLEY, CLIP, SEAL, SLASH, IMPACT }

@export var kind := Kind.MELEE
## 相对动作时长，-1 使用技能的 contact / active_end。瞬发弹道只使用 start。
@export_range(-1, 1, 0.001) var start := -1.0
@export_range(-1, 1, 0.001) var end := -1.0
## 相对于技能基础伤害的倍率。
@export var damage_scale := 1.0
@export var push := 0
@export var attack_box: AttackBox
@export var hit_effect: HitEffectData
@export var heavy := false
@export_group("位移")
@export var travel := 0.0
## 非负时，从动作起点向最近的前方目标靠近，保留指定间距。
@export var stop_gap := -1.0
@export var offset := Vector2.ZERO
@export var move_scale := 0.65
@export_group("弹道")
@export_enum("horizontal", "vertical") var style := "horizontal"
## 自定义弹体以贴图中心为原点，替代默认剑气和花瓣。
@export var projectile_texture: Texture2D
@export var projectile_origin := Vector2(18, -53)
@export var landings: Array[int] = []
@export var interval := 0.09
@export var recoil := Vector2.ZERO
@export var recoil_seconds := 0.095
@export_group("动画")
@export var clip: StringName
@export_group("范围攻击")
## 在事件区间内等距采样，每段在各自区间的中点判定。
@export_range(1, 100) var count := 1

func valid(contact: float, active_end: float, cancel_from: float) -> bool:
	if (attack_box and not attack_box.valid()) or (hit_effect and not hit_effect.valid()):
		return false
	var first := contact if start == -1 else start
	var last := active_end if end == -1 else end
	if first < 0 or first > cancel_from or damage_scale < 0 or kind not in Kind.values():
		return false
	if kind in [Kind.PROJECTILE, Kind.VOLLEY] and not projectile_origin.is_finite():
		return false
	if kind == Kind.PROJECTILE:
		return style in ["horizontal", "vertical"]
	if kind == Kind.VOLLEY:
		return not landings.is_empty() and interval > 0 and recoil_seconds > 0
	if kind == Kind.CLIP:
		return clip != &""
	if kind == Kind.DASH and stop_gap >= 0 and travel < 0:
		return false
	if kind in [Kind.SLASH, Kind.IMPACT]:
		return true
	return last > first and last <= cancel_from and count > 0
