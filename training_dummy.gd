class_name TrainingDummy
extends Node2D

const Hurtbox = preload("res://hurtbox.gd")
const FX = preload("res://combat_fx.gd")
const Air = preload("res://air_reaction.gd")
var air := Air.new()
var stun := 0.0
const MAX_HP := 3000
const COUNTER_INTERVAL := 2.4
const COUNTER_WARNING := 1.85
const COUNTER_RANGE := 86.0
const COUNTER_DAMAGE := 100

@export var team := 1
@export var bounds := Vector2(50, 590)
var home_x := 0.0
var hp := MAX_HP
var knockback := 0.0
var knockback_distance := 0.0
var flash := 0.0
var recoil := 0.0
var counter_time := 0.0
var hurtbox := Hurtbox.new()

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	home_x = position.x
	hurtbox.team = team
	hurtbox.receiver = self
	hurtbox.control_changed.connect(_control_changed)
	add_child(hurtbox)

func reset() -> void:
	hurtbox.controlled = false
	air = Air.new()
	hurtbox.position.y = 0
	stun = 0
	hp = MAX_HP
	position.x = home_x
	knockback = 0
	flash = 0
	recoil = 0
	rotation = 0
	counter_time = 0
	reset_physics_interpolation()
	queue_redraw()

func _control_changed(active: bool) -> void:
	if active:
		knockback = 0
		stun = 0
		counter_time = 0
		recoil = 0
		rotation = 0
	queue_redraw()

func take_hit(amount: int, push := 0, source: Node2D = null, effect: HitEffectData = null, tier := Hurtbox.Tier.NORMAL) -> bool:
	if air.protected():
		return false
	hp = maxi(0, hp - amount)
	flash = effect.hit_flash if effect else 0.11
	queue_redraw()
	if hurtbox.controlled or (counter_time > COUNTER_WARNING and tier == Hurtbox.Tier.NORMAL):
		return true
	if tier >= Hurtbox.Tier.HEAVY:
		counter_time = 0
	air.hit(effect)
	stun = maxf(0, effect.hit_stun) if effect else 0.0
	var away := 1.0
	if source:
		away = signf(global_position.x - source.global_position.x)
	knockback = push if push or (effect and effect.knockback == 0) else away * 6
	knockback_distance = knockback
	recoil = away * (0.18 if absi(push) >= 30 else 0.09)
	rotation = recoil
	return true

## 命中前的状态：回正、闪白衰减和反击计时。
func update_state(dt: float, counter_enabled: bool) -> void:
	flash = maxf(0, flash - dt)
	if hurtbox.controlled:
		queue_redraw()
		return
	air.tick(dt)
	hurtbox.position.y = -air.height
	stun = maxf(0, stun - dt)
	recoil = move_toward(recoil, 0, dt * 1.1)
	rotation = recoil
	if counter_enabled and air.phase == &"" and stun <= 0:
		counter_time += dt
		if counter_time >= COUNTER_INTERVAL:
			counter_time = 0
			for box in Hurtbox.opponents(get_tree(), team):
				if absf(box.global_position.x - global_position.x) <= COUNTER_RANGE:
					box.receiver.take_hit(COUNTER_DAMAGE, 0, self)
	else:
		counter_time = 0
	queue_redraw()

## 英雄结算之后的位移：先完成击退，再缓慢回到原位。
func update_motion(dt: float) -> void:
	if hurtbox.controlled:
		return
	if not is_zero_approx(knockback):
		var step := move_toward(0.0, knockback, 290 * dt)
		position.x = clampf(position.x + step, bounds.x, bounds.y)
		knockback -= step
	elif flash == 0 and air.phase == &"":
		position.x = move_toward(position.x, home_x, dt * 45)
		if hp == 0:
			hp = MAX_HP

func _draw() -> void:
	FX.shadow(self)
	draw_set_transform(Vector2(0, -air.height), 0)
	draw_rect(Rect2(-32, -98, 64, 7), Color("221629"))
	draw_rect(Rect2(-31, -97, 62.0 * hp / MAX_HP, 5), Color("ff5864"))
	if counter_time > COUNTER_WARNING:
		draw_rect(Rect2(-COUNTER_RANGE, -5, COUNTER_RANGE * 2, 6), Color("ff433bb0"))
		draw_string(ThemeDB.fallback_font, Vector2(-4, -96), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.ORANGE_RED)
	var lead := FX.knockback_lead(knockback_distance, knockback)
	var shift := clampf(position.x + lead, bounds.x, bounds.y) - position.x
	var dip := absf(recoil) * 0.4
	draw_set_transform(Vector2(shift, -air.height), air.tilt(), Vector2(1 + dip * 0.4, 1 - dip))
	var shine := clampf(flash * 8, 0, 0.85)
	var edge := Color("442433").lerp(Color.WHITE, shine)
	for box: Rect2 in [Rect2(-7, -85, 14, 84), Rect2(-34, -63, 68, 12), Rect2(-25, -9, 50, 9)]:
		draw_rect(box, edge)
		draw_rect(box.grow(-2), Color("ac5a31"))
		draw_line(box.position + Vector2(2, 2), box.position + Vector2(box.size.x - 2, 2), Color("ffcd77"), 2)
	for r in [22, 19, 14, 9, 4]:
		var color := Color("cd4031") if r in [14, 4] else Color("ffe1a1")
		draw_circle(Vector2(0, -52), r, edge if r == 22 else color.lerp(Color.WHITE, shine))
	if hurtbox.controlled:
		draw_set_transform(Vector2.ZERO)
		FX.control_mark(self, hurtbox.size, air.height)
