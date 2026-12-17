class_name Enemy
extends Node2D

signal defeated(enemy: Enemy)
signal swung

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
## spawn、idle、approach、windup、strike、recover、hurt、airborne、down、rising、dead
var state := &"spawn"
var state_time := 0.0
var attack: Attack
var cast_id := 0
var hit_index := 0
var next_attack: Attack
var cooldown := 0.0
var knockback := 0.0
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

static func make(config: Data) -> Enemy:
	var enemy := Enemy.new()
	enemy.data = config
	return enemy

func _ready() -> void:
	hp = data.max_hp
	damage_trail = hp
	hurtbox.team = team
	hurtbox.receiver = self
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

func _target() -> Hurtbox:
	var best: Hurtbox = null
	var nearest := INF
	for box in Hurtbox.opponents(get_tree(), team):
		var distance := absf(box.global_position.x - global_position.x)
		if distance < nearest:
			nearest = distance
			best = box
	return best

func _attackers() -> int:
	var count := 0
	for other: Enemy in get_tree().get_nodes_in_group(GROUP):
		if other != self and other.state in [&"windup", &"strike"]:
			count += 1
	return count

func _choose() -> Attack:
	var total := 0.0
	for option in data.attacks:
		total += option.weight
	var roll := rng.randf() * total
	for option in data.attacks:
		roll -= option.weight
		if roll <= 0:
			return option
	return data.attacks.back()

func _walk(direction: float, dt: float, speed_scale := 1.0) -> void:
	position.x = clampf(position.x + direction * data.speed * speed_scale * dt, bounds.x, bounds.y)
	walk_time += dt * speed_scale

func _separate(dt: float) -> void:
	for other: Enemy in get_tree().get_nodes_in_group(GROUP):
		if other == self or not other.is_alive():
			continue
		var apart := position.x - other.position.x
		if absf(apart) < 26 * data.body_scale:
			var side := signf(apart) if apart != 0 else (1.0 if get_instance_id() > other.get_instance_id() else -1.0)
			position.x = clampf(position.x + side * 45 * dt, bounds.x, bounds.y)

func tick(dt: float) -> void:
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
	var target := _target()
	var distance := INF
	if target:
		var offset := target.global_position.x - global_position.x
		distance = absf(offset)
		if state in [&"spawn", &"idle", &"approach"] and offset != 0:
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
			if not target:
				_enter(&"idle")
			elif distance > next_attack.reach * 0.8:
				_walk(facing, dt)
			elif cooldown <= 0 and _attackers() < max_attackers:
				attack = next_attack
				cast_id += 1
				hit_index = 0
				unblockable = attack.unblockable
				_enter(&"windup")
			elif distance < next_attack.reach * 0.45:
				_walk(-facing, dt, 0.6)
			else:
				_separate(dt)
		&"windup":
			if state_time >= _windup_time():
				_strike()
		&"strike":
			if state_time >= STRIKE_FLASH:
				var overshoot := state_time - STRIKE_FLASH
				if hit_index < attack.hit_count:
					_enter(&"windup")
					state_time = overshoot
				else:
					_enter(&"recover")
		&"recover":
			if state_time >= attack.recover:
				cooldown = data.cooldown
				attack = null
				unblockable = false
				_enter(&"idle")
		&"hurt":
			if state_time >= stun:
				_enter(&"idle")
	queue_redraw()

func _windup_time() -> float:
	return attack.windup if hit_index == 0 else attack.hit_interval - STRIKE_FLASH

func in_combo(id: int) -> bool:
	return cast_id == id and attack != null and attack.hit_count > 1 and state in [&"windup", &"strike"]

func strike_bounds() -> Rect2:
	if attack.attack_box:
		return attack.attack_box.bounds(global_position, facing)
	var span := Vector2(attack.reach, data.hurtbox_size.y * data.body_scale)
	return Rect2(Vector2(global_position.x if facing > 0 else global_position.x - attack.reach, global_position.y - span.y), span)

func _strike() -> void:
	_enter(&"strike")
	hit_index += 1
	swung.emit()
	var area := strike_bounds()
	var circle := attack.attack_box != null and attack.attack_box.shape == AttackBox.Shape.CIRCLE
	for box in Hurtbox.opponents(get_tree(), team):
		if AttackBox.overlaps(area, circle, box.rect()):
			var away := int(signf(box.global_position.x - global_position.x))
			box.receiver.take_hit(attack.damage, away * attack.push, self)
			if not attack:
				break

func take_hit(amount: int, push := 0, source: Node2D = null, effect: HitEffectData = null) -> bool:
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
	var committed: bool = data.armor and state in [&"windup", &"strike"]
	if committed:
		flash = ARMOR_FLASH
		return true
	recoil = away * (0.32 if absi(push) >= 30 else 0.17)
	knockback = push if push or not source or (effect and effect.knockback == 0) else away * 6
	attack = null
	unblockable = false
	stun = effect.hit_stun if effect and effect.hit_stun >= 0 else data.stun_time
	if not data.launch_immune:
		air.hit(effect)
	_enter(air.phase if air.phase != &"" else &"hurt")
	return true

## 被完美防反：即使有霸体也会被打断。
func stagger(seconds: float) -> void:
	if state in [&"dead", &"spawn"]:
		return
	attack = null
	unblockable = false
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
	defeated.emit(self)

func _draw_fragments(t: float) -> void:
	var spread := 1 - (1 - t) * (1 - t)
	for i in 40:
		var origin := Vector2(i * 17 % 25 - 12, -(i * 31 % 82) - 5)
		var drift := Vector2(recoil * (15 + i % 7 * 6) + sin(i * 2.4) * 37, -12 - i * 13 % 47)
		var point := origin + drift * spread + Vector2.DOWN * (t * t * 24)
		var size := (4 + i % 6) * (1 - t)
		var tint := data.accent if i % 3 == 0 else data.color
		draw_rect(Rect2(point.round(), Vector2.ONE * size), tint.lerp(Color.WHITE, (1 - t) * 0.6))

func _draw() -> void:
	var s := data.body_scale
	if state != &"dead" or state_time < 0.23:
		FX.shadow(self)
	var shine := clampf(flash * 8, 0, 0.85)
	var cloth := data.color.lerp(Color.WHITE, shine)
	var trim := data.accent.lerp(Color.WHITE, shine)
	var dark := Color("2a1c24").lerp(Color.WHITE, shine * 0.6)
	var skin := Color("e0b894").lerp(Color.WHITE, shine)
	var windup := clampf(state_time / _windup_time(), 0, 1) if attack and state == &"windup" else 0.0
	var swing := REST_SWING
	match state:
		&"windup":
			swing = lerpf(REST_SWING if hit_index == 0 else 1.15, -1.9, smoothstep(0.0, 1.0, windup))
		&"strike":
			swing = lerpf(-1.9, 1.15, smoothstep(0.0, 0.7, state_time / STRIKE_FLASH))
		&"recover":
			swing = lerpf(1.15, REST_SWING, smoothstep(0.0, 1.0, state_time / attack.recover))
		&"hurt":
			swing = 0.9
		&"dead":
			swing = 1.4
	var lean := -0.14 * windup + (0.22 if state == &"strike" else 0.0)
	var angle := (lean - air.tilt()) * facing + recoil
	var origin := Vector2(0, -2 * s - air.height)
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
	var stride := sin(walk_time * 9.0) * 8.0 if state == &"approach" else 0.0
	draw_set_transform(origin, angle, Vector2(facing * s, s) * scale_factor)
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
	if state == &"strike":
		draw_arc(Vector2(2, -60), attack.reach / s * 0.75, -1.35, 0.55, 20, Color(1, 0.94, 0.8, 0.8 * (1 - state_time / STRIKE_FLASH)), 3)
	draw_set_transform(Vector2.ZERO)
	var warning := Color("ff3b3b") if unblockable else Color("ffc547")
	if state == &"windup":
		var pulse := 0.55 + 0.45 * sin(state_time * 28)
		var area := strike_bounds()
		var bar := Rect2(area.position.x - global_position.x, -4, area.size.x, 5)
		draw_rect(bar, Color(warning, 0.2 + 0.25 * pulse))
		if attack.hit_count > 1:
			for i in attack.hit_count:
				var x := (i - (attack.hit_count - 1) * 0.5) * 7
				draw_rect(Rect2(x - 2, -9, 5, 3), warning if i >= hit_index else Color("38262b"))
		draw_string(ThemeDB.fallback_font, Vector2(-5, -94 * s - 4), "!!" if unblockable else "!", HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * clampf(s, 1, 1.5)), warning)
	if state != &"dead" and (hp < data.max_hp or data.show_name):
		var width := 34.0 * maxf(s, 1.0) * (1.6 if data.show_name else 1.0)
		var top := -(data.hurtbox_size.y * s + 14) - air.height
		draw_rect(Rect2(-width / 2 - 1, top - 1, width + 2, 6), Color("221629"))
		draw_rect(Rect2(-width / 2, top, width * damage_trail / data.max_hp, 4), Color("fff1ba"))
		draw_rect(Rect2(-width / 2, top, width * hp / data.max_hp, 4), Color("ff5864") if not data.show_name else Color("ff9a3d"))
		if data.show_name:
			draw_string(ThemeDB.fallback_font, Vector2(-width / 2, top - 5), data.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("ffe5a1"))
