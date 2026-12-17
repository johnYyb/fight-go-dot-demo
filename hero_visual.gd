extends Node2D

const Hero = preload("res://hero_data.gd")
const Rig = preload("res://hero_rig.gd")
const FX = preload("res://combat_fx.gd")

var data: Hero
var body := Sprite2D.new()
var rig: Rig
var player: AnimationPlayer
var model: Node2D
var motion: StringName
var clock := 0.0
var defense_length := 0.0
var weight_shift := Vector2.ZERO
var preview := false

func setup(hero: Hero, in_lobby := false, facing := 1) -> void:
	data = hero
	preview = in_lobby
	body.visible = data.animation_mode == Hero.AnimationMode.FRAMES
	add_child(body)
	match data.animation_mode:
		Hero.AnimationMode.FRAMES:
			if preview:
				position = Vector2(71, 96)
				var idle := data.frame_data(&"idle")
				scale = Vector2.ONE * (190.0 * idle.rows / idle.texture.get_height() / idle.scale)
		Hero.AnimationMode.SKELETON:
			rig = data.create_rig()
			rig.echo_color = data.accent
			if preview:
				position = Vector2(78, 171)
			else:
				rig.z_index = -7
			add_child(rig)
		Hero.AnimationMode.LIBRARY:
			model = data.create_model()
			add_child(model)
			player = AnimationPlayer.new()
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			add_child(player)
			player.root_node = player.get_path_to(model)
			var err := player.add_animation_library(&"", data.animation_library)
			if err != OK:
				push_error("英雄 %s 无法挂载动画库：%s" % [data.id, error_string(err)])
				return
	locomotion(0, facing, 0, 0, 0, 0)

func reset_pose(height: float, facing: int) -> void:
	if not preview:
		transform = Transform2D.IDENTITY
	if rig:
		rig.position = Vector2(0, -height)
	elif player:
		if not preview:
			position = Vector2(0, -height)
			scale.x = facing
	else:
		body.position = data.sprite_offset + Vector2(0, -height)
		body.rotation = 0
		body.scale = Vector2.ONE

func locomotion(dt: float, facing: int, pace: float, travel: float, height: float, lift: float) -> void:
	defense_length = 0
	reset_pose(height, facing)
	var key: StringName = &"run" if pace > 0 else &"idle"
	if rig:
		motion = &"jump" if height > 0 else (&"run" if travel > 0 else &"idle")
		rig.scale = Vector2(facing, 1) * (data.preview_scale if preview else data.rig_scale)
		rig.locomotion(dt, travel, height)
		return
	if height > 0:
		key = &"jump" if player and data.animation_library.has_animation(&"jump") else &"run"
		if player and lift < 0 and data.animation_library.has_animation(&"fall"):
			key = &"fall"
	elif player and pace > 0 and pace < 1 and data.animation_library.has_animation(&"walk"):
		key = &"walk"
	if motion != key:
		clock = 0.0
	else:
		clock += dt * (pace if pace > 0 and height == 0 else 1.0)
	motion = key
	if player:
		var animation := data.animation_library.get_animation(key)
		var seconds := minf(clock, animation.length)
		if animation.loop_mode == Animation.LOOP_LINEAR:
			seconds = fposmod(clock, animation.length)
		elif animation.loop_mode == Animation.LOOP_PINGPONG:
			seconds = pingpong(clock, animation.length)
		_sample(seconds, facing, Vector2(0, -height))
		return
	var clip := data.frame_data(key)
	var index := clip.frame_at(clock, 0.09 if pace > 0 else 0.16)
	if height > 0:
		index = 1 if lift > 0 else 3
		body.rotation = -facing * lift * 0.00023
	clip.apply(body, index, Vector2.ZERO if preview else body.position, facing)

func plant_feet(direction: int, turning := false) -> void:
	if direction == 0:
		weight_shift = Vector2(0, 0.04 if rig else 0.1)
	elif turning:
		weight_shift = Vector2(direction * 0.12, 0.07)
	else:
		weight_shift = Vector2(-direction * 0.09, 0.055)

func settle(dt: float) -> void:
	if weight_shift == Vector2.ZERO:
		return
	_shift(weight_shift, 0)
	weight_shift = weight_shift.move_toward(Vector2.ZERO, dt * 1.1)

func _shift(amount: Vector2, height: float) -> void:
	# 在父坐标系绕当前脚底变形，空中不放大跳跃高度，也不覆盖动画库的镜像。
	var across := Vector2(1 + amount.y * 0.35, 0)
	var down := Vector2(-amount.x, 1 - amount.y)
	transform = Transform2D(across, down, -amount * height) * transform

func attack_pose(facing: int, height: float, swing: float, impact: float) -> void:
	var lean := swing - impact * 0.026
	var dip := maxf(0, -swing) * 0.8 + impact * 0.042
	var weight := data.combat_weight * (0.55 if height > 0 else 1.0)
	_shift(Vector2(facing * lean, dip) * weight, height)

func hurt_pose(elapsed: float, height: float, direction: float, travel: float) -> void:
	var remaining := 1.0 - clampf(elapsed / 0.14, 0, 1)
	var weight := data.combat_weight * remaining * remaining
	_shift(Vector2(direction * 0.13, 0.085) * weight, height)
	position.x -= clampf(travel * 0.45, -12, 12) * weight

func _defense_duration(key: StringName) -> float:
	if rig:
		return rig.defense_duration(key)
	if player:
		return data.animation_library.get_animation(key).length if data.animation_library.has_animation(key) else 0.0
	var clip := data.frame_data(key)
	if not clip:
		return 0.0
	if clip.frame_durations.is_empty():
		return clip.count() * (0.16 if key == &"guard" else 1.0 / 30)
	var duration := 0.0
	for seconds in clip.frame_durations:
		duration += seconds
	return duration

func start_defense(key: StringName, facing: int, holding: bool) -> void:
	defense_length = _defense_duration(key)
	if defense_length <= 0 and holding and key != &"guard":
		key = &"guard"
		defense_length = _defense_duration(key)
	if defense_length <= 0:
		locomotion(0, facing, 0, 0, 0, 0)
		return
	reset_pose(0, facing)
	clock = 0
	motion = key
	_sample_defense(0, facing)

func advance_defense(dt: float, facing: int, holding: bool) -> bool:
	if defense_length <= 0:
		return false
	clock += dt
	if clock >= defense_length:
		if motion == &"guard":
			clock = fposmod(clock, defense_length)
		elif holding:
			start_defense(&"guard", facing, true)
			return true
		else:
			return false
	_sample_defense(dt, facing)
	return true

func _sample_defense(dt: float, facing: int) -> void:
	if rig:
		rig.scale = Vector2(facing, 1) * data.rig_scale
		rig.combat(dt, motion, clock / defense_length, clock, 0, 0)
	elif player:
		_sample(clock, facing, Vector2.ZERO)
	else:
		var clip := data.frame_data(motion)
		clip.apply(body, clip.frame_at(clock, defense_length / clip.count()), data.sprite_offset, facing)

func action(key: StringName, dt: float, elapsed: float, facing: int, height: float, offset := Vector2.ZERO, roll := 0.0) -> void:
	defense_length = 0
	if not preview:
		transform = Transform2D.IDENTITY
	var skill := data.skills[key]
	var t := minf(1, elapsed / skill.duration)
	motion = data.animation_for(skill.clip_at(key, t))
	var origin := Vector2(0, -height) + offset
	if rig:
		rig.position = origin
		rig.scale = Vector2(facing, 1) * (data.preview_scale if preview else data.rig_scale)
		rig.current_skill = skill
		if dt > 0:
			rig.combat(dt, motion, t, elapsed, -origin.y, skill.contact)
	elif player:
		var span := skill.clip_range(t)
		var progress := clampf(inverse_lerp(span.x, span.y, t), 0, 1)
		_sample(progress * data.animation_library.get_animation(motion).length, facing, origin)
		if preview and skill.preview_bounds.has_area():
			var bounds := skill.preview_bounds
			scale = Vector2(facing, 1) * minf(140.0 / bounds.size.x, 170.0 / bounds.size.y)
			position = Vector2(71, 86) - bounds.get_center() * scale
	else:
		var clip := data.frame_data(motion)
		var zoom := 1.0
		if key == &"dodge" and data.dodge_roll and not preview:
			body.rotation = facing * TAU * roll
			zoom -= 0.32 * sin(PI * t)
		var center := Vector2.ZERO if preview else Vector2(data.sprite_offset.x, data.sprite_offset.y * zoom) + origin
		if preview:
			var idle := data.frame_data(&"idle")
			var cell := clip.texture.get_size() * clip.scale / Vector2(clip.columns, clip.rows)
			var idle_width := idle.texture.get_width() * idle.scale / idle.columns
			if cell.x > idle_width or cell.y * scale.y > 190.01:
				zoom = minf(1.0, 140.0 / (cell.x * scale.x))
				zoom = minf(zoom, 170.0 / (cell.y * scale.y))
				center.y = 80.0 / scale.y - (cell.y / 2 + clip.offset.y) * zoom
		clip.apply(body, skill.frame_at(t, clip), center, facing, zoom)

func _sample(seconds: float, facing: int, origin: Vector2) -> void:
	position = Vector2(71, 171) if preview else origin
	scale = Vector2(facing, 1) * (1.6 if preview else 1.0)
	if player.current_animation != motion:
		if player.has_animation(&"RESET"):
			player.play(&"RESET")
			player.seek(0, true, true)
		player.play(motion)
	# 只采样画面，不允许播放器自行推进战斗时间。
	player.seek(seconds, true, true)

func echo() -> void:
	if rig:
		rig.echo()
	elif player:
		FX.echo(model, data.accent)
	else:
		FX.echo(body, data.accent)

func frame_label() -> String:
	if rig:
		return "骨骼"
	if player:
		return "%.2fs" % player.current_animation_position
	return "%d/%d" % [body.frame + 1, data.frame_data(motion).count()]
