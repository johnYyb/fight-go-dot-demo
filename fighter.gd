class_name FighterController
extends Node2D

const Machine = preload("res://fighter_state.gd")
const State = Machine.State

signal hit(target: Hurtbox, damage: int, push: int)
signal impact(target: Hurtbox, damage: int, push: int, effect: HitEffectData, ultimate: bool)
signal attack_region(area: Rect2, circle: bool)
signal action_started(key: StringName)
signal kicked_dust(point: Vector2, direction: int)

signal parried
signal defeated
signal damaged(amount: int, guarded: bool)

const Hero = preload("res://hero_data.gd")
const Skill = preload("res://skill_data.gd")
const Timeline = preload("res://skill_timeline.gd")
const Hurtbox = preload("res://hurtbox.gd")
const Cutin = preload("res://skill_cutin.gd")
@export var team := 0
## 可移动的左右边界，由场景设置。
var bounds := Vector2(44, 596)
var hurtbox := Hurtbox.new()
## 顿帧期间的输入先记下，顿帧结束后再执行。
var hitstop := false
var launched := 0
var struck := {}
var timeline := Timeline.new()
var intro: Cutin
const Crescent = preload("res://crescent.gd")
const FX = preload("res://combat_fx.gd")
const Rig = preload("res://hero_rig.gd")
var rig: Rig
var seal: Sprite2D
var last_echo := 0.0
var data: Hero
var skills: Dictionary[StringName, Skill]
var settings: Dictionary
var machine := Machine.new(self)
var state: State:
	get:
		return machine.state
var queued: bool:
	get:
		return machine.queued
var pending: StringName:
	get:
		return machine.pending
var guarding: bool:
	get:
		return state == State.GUARD
var guard := 0.0
var parry_left := 0.0
var retry := 0.0
var immune := 0.0
## 受伤后的短暂免疫，防止被多个敌人连续控制。
var grace := 0.0
var counter_left := 0.0
var countering := false
var parry_source: Node2D
const COUNTER_FX = preload("res://assets/effects/counter.tres")
var waves: Array[Crescent] = []
@onready var body: Sprite2D = $Body
@onready var disc: Sprite2D = $Disc
var cooldowns: Dictionary[StringName, float] = {}
var hp := 0
var rage := 0
var facing := 1
var action: StringName:
	get:
		return machine.action
var elapsed := 0.0
var combo := 0
var hits := 0
var start_x := 0.0
var motion: StringName
var animation_time := 0.0
var speed_x := 0.0
var height := 0.0
var start_height := 0.0
var debug_invincible := false
var lift_speed := 0.0
var stride := 0.0
@onready var trail: Node2D = $Trail

func _ready() -> void:
	hurtbox.team = team
	hurtbox.receiver = self
	add_child(hurtbox)
	trail.draw.connect(_draw_trail)
	seal = FX.light(self, FX.SEAL, Vector2.ZERO, Vector2(184, 52))
	seal.z_index = -9
	move_child(seal, 0)
	draw.connect(_draw_guard)

func select_hero(hero: Hero) -> void:
	_clear_intro()
	data = hero
	skills = data.skills
	settings = data.preferences()
	disc.texture = data.disc
	if rig:
		remove_child(rig)
		rig.queue_free()
		rig = null
	if data.use_rig:
		rig = data.create_rig()
		rig.echo_color = data.accent
		rig.z_index = -7
		add_child(rig)
	else:
		body.texture = null
	hurtbox.size = data.hurtbox_size
	hurtbox.position = Vector2.ZERO
	hitstop = false
	launched = 0
	body.visible = not data.use_rig
	guard = data.guard_max
	machine.reset()
	parry_left = 0
	retry = 0
	immune = 0
	grace = 0
	modulate.a = 1.0
	counter_left = 0
	parry_source = null
	countering = false
	combo = 0
	elapsed = 0
	queue_redraw()
	for wave in waves:
		wave.queue_free()
	waves.clear()
	cooldowns.clear()
	hp = data.max_hp
	rage = 0
	height = 0
	lift_speed = 0
	speed_x = 0
	animation_time = 0.0
	trail.queue_redraw()
	motion = &""
	_reset_pose()
	disc.hide()
	_pose(&"idle", 0)

func _pose(key: StringName, index: int, offset := Vector2.ZERO, zoom := 1.0) -> void:
	key = data.animation_for(key)
	motion = key
	if data.use_rig:
		rig.scale = Vector2(facing * data.rig_scale, data.rig_scale)
		return
	var center := Vector2(data.sprite_offset.x, data.sprite_offset.y * zoom - height) + offset
	data.frame_data(key).apply(body, index, center, facing, zoom)

func _reset_pose() -> void:
	body.position = data.sprite_offset
	body.rotation = 0.0
	body.scale = Vector2.ONE
	seal.hide()

func _draw_trail() -> void:
	if state != State.COMBO or skills[action].trail == Skill.Trail.NONE:
		return
	var shape := skills[action].trail
	var t: float = elapsed / skills[action].duration
	var contact := skills[action].contact
	var sweep := smoothstep(-0.14, 0.14, t - contact)
	var fade := 1.0 - smoothstep(0.10, 0.34, t - contact)
	if sweep <= 0 or fade <= 0:
		return
	var tint := data.accent
	var reach: float = skills[action].reach
	for layer in [2, 1, 0]:
		var path := PackedVector2Array()
		var colors := PackedColorArray()
		var head := maxf(0, sweep - layer * 0.075)
		if head == 0:
			continue
		for i in 33:
			var u := head * i / 32.0
			var angle := lerpf(-1.65, 1.45, u)
			var point := Vector2(reach * cos(angle), 48 * sin(angle))
			match shape:
				Skill.Trail.RISING:
					point.y *= -1
				Skill.Trail.THRUST:
					point = Vector2(8 + reach * u, -6 + 4 * sin(u * PI))
				Skill.Trail.FLAT:
					point = Vector2(reach * cos(PI * (u - 0.42)), 21 * sin(angle))
			point.x *= facing
			path.append(point + Vector2(0, -52 - height + layer * 3))
			colors.append(Color(tint, fade * (0.18 + 0.82 * i / 32.0) / (layer + 1)))
		trail.draw_polyline_colors(path, colors, 6 + layer * 2, true)
		if layer == 0:
			trail.draw_polyline(path, Color(1, 0.96, 0.8, fade), 2, true)

func _clear_intro() -> void:
	if is_instance_valid(intro):
		remove_child(intro)
		intro.queue_free()
		intro = null

func _reset_action_pose() -> void:
	disc.hide()
	_reset_pose()
	body.position.y -= height
	if rig:
		rig.position = Vector2(0, -height)
	trail.queue_redraw()

func _enter_action(key: StringName) -> void:
	_clear_intro()
	speed_x = 0
	last_echo = 0
	elapsed = 0.0
	hits = 0
	launched = 0
	struck.clear()
	timeline.reset(skills[key])
	stride = 0
	start_x = position.x
	start_height = height
	_pose(key, 0)
	action_started.emit(key)
	var skill := skills[key]
	if skill.cutin and skill.cutin.enabled:
		intro = Cutin.new(skill.cutin, skill.title)
		add_child(intro)

func can_cancel() -> bool:
	return machine.can_cancel()

func release_guard() -> void:
	machine.release_guard()

func request(key: StringName, direction: int) -> void:
	machine.request(key, direction)

func _draw_guard() -> void:
	if immune > 0 or guarding:
		var glow := Color("ffdb73") if immune > 0 or parry_left > 0 else Color("86cbff")
		if immune > 0:
			glow.a = minf(1, immune * 5)
		var center := Vector2(0, -45 - height)
		draw_arc(center, 49, 0, TAU, 64, glow, 2, true)
		draw_circle(center, 48, Color(glow, glow.a * 0.13))

func take_hit(amount: int, push := 0, source: Node2D = null, _effect: HitEffectData = null) -> bool:
	if debug_invincible or immune > 0 or grace > 0 or state == State.DEATH or (action != &"" and skills[action].invulnerable):
		return false
	var unblockable: bool = source != null and source.get(&"unblockable") == true
	if guarding and not unblockable and parry_left > 0:
		parry_left = 0
		release_guard()
		immune = settings.immunity
		counter_left = data.counter_window
		parry_source = source
		face_attacker()
		rage = mini(100, rage + data.parry_rage)
		if source != null and source.has_method(&"stagger"):
			source.stagger(data.parry_stun)
		parried.emit()
		if settings.auto:
			machine.execute(&"attack", facing)
		return false
	if guarding and not unblockable:
		var chip := roundi(amount * (1 - data.reduction))
		guard = maxf(0, guard - amount * 0.4)
		hp = maxi(0, hp - chip)
		_move_to(position.x + push * 0.4)
		damaged.emit(chip, true)
		if hp > 0 and guard > 0:
			return true
		_hurt()
		return true
	hp = maxi(0, hp - amount)
	rage = mini(100, rage + 5)
	_move_to(position.x + push)
	damaged.emit(amount, false)
	_hurt()
	return true

func face_attacker() -> void:
	if is_instance_valid(parry_source):
		var side := signf(parry_source.global_position.x - global_position.x)
		if side != 0:
			facing = int(side)

func _hurt() -> void:
	counter_left = 0
	parry_source = null
	if hp > 0:
		machine.transition(State.HURT, &"hurt")
		grace = data.hurt_grace
	else:
		machine.transition(State.DEATH, &"death")

func respawn(x: float) -> void:
	hp = data.max_hp
	rage = 0
	grace = 0
	position.x = x
	machine.transition(State.MOVE)

func _move_to(x: float) -> void:
	position.x = clampf(x, bounds.x, bounds.y)

func _opponents() -> Array[Hurtbox]:
	return Hurtbox.opponents(get_tree(), team)

func _gap(box: Hurtbox) -> float:
	return (box.global_position.x - global_position.x) * facing

## 前方最近目标的中心距离，没有目标时返回 INF。
func _front_gap(from_x: float) -> float:
	var nearest := INF
	for box in _opponents():
		var gap := (box.global_position.x - from_x) * facing
		if gap >= 0:
			nearest = minf(nearest, gap)
	return nearest

func _deal(box: Hurtbox, damage: int, push: int, effect: HitEffectData, ultimate: bool) -> bool:
	if not is_instance_valid(box.receiver) or not box.receiver.take_hit(damage, push, self, effect):
		return false
	hit.emit(box, damage, push)
	impact.emit(box, damage, push, effect, ultimate)
	return true

func _strike(box: Hurtbox, skill: Skill, event: SkillEvent = null) -> void:
	var effect := event.hit_effect if event and event.hit_effect else skill.hit_effect
	if countering:
		effect = COUNTER_FX
	var push := event.push if event else skill.push
	if effect and effect.knockback >= 0:
		push = effect.knockback
	var damage_scale := event.damage_scale if event else 1.0
	var damage := roundi(data.power * (data.counter_ratio if countering else skill.ratio * damage_scale))
	var ultimate := machine.skill_slot == data.ultimate
	if _deal(box, damage, push * facing, effect, ultimate):
		hits += 1
		if not ultimate:
			rage = mini(100, rage + 12)

func _launch(skill: Skill, event: SkillEvent, offset: Vector2, landing := 0) -> void:
	var style: StringName = &"volley" if event.kind == SkillEvent.Kind.VOLLEY else StringName(event.style)
	var origin := position + Vector2(18 * facing, -53 - height)
	var aim := Vector2(facing, 0)
	origin += offset
	if style == &"volley":
		aim = Vector2(facing * landing, position.y - origin.y).normalized()
	var wave := Crescent.new(origin, aim * skill.speed, style, roundi(data.power * skill.ratio * event.damage_scale))
	wave.ultimate = machine.skill_slot == data.ultimate
	wave.attack_box = event.attack_box if event.attack_box else skill.attack_box
	wave.effect = event.hit_effect if event.hit_effect else skill.hit_effect
	wave.facing = facing
	wave.push = (wave.effect.knockback if wave.effect and wave.effect.knockback >= 0 else event.push) * facing
	FX.burst(get_parent(), origin, Vector2(55, 40), aim.angle())
	get_parent().add_child(wave)
	waves.append(wave)
	launched += 1

func _advance_waves(dt: float) -> void:
	var targets := _opponents()
	for i in range(waves.size() - 1, -1, -1):
		var wave := waves[i]
		var previous := wave.global_position
		wave.advance(dt)
		var end := wave.position
		var travel := wave.global_position - previous
		var region := wave.attack_box.bounds(previous, wave.facing) if wave.attack_box else Rect2(previous - Vector2(4, 0), Vector2(8, 0))
		var circle := wave.attack_box != null and wave.attack_box.shape == AttackBox.Shape.CIRCLE
		attack_region.emit(Rect2(region.position + travel, region.size), circle)
		var target: Hurtbox = null
		for box in targets:
			if is_instance_valid(box.receiver) and AttackBox.swept(region, circle, travel, box.rect()):
				target = box
				break
		if target:
			var landed := _deal(target, wave.damage, wave.push, wave.effect, wave.ultimate)
			if landed and not wave.ultimate:
				rage = mini(100, rage + 12)
			var size := Vector2(74, 125) if wave.kind == &"vertical" else Vector2(100, 78)
			FX.burst(get_parent(), end, size, wave.rotation)
			FX.petals(get_parent(), end, 4, wave.velocity * 0.04)
		elif wave.position.y < position.y and wave.position.x > bounds.x - 94 and wave.position.x < bounds.y + 94:
			continue
		elif wave.ultimate and wave.position.y >= position.y:
			FX.burst(get_parent(), Vector2(end.x, position.y), Vector2(70, 32), 0)
		waves.remove_at(i)
		wave.queue_free()

func _tick_defense(dt: float) -> void:
	retry = maxf(0, retry - dt)
	counter_left = maxf(0, counter_left - dt)
	if counter_left == 0 and not countering:
		parry_source = null
	if grace > 0:
		grace = maxf(0, grace - dt)
		modulate.a = 0.45 if grace > 0 and int(grace * 18) % 2 == 0 else 1.0
	if immune > 0:
		immune = maxf(0, immune - dt)
		if immune < 0.000001:
			immune = 0
		queue_redraw()
	if parry_left > 0:
		parry_left = maxf(0, parry_left - dt)
		if parry_left <= 0.000001:
			parry_left = 0
			retry = data.retry_delay
			queue_redraw()
	if not guarding and state != State.HURT:
		guard = minf(data.guard_max, guard + data.guard_regen * dt)

func tick(dt: float, direction: int, running := false) -> void:
	if get_tree().paused:
		return
	machine.process_commands(dt, direction)
	if get_tree().paused:
		return
	if guarding:
		speed_x = 0
		direction = 0
	if not waves.is_empty():
		_advance_waves(dt)
	for key in cooldowns:
		cooldowns[key] = maxf(0.0, cooldowns[key] - dt)
	var airborne_skill := skills[action] if state == State.SKILL and start_height > 0 else null
	var previous_height := height
	if airborne_skill and airborne_skill.dive:
		height = start_height * (1 - smoothstep(0, maxf(0.001, airborne_skill.duration * airborne_skill.contact), elapsed + dt))
		lift_speed = 0
	elif airborne_skill and airborne_skill.hover:
		lift_speed = 0
	elif state != State.DODGE and (height > 0 or lift_speed > 0):
		lift_speed -= data.gravity * dt
		if lift_speed < 0 and state == State.COMBO:
			lift_speed = maxf(lift_speed, -data.air_attack_fall_speed)
		height = maxf(0, height + lift_speed * dt)
		if height == 0:
			lift_speed = 0
	if previous_height > 0 and height == 0:
		kicked_dust.emit(position, 0)
	hurtbox.position.y = -height
	if rig and state != State.SKILL:
		rig.position = Vector2(0, -height)
	machine.advance(dt, direction, running)

func _tick_action(dt: float, direction: int) -> void:
	var skill := skills[action]
	var previous := elapsed / skill.duration
	elapsed += dt
	var t := minf(1.0, elapsed / skill.duration)
	var offset := Vector2.ZERO
	var zoom := 1.0
	if state == State.DODGE or (state == State.COMBO and absf(t - skill.contact) < 0.14):
		_echo()
	match state:
		State.COMBO:
			_tick_combo(skill, dt, t)
			offset.x = facing * skill.windup_pixels * _combo_pose(t, skill.contact)
		State.DODGE:
			_tick_dodge(skill, t)
			if data.dodge_roll:
				zoom = 1 - 0.32 * sin(PI * t)
		State.SKILL:
			offset = timeline.advance(self, skill, previous, t, direction)
	var clip := skill.clip_at(action, t) if state == State.SKILL else action
	var frame := 0 if rig else skill.frame_at(t, data.frame_data(data.animation_for(clip)))
	_pose(clip, frame, offset, zoom)
	if rig:
		rig.position = Vector2(0, -height) + offset
		rig.current_skill = skill
		rig.combat(dt, motion, t, elapsed, -rig.position.y, skill.contact)
	if t >= 1.0:
		machine.complete()

func _combo_pose(t: float, contact: float) -> float:
	if t >= contact:
		return 0.6 * (1 - smoothstep(0, 0.2, t - contact))
	var pull := contact * 0.6
	return -smoothstep(0, pull, t) + 1.6 * smoothstep(pull, contact, t)

func _echo() -> void:
	if elapsed - last_echo < 0.045:
		return
	if rig:
		rig.echo()
	else:
		FX.echo(body, data.accent)
	last_echo = elapsed

func _tick_move(dt: float, direction: int, running: bool) -> void:
	_reset_pose()
	var previous_x := position.x
	var pace := 1.0 if running else data.walk_ratio
	var rate := data.acceleration if direction else data.braking
	if direction * speed_x < 0:
		if height == 0 and absf(speed_x) > data.speed * data.walk_ratio:
			kicked_dust.emit(position, -direction)
		rate *= data.turn_boost
	speed_x = move_toward(speed_x, direction * data.speed * pace, dt * rate)
	if direction != 0 and (not data.use_rig or direction * speed_x >= 0):
		facing = direction
	_move_to(position.x + speed_x * dt)
	if data.use_rig:
		var travel := absf(position.x - previous_x)
		_pose(&"jump" if height > 0 else (&"run" if travel > 0 else &"idle"), 0)
		rig.locomotion(dt, travel, height)
		return
	if height > 0:
		_pose(&"run", 1 if lift_speed > 0 else 3)
		body.rotation = -facing * lift_speed * 0.00023
		return
	var clip: StringName = &"run" if direction else &"idle"
	animation_time = animation_time + dt * (pace if direction else 1.0) if clip == motion else 0.0
	_pose(clip, data.frame_data(clip).frame_at(animation_time, 0.09 if direction else 0.16))

func _tick_dodge(skill: Skill, t: float) -> void:
	var progress := lerpf(smoothstep(0, 1, t), 1 - pow(1 - t, 3), data.dodge_burst)
	_move_to(start_x + facing * skill.distance * progress)
	if not data.use_rig and data.dodge_roll:
		body.rotation = facing * TAU * progress

func _tick_combo(skill: Skill, dt: float, t: float) -> void:
	var contact := skill.contact
	if elapsed <= dt:
		stride = skill.distance
		var room := _front_gap(start_x)
		if room < INF:
			stride = minf(stride, maxf(0, room - 18))
		if countering and is_instance_valid(parry_source):
			var gap := (parry_source.global_position.x - global_position.x) * facing
			stride = clampf(gap - 32, 0, 124)
	_move_to(start_x + facing * stride * smoothstep(0.12, contact, t))
	trail.queue_redraw()
	var finisher := combo == data.combo.size() - 1
	if data.petal_effects and skill.trail == Skill.Trail.THRUST:
		if t >= contact and t - dt / skill.duration < contact:
			var streak := FX.light(self, FX.STREAK, Vector2(51 * facing, -63 - height), Vector2(115, 45))
			streak.flip_h = facing < 0
			var fade := streak.create_tween()
			fade.tween_property(streak, "modulate:a", 0.0, 0.17)
			fade.tween_callback(streak.queue_free)
	if t >= contact and t - dt / skill.duration < skill.active_end:
		var blade := Rect2(global_position.x, global_position.y - height - 78, facing * skill.reach, 68).abs()
		var circle := skill.attack_box != null and skill.attack_box.shape == AttackBox.Shape.CIRCLE
		if skill.attack_box:
			blade = skill.attack_box.bounds(hurtbox.global_position, facing)
		attack_region.emit(blade, circle)
		for box in _opponents():
			var area := box.rect()
			var id := box.get_instance_id()
			if struck.has(id) or not AttackBox.overlaps(blade, circle, area):
				continue
			struck[id] = true
			if data.petal_effects:
				var point := blade.intersection(area).get_center()
				FX.burst(get_parent(), point, Vector2(112, 96) if finisher else Vector2(68, 68), combo * 0.55)
				FX.petals(get_parent(), point, 6, Vector2(25 * facing, -17))
			_strike(box, skill)
