extends Node

signal back_requested

const Training = preload("res://training.tscn")
const StageData = preload("res://stage_data.gd")
const Wave = preload("res://wave_data.gd")
const Spawn = preload("res://spawn_data.gd")
const Enemy = preload("res://enemy.gd")
const Roster = preload("res://roster.gd")
const HUD = preload("res://hud.gd")
const UI_FONT = preload("res://assets/fonts/ui.tres")
const SCREEN := Vector2(640, 360)
const EDGE := 44.0
const SPAWN_MARGIN := 40.0
const VICTORY_DELAY := 1.2

@export var stage: StageData
@export var selected := 0
var arena
var hero
var cam_x := SCREEN.x / 2
var lock_x := 0.0
var locked := false
var wave_index := 0
var active: Wave
var wave_time := 0.0
var queue: Array[Spawn] = []
var state := &"playing"
var end_timer := 0.0
var clock := 0.0
var banner_time := 0.0
var world: Node2D
var hud_layer := CanvasLayer.new()
var title_label: Label
var go_label: Label
var banner_label: Label
var overlay: Control
var result_buttons: Array[Button] = []

func _ready() -> void:
	if not stage or not stage.valid():
		push_error("关卡配置无效或未设置")
		set_physics_process(false)
		return
	hud_layer.layer = 6
	add_child(hud_layer)
	_build()

func _label(size: int, tint: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", UI_FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color("101428"))
	hud_layer.add_child(label)
	return label

## 创建一轮新的关卡：重试时会整体重建，不遗留上一轮的敌人和状态。
func _build() -> void:
	arena = Training.instantiate()
	arena.training_mode = false
	arena.extra_dummies = 0
	arena.selected = selected
	arena.arena_bounds = Vector2(EDGE, stage.length - EDGE)
	arena.spawn_x = stage.spawn_x
	arena.back_requested.connect(_back)
	arena.hero_down.connect(_lose)
	# 在本步位移和击退都结算后取样，避免镜头总比角色慢一帧。
	arena.combat_advanced.connect(_apply_camera)
	add_child(arena)
	hero = arena.hero
	hero.position.x = stage.spawn_x
	hero.reset_physics_interpolation()
	var background := arena.get_node("Background") as Sprite2D
	background.hide()
	world = Node2D.new()
	world.z_index = -20
	arena.add_child(world)
	arena.backdrop = world
	for i in ceili(stage.length / SCREEN.x):
		var tile := Sprite2D.new()
		tile.texture = stage.backdrop
		if tile.texture == background.texture:
			tile.material = background.material
		tile.flip_h = i % 2 == 1
		tile.position = Vector2(SCREEN.x * (i + 0.5), SCREEN.y / 2)
		tile.scale = Vector2.ONE * 1.0125
		world.add_child(tile)
	cam_x = SCREEN.x / 2
	locked = false
	lock_x = 0
	wave_index = 0
	active = null
	queue.clear()
	state = &"playing"
	end_timer = 0
	banner_time = 0
	if not is_instance_valid(title_label):
		title_label = _label(12, Color("ffe5a1"))
		title_label.position = Vector2(226, 6)
		go_label = _label(22, Color("ffe27a"))
		go_label.text = "GO  ▶"
		go_label.position = Vector2(540, 120)
		banner_label = _label(26, Color("fff2c9"))
		banner_label.position = Vector2(0, 76)
		banner_label.size.x = SCREEN.x
		banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	go_label.hide()
	banner_label.hide()
	_apply_camera()
	arena.camera.reset_physics_interpolation()
	_update_title()

func _update_title() -> void:
	var cleared := wave_index - (1 if active else 0)
	title_label.text = "%s  %d/%d" % [stage.title, cleared, stage.waves.size()]

func _apply_camera() -> void:
	if state != &"playing":
		return
	if locked:
		cam_x = lock_x
	else:
		cam_x = maxf(cam_x, clampf(hero.position.x, SCREEN.x / 2, stage.length - SCREEN.x / 2))
	arena.camera.position.x = cam_x
	var left := cam_x - SCREEN.x / 2 + EDGE
	hero.bounds = Vector2(left, lock_x + SCREEN.x / 2 - EDGE if locked else stage.length - EDGE)

func enemy_bounds() -> Vector2:
	return Vector2(cam_x - SCREEN.x / 2 + 24, cam_x + SCREEN.x / 2 - 24)

func alive_enemies() -> int:
	var count := 0
	# 消散结束的节点可能已释放，战斗场景会在本步稍后清理列表。
	for enemy in arena.actors:
		if is_instance_valid(enemy) and enemy.is_alive():
			count += 1
	return count

func _show_banner(text: String, duration: float) -> void:
	banner_label.text = text
	banner_label.modulate.a = 1
	banner_label.visible = not arena.hud.counter_prompt.visible
	banner_time = duration

func _phase_two_started(enemy: Enemy) -> void:
	_show_banner("%s · 第二阶段" % enemy.data.title, 1.4)

func _start_wave() -> void:
	active = stage.waves[wave_index]
	wave_index += 1
	locked = true
	cam_x = maxf(cam_x, clampf(hero.position.x, SCREEN.x / 2, stage.length - SCREEN.x / 2))
	lock_x = cam_x
	wave_time = 0
	queue.assign(active.spawns)
	go_label.hide()
	if not active.banner.is_empty():
		_show_banner(active.banner, 1.8)
	_apply_camera()
	_update_title()

func _spawn(entry: Spawn) -> void:
	var enemy := Enemy.make(entry.enemy)
	enemy.swung.connect(arena.audio.play.bind(arena.Audio.SWING))
	enemy.phase_two_started.connect(_phase_two_started)
	enemy.defeated.connect(arena.audio.play.bind(arena.Audio.FALL).unbind(1))
	enemy.team = 1
	enemy.max_attackers = stage.max_attackers
	enemy.bounds = enemy_bounds()
	enemy.facing = -entry.side
	enemy.position = Vector2(lock_x + entry.side * (SCREEN.x / 2 - SPAWN_MARGIN), hero.position.y)
	enemy.z_index = -10
	arena.add_child(enemy)
	arena.actors.append(enemy)

func _end_wave() -> void:
	active = null
	locked = false
	banner_time = 0
	banner_label.hide()
	_apply_camera()
	if wave_index >= stage.waves.size():
		state = &"clearing"
		end_timer = VICTORY_DELAY
	else:
		go_label.show()
	_update_title()

func tick(dt: float) -> void:
	# 死亡动画结束才发出战败信号，期间离手的飞行物仍可能清掉最后一波。
	if hero.hp <= 0:
		return
	if state == &"clearing":
		end_timer -= dt
		if end_timer <= 0:
			_win()
		return
	if banner_time > 0:
		banner_label.visible = not arena.hud.counter_prompt.visible
	if state != &"playing" or arena.freeze > 0:
		return
	dt *= arena.combat_speed()
	clock += dt
	if banner_time > 0 and banner_label.visible:
		banner_time -= dt
		banner_label.modulate.a = clampf(banner_time * 2, 0, 1)
		if banner_time <= 0:
			banner_label.hide()
	if not active and wave_index < stage.waves.size() and hero.position.x >= stage.waves[wave_index].trigger_x:
		_start_wave()
	if active:
		wave_time += dt
		while not queue.is_empty() and queue[0].delay <= wave_time:
			_spawn(queue.pop_front())
		if queue.is_empty() and alive_enemies() == 0:
			_end_wave()
	if go_label.visible:
		go_label.modulate.a = 0.35 + 0.65 * absf(sin(clock * 4))
		if hero.position.x > cam_x + 60:
			go_label.hide()
	var limits := enemy_bounds() if locked else Vector2(EDGE, stage.length - EDGE)
	for enemy in arena.actors:
		if is_instance_valid(enemy) and enemy.is_alive():
			enemy.bounds = limits

func _physics_process(dt: float) -> void:
	tick(dt)

func _input(event: InputEvent) -> void:
	if state not in [&"won", &"lost"] or event.is_echo() or not event.is_pressed():
		return
	var choice := -1
	if event.is_action_pressed(&"retry_stage"):
		choice = 0
	elif event.is_action_pressed(&"back"):
		choice = 1
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up"):
		result_buttons[0].grab_focus()
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down"):
		result_buttons[1].grab_focus()
	elif event.is_action_pressed(&"ui_accept"):
		choice = 1 if result_buttons[1].has_focus() else 0
	else:
		return
	get_viewport().set_input_as_handled()
	if choice >= 0:
		result_buttons[choice].pressed.emit()

func _panel(heading: String, tint: Color, subtitle: String) -> void:
	overlay = Control.new()
	overlay.size = SCREEN
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	hud_layer.add_child(overlay)
	var dim := ColorRect.new()
	dim.size = SCREEN
	dim.color = Color("060a1acc")
	overlay.add_child(dim)
	var head := Label.new()
	head.text = heading
	head.size = Vector2(SCREEN.x, 50)
	head.position = Vector2(0, 96)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_override("font", UI_FONT)
	head.add_theme_font_size_override("font_size", 38)
	head.add_theme_color_override("font_color", tint)
	head.add_theme_constant_override("outline_size", 6)
	head.add_theme_color_override("font_outline_color", Color("101428"))
	overlay.add_child(head)
	var sub := Label.new()
	sub.text = subtitle
	sub.size = Vector2(SCREEN.x, 20)
	sub.position = Vector2(0, 150)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", UI_FONT)
	sub.add_theme_font_size_override("font_size", 13)
	overlay.add_child(sub)
	var labels := [HUD.key_label(&"retry_stage") + "  重新挑战", HUD.key_label(&"back") + "  返回英雄大厅"]
	var actions := [_retry, _back]
	result_buttons.clear()
	for i in 2:
		var button := Button.new()
		button.text = labels[i]
		button.pressed.connect(arena.audio.play.bind(arena.Audio.UI))
		button.position = Vector2(180 + i * 150, 190)
		button.size = Vector2(130, 34)
		button.add_theme_font_override("font", UI_FONT)
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(actions[i])
		overlay.add_child(button)
		result_buttons.append(button)
	result_buttons[0].grab_focus()
	var hint := Label.new()
	hint.text = "方向键选择  ·  回车确认"
	hint.add_theme_font_override("font", UI_FONT)
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color("c8d7ee")
	hint.position = Vector2(0, 235)
	hint.size.x = SCREEN.x
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay.add_child(hint)

func _freeze_arena() -> void:
	arena.audio.music.stop()
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	go_label.hide()

func _win() -> void:
	state = &"won"
	_freeze_arena()
	_panel("通 关", Color("ffe27a"), "%s  ·  累计伤害 %d" % [stage.title, arena.total])

func _lose() -> void:
	if state not in [&"playing", &"clearing"]:
		return
	state = &"lost"
	_freeze_arena()
	_panel("战 败", Color("ff6b6b"), "%s  ·  第 %d 波" % [stage.title, wave_index])

func _retry() -> void:
	if is_instance_valid(overlay):
		overlay.queue_free()
	arena.queue_free()
	remove_child(arena)
	for enemy in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.queue_free()
	selected = arena.selected
	_build()

func _back() -> void:
	if back_requested.get_connections().is_empty():
		var err := get_tree().change_scene_to_file("res://lobby.tscn")
		if err != OK:
			push_error(error_string(err))
	else:
		back_requested.emit()
