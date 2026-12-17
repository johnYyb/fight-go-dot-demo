extends Node2D

signal back_requested
signal hero_down
const Roster = preload("res://roster.gd")
const Fighter = preload("res://fighter.gd")
const HUD = preload("res://hud.gd")
const Dummy = preload("res://training_dummy.gd")
const Hurtbox = preload("res://hurtbox.gd")
const FX = preload("res://combat_fx.gd")
const Audio = preload("res://combat_audio.gd")
const Chain = preload("res://hit_chain.gd")
const DebugPanel = preload("res://combat_debug.gd")
const HITSTOP := 0.05
const PARRY_STOP := 0.08
const PARRY_SLOW := 0.55
const Sparks = preload("res://parry_sparks.gd")
var sparks := Sparks.new()
var motion_fx := preload("res://motion_fx.gd").new()
var slow_left := 0.0
const MOVE_ACTIONS := {&"move_left": -1, &"move_right": 1}
## 英雄可移动的左右边界，以及死亡后的复活位置。
@export var arena_bounds := Vector2(44, 596)
@export var spawn_x := 218.0
## 场景中的木桩之外，再按间距额外生成的数量。
@export var extra_dummies := 1
## 关闭后不放木桩、不能切换英雄，由关卡接管场景。
@export var training_mode := true
@export var dummy_spacing := 120.0
var selected := 0
@onready var hero: Fighter = $Hero
@onready var hud: HUD = $HUD
@onready var dummy: Dummy = $Dummy
@onready var camera: Camera2D = $Camera2D
@onready var backdrop: CanvasItem = $Background
var dummies: Array[Dummy] = []
## 每个物理帧会被调用 tick(dt) 的额外对象，例如敌人，顿帧时同样冻结。
var actors: Array[Node] = []
var freeze := 0.0
var total := 0
var shake_left := 0.0
var shake_strength := 0.0
var shake_direction := 0
var zoom_peak := 0.0
var zoom_start := 0.0
var zoom_age := 0.0
var chain := Chain.new()
var audio := Audio.new()
var debug_panel: DebugPanel
var played_hit := false
var clock := 0.0
var held_directions: Dictionary[int, int] = {}
var walking := false

## 暂停（大招特写）期间仍接收方向键，保证按住的方向在恢复后依然有效。
class MoveListener extends Node:
	var arena: Node
	func _input(event: InputEvent) -> void:
		arena._move_event(event)

func _ready() -> void:
	motion_fx.z_index = 2
	add_child(motion_fx)
	hero.kicked_dust.connect(_dust)
	sparks.z_index = 3
	add_child(sparks)
	add_child(audio)
	audio.start_music()
	for button in [hud.selector, hud.counter]:
		button.pressed.connect(audio.play.bind(Audio.UI))
	hero.draw.connect(func(): FX.shadow(hero))
	hero.impact.connect(_hit)
	hero.action_started.connect(_action_sound)
	hero.parried.connect(_parried)
	hero.damaged.connect(_damaged)
	hero.defeated.connect(_hero_defeated)
	hero.bounds = arena_bounds
	hud.command.connect(_command)
	hud.guard_released.connect(_release_guard)
	hud.jump_released.connect(hero.release_jump)
	hud.left.button_down.connect(_move_input.bind(-1, -1, true))
	hud.left.button_up.connect(_move_input.bind(-1, -1, false))
	hud.right.button_down.connect(_move_input.bind(1, 1, true))
	hud.right.button_up.connect(_move_input.bind(1, 1, false))
	hud.back_requested.connect(_back)
	hud.switch_requested.connect(_switch_character)
	var listener := MoveListener.new()
	listener.arena = self
	listener.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(listener)
	if training_mode:
		dummies.append(dummy)
		for i in extra_dummies:
			spawn_dummy(dummy.position.x + dummy_spacing * (i + 1))
	else:
		remove_child(dummy)
		dummy.free()
	if Roster.load_all().is_empty():
		set_physics_process(false)
		return
	select_hero(selected)
	if training_mode and OS.is_debug_build():
		debug_panel = DebugPanel.new()
		add_child(debug_panel)
		debug_panel.setup(hero)
	hero.queue_redraw()
	hud.refresh(hero, total)

func _hero_defeated() -> void:
	chain.reset()
	audio.play(Audio.FALL)
	if training_mode:
		hero.respawn(spawn_x)
	else:
		hero_down.emit()

func spawn_dummy(x: float) -> Dummy:
	var extra := Dummy.new()
	extra.position = Vector2(x, dummy.position.y)
	extra.z_index = dummy.z_index
	add_child(extra)
	dummies.append(extra)
	return extra

func remove_dummy(target: Dummy) -> void:
	dummies.erase(target)
	remove_child(target)
	target.queue_free()

func _direction() -> int:
	var directions := held_directions.values()
	return int(directions.has(1)) - int(directions.has(-1))

func _move_input(source: int, direction: int, pressed: bool) -> void:
	if pressed:
		held_directions[source] = direction
	else:
		held_directions.erase(source)

func _source(event: InputEvent) -> int:
	if event is InputEventKey:
		return event.physical_keycode if event.physical_keycode else event.keycode
	if event is InputEventJoypadButton:
		return 1_000_000 + event.device * 128 + event.button_index
	return 2_000_000

func _move_event(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action(&"walk"):
		walking = event.is_pressed()
		return
	if event.is_action_released(&"jump"):
		hero.release_jump()
		return
	if event.is_action_released(&"guard"):
		_release_guard()
		return
	for action: StringName in MOVE_ACTIONS:
		if event.is_action(action):
			_move_input(_source(event), MOVE_ACTIONS[action], event.is_pressed())
			return

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		held_directions.clear()
		walking = false
		if is_node_ready():
			_release_guard()
			hero.release_jump()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	for action: StringName in hud.keys:
		if event.is_action_pressed(action):
			_command(hud.keys[action])
			return
	if event.is_action_pressed(&"jump"):
		_command(&"jump")
	elif event.is_action_pressed(&"guard"):
		_command(&"guard")
	elif event.is_action_pressed(&"switch_hero"):
		_switch_character()
	elif event.is_action_pressed(&"toggle_counter") and training_mode:
		hud.counter.button_pressed = not hud.counter.button_pressed
	elif event.is_action_pressed(&"back"):
		_back()

func _back() -> void:
	if back_requested.get_connections().is_empty():
		var err := get_tree().change_scene_to_file("res://lobby.tscn")
		if err != OK:
			push_error(error_string(err))
	else:
		back_requested.emit()

func _freeze(seconds: float, strength: float, duration: float, direction := 0) -> void:
	freeze = maxf(freeze, seconds)
	hero.hitstop = freeze > 0.000001
	if duration > 0 and strength > 0:
		shake_left = maxf(shake_left, duration)
		if strength >= shake_strength:
			shake_direction = direction
		shake_strength = maxf(shake_strength, strength)
		camera.offset = Vector2(shake_direction if shake_direction else 1, 0.5) * shake_strength

func _dust(point: Vector2, direction: int) -> void:
	motion_fx.emit(point, direction, hero.data.accent)

func _action_sound(key: StringName) -> void:
	if hero.state == Fighter.State.COMBO:
		audio.play(Audio.SWING)
	elif key == &"dodge":
		if hero.height == 0:
			_dust(hero.position, -hero.facing)
		audio.play(Audio.DODGE)
	elif hero.state == Fighter.State.SKILL:
		audio.play(Audio.ULTIMATE if hero.machine.skill_slot == hero.data.ultimate else Audio.SKILL)

func _parried() -> void:
	var stop := 0.04 if hero.chain_hits > 0 else PARRY_STOP
	_freeze(stop, 4, stop)
	slow_left = 0.15 if hero.chain_hits > 0 else PARRY_SLOW
	backdrop.modulate = Color("596181")
	sparks.burst(hero.position + Vector2(hero.facing * 28, -52 - hero.height))
	audio.play(Audio.PARRY)
	hud.refresh(hero, total)

func combat_speed() -> float:
	if (hero.countering and not hero.settings.auto) or (hero.pending == &"attack" and hero.counter_left > 0):
		return 1.0
	return 0.22 if slow_left > 0 else 1.0

func _command(key: StringName) -> void:
	if debug_panel and debug_panel.paused:
		debug_panel.command = key
		return
	hero.request(key, _direction())

func _release_guard() -> void:
	if debug_panel and debug_panel.command == &"guard":
		debug_panel.command = &""
	hero.release_guard()

func _switch_character() -> void:
	if not training_mode or Roster.heroes.size() < 2:
		return
	select_hero((selected + 1) % Roster.heroes.size())

func select_hero(index: int) -> void:
	selected = index
	hero.select_hero(Roster.heroes[index])
	hero.bounds = arena_bounds
	hud.select_hero(hero.data, Roster.heroes[(index + 1) % Roster.heroes.size()])
	hud.selector.visible = training_mode and hud.selector.visible
	hud.counter.visible = training_mode
	total = 0
	chain.reset()
	hud.refresh_chain(chain)
	if debug_panel:
		debug_panel.clear_frame()
		debug_panel.command = &""
	backdrop.modulate = Color.WHITE
	slow_left = 0
	sparks.hide()
	motion_fx.bursts.clear()
	motion_fx.queue_redraw()
	freeze = 0
	shake_left = 0
	shake_strength = 0
	shake_direction = 0
	camera.offset = Vector2.ZERO
	zoom_peak = 0
	camera.zoom = Vector2.ONE
	for target in dummies:
		target.reset()
	hud.refresh(hero, total)

func _physics_process(dt: float) -> void:
	if debug_panel:
		if not debug_panel.advance():
			return
		if debug_panel.command != &"":
			hero.request(debug_panel.command, _direction())
			debug_panel.command = &""
			if get_tree().paused:
				return
	sparks.advance(dt)
	if zoom_peak > 0:
		zoom_age += dt
		var amount := lerpf(zoom_start, zoom_peak, smoothstep(0, 0.045, zoom_age))
		camera.zoom = Vector2.ONE * (1 + amount * (1 - smoothstep(0.055, 0.24, zoom_age)))
		if zoom_age >= 0.24:
			zoom_peak = 0
	if shake_left > 0:
		if shake_direction:
			shake_strength *= maxf(0, 1 - dt / shake_left)
		shake_left = maxf(0, shake_left - dt)
		if shake_left <= 0.000001:
			shake_left = 0
			shake_strength = 0
			camera.offset = Vector2.ZERO
		elif shake_direction:
			shake_direction = -shake_direction
			camera.offset = Vector2(shake_direction * shake_strength, -camera.offset.y * 0.5)
		else:
			camera.offset = Vector2(-camera.offset.x, randf_range(-shake_strength, shake_strength))
	clock += dt
	if freeze > 0.000001:
		freeze = maxf(0, freeze - dt)
		if freeze <= 0.000001:
			freeze = 0
			hero.hitstop = false
		return
	var real_dt := dt
	var speed := combat_speed()
	slow_left = maxf(0, slow_left - dt) if speed < 1 else 0.0
	dt *= speed
	motion_fx.advance(dt, camera.position.x)
	played_hit = false
	chain.tick(dt)
	hud.refresh_chain(chain)
	if debug_panel:
		debug_panel.clear_frame()
	var tint: Color = hero.skills[hero.action].screen_tint if hero.action != &"" else Color.WHITE
	if slow_left > 0:
		tint = Color("596181")
	backdrop.modulate = backdrop.modulate.lerp(tint, minf(1, real_dt * 12))
	for target in dummies:
		target.update_state(dt, hud.counter.button_pressed and not (debug_panel and debug_panel.stop_ai))
	if freeze > 0:
		return
	var direction := _direction()
	hero.tick(dt, direction, not walking)
	if debug_panel:
		debug_panel.apply_options()
	for target in dummies:
		target.update_motion(dt)
	for i in range(actors.size() - 1, -1, -1):
		if is_instance_valid(actors[i]):
			if not (debug_panel and debug_panel.stop_ai):
				actors[i].tick(dt)
		else:
			actors.remove_at(i)
	hud.refresh(hero, total)

func _hit(target: Hurtbox, damage: int, push: int, effect: HitEffectData, ultimate: bool, counter_hit: bool) -> void:
	total += damage
	var reward := chain.record(damage)
	if not ultimate:
		hero.rage = mini(100, hero.rage + reward)
	hud.refresh_chain(chain)
	var heavy := absi(push) >= 30
	var zoom := 2.5 if heavy else 0.0
	if effect and effect.zoom_percent >= 0:
		zoom = effect.zoom_percent
	if zoom * 0.01 > zoom_peak:
		zoom_start = camera.zoom.x - 1
		zoom_peak = zoom * 0.01
		zoom_age = 0
	var direction := signi(push) if push else int(signf(target.global_position.x - hero.global_position.x))
	if not effect or effect.burst_size > 0:
		var point := to_local(target.rect().get_center())
		point.x -= direction * target.size.x * 0.25
		var scale_factor := clampf(effect.burst_size / 60.0, 0.6, 1.4) if effect else 1.0
		motion_fx.emit(point, direction, hero.data.accent, scale_factor)
		if effect:
			FX.burst(self, point, Vector2.ONE * effect.burst_size, 0)
	if effect:
		_freeze(effect.hitstop, effect.shake_strength, effect.shake_duration, direction)
	else:
		_freeze(HITSTOP, 3 if heavy else 2, HITSTOP, direction)
	if not played_hit:
		audio.play(effect.hit_sound if effect and effect.hit_sound else (Audio.HEAVY if heavy else Audio.HIT))
		played_hit = true
	var anchor := target.global_position
	var number := Label.new()
	number.text = "反击！%d" % damage if counter_hit else str(damage)
	if counter_hit:
		number.add_theme_font_size_override("font_size", 23)
	number.position = anchor + Vector2(randf_range(-18, 0), -104)
	# 连续快速命中同一目标时左右交替，避免数字重叠。
	if clock - float(target.get_meta(&"number_time", -1.0)) < 0.15:
		var side := -int(target.get_meta(&"number_side", 1))
		target.set_meta(&"number_side", side)
		number.position.x = anchor.x - 14 + side * 20
	target.set_meta(&"number_time", clock)
	number.add_theme_color_override("font_color", Color("ffdd69"))
	number.add_theme_constant_override("outline_size", 4)
	add_child(number)
	var tween := number.create_tween()
	tween.tween_property(number, "position:y", number.position.y - 34, 0.5)
	tween.parallel().tween_property(number, "modulate:a", 0.0, 0.3).set_delay(0.2)
	tween.tween_callback(number.queue_free)

func _damaged(amount: int, guarded: bool) -> void:
	audio.play(Audio.GUARD if guarded else Audio.HURT)
	if amount > 0:
		chain.reset()
		hud.refresh_chain(chain)
	var number := Label.new()
	number.text = str(amount)
	number.position = hero.global_position + Vector2(-8, -112)
	number.add_theme_color_override("font_color", Color("9ad4ff") if guarded else Color("ff6b6b"))
	number.add_theme_constant_override("outline_size", 4)
	add_child(number)
	var tween := number.create_tween()
	tween.tween_property(number, "position:y", number.position.y - 30, 0.5)
	tween.parallel().tween_property(number, "modulate:a", 0.0, 0.3).set_delay(0.2)
	tween.tween_callback(number.queue_free)
