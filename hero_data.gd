class_name HeroData
extends Resource

const Category = preload("res://category_data.gd")
const Skill = preload("res://skill_data.gd")
const Clip = preload("res://animation_data.gd")
const Rig = preload("res://hero_rig.gd")
enum AnimationMode { FRAMES, SKELETON, LIBRARY }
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
## 默认跑速，按住行走键时乘以 walk_ratio。
@export var speed := 180.0
@export_range(0.1, 1.0, 0.05) var walk_ratio := 0.5
@export var jump_speed := 420.0
@export var gravity := 1120.0
@export_range(1, 3, 0.05) var fall_gravity_scale := 1.55
@export_range(0.1, 1, 0.05) var jump_cut_ratio := 0.55
@export_range(0, 1, 0.05) var attack_inertia := 0.55
## 地面普攻前进或接段时，最多额外补足的距离。0 关闭。
@export_range(0, 16, 1) var attack_assist := 0.0
@export var acceleration := 3600.0
@export var braking := 5400.0
@export_range(1.0, 5.0, 0.1) var turn_boost := 2.5
@export_range(0.0, 1.0, 0.05) var dodge_burst := 0.65
@export var dodge_roll := false
## 空中普攻时的最大下落速度，用于延长滞空。
@export var air_attack_fall_speed := 145.0
## 每段空中普攻首次命中后，减缓下落的战斗秒数。0 关闭。
@export_range(0, 0.2, 0.01) var air_hit_slow := 0.1
@export var hurtbox_size := Vector2(36, 85)
@export_group("动画")
## 出招重心、命中回弹与受击惯性的表现倍率，不影响判定。
@export_range(0, 1.5, 0.05) var combat_weight := 1.0
## FRAMES 读取图集，SKELETON 创建程序骨架，LIBRARY 采样原生动画库。
@export var animation_mode := AnimationMode.FRAMES
@export var animation_library: AnimationLibrary
## 可选的纯表现 Node2D 场景。留空时提供一个名为 Body 的 Sprite2D。
@export var visual_scene: PackedScene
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
## 大招实际命中后定住目标，动作结束或中断时解除。
@export var ultimate_lock := true
@export var skills: Dictionary[StringName, Skill] = {}
@export var input_buffer := 0.15
@export_group("防反")
@export_range(0.1, 0.5, 0.05) var parry_window := 0.3
@export_range(0.1, 2, 0.1) var immunity := 0.8
@export var auto_counter := false
@export var counter_skill: StringName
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

func create_model() -> Node2D:
	if visual_scene:
		var instance := visual_scene.instantiate()
		if not instance is Node2D:
			if instance:
				instance.free()
			return null
		# 编辑器预览用的播放器不能与战斗时钟同时驱动模型。
		for child in instance.get_children():
			if child is AnimationPlayer:
				child.free()
		return instance
	var model := Node2D.new()
	var sprite := Sprite2D.new()
	sprite.name = "Body"
	sprite.position = sprite_offset
	model.add_child(sprite)
	return model

func _validate_library() -> bool:
	if not animation_library or (visual_scene and not visual_scene.can_instantiate()):
		return _fail("LIBRARY 需要 AnimationLibrary 和可实例化的表现模型")
	var model := create_model()
	if not model:
		return _fail("visual_scene 的根节点必须为 Node2D")
	var issue := _track_issue(model)
	model.free()
	if not issue.is_empty():
		return _fail(issue)
	return true

func _track_issue(model: Node2D) -> String:
	for key in animation_library.get_animation_list():
		var animation := animation_library.get_animation(key)
		if not animation or animation.length <= 0 or not is_finite(animation.length):
			return "动画「%s」时长无效" % key
		for i in animation.get_track_count():
			if not animation.track_is_enabled(i):
				continue
			var path := animation.track_get_path(i)
			if animation.track_get_type(i) not in [Animation.TYPE_VALUE, Animation.TYPE_BEZIER]:
				return "动画「%s」只支持属性和贝塞尔轨道：%s" % [key, path]
			var names := path.get_concatenated_names()
			if path.is_absolute() or ".." in names.split("/") or path.get_subname_count() == 0:
				return "动画「%s」轨道必须指向表现模型内的属性：%s" % [key, path]
			var target := model.get_node_or_null(NodePath(names))
			if not target or not (path.get_subname(0) in target) or path.get_subname(0) == &"script":
				return "动画「%s」轨道目标无效：%s" % [key, path]
	return ""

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
	if animation_mode == AnimationMode.LIBRARY and not _validate_library():
		return false
	if animation_mode == AnimationMode.FRAMES:
		for key in [&"guard_start", &"guard", &"guard_hit", &"parry"]:
			if (animations.has(key) or sheets.has(key) or frames.has(key)) and not _valid_clip(key):
				return _fail("防御动画「%s」的图集或帧配置无效" % key)
	if id.is_empty() or title.is_empty() or not portrait:
		return _fail("id、title、portrait 均为必填")
	if combo.is_empty():
		return _fail("combo 不能为空")
	if max_hp <= 0 or guard_max <= 0 or speed <= 0 or acceleration <= 0 or braking <= 0:
		return _fail("生命、防御值、速度和加减速必须大于 0")
	if hurtbox_size.x <= 0 or hurtbox_size.y <= 0:
		return _fail("hurtbox_size 必须大于 0")
	if not (0 <= combat_weight and combat_weight <= 1.5):
		return _fail("combat_weight 应为 0–1.5")
	if not (turn_boost >= 1 and turn_boost <= 5 and dodge_burst >= 0 and dodge_burst <= 1):
		return _fail("turn_boost 应为 1–5，dodge_burst 应为 0–1")
	if not (1 <= fall_gravity_scale and fall_gravity_scale <= 3 and 0.1 <= jump_cut_ratio and jump_cut_ratio <= 1 and 0 <= attack_inertia and attack_inertia <= 1):
		return _fail("下落重力倍率、短跳比例或普攻惯性超出范围")
	if not (0 <= attack_assist and attack_assist <= 16):
		return _fail("普攻补步距离应为 0–16 像素")
	if not (0 <= air_hit_slow and air_hit_slow <= 0.2):
		return _fail("空中命中减速时间应为 0–0.2 秒")
	var slots := [skill_one, skill_two, ultimate]
	var required: Array[StringName] = [&"idle", &"run", &"hurt", &"death", &"dodge"]
	if counter_skill != &"":
		if counter_skill in RESERVED or counter_skill in combo or counter_skill in slots:
			return _fail("独立防反不能使用保留名称、普攻段或技能槽 ID")
		required.append(counter_skill)
	for key in slots:
		if key in RESERVED or key in combo or slots.count(key) > 1:
			return _fail("技能槽 ID「%s」为空、重复或使用了保留名称" % key)
		var current: StringName = key
		var chain: Array[StringName] = []
		while current != &"":
			if current in chain or current in RESERVED or current in combo or current == counter_skill or (current != key and current in slots):
				return _fail("技能「%s」的追击段「%s」循环引用或与其他入口冲突" % [key, current])
			chain.append(current)
			var part := skills.get(current) as Skill
			if not part or not part.valid_timeline(disc != null):
				return _fail("技能「%s」缺失或时间轴无效" % current)
			if part.follow_up != &"" and not (is_finite(part.follow_close) and 0 <= part.follow_open and part.follow_open < part.follow_close):
				return _fail("技能「%s」追击窗口无效，需要 0 ≤ follow_open < follow_close" % current)
			current = part.follow_up
		required.append_array(chain)
	required.append_array(combo)
	for key in required:
		var clip := animation_for(key)
		if not _valid_clip(clip):
			return _fail("动作缺失或无效，请检查动画库或图集配置：%s" % clip)
		if key in [&"idle", &"run"]:
			continue
		var skill := skills.get(key) as Skill
		if not skill:
			return _fail("缺少动作配置：%s" % key)
		if key in combo or key == counter_skill:
			if skill.follow_up != &"" or (not skill.timeline.is_empty() and not skill.valid_timeline(disc != null)):
				return _fail("普攻或防反「%s」时间轴无效，不能设置同键追击" % key)
		for event in skill.timeline:
			if event and event.kind == Skill.Event.Kind.CLIP and not _valid_clip(animation_for(event.clip)):
				return _fail("时间轴动作缺失或无效：%s" % event.clip)
		if not (0 <= skill.windup_pixels and skill.windup_pixels <= 16):
			return _fail("动作「%s」蓄势距离应为 0–16 像素" % key)
		if (skill.attack_box and not skill.attack_box.valid()) or (skill.hit_effect and not skill.hit_effect.valid()):
			return _fail("动作「%s」的攻击框或命中反馈无效" % key)
		if (skill.hover and skill.dive) or ((skill.hover or skill.dive or skill.preserve_follow) and not skill.allow_air):
			return _fail("动作「%s」的空中技能选项冲突" % key)
		for point in [skill.move_cancel_from, skill.jump_cancel_from, skill.guard_cancel_from, skill.dodge_cancel_from]:
			if point != -1 and not (0 <= point and point <= 1):
				return _fail("动作「%s」的独立取消点应为 -1 或 0–1" % key)
		if skill.duration <= 0 or skill.contact < 0 or skill.contact > skill.active_end or skill.active_end > skill.cancel_from or skill.cancel_from > 1:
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

func _valid_clip(clip: StringName) -> bool:
	if use_rig:
		return true
	if animation_mode == AnimationMode.LIBRARY:
		return animation_library.has_animation(clip)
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
