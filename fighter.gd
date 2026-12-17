class_name FighterController
extends Node2D

const Machine = preload("res://fighter_state.gd")
const State = Machine.State

signal hit(target: Hurtbox, damage: int, push: int)
signal impact(target: Hurtbox, damage: int, push: int, effect: HitEffectData, tier: Hurtbox.Tier, counter: bool)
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
var last_contact := Vector2.ZERO
## 顿帧期间的输入先记下，顿帧结束后再执行。
var hitstop := false
var launched := 0
var struck := {}
var timeline := Timeline.new()
var intro: Cutin
const Crescent = preload("res://crescent.gd")
const FX = preload("res://combat_fx.gd")
var effects := FX.new()
const Visual = preload("res://hero_visual.gd")
var visual: Visual
var rig: HeroRig:
	get:
		return visual.rig
var seal: Sprite2D
var last_echo := 0.0
var hit_rebound := 0.0
var hurt_direction := 0.0
var hurt_travel := 0.0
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
var guard_broken := false
var parry_left := 0.0
var chain_hits := 0
var parried_cast := -1
var retry := 0.0
var immune := 0.0
## 受伤后的短暂免疫，防止被多个敌人连续控制。
var grace := 0.0
var counter_left := 0.0
var countering := false
var parry_source: Node2D
const COUNTER_FX = preload("res://assets/effects/counter.tres")
var waves: Array[Crescent] = []
var cast_id := 0
var held_targets: Array[Hurtbox] = []
var body: Sprite2D:
	get:
		return visual.body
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
var motion: StringName:
	get:
		return visual.motion
var speed_x := 0.0
var height := 0.0
var start_height := 0.0
var debug_invincible := false
var lift_speed := 0.0
var air_slow_left := 0.0
var move_direction := 0
var jump_held := false
var stride := 0.0
var glide := 0.0
@onready var trail: Node2D = $Trail
@onready var guard_fx: ColorRect = $Guard
@onready var guard_material: ShaderMaterial = guard_fx.material
var guard_age := 0.0

func _ready() -> void:
	hurtbox.team = team
	hurtbox.receiver = self
	add_child(hurtbox)
	trail.draw.connect(_draw_trail)
	seal = FX.light(self, FX.SEAL, Vector2.ZERO, Vector2(184, 52))
	seal.z_index = -9
	move_child(seal, 0)
	draw.connect(_draw_immunity)

func _exit_tree() -> void:
	_end_cast()

func _end_cast() -> void:
	cast_id += 1
	for target in held_targets:
		if is_instance_valid(target):
			target.controlled = false
	held_targets.clear()

func select_hero(hero: Hero) -> void:
	_clear_intro()
	data = hero
	skills = data.skills
	settings = data.preferences()
	disc.texture = data.disc
	if visual:
		remove_child(visual)
		visual.queue_free()
	visual = Visual.new()
	add_child(visual)
	move_child(visual, trail.get_index())
	visual.setup(data, false, facing)
	hurtbox.size = data.hurtbox_size
	hurtbox.position = Vector2.ZERO
	hitstop = false
	launched = 0
	guard = data.guard_max
	guard_broken = false
	chain_hits = 0
	parried_cast = -1
	machine.reset()
	guard_fx.hide()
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
	air_slow_left = 0
	move_direction = 0
	jump_held = false
	speed_x = 0
	trail.queue_redraw()
	seal.hide()
	disc.hide()
	reset_physics_interpolation()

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
	seal.hide()
	hit_rebound = 0
	move_direction = 0
	visual.weight_shift = Vector2.ZERO
	if state not in [State.MOVE, State.COMBO]:
		air_slow_left = 0
	visual.reset_pose(height, facing)
	trail.queue_redraw()

func _enter_action(key: StringName) -> void:
	_clear_intro()
	last_echo = 0
	elapsed = 0.0
	hits = 0
	launched = 0
	struck.clear()
	timeline.reset(skills[key])
	if state == State.COMBO and counter_left <= 0 and not timeline.controls_movement and speed_x * facing > 0:
		speed_x *= data.attack_inertia
	else:
		speed_x = 0
	stride = 0
	glide = 0
	start_x = position.x
	start_height = height
	visual.action(key, 0, 0, facing, height)
	action_started.emit(key)
	var skill := skills[key]
	if skill.cutin and skill.cutin.enabled:
		intro = Cutin.new(skill.cutin, skill.title)
		add_child(intro)

func can_cancel() -> bool:
	return machine.can_cancel()

func release_guard() -> void:
	machine.release_guard()

func release_jump() -> void:
	jump_held = false

func request(key: StringName, direction: int) -> void:
	machine.request(key, direction)

func _sync_immunity_fx() -> void:
	var fade := smoothstep(0, 0.16, immune)
	visual.modulate = Color.WHITE.lerp(Color(1.65, 1.32, 0.86), fade)
	queue_redraw()

func _draw_immunity() -> void:
	if immune <= 0:
		return
	var age: float = settings.immunity - immune
	var fade := smoothstep(0, 0.16, immune)
	for i in 12:
		var t := fposmod(age * (1.1 + 0.15 * (i % 3)) + i * 0.38, 1.0)
		var side := 1 if i % 2 else -1
		var x := side * (18 + i * 7 % 19 + 5 * sin(i + t * PI))
		var point := Vector2(x, -height - 4 - t * 96).round()
		var alpha := fade * sin(t * PI)
		draw_rect(Rect2(point - Vector2(1, 1), Vector2(4, 5)), Color(1, 0.65, 0.12, 0.24 * alpha))
		draw_rect(Rect2(point, Vector2(2, 3)), Color(1, 0.9, 0.48, alpha))

func _sync_guard_fx() -> void:
	if guarding:
		visual.start_defense(&"guard_start", facing, true)
	else:
		chain_hits = 0
		visual.locomotion(0, facing, 0, 0, height, lift_speed)
	guard_fx.visible = guarding
	guard_age = 0.0
	guard_fx.scale.x = facing
	guard_material.set_shader_parameter(&"parry", parry_left > 0 or chain_hits > 0)
	guard_material.set_shader_parameter(&"age", 0.0)

func take_hit(amount: int, push := 0, source: Node2D = null, _effect: HitEffectData = null, _tier := Hurtbox.Tier.NORMAL) -> bool:
	if debug_invincible or grace > 0 or state == State.DEATH or (action != &"" and skills[action].invulnerable):
		return false
	var in_front := source == null or (source.global_position.x - global_position.x) * facing >= 0
	var blocked: bool = guarding and in_front and (source == null or source.get(&"unblockable") != true)
	# 无敌期间仅允许同一敌人本次连击的后续段再次触发防反。
	var linked := false
	if blocked and chain_hits > 0 and source == parry_source:
		var enemy := _parried_combo()
		linked = enemy != null and enemy.hit_index == chain_hits + 1
	if immune > 0 and not linked:
		return false
	if blocked and (parry_left > 0 or linked):
		_perfect_parry(source)
		return false
	var previous_x := position.x
	if blocked:
		var chip := roundi(amount * (1 - data.reduction))
		guard = maxf(0, guard - amount * 0.4)
		guard_broken = guard == 0
		hp = maxi(0, hp - chip)
		_move_to(position.x + push * 0.4)
		damaged.emit(chip, true)
		if hp > 0 and guard > 0:
			visual.start_defense(&"guard_hit", facing, true)
			return true
	else:
		hp = maxi(0, hp - amount)
		rage = mini(100, rage + 5)
		_move_to(position.x + push)
		damaged.emit(amount, false)
	hurt_direction = signi(push) if push else (-facing if in_front else facing)
	hurt_travel = position.x - previous_x
	_hurt()
	return true

func _parried_combo() -> Enemy:
	if is_instance_valid(parry_source) and parry_source is Enemy and parry_source.in_combo(parried_cast):
		return parry_source
	return null

func _perfect_parry(source: Node2D) -> void:
	parry_left = 0
	parry_source = source
	parried_cast = source.cast_id if source is Enemy else -1
	var enemy := _parried_combo()
	var more_hits := enemy != null and enemy.hit_index < enemy.attack.hit_count
	if more_hits and enemy.hit_index == chain_hits + 1:
		chain_hits += 1
	else:
		machine.transition(State.MOVE)
	immune = settings.immunity
	_sync_immunity_fx()
	counter_left = data.counter_window
	face_attacker()
	rage = mini(100, rage + data.parry_rage)
	if not more_hits and source != null and source.has_method(&"stagger"):
		source.stagger(data.parry_stun)
	visual.start_defense(&"parry", facing, guarding)
	parried.emit()
	if settings.auto:
		machine.execute(&"attack", facing)

func begin_counter() -> void:
	face_attacker()
	var enemy := _parried_combo()
	if enemy:
		enemy.stagger(data.parry_stun)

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
		visual.hurt_pose(0, height, hurt_direction, hurt_travel)
		grace = data.hurt_grace
	else:
		machine.transition(State.DEATH, &"death")

func respawn(x: float) -> void:
	hp = data.max_hp
	rage = 0
	grace = 0
	position.x = x
	machine.transition(State.MOVE)
	reset_physics_interpolation()

func _move_to(x: float) -> void:
	position.x = clampf(x, bounds.x, bounds.y)

func _opponents() -> Array[Hurtbox]:
	return Hurtbox.opponents(get_tree(), team)

func _gap(box: Hurtbox) -> float:
	return (box.global_position.x - global_position.x) * facing

func _front_target(from_x: float) -> Hurtbox:
	var target: Hurtbox
	var nearest := INF
	for box in _opponents():
		var gap := (box.global_position.x - from_x) * facing
		if gap >= 0 and gap < nearest:
			nearest = gap
			target = box
	return target

func _front_gap(from_x: float) -> float:
	var target := _front_target(from_x)
	return absf(target.global_position.x - from_x) if target else INF

func _hit_tier(skill: Skill, event: SkillEvent) -> Hurtbox.Tier:
	if state == State.SKILL and machine.skill_slot == data.ultimate:
		return Hurtbox.Tier.ULTIMATE
	if skill.heavy or (event and event.heavy):
		return Hurtbox.Tier.HEAVY
	if state == State.COMBO and not event and (countering or combo == data.combo.size() - 1):
		return Hurtbox.Tier.HEAVY
	return Hurtbox.Tier.NORMAL

func _deal(box: Hurtbox, point: Vector2, damage: int, push: int, effect: HitEffectData, tier: Hurtbox.Tier, counter: bool, source_cast: int) -> bool:
	if not is_instance_valid(box.receiver) or not box.receiver.take_hit(damage, push, self, effect, tier):
		return false
	var ultimate := tier == Hurtbox.Tier.ULTIMATE
	# 离手的弹道保留打断等级，但不能在原大招结束后重新锁人。
	if ultimate and data.ultimate_lock and source_cast == cast_id and is_instance_valid(box.receiver) and not box.controlled:
		held_targets.append(box)
		box.controlled = true
	last_contact = point
	hit.emit(box, damage, push)
	impact.emit(box, damage, push, effect, tier, counter)
	return true

func _damage(skill: Skill, event: SkillEvent) -> int:
	var ratio := data.counter_ratio if countering else skill.ratio
	return roundi(data.power * ratio * (event.damage_scale if event else 1.0))

func _effect(skill: Skill, event: SkillEvent) -> HitEffectData:
	if event and event.hit_effect:
		return event.hit_effect
	if countering and not event and (data.counter_skill == &"" or not skill.hit_effect):
		return COUNTER_FX
	return skill.hit_effect

func _strike(box: Hurtbox, skill: Skill, area: Rect2, circle: bool, event: SkillEvent = null) -> bool:
	var effect := _effect(skill, event)
	var push := event.push if event else skill.push
	if effect and effect.knockback >= 0:
		push = effect.knockback
	var tier := _hit_tier(skill, event)
	var point := AttackBox.contact_point(area, circle, box.rect())
	if not _deal(box, point, _damage(skill, event), push * facing, effect, tier, countering, cast_id):
		return false
	if not event or event.kind in [SkillEvent.Kind.MELEE, SkillEvent.Kind.IMPACT]:
		hit_rebound = maxf(hit_rebound, 1.5 if tier != Hurtbox.Tier.NORMAL else 1.0)
	if state == State.COMBO and not countering and height > 0 and hits == 0:
		air_slow_left = data.air_hit_slow
	hits += 1
	if tier != Hurtbox.Tier.ULTIMATE:
		rage = mini(100, rage + 12)
	return true

func _launch(skill: Skill, event: SkillEvent, offset: Vector2, landing := 0) -> void:
	var style: StringName = &"volley" if event.kind == SkillEvent.Kind.VOLLEY else StringName(event.style)
	var origin := position + Vector2(event.projectile_origin.x * facing, event.projectile_origin.y - height)
	var aim := Vector2(facing, 0)
	origin += offset
	if style == &"volley":
		aim = Vector2(facing * landing, position.y - origin.y).normalized()
	var wave := Crescent.new(origin, aim * skill.speed, style, _damage(skill, event), event.projectile_texture)
	wave.tier = _hit_tier(skill, event)
	wave.cast_id = cast_id
	wave.counter = countering
	wave.attack_box = event.attack_box if event.attack_box else skill.attack_box
	wave.launch_x = global_position.x
	wave.effect = _effect(skill, event)
	wave.facing = facing
	wave.push = (wave.effect.knockback if wave.effect and wave.effect.knockback >= 0 else event.push) * facing
	if not wave.custom_art:
		effects.burst(get_parent(), origin, Vector2(55, 40), aim.angle())
	get_parent().add_child(wave)
	waves.append(wave)
	launched += 1

func _advance_waves(dt: float) -> void:
	var targets := _opponents()
	for i in range(waves.size() - 1, -1, -1):
		var wave := waves[i]
		var previous := wave.global_position
		wave.advance(dt, effects)
		var end := wave.position
		var travel := wave.global_position - previous
		var region := wave.attack_box.bounds(previous, wave.facing) if wave.attack_box else Rect2(previous - Vector2(4, 4), Vector2(8, 8))
		var circle := wave.attack_box != null and wave.attack_box.shape == AttackBox.Shape.CIRCLE
		var target: Hurtbox = null
		var nearest := INF
		for box in targets:
			if not is_instance_valid(box.receiver):
				continue
			var body := wave.forward_part(box.rect())
			if not body.has_area():
				continue
			var distance := AttackBox.sweep_distance(region, circle, travel, body)
			if distance < nearest:
				nearest = distance
				target = box
		region.position += travel.normalized() * nearest if target else travel
		region = wave.forward_part(region)
		attack_region.emit(region, circle)
		if target:
			var contact := AttackBox.contact_point(region, circle, target.rect())
			var landed := _deal(target, contact, wave.damage, wave.push, wave.effect, wave.tier, wave.counter, wave.cast_id)
			if landed and not wave.ultimate:
				rage = mini(100, rage + 12)
			if landed and not wave.custom_art:
				var point: Vector2 = get_parent().to_local(contact)
				if not wave.effect:
					var size := Vector2(54, 78) if wave.kind == &"vertical" else Vector2(68, 54)
					effects.burst(get_parent(), point, size, wave.rotation)
				effects.petals(get_parent(), point, 4, wave.velocity * 0.04)
		elif wave.position.y < position.y and wave.position.x > bounds.x - 94 and wave.position.x < bounds.y + 94:
			continue
		elif wave.ultimate and not wave.custom_art and wave.position.y >= position.y:
			effects.burst(get_parent(), Vector2(end.x, position.y), Vector2(70, 32), 0)
		waves.remove_at(i)
		wave.queue_free()

func _tick_defense(dt: float) -> void:
	retry = maxf(0, retry - dt)
	counter_left = maxf(0, counter_left - dt)
	if chain_hits > 0:
		var enemy := _parried_combo()
		if not enemy or enemy.hit_index != chain_hits:
			chain_hits = 0
			guard_material.set_shader_parameter(&"parry", false)
	if counter_left == 0 and not countering and chain_hits == 0:
		parry_source = null
	if grace > 0:
		grace = maxf(0, grace - dt)
		modulate.a = 0.45 if grace > 0 and int(grace * 18) % 2 == 0 else 1.0
	if immune > 0:
		immune = maxf(0, immune - dt)
		if immune < 0.000001:
			immune = 0
		_sync_immunity_fx()
	if parry_left > 0:
		parry_left = maxf(0, parry_left - dt)
		if parry_left <= 0.000001:
			parry_left = 0
			retry = data.retry_delay
			guard_material.set_shader_parameter(&"parry", false)
	if guarding:
		guard_age += dt
		guard_material.set_shader_parameter(&"age", guard_age)
	if not guarding and state != State.HURT:
		guard = minf(data.guard_max, guard + data.guard_regen * dt)
		if guard >= data.guard_max * 0.2:
			guard_broken = false

func tick(dt: float, direction: int, running := true) -> void:
	if get_tree().paused:
		return
	machine.process_commands(dt, direction)
	if get_tree().paused:
		return
	if guarding:
		speed_x = 0
		if direction != 0 and direction != facing:
			facing = direction
			guard_fx.scale.x = facing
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
		if not jump_held and lift_speed > 0:
			lift_speed = minf(lift_speed, data.jump_speed * data.jump_cut_ratio)
		lift_speed -= data.gravity * (data.fall_gravity_scale if lift_speed <= 0 else 1.0) * dt
		if lift_speed < 0 and state == State.COMBO:
			lift_speed = maxf(lift_speed, -data.air_attack_fall_speed)
		# 只缩短命中后向下移动的距离，不重置重力或提供二次起跳。
		var fall_dt := dt - minf(dt, air_slow_left) * 0.75 if lift_speed < 0 else dt
		height = maxf(0, height + lift_speed * fall_dt)
		if height == 0:
			lift_speed = 0
	air_slow_left = maxf(0, air_slow_left - dt)
	hurtbox.position.y = -height
	if previous_height > 0 and height == 0:
		air_slow_left = 0
		kicked_dust.emit(position, 0)
		machine.on_landed()
		if get_tree().paused:
			return
		if state == State.MOVE and lift_speed == 0:
			visual.plant_feet(0)
	machine.advance(dt, direction, running)

func _tick_action(dt: float, direction: int) -> void:
	var skill := skills[action]
	var previous := elapsed / skill.duration
	elapsed += dt
	var t := minf(1.0, elapsed / skill.duration)
	var offset := Vector2.ZERO
	var roll := 0.0
	var swing := 0.0
	hit_rebound = move_toward(hit_rebound, 0, dt * 15)
	if state == State.DODGE:
		_echo()
	match state:
		State.COMBO:
			var before := position.x
			_tick_combo(skill, dt, t, direction)
			if not skill.timeline.is_empty():
				offset = timeline.advance(self, skill, previous, t, direction)
			var pose := _combo_pose(t, skill.contact)
			offset.x += facing * skill.windup_pixels * pose
			var power := minf(skill.windup_pixels / 5.0, 1.6)
			if t < skill.contact:
				swing = pose * 0.055 * power
			else:
				var follow := (t - skill.contact) / maxf(0.001, 1.0 - skill.contact)
				swing = power * (0.085 * (1 - smoothstep(0.04, 0.5, follow)) - 0.018 * sin(PI * follow))
			if absf(t - skill.contact) < 0.14 and dt > 0:
				var speed := absf(position.x - before) / dt
				_echo(lerpf(0.075, 0.04, smoothstep(60, 360, speed)))
		State.DODGE:
			roll = lerpf(smoothstep(0, 1, t), 1 - pow(1 - t, 3), data.dodge_burst)
			_move_to(start_x + facing * skill.distance * roll)
		State.SKILL:
			offset = timeline.advance(self, skill, previous, t, direction)
	visual.action(action, dt, elapsed, facing, height, offset, roll)
	if state == State.HURT:
		visual.hurt_pose(elapsed, height, hurt_direction, hurt_travel)
	elif swing != 0 or hit_rebound > 0:
		visual.attack_pose(facing, height, swing, hit_rebound)
	if t >= 1.0:
		machine.complete()

func _combo_pose(t: float, contact: float) -> float:
	if t >= contact:
		return 0.6 * (1 - smoothstep(0, 0.2, t - contact))
	var pull := contact * 0.6
	var depth := 0.6 if combo > 0 and not countering and start_height == 0 else 1.0
	return -depth * smoothstep(0, pull, t) + (depth + 0.6) * smoothstep(pull, contact, t)

func _echo(interval := 0.045) -> void:
	if elapsed - last_echo < interval:
		return
	visual.echo()
	last_echo = elapsed

func _tick_move(dt: float, direction: int, running: bool) -> void:
	var previous_x := position.x
	var pace := 1.0 if running else data.walk_ratio
	var rate := data.acceleration if direction else data.braking
	if height == 0 and move_direction != 0 and direction != move_direction and absf(speed_x) > data.speed * data.walk_ratio:
		kicked_dust.emit(position, move_direction)
		visual.plant_feet(move_direction, direction != 0)
	move_direction = direction if height == 0 else 0
	if direction * speed_x < 0:
		rate *= data.turn_boost
	speed_x = move_toward(speed_x, direction * data.speed * pace, dt * rate)
	if direction != 0:
		facing = direction
	_move_to(position.x + speed_x * dt)
	if (speed_x < 0 and position.x == bounds.x) or (speed_x > 0 and position.x == bounds.y):
		speed_x = 0
		move_direction = 0
	if direction == 0 and height == 0 and visual.advance_defense(dt, facing, guarding):
		return
	var travel := absf(position.x - previous_x)
	visual.locomotion(dt, facing, pace if direction and travel > 0 else 0.0, travel, height, lift_speed)
	visual.settle(dt)

func _combo_area(skill: Skill, shape: AttackBox, progress := 0.0) -> Rect2:
	var origin := hurtbox.global_position
	if shape:
		return shape.bounds(origin, facing, progress)
	return Rect2(origin + Vector2(0, -78), Vector2(facing * skill.reach, 68)).abs()

func _assist_step(skill: Skill, target: Hurtbox, limit: float) -> float:
	var shape := skill.attack_box
	if not skill.timeline.is_empty():
		var first := skill.timeline[0]
		if first.kind != SkillEvent.Kind.MELEE or (first.start >= 0 and not is_equal_approx(first.start, skill.contact)):
			return 0
		if first.attack_box:
			shape = first.attack_box
	var area := _combo_area(skill, shape)
	var box := target.rect()
	var center := area.get_center()
	var reach := area.size.x * 0.5
	var circle := shape != null and shape.shape == AttackBox.Shape.CIRCLE
	if circle:
		var dy := center.y - clampf(center.y, box.position.y, box.end.y)
		if absf(dy) > reach:
			return 0
		reach = sqrt(reach * reach - dy * dy)
	elif area.end.y <= box.position.y or box.end.y <= area.position.y:
		return 0
	# 只补足实际判定框之间的空隙。矩形边缘刚好相接不算命中。
	var gap := (box.get_center().x - center.x) * facing - box.size.x * 0.5 - reach - stride - glide
	if circle:
		return gap if gap > 0 and gap <= limit else 0.0
	if gap < 0 or gap >= limit:
		return 0
	return minf(gap + 1, limit)

func _tick_combo(skill: Skill, dt: float, t: float, direction: int) -> void:
	trail.queue_redraw()
	if timeline.controls_movement:
		return
	var contact := skill.contact
	if elapsed <= dt:
		stride = skill.distance
		glide = absf(speed_x) * skill.duration * contact * 0.5
		var target := _front_target(global_position.x)
		if target:
			var room := maxf(0, _gap(target) - 18)
			stride = minf(stride, room)
			glide = minf(glide, maxf(0, room - stride))
			var limit := minf(data.attack_assist, room - stride - glide)
			var advancing := direction == facing or (combo > 0 and direction == 0)
			if limit > 0 and advancing and start_height == 0 and height == 0 and not countering and contact > 0 and skill.distance >= 0:
				stride += _assist_step(skill, target, limit)
		if countering and is_instance_valid(parry_source):
			var gap := (parry_source.global_position.x - global_position.x) * facing
			stride = clampf(gap - 32, 0, 124)
	var progress := smoothstep(0.12 if contact > 0.12 else 0.0, contact, t) if contact > 0 else 1.0
	# 起手惯性匀减速至命中点，补步随原有步幅推进。
	var remaining := maxf(0, 1 - t / contact) if contact > 0 else 0.0
	speed_x = facing * 2 * glide * remaining / (skill.duration * contact) if contact > 0 else 0.0
	_move_to(start_x + facing * (stride * progress + glide * (1 - remaining * remaining)))
	if not skill.timeline.is_empty():
		return
	if data.petal_effects and skill.trail == Skill.Trail.THRUST:
		if t >= contact and t - dt / skill.duration < contact:
			var streak := FX.light(self, FX.STREAK, Vector2(51 * facing, -63 - height), Vector2(115, 45))
			streak.flip_h = facing < 0
			var fade := streak.create_tween()
			fade.tween_property(streak, "modulate:a", 0.0, 0.17)
			fade.tween_callback(streak.queue_free)
	if t >= contact and t - dt / skill.duration < skill.active_end:
		var phase := clampf((t - contact) / maxf(skill.active_end - contact, 0.000001), 0, 1)
		var blade := _combo_area(skill, skill.attack_box, phase)
		var circle := skill.attack_box != null and skill.attack_box.shape == AttackBox.Shape.CIRCLE
		attack_region.emit(blade, circle)
		for box in _opponents():
			var area := box.rect()
			var id := box.get_instance_id()
			if struck.has(id) or not AttackBox.overlaps(blade, circle, area):
				continue
			struck[id] = true
			if not _strike(box, skill, blade, circle) or not data.petal_effects:
				continue
			var point: Vector2 = get_parent().to_local(last_contact)
			if not _effect(skill, null):
				var finisher := combo == data.combo.size() - 1
				effects.burst(get_parent(), point, Vector2(112, 96) if finisher else Vector2(68, 68), combo * 0.55)
			effects.petals(get_parent(), point, 6, Vector2(25 * facing, -17))
