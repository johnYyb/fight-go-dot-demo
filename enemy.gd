class_name Enemy
extends Node2D

signal defeated(enemy: Enemy)
signal swung
signal phase_two_started(enemy: Enemy)

const Data = preload("res://enemy_data.gd")
const Attack = preload("res://enemy_attack.gd")
const Hurtbox = preload("res://hurtbox.gd")
const FX = preload("res://combat_fx.gd")
const Air = preload("res://air_reaction.gd")
var air := Air.new()
const GROUP := &"enemies"
const STRIKE_FLASH := 0.14
const DEATH_TIME := 0.7
const ARMOR_FLASH := 0.06
## 武器放松时指向前下方的角度。
const REST_SWING := 0.85

@export var team := 1
var data: Data
var hp := 0
var phase_two := false
## spawn、idle、approach、windup、strike、recover、hurt、controlled、airborne、down、rising、dead
var state := &"spawn"
var state_time := 0.0
var attack: Attack
var cast_id := 0
var hit_index := 0
var next_attack: Attack
var cooldown := 0.0
var knockback := 0.0
var knockback_distance := 0.0
var flash := 0.0
var recoil := 0.0
var damage_trail := 0.0
var trail_hold := 0.0
var stun := 0.0
var facing := -1
var bounds := Vector2(44, 596)
## 同一时间最多有几个敌人处于出招状态，避免围殴时无处可躲。
var max_attackers := 2
var unblockable := false
var hurtbox := Hurtbox.new()
var rng := RandomNumberGenerator.new()
var walk_time := 0.0
var walking := false

## 英雄本步伤害结算后创建，敌人依次行动时仍读取目标的实时位置。
class CombatFrame:
	var enemies: Array[Node]
	var attackers: Array[Enemy] = []
	var lineup: Array[Vector2] = []
	var order: Dictionary[Node, int] = {}
	var by_team: Dictionary[int, Array] = {}

	func _init(tree: SceneTree) -> void:
		enemies = tree.get_nodes_in_group(Enemy.GROUP)
		for enemy: Enemy in enemies:
			if enemy.is_attacking():
				attackers.append(enemy)

	func targets(enemy: Enemy) -> Array[Hurtbox]:
		if not by_team.has(enemy.team):
			by_team[enemy.team] = Hurtbox.opponents(enemy.get_tree(), enemy.team)
		return by_team[enemy.team]

	# 只在需要排队时建立一次左右顺序，重合时按入场顺序稳定分开。
	func ahead(enemy: Enemy) -> Enemy:
		if enemies.size() < 2:
			return null
		if lineup.is_empty():
			lineup.resize(enemies.size())
			for i in enemies.size():
				var unit: Enemy = enemies[i]
				lineup[i] = Vector2(unit.position.x, i)
			lineup.sort()
			for i in lineup.size():
				order[enemies[int(lineup[i].y)]] = i
		var index := order[enemy] + enemy.facing
		return enemies[int(lineup[index].y)] if index >= 0 and index < lineup.size() else null

static func make(config: Data) -> Enemy:
	var enemy := Enemy.new()
	enemy.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	enemy.data = config
	return enemy

func _ready() -> void:
	hp = data.max_hp
	damage_trail = hp
	hurtbox.team = team
	hurtbox.receiver = self
	hurtbox.control_changed.connect(_control_changed)
	hurtbox.size = data.hurtbox_size * data.body_scale
	add_child(hurtbox)
	add_to_group(GROUP)
	rng.randomize()
	queue_redraw()

func is_alive() -> bool:
	return state != &"dead"

func _enter(next: StringName) -> void:
	state = next
	state_time = 0.0

func _finish_attack() -> void:
	if attack:
		var interval := data.cooldown * (data.phase_two_cooldown_scale if phase_two else 1.0)
		cooldown = maxf(cooldown, interval)
	attack = null
	unblockable = false

func is_attacking() -> bool:
	return state == &"windup" or state == &"strike"

func _target(targets: Array[Hurtbox]) -> Hurtbox:
	var best: Hurtbox = null
	var nearest := INF
	for box in targets:
		if not is_instance_valid(box.receiver):
			continue
		var distance := absf(box.global_position.x - global_position.x)
		if distance < nearest:
			nearest = distance
			best = box
	return best

func _weight(option: Attack) -> float:
	return option.weight * (option.phase_two_weight_scale if phase_two else 1.0)

func _choose() -> Attack:
	var total := 0.0
	for option in data.attacks:
		total += _weight(option)
	var roll := rng.randf() * total
	for option in data.attacks:
		roll -= _weight(option)
		if roll <= 0:
			return option
	return data.attacks.back()

func _walk(direction: float, dt: float, speed_scale := 1.0) -> void:
	var start := position.x
	position.x = clampf(position.x + direction * data.speed * speed_scale * dt, bounds.x, bounds.y)
	walking = position.x != start
	walk_time += dt * speed_scale

func _approach(dt: float, frame: CombatFrame, distance: float) -> void:
	var reach := next_attack.reach * data.approach_ratio
	var ready := cooldown <= 0 and frame.attackers.size() < max_attackers
	var minimum := 0.0
	for other in frame.attackers:
		var gap := (other.position.x - position.x) * facing
		var spacing := 13.0 * (data.body_scale + other.data.body_scale)
		if gap <= distance and gap > -spacing:
			minimum = maxf(minimum, distance - gap + spacing)
	if ready and distance <= reach and distance >= minimum:
		attack = next_attack
		cast_id += 1
		hit_index = 0
		unblockable = attack.unblockable
		_enter(&"windup")
		return
	if not ready or minimum > reach:
		var front := frame.ahead(self)
		if front:
			var gap := (front.position.x - position.x) * facing
			if gap < distance:
				minimum = maxf(minimum, distance - gap + 13.0 * (data.body_scale + front.data.body_scale))
		minimum = maxf(minimum, next_attack.reach * data.backoff_ratio)
	if distance < minimum:
		_walk(-facing, minf(dt, (minimum - distance) / (data.speed * 0.6)), 0.6)
	elif distance > reach and distance > minimum:
		_walk(facing, minf(dt, (distance - minimum) / data.speed))

func tick(dt: float, frame: CombatFrame = null) -> void:
	state_time += dt
	flash = maxf(0, flash - dt)
	cooldown = maxf(0, cooldown - dt)
	if state == &"dead":
		modulate.a = 1.0 - smoothstep(0.4, DEATH_TIME, state_time)
		if state_time >= DEATH_TIME:
			queue_free()
		queue_redraw()
		return
	recoil = move_toward(recoil, 0, dt * 1.8)
	trail_hold = maxf(0, trail_hold - dt)
	if trail_hold == 0:
		damage_trail = move_toward(damage_trail, hp, data.max_hp * dt * 1.6)
	if hurtbox.controlled:
		queue_redraw()
		return
	if not is_zero_approx(knockback):
		var step := move_toward(0.0, knockback, 290 * dt)
		position.x = clampf(position.x + step, bounds.x, bounds.y)
		knockback -= step
	if air.phase != &"":
		air.tick(dt)
		hurtbox.position.y = -air.height
		if state != air.phase:
			_enter(air.phase if air.phase != &"" else &"idle")
		queue_redraw()
		return
	if not frame:
		frame = CombatFrame.new(get_tree())
	var was_attacking := is_attacking()
	var target: Hurtbox
	var distance := INF
	if state in [&"spawn", &"idle", &"approach"]:
		target = _target(frame.targets(self))
	if target:
		var offset := target.global_position.x - global_position.x
		distance = absf(offset)
		if offset != 0:
			facing = 1 if offset > 0 else -1
	match state:
		&"spawn":
			if state_time >= data.spawn_time:
				_enter(&"idle")
		&"idle":
			if state_time >= 0.15 and target:
				next_attack = _choose()
				_enter(&"approach")
		&"approach":
			walking = false
			if not target:
				_enter(&"idle")
			else:
				_approach(dt, frame, distance)
		&"windup":
			if state_time >= _windup_time():
				_strike(frame)
		&"strike":
			if state_time >= STRIKE_FLASH:
				var overshoot := state_time - STRIKE_FLASH
				if hit_index < attack.hit_count:
					_enter(&"windup")
					state_time = overshoot
				else:
					_enter(&"recover")
		&"recover":
			if attack.retreat_distance > 0:
				var before := _retreat_progress(state_time - dt)
				var step := attack.retreat_distance * (_retreat_progress(state_time) - before)
				position.x = clampf(position.x - facing * step, bounds.x, bounds.y)
			if state_time >= attack.recover:
				_finish_attack()
				_enter(&"idle")
		&"hurt":
			if state_time >= stun:
				_enter(&"idle")
	if was_attacking != is_attacking():
		if was_attacking:
			frame.attackers.erase(self)
		else:
			frame.attackers.append(self)
	queue_redraw()

func _windup_time() -> float:
	return attack.windup if hit_index == 0 else attack.hit_interval - STRIKE_FLASH

func _retreat_progress(time: float) -> float:
	return smoothstep(0.08, 0.8, time / attack.recover)

func in_combo(id: int) -> bool:
	return cast_id == id and attack != null and attack.hit_count > 1 and is_attacking()

func strike_bounds() -> Rect2:
	if attack.attack_box:
		return attack.attack_box.bounds(global_position, facing)
	var span := Vector2(attack.reach, data.hurtbox_size.y * data.body_scale)
	return Rect2(Vector2(global_position.x if facing > 0 else global_position.x - attack.reach, global_position.y - span.y), span)

func _strike(frame: CombatFrame = null) -> void:
	_enter(&"strike")
	hit_index += 1
	swung.emit()
	var area := strike_bounds()
	var circle := attack.attack_box != null and attack.attack_box.shape == AttackBox.Shape.CIRCLE
	var targets := frame.targets(self) if frame else Hurtbox.opponents(get_tree(), team)
	for box in targets:
		if is_instance_valid(box.receiver) and AttackBox.overlaps(area, circle, box.rect()):
			var away := int(signf(box.global_position.x - global_position.x))
			box.receiver.take_hit(attack.damage, away * attack.push, self)
			if not attack:
				break

func _resists(tier: Hurtbox.Tier) -> bool:
	if not attack or not is_attacking():
		return false
	return tier < (Hurtbox.Tier.ULTIMATE if attack.heavy else Hurtbox.Tier.HEAVY)

func _control_changed(active: bool) -> void:
	if state == &"dead":
		return
	if active:
		_finish_attack()
		knockback = 0
		stun = 0
		recoil = 0
		_enter(&"controlled")
	else:
		_enter(air.phase if air.phase != &"" else &"idle")
	queue_redraw()

func take_hit(amount: int, push := 0, source: Node2D = null, effect: HitEffectData = null, tier := Hurtbox.Tier.NORMAL) -> bool:
	if state in [&"dead", &"spawn"] or air.protected():
		return false
	hp = maxi(0, hp - amount)
	trail_hold = 0.13
	queue_redraw()
	flash = effect.hit_flash if effect else 0.11
	var away := signf(global_position.x - source.global_position.x) if source else -float(facing)
	if push:
		away = signi(push)
	if hp == 0:
		_die(away)
		return true
	# 转阶段只影响后续选招和冷却，不切换动作，也不解除已有强控。
	if not phase_two and data.phase_two_at > 0 and hp <= data.max_hp * data.phase_two_at:
		phase_two = true
		phase_two_started.emit(self)
	if hurtbox.controlled:
		return true
	if _resists(tier):
		if data.armor:
			flash = ARMOR_FLASH
		else:
			recoil = away * 0.08
		return true
	recoil = away * (0.32 if absi(push) >= 30 else 0.17)
	knockback = push if push or not source or (effect and effect.knockback == 0) else away * 6
	knockback_distance = knockback
	_finish_attack()
	stun = effect.hit_stun if effect and effect.hit_stun >= 0 else data.stun_time
	if not data.launch_immune:
		air.hit(effect)
	_enter(air.phase if air.phase != &"" else &"hurt")
	return true

## 完美防反和提前反击可以打断普通出招，不能中断重击。
func stagger(seconds: float) -> void:
	if state in [&"dead", &"spawn", &"controlled"] or _resists(Hurtbox.Tier.HEAVY):
		return
	_finish_attack()
	stun = seconds
	cooldown = maxf(cooldown, 0.4)
	flash = 0.2
	recoil = -facing * 0.28
	_enter(&"hurt")

func _die(away: float) -> void:
	recoil = away
	attack = null
	unblockable = false
	hurtbox.receiver = null
	hurtbox.remove_from_group(Hurtbox.GROUP)
	remove_from_group(GROUP)
	_enter(&"dead")
	hurtbox.controlled = false
	defeated.emit(self)

func _draw_fragments(t: float) -> void:
	var spread := 1 - (1 - t) * (1 - t)
	for i in 40:
		var origin := Vector2(i * 17 % 25 - 12, -(i * 31 % 82) - 5)
		var drift := Vector2(recoil * (15 + i % 7 * 6) + sin(i * 2.4) * 37, -12 - i * 13 % 47)
		var point := origin + drift * spread + Vector2.DOWN * (t * t * 24)
		var size := (4 + i % 6) * (1 - t)
		var tint := data.accent if i % 3 == 0 else (data.phase_two_color if phase_two else data.color)
		draw_rect(Rect2(point.round(), Vector2.ONE * size), tint.lerp(Color.WHITE, (1 - t) * 0.6))

func _draw_warning(progress: float, s: float) -> void:
	var warning := Color("ff3b3b") if unblockable else Color("ffc547")
	var area := strike_bounds()
	var bar := Rect2(area.position.x - global_position.x, -4, area.size.x, 5)
	var fill := bar
	fill.size.x *= progress
	if facing < 0:
		fill.position.x = bar.end.x - fill.size.x
	var imminent := _windup_time() - state_time <= 0.12
	draw_rect(bar.grow(1), Color("24162ae6"))
	draw_rect(bar, Color(warning, 0.28))
	draw_rect(fill, warning)
	var edge := fill.end.x if facing > 0 else fill.position.x
	draw_rect(Rect2(edge - 1, -5, 2, 7), Color.WHITE)
	if attack.hit_count > 1:
		for i in attack.hit_count:
			var x := (i - (attack.hit_count - 1) * 0.5) * 7
			draw_rect(Rect2(x - 2, -10, 5, 3), warning if i >= hit_index else Color("38262b"))
	var badge := Vector2(-facing * (32 * s + 13), -78 * s)
	if data.sprite_sheet:
		badge = Vector2(-facing * (44 * s + 13), -63 * s)
	if position.x + badge.x < bounds.x or position.x + badge.x > bounds.y:
		badge.x = -badge.x
	draw_circle(badge, 13, Color("291729"))
	if imminent:
		draw_arc(badge, 13, 0, TAU, 24, warning, 2)
	if attack.heavy:
		for y in [10, 15]:
			var tip := badge + Vector2(0, y)
			draw_polyline(PackedVector2Array([tip + Vector2(-10, 0), tip + Vector2(0, 5), tip + Vector2(10, 0)]), warning, 3)
	draw_string(ThemeDB.fallback_font, badge + Vector2(-12, 7), "!!" if unblockable else "!", HORIZONTAL_ALIGNMENT_CENTER, 24, 20, warning)

func _sprite_frame(windup: float) -> int:
	match state:
		&"approach":
			if walking:
				return 2 + int(walk_time * 9) % 4
		&"windup":
			if windup < 0.4:
				return 6 if windup < 0.2 else 7
			return 8 if windup < 0.86 else 9
		&"strike":
			return 10 if state_time < STRIKE_FLASH * 0.5 else 11
		&"recover":
			return 12 if state_time < attack.recover * 0.6 else 13
		&"hurt":
			return 14 if state_time < minf(stun * 0.5, 0.12) else 15
		&"controlled", &"airborne", &"dead":
			return 14
		&"down", &"rising":
			return 15
	return int(state_time * 2.5) % 2

func _draw_placeholder(origin: Vector2, angle: float, size: float, windup: float, shine: float) -> void:
	var cloth := (data.phase_two_color if phase_two else data.color).lerp(Color.WHITE, shine)
	var trim := data.accent.lerp(Color.WHITE, shine)
	var dark := Color("2a1c24").lerp(Color.WHITE, shine * 0.6)
	var skin := Color("e0b894").lerp(Color.WHITE, shine)
	var swing := REST_SWING
	var lean := 0.0
	var compression := 0.0
	var stride := sin(walk_time * 9.0) * 8.0 if state == &"approach" else 0.0
	match state:
		&"windup":
			# 先蓄势，再在命中前挥出；判定帧已到达接触姿势。
			var brace := smoothstep(0.0, 0.58, windup)
			var release := smoothstep(0.82, 1.0, windup)
			swing = lerpf(REST_SWING if hit_index == 0 else 1.15, -2.25 if attack.heavy else -1.9, brace)
			swing = lerpf(swing, -0.15, release)
			lean = lerpf(-brace * (0.22 if attack.heavy else 0.14), 0.22, release)
			compression = brace * (0.12 if attack.heavy else 0.055) * (1.0 - release)
		&"strike":
			swing = lerpf(-0.15, 1.15, smoothstep(0.0, 0.7, state_time / STRIKE_FLASH))
			lean = 0.22 * (1.0 - smoothstep(0.0, STRIKE_FLASH, state_time))
		&"recover":
			var recovery := state_time / attack.recover
			swing = lerpf(1.15, REST_SWING, smoothstep(0.0, 1.0, recovery))
			if attack.retreat_distance > 0:
				var retreat := _retreat_progress(state_time)
				stride = sin(retreat * TAU) * 8
				lean = -0.12 * sin(retreat * PI)
			elif attack.heavy:
				var opening := smoothstep(0.0, 0.14, recovery) * (1.0 - smoothstep(0.55, 1.0, recovery))
				lean = 0.18 * opening
				compression = 0.1 * opening
				swing += 0.35 * opening
		&"hurt":
			var impact := 1.0 - smoothstep(0.0, maxf(0.01, minf(stun, 0.2)), state_time)
			compression = impact * (0.07 + 0.2 * absf(recoil))
			swing += 0.55 * impact
			stride = -5 * impact
		&"controlled":
			swing = 0.9
		&"dead":
			swing = 1.4
	draw_set_transform(origin, angle + lean * facing, Vector2(facing * (1 + compression * 0.4), 1 - compression) * size)
	draw_rect(Rect2(-9 + stride, -34, 8, 34), dark)
	draw_rect(Rect2(1 - stride, -34, 8, 34), dark.lightened(0.08))
	draw_rect(Rect2(-12, -66, 24, 36), cloth)
	draw_rect(Rect2(-12, -40, 24, 5), trim)
	draw_rect(Rect2(-14, -70, 28, 7), trim)
	draw_circle(Vector2(1, -80), 9, skin)
	draw_arc(Vector2(1, -82), 10, PI, TAU, 14, dark, 4)
	draw_rect(Rect2(-8, -90, 18, 6), dark)
	draw_rect(Rect2(3, -83, 5, 2), dark)
	var shoulder := Vector2(8, -62)
	var tip := shoulder + Vector2.from_angle(swing) * 34
	draw_line(shoulder, shoulder + Vector2.from_angle(swing) * 14, skin, 5)
	draw_line(shoulder + Vector2.from_angle(swing) * 14, tip, Color("c9d2e0").lerp(Color.WHITE, shine), 4)
	draw_line(shoulder + Vector2.from_angle(swing) * 12, shoulder + Vector2.from_angle(swing) * 16 + Vector2.from_angle(swing + PI / 2) * 6, trim, 3)

func _draw() -> void:
	var s := data.body_scale
	if state != &"dead" or state_time < 0.23:
		FX.shadow(self)
	var angle := recoil - air.tilt() * facing
	var origin := Vector2(0, -2 * s - air.height)
	if knockback != 0:
		var lead := FX.knockback_lead(knockback_distance, knockback)
		origin.x = clampf(position.x + lead, bounds.x, bounds.y) - position.x
	var scale_factor := 1.0
	if state == &"dead":
		angle = recoil * 0.32
		origin.x = recoil * 12 * smoothstep(0, 0.16, state_time)
		if state_time > 0.09:
			draw_set_transform(origin, angle, Vector2.ONE * s)
			_draw_fragments(clampf((state_time - 0.09) / (DEATH_TIME - 0.09), 0, 1))
			scale_factor = 1 - smoothstep(0.09, 0.23, state_time)
			if scale_factor <= 0:
				return
			origin.y -= 42 * s * (1 - scale_factor)
	var windup := clampf(state_time / _windup_time(), 0, 1) if attack and state == &"windup" else 0.0
	var shine := clampf(flash * 8, 0, 0.85)
	if data.sprite_sheet:
		var frame := _sprite_frame(windup)
		var cell := Rect2(frame % 4 * 128, floori(frame / 4.0) * 128, 128, 128)
		var tint := Color.WHITE
		if phase_two:
			tint = Color.WHITE.lerp(data.phase_two_color, 0.6) * 1.9
		tint = tint.lerp(Color(4, 4, 4), shine)
		tint.a = 1
		var dip := absf(recoil) * 0.3 if state == &"hurt" else 0.0
		draw_set_transform(origin, angle, Vector2(facing * (1 + dip * 0.4), 1 - dip) * s * scale_factor)
		draw_texture_rect_region(data.sprite_sheet, Rect2(-56, -124, 128, 128), cell, tint)
	else:
		_draw_placeholder(origin, angle, s * scale_factor, windup, shine)
	if is_attacking() and data.armor and flash > 0:
		draw_line(Vector2(-13, -67), Vector2(13, -67), Color("fff4b8"), 3)
		draw_line(Vector2(8, -73), Vector2(8, -61), Color.WHITE, 2)
	if state == &"strike":
		draw_arc(Vector2(2, -60), attack.reach / s * 0.75, -1.35, 0.55, 20, Color(1, 0.94, 0.8, 0.8 * (1 - state_time / STRIKE_FLASH)), 3)
	draw_set_transform(Vector2.ZERO)
	if hurtbox.controlled:
		FX.control_mark(self, hurtbox.size, air.height)
	if state == &"windup":
		_draw_warning(windup, s)
	if state != &"dead" and (hp < data.max_hp or data.show_name):
		var width := 34.0 * maxf(s, 1.0) * (1.6 if data.show_name else 1.0)
		var height := maxf(data.hurtbox_size.y, 91.0) if data.sprite_sheet else data.hurtbox_size.y
		var top := -(height * s + 14) - air.height
		draw_rect(Rect2(-width / 2 - 1, top - 1, width + 2, 6), Color("221629"))
		draw_rect(Rect2(-width / 2, top, width * damage_trail / data.max_hp, 4), Color("fff1ba"))
		var bar_color := Color("ff9a3d") if data.show_name else Color("ff5864")
		draw_rect(Rect2(-width / 2, top, width * hp / data.max_hp, 4), Color("ff344e") if phase_two else bar_color)
		if data.phase_two_at > 0:
			draw_rect(Rect2(width * (data.phase_two_at - 0.5) - 1, top - 1, 2, 6), Color("ffe5a1"))
		if data.show_name:
			var title := data.title + "  II" if phase_two else data.title
			draw_string(ThemeDB.fallback_font, Vector2(-width / 2, top - 5), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("ffe5a1"))
