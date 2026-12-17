extends CanvasLayer

const TRACE_STEPS := 6

class Trace:
	var attacks: Array[Rect2] = []
	var circles: Array[bool] = []
	var contacts: Array[Vector2] = []

var hero: FighterController
var paused := false
var stop_ai := false
var command: StringName
var step := false
var divisor := 1
var subframe := 0
var panel := Panel.new()
var info := Label.new()
var overlay := Node2D.new()
var traces: Array[Trace] = []
var show_attack: CheckBox
var show_hurt: CheckBox
var show_trace: CheckBox
var life: CheckBox
var rage: CheckBox
var cooldown: CheckBox
var freeze_ai: CheckBox
var pause_button: Button

func _button(text: String, x: int, y: int, width: int, check := false) -> Button:
	var button := CheckBox.new() if check else Button.new()
	button.text = text
	button.position = Vector2(x, y)
	button.size = Vector2(width, 23)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 11)
	panel.add_child(button)
	return button

func setup(fighter: FighterController) -> void:
	hero = fighter
	layer = 8
	add_child(overlay)
	overlay.draw.connect(_draw_boxes)
	hero.attack_region.connect(_capture)
	hero.hit.connect(_contact)
	panel.size = Vector2(184, 221)
	panel.position = Vector2(450, 68)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0c1325f0")
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var side := _button("F1 战斗调试  ·  换边", 5, 4, 174)
	side.pressed.connect(func(): panel.position.x = 6 if panel.position.x > 10 else 450)
	show_attack = _button("攻击框", 4, 29, 86, true)
	show_hurt = _button("受击框", 92, 29, 86, true)
	show_attack.button_pressed = true
	show_hurt.button_pressed = true
	show_trace = _button("轨迹 · 黄点为命中位置", 4, 195, 176, true)
	show_trace.button_pressed = true
	life = _button("无限生命", 4, 52, 86, true)
	rage = _button("无限怒气", 92, 52, 86, true)
	cooldown = _button("无冷却", 4, 75, 86, true)
	freeze_ai = _button("停止反击", 92, 75, 86, true)
	for button in [life, rage, cooldown, freeze_ai]:
		button.toggled.connect(func(_on): apply_options())
	var group := ButtonGroup.new()
	for i in 3:
		var speed := _button(["¼×", "½×", "1×"][i], 5 + i * 58, 100, 57)
		speed.toggle_mode = true
		speed.button_group = group
		speed.button_pressed = i == 2
		speed.pressed.connect(func(): divisor = [4, 2, 1][i])
	pause_button = _button("暂停", 5, 126, 86)
	pause_button.pressed.connect(func(): set_paused(not paused))
	_button("单帧", 93, 126, 86).pressed.connect(func():
		set_paused(true)
		step = true
	)
	info.position = Vector2(8, 151)
	info.add_theme_font_size_override("font_size", 11)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(info)
	hide()
	set_process(false)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_F1:
		return
	visible = not visible
	set_process(visible)
	clear_frame()
	if not visible:
		set_paused(false)
		command = &""
	apply_options()
	get_viewport().set_input_as_handled()

func set_paused(value: bool) -> void:
	paused = value
	step = false
	pause_button.text = "继续" if paused else "暂停"

func apply_options() -> void:
	hero.debug_invincible = visible and life.button_pressed
	stop_ai = visible and freeze_ai.button_pressed
	if visible and rage.button_pressed:
		hero.rage = 100
	if visible and cooldown.button_pressed:
		hero.cooldowns.clear()

func advance() -> bool:
	if not visible:
		return true
	if paused:
		var once := step
		step = false
		return once
	subframe = (subframe + 1) % divisor
	return subframe == 0

func _capture(area: Rect2, circle: bool) -> void:
	if visible:
		traces[-1].attacks.append(area)
		traces[-1].circles.append(circle)

func _contact(_target: Hurtbox, _damage: int, _push: int) -> void:
	if visible:
		traces[-1].contacts.append(hero.last_contact)

func clear_frame() -> void:
	traces.clear()
	next_frame()

func next_frame() -> void:
	if not visible:
		return
	var trace := traces.pop_front() as Trace if traces.size() == TRACE_STEPS else Trace.new()
	trace.attacks.clear()
	trace.circles.clear()
	trace.contacts.clear()
	traces.append(trace)

func _process(_dt: float) -> void:
	var progress := hero.elapsed / hero.skills[hero.action].duration if hero.action != &"" else 0.0
	var frame := hero.visual.frame_label()
	info.text = "%s · %s\n帧 %s   进度 %.0f%%\n可取消 %s" % [
		FighterController.State.keys()[hero.state], hero.motion, frame, progress * 100, "是" if hero.can_cancel() else "否"]
	if hero.machine.follow_source:
		info.text += "   追击 %.2fs" % (hero.machine.follow_source.follow_close - hero.machine.follow_age)
	overlay.queue_redraw()

func _draw_boxes() -> void:
	var transform := hero.get_canvas_transform()
	overlay.draw_set_transform_matrix(transform)
	if show_hurt.button_pressed:
		for box: Hurtbox in get_tree().get_nodes_in_group(Hurtbox.GROUP):
			overlay.draw_rect(box.rect(), Color("5dffc8"), false, 1.5)
	if show_attack.button_pressed:
		for step_index in traces.size():
			var age := traces.size() - 1 - step_index
			if age > 0 and not show_trace.button_pressed:
				continue
			var trace := traces[step_index]
			var color := Color("ff605c")
			if age > 0:
				color.a = 0.45 * (1.0 - float(age) / TRACE_STEPS)
			for i in trace.attacks.size():
				var area := trace.attacks[i]
				if trace.circles[i]:
					overlay.draw_circle(area.get_center(), area.size.x / 2, color, false, 2)
				else:
					overlay.draw_rect(area, color, false, 2)
			for point in trace.contacts:
				overlay.draw_circle(point, 4, Color.BLACK)
				overlay.draw_circle(point, 3, Color.YELLOW)
