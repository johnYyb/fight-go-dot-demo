extends CanvasLayer

signal command(key: StringName)
signal switch_requested
signal back_requested
signal guard_released
signal jump_released

const Hero = preload("res://hero_data.gd")
const Fighter = preload("res://fighter.gd")
const Chain = preload("res://hit_chain.gd")
const UI_FONT = preload("res://assets/fonts/ui.tres")
var left: Button
var right: Button
var counter: Button
var hp: ColorRect
var rage: ColorRect
var status: Label
var damage: Label
var buttons: Dictionary[StringName, Button] = {}
var portrait := Sprite2D.new()
var selector: Button
const SLOTS: Array[StringName] = [&"dodge", &"skill_one", &"skill_two", &"ultimate", &"attack"]
var captions: Dictionary[StringName, Label] = {}
var base_captions: Dictionary[StringName, String] = {}
var slots: Dictionary[StringName, Button] = {}
var keys: Dictionary
var guard_bar: ColorRect
var guard_button: Button
var feedback: Label
var counter_prompt: Label
var chain_label: Label
var chain_bar: ColorRect
var slot_labels: Dictionary[StringName, String] = {}
var slot_display: Dictionary[StringName, Vector3i] = {}
var shown_status := Vector3i(-1, -1, -1)
var shown_total := -1
var shown_chain := Vector2i(-1, -1)
var guard_key: String

## 输入动作当前绑定的第一个键盘按键名称。
static func key_label(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "?"
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
			var label := OS.get_keycode_string(code)
			return "Esc" if label == "Escape" else label
	return "?"

func _rect(box: Rect2, color: Color) -> ColorRect:
	var panel := ColorRect.new()
	panel.color = color
	panel.position = box.position
	panel.size = box.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	return panel

func _label(pos: Vector2, text: String) -> Label:
	var label := Label.new()
	label.position = pos
	label.text = text
	label.add_theme_font_override("font", UI_FONT)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_constant_override("outline_size", 3)
	add_child(label)
	return label

func _button(box: Rect2, text: String) -> Button:
	var button := Button.new()
	button.position = box.position
	button.size = box.size
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", UI_FONT)
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", Color("ffe5a1"))
	add_child(button)
	return button

func _ready() -> void:
	_rect(Rect2(8, 8, 210, 48), Color("101831e6"))
	selector = _button(Rect2(224, 12, 128, 32), "")
	selector.pressed.connect(switch_requested.emit)
	portrait.scale = Vector2(0.625, 0.625)
	portrait.position = Vector2(32, 32)
	add_child(portrait)
	hp = _rect(Rect2(58, 31, 150, 8), Color("30d39c"))
	rage = _rect(Rect2(58, 43, 150, 6), Color("ffb537"))
	guard_bar = _rect(Rect2(58, 51, 150, 3), Color("82ccff"))
	_button(Rect2(358, 12, 108, 32), key_label(&"back") + "  英雄大厅").pressed.connect(back_requested.emit)
	feedback = _label(Vector2(230, 51), "")
	counter_prompt = _label(Vector2(170, 76), "")
	counter_prompt.size.x = 300
	counter_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter_prompt.add_theme_font_size_override("font_size", 19)
	counter_prompt.modulate = Color("ffdf75")
	chain_label = _label(Vector2(14, 67), "")
	chain_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chain_label.add_theme_font_size_override("font_size", 15)
	chain_bar = _rect(Rect2(14, 91, 0, 2), Color("ffdb73"))
	status = _label(Vector2(58, 11), "")
	_rect(Rect2(491, 8, 141, 54), Color("101831e6"))
	damage = _label(Vector2(502, 11), "")
	counter = _button(Rect2(498, 31, 126, 26), "")
	counter.toggle_mode = true
	counter.toggled.connect(_counter_toggled)
	_counter_toggled(counter.button_pressed)
	_rect(Rect2(0, 294, 640, 66), Color("0b1127df"))
	left = _button(Rect2(12, 303, 54, 47), key_label(&"move_left") + "  ◀")
	right = _button(Rect2(72, 303, 54, 47), "▶  " + key_label(&"move_right"))
	left.tooltip_text = "默认跑步，按住 %s 走路" % key_label(&"walk")
	right.tooltip_text = left.tooltip_text
	var jump := _button(Rect2(133, 297, 135, 28), key_label(&"jump") + "  跳跃")
	jump.tooltip_text = "轻点小跳，按住高跳"
	jump.button_down.connect(command.emit.bind(&"jump"))
	jump.button_up.connect(jump_released.emit)
	guard_key = key_label(&"guard")
	guard_button = _button(Rect2(133, 327, 135, 28), guard_key + "  防御 / 防反")
	guard_button.button_down.connect(command.emit.bind(&"guard"))
	guard_button.button_up.connect(guard_released.emit)
	# 暂停期间也要收到松开事件，否则方向或防御会卡在按下状态。
	for held in [left, right, jump, guard_button]:
		held.process_mode = Node.PROCESS_MODE_ALWAYS
	for action: StringName in SLOTS:
		var x := 278 + slots.size() * 71
		var slot := _button(Rect2(x, 299, 65, 38), "")
		slot.expand_icon = true
		slot.button_down.connect(func(): command.emit(keys[action]))
		slots[action] = slot
		captions[action] = _label(Vector2(x + 10, 338), "")

func _counter_toggled(enabled: bool) -> void:
	counter.text = key_label(&"toggle_counter") + "   木桩反击：" + ("开" if enabled else "关")

func select_hero(data: Hero, next: Hero) -> void:
	selector.text = key_label(&"switch_hero") + "  切换至" + next.title
	selector.visible = data != next
	portrait.texture = data.portrait
	keys = data.bindings()
	buttons.clear()
	slot_display.clear()
	for action: StringName in keys:
		var key: StringName = keys[action]
		var b := slots[action]
		buttons[key] = b
		b.icon = data.skills[key].icon
		slot_labels[action] = key_label(action)
		base_captions[action] = slot_labels[action] + " " + data.skills[key].title
	counter_prompt.text = "完美防反   [ %s ]  强力反击" % slot_labels[&"attack"]

func refresh_chain(chain: Chain) -> void:
	var current := Vector2i(chain.count, chain.damage)
	if chain.count > 0 or shown_chain.x != 0:
		chain_bar.size.x = 140.0 * chain.remaining / Chain.WINDOW
	if shown_chain == current:
		return
	shown_chain = current
	chain_label.visible = chain.count > 0
	if chain.count > 0:
		chain_label.text = "%s   %d HIT   ·   %d 伤害" % [chain.rank, chain.count, chain.damage]
		chain_label.modulate = Color("ffdb73") if chain.count >= 7 else Color("a6f6ff")

func refresh(hero: Fighter, total: int) -> void:
	var current := Vector3i(hero.hp, hero.data.max_hp, hero.rage)
	if current != shown_status:
		shown_status = current
		hp.size.x = 150.0 * hero.hp / hero.data.max_hp
		rage.size.x = 1.5 * hero.rage
		status.text = "HP %d/%d   怒气 %d" % [hero.hp, hero.data.max_hp, hero.rage]
	if total != shown_total:
		shown_total = total
		damage.text = "累计伤害   %d" % total
	var width := 150.0 * hero.guard / hero.data.guard_max
	if not is_equal_approx(guard_bar.size.x, width):
		guard_bar.size.x = width
	var message := ""
	if hero.chain_hits > 0:
		message = "连续防反 ×%d · 按住 %s" % [hero.chain_hits, guard_key]
	elif hero.immune > 0:
		message = "完美防反 · 无敌 %.1f 秒" % hero.immune
	elif hero.guard_broken:
		message = "破防 · 恢复中"
	elif hero.guarding:
		message = "招架中" if hero.parry_left > 0 else "防御中"
	if feedback.text != message:
		feedback.text = message
	var counter_ready: bool = hero.counter_left > 0 and not hero.settings.auto
	if counter_prompt.visible != counter_ready:
		counter_prompt.visible = counter_ready
	var follow := hero.machine.follow_source
	for slot: StringName in keys:
		var key: StringName = keys[slot]
		var following := follow != null and key == hero.machine.follow_slot
		var remaining: float = follow.follow_close - hero.machine.follow_age if following else hero.cooldowns.get(key, 0.0)
		var tenths := maxi(0, ceili(remaining * 10))
		var disabled := tenths > 0 or (key == &"dodge" and hero.action == key) or (key == hero.data.ultimate and hero.rage < 100)
		var stage := 0
		if following:
			stage = hero.machine.stage + 1
			disabled = not hero.machine.can_input_follow()
			if not hero.machine.follow_ready():
				tenths = -1
		elif key == &"attack" and counter_ready:
			stage = -1
		# 显示到十分之一秒；追击预输入窗口开放时，即便文字未变也要解禁按钮。
		var display := Vector3i(tenths, stage, int(disabled))
		if slot_display.get(slot) == display:
			continue
		slot_display[slot] = display
		var b := buttons[key]
		var caption := captions[slot]
		b.disabled = disabled
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if following or tenths > 0 else HORIZONTAL_ALIGNMENT_CENTER
		if tenths < 0:
			b.text = "…"
		else:
			b.text = "%.1f" % (tenths / 10.0) if following or tenths > 0 else ""
		if following:
			caption.text = "%s %s·%d" % [slot_labels[slot], hero.skills[follow.follow_up].title, stage]
			caption.modulate = Color("ffdb73") if tenths >= 0 else Color("9ccfff")
		elif stage == -1:
			caption.text = slot_labels[slot] + " 反击"
			caption.modulate = Color("ffdf75")
		else:
			caption.text = base_captions[slot]
			caption.modulate = Color.WHITE
