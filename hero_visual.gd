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
				scale = Vector2.ONE * (190.0 * idle.rows / idle.texture.get_height())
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

func reset_pose(height: float) -> void:
	if rig:
		rig.position = Vector2(0, -height)
	elif player:
		if not preview:
			position = Vector2(0, -height)
	else:
		body.position = data.sprite_offset + Vector2(0, -height)
		body.rotation = 0
		body.scale = Vector2.ONE

func locomotion(dt: float, facing: int, pace: float, travel: float, height: float, lift: float) -> void:
	reset_pose(height)
	var key: StringName = &"run" if pace > 0 else &"idle"
	if rig:
		motion = &"jump" if height > 0 else (&"run" if travel > 0 else &"idle")
		rig.scale = Vector2(facing, 1) * (data.preview_scale if preview else data.rig_scale)
		rig.locomotion(dt, travel, height)
		return
	if height > 0:
		key = &"jump" if player and data.animation_library.has_animation(&"jump") else &"run"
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

func action(key: StringName, dt: float, elapsed: float, facing: int, height: float, offset := Vector2.ZERO, roll := 0.0) -> void:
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
	else:
		var clip := data.frame_data(motion)
		var zoom := 1.0
		if key == &"dodge" and data.dodge_roll and not preview:
			body.rotation = facing * TAU * roll
			zoom -= 0.32 * sin(PI * t)
		var center := Vector2.ZERO if preview else Vector2(data.sprite_offset.x, data.sprite_offset.y * zoom) + origin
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
