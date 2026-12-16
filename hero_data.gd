class_name HeroData
extends Resource

const Category = preload("res://category_data.gd")
const Skill = preload("res://skill_data.gd")
const Clip = preload("res://animation_data.gd")
const Rig = preload("res://hero_rig.gd")
enum AnimationMode { FRAMES, SKELETON }
const SETTINGS := "user://combat.cfg"
const RESERVED: Array[StringName] = [&"", &"idle", &"run", &"attack", &"dodge", &"hurt", &"death", &"jump", &"guard"]
@export var id: String
@export var title: String
@export var portrait: Texture2D
@export var accent := Color("ffb424")
@export var categories: Array[Category] = []
@export_group("属性")
@export var max_hp := 1000
@export var power := 100
## 双击方向键后的跑速。
@export var speed := 180.0
@export_range(0.1, 1.0, 0.05) var walk_ratio := 0.5
@export var jump_speed := 420.0
@export var gravity := 1120.0
@export var acceleration := 3600.0
@export var braking := 5400.0
@export_range(1.0, 5.0, 0.1) var turn_boost := 2.5
@export_range(0.0, 1.0, 0.05) var dodge_burst := 0.65
@export var dodge_roll := false
## 空中普攻时的最大下落速度，用于延长滞空。
@export var air_attack_fall_speed := 145.0
@export var hurtbox_size := Vector2(36, 85)
@export_group("动画")
## FRAMES 读取动作资源；SKELETON 实例化当前英雄绑定的 HeroRig 子类。
@export var animation_mode := AnimationMode.FRAMES
@export var rig_script: GDScript
@export_range(0.001, 5.0, 0.001) var rig_scale := 0.084
@export_range(0.001, 5.0, 0.001) var preview_scale := 0.136
var use_rig: bool:
	get:
		return animation_mode == AnimationMode.SKELETON
@export var animations: Dictionary[StringName, Clip] = {}
var _legacy_clips: Dictionary[StringName, Clip] = {}
## 兼容旧单行图集；同名的 animations 配置优先。
@export var sheets: Dictionary[StringName, Texture2D] = {}
@export var frames: Dictionary[StringName, int] = {}
## 逐帧精灵相对脚底的偏移。
@export var sprite_offset := Vector2(0, -47)
@export var disc: Texture2D
@export_group("招式")
@export var petal_effects := false
@export var combo: Array[StringName] = [&"attack1", &"attack2", &"attack3"]
@export var skill_one: StringName
@export var skill_two: StringName
@export var ultimate: StringName
@export var skills: Dictionary[StringName, Skill] = {}
@export var input_buffer := 0.15
@export_group("防反")
@export_range(0.1, 0.5, 0.05) var parry_window := 0.3
@export_range(0.1, 2, 0.1) var immunity := 0.8
@export var auto_counter := false
@export var counter_window := 0.8
@export var counter_ratio := 5.0
@export var parry_rage := 15
@export_range(0, 1) var reduction := 0.7
@export var guard_max := 100.0
@export var guard_regen := 35.0
@export var retry_delay := 0.3
## 完美防反时，攻击者陷入硬直的秒数。
@export var parry_stun := 0.8
## 受伤后不会再次受伤的秒数，包含受击硬直本身。
@export var hurt_grace := 0.9

## 输入动作名 → 技能 ID，按键本身在项目设置的 InputMap 中配置；顺序即技能栏顺序。
func bindings() -> Dictionary:
	return {&"dodge": &"dodge", &"skill_one": skill_one, &"skill_two": skill_two, &"ultimate": ultimate, &"attack": &"attack"}

func _number(config: ConfigFile, key: String, fallback: float) -> float:
	var value = config.get_value(id, key, fallback)
	return float(value) if typeof(value) in [TYPE_FLOAT, TYPE_INT] else fallback

func preferences() -> Dictionary:
	var config := ConfigFile.new()
	var err := config.load(SETTINGS)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_error(error_string(err))
	var automatic = config.get_value(id, "auto", auto_counter)
	return {
		"window": clampf(_number(config, "window", parry_window), 0.1, 0.5),
		"immunity": clampf(_number(config, "immunity", immunity), 0.1, 2.0),
		"auto": automatic if typeof(automatic) == TYPE_BOOL else auto_counter
	}

func save_preferences(window: float, seconds: float, automatic: bool) -> Error:
	var config := ConfigFile.new()
	var err := config.load(SETTINGS)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		return err
	config.set_value(id, "window", window)
	config.set_value(id, "immunity", seconds)
	config.set_value(id, "auto", automatic)
	return config.save(SETTINGS)

func create_rig() -> Rig:
	return rig_script.new() as Rig

func _valid_rig() -> bool:
	if not rig_script or not rig_script.can_instantiate() or rig_scale <= 0 or preview_scale <= 0:
		return false
	var base := rig_script.get_base_script()
	while base:
		if base == Rig:
			return true
		base = base.get_base_script()
	return false

func _fail(reason: String) -> bool:
	push_error("英雄配置 %s：%s" % [id if not id.is_empty() else resource_path, reason])
	return false

func valid() -> bool:
	if animation_mode not in AnimationMode.values() or (use_rig and not _valid_rig()):
		return _fail("动画模式无效或未绑定可实例化的 HeroRig 脚本")
	if id.is_empty() or title.is_empty() or not portrait:
		return _fail("id、title、portrait 均为必填")
	if combo.is_empty():
		return _fail("combo 不能为空")
	if max_hp <= 0 or guard_max <= 0 or speed <= 0 or acceleration <= 0 or braking <= 0:
		return _fail("生命、防御值、速度和加减速必须大于 0")
	if hurtbox_size.x <= 0 or hurtbox_size.y <= 0:
		return _fail("hurtbox_size 必须大于 0")
	if not (turn_boost >= 1 and turn_boost <= 5 and dodge_burst >= 0 and dodge_burst <= 1):
		return _fail("turn_boost 应为 1–5，dodge_burst 应为 0–1")
	var slots := [skill_one, skill_two, ultimate]
	var required: Array[StringName] = [&"idle", &"run", &"hurt", &"death", &"dodge"]
	for key in slots:
		if key in RESERVED or key in combo or slots.count(key) > 1:
			return _fail("技能槽 ID「%s」为空、重复或使用了保留名称" % key)
		var current: StringName = key
		var chain: Array[StringName] = []
		while current != &"":
			if current in chain or current in RESERVED or current in combo or (current != key and current in slots):
				return _fail("技能「%s」的追击段「%s」循环引用或与其他入口冲突" % [key, current])
			chain.append(current)
			var part := skills.get(current) as Skill
			if not part or not part.valid_timeline(disc != null):
				return _fail("技能「%s」缺失或时间轴无效" % current)
			if part.follow_up != &"" and not (is_finite(part.follow_close) and 0 <= part.follow_open and part.follow_open < part.follow_close):
				return _fail("技能「%s」追击窗口无效，需要 0 ≤ follow_open < follow_close" % current)
			for event in part.timeline:
				if event.kind == Skill.Event.Kind.CLIP and not use_rig and not _valid_sheet(animation_for(event.clip)):
					return _fail("时间轴动作无效，请检查图集、行列、帧数、帧时长及缩放：%s" % event.clip)
			current = part.follow_up
		required.append_array(chain)
	required.append_array(combo)
	for key in required:
		var clip := animation_for(key)
		if not use_rig and not _valid_sheet(clip):
			return _fail("动作无效，请检查图集、行列、帧数、帧时长及缩放：%s" % clip)
		if key in [&"idle", &"run"]:
			continue
		var skill := skills.get(key) as Skill
		if not skill:
			return _fail("缺少动作配置：%s" % key)
		if not (0 <= skill.windup_pixels and skill.windup_pixels <= 16):
			return _fail("动作「%s」蓄势距离应为 0–16 像素" % key)
		if (skill.attack_box and not skill.attack_box.valid()) or (skill.hit_effect and not skill.hit_effect.valid()):
			return _fail("动作「%s」的攻击框或命中反馈无效" % key)
		if (skill.hover and skill.dive) or ((skill.hover or skill.dive or skill.preserve_follow) and not skill.allow_air):
			return _fail("动作「%s」的空中技能选项冲突" % key)
		if skill.duration <= 0 or skill.contact > skill.active_end or skill.active_end > skill.cancel_from:
			return _fail("动作「%s」时序无效，需要 contact ≤ active_end ≤ cancel_from" % key)
		if skill.cutin and not skill.cutin.valid():
			return _fail("技能「%s」的特写配置无效" % key)
	for key in bindings().values():
		if not skills.get(key) or not skills[key].icon:
			return _fail("技能栏「%s」缺少配置或图标" % key)
	if categories.has(null):
		return _fail("categories 含有空项")
	return true

func animation_for(key: StringName) -> StringName:
	if skills.get(key) and skills[key].animation != &"":
		return skills[key].animation
	return key

func _valid_sheet(clip: StringName) -> bool:
	var config := frame_data(clip)
	return config != null and config.valid()

func frame_data(clip: StringName) -> Clip:
	if animations.has(clip):
		return animations[clip]
	if not sheets.get(clip) or not frames.has(clip):
		return null
	if not _legacy_clips.has(clip):
		var config := Clip.new()
		config.loop = clip in [&"idle", &"run"]
		_legacy_clips[clip] = config
	var legacy := _legacy_clips[clip]
	legacy.texture = sheets[clip]
	legacy.columns = frames[clip]
	return legacy
