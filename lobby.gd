extends Control

const Roster = preload("res://roster.gd")
const Hero = preload("res://hero_data.gd")
const Rig = preload("res://hero_rig.gd")
const Training = preload("res://training.tscn")
const Stage = preload("res://stage.tscn")
const Arena = preload("res://training.gd")
const HUD = preload("res://hud.gd")
const Audio = preload("res://combat_audio.gd")
var audio := Audio.new()
const GOLD := Color("ffda90")
const MUTED := Color("a5b6d0")
var selected: Hero
var filters := {}
var cards := GridContainer.new()
var details := Panel.new()
var window: HSlider
var immunity: HSlider
var automatic: CheckBox
var message: Label
var arena: Node
var all_filter: Button
var previews := {}
var preview_key: StringName
var preview_elapsed := 0.0
var clock := 0.0

func _style(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 6
	style.content_margin_right = 6
	return style

func _label(parent: Control, pos: Vector2, text: String, font_size := 12, tint := Color.WHITE) -> Label:
	var label := Label.new()
	label.position = pos
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func _button(parent: Control, box: Rect2, title: String, tint := GOLD) -> Button:
	var button := Button.new()
	button.text = title
	button.position = box.position
	button.custom_minimum_size = box.size
	button.size = box.size
	button.add_theme_stylebox_override("normal", _style(Color("162339"), Color("354663")))
	button.add_theme_stylebox_override("hover", _style(Color("253751"), tint))
	button.add_theme_stylebox_override("pressed", _style(Color("2b3650"), tint))
	button.add_theme_color_override("font_pressed_color", tint)
	parent.add_child(button)
	button.pressed.connect(audio.play.bind(Audio.UI))
	return button

func _ready() -> void:
	add_child(audio)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Microsoft YaHei", "Noto Sans CJK SC"])
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 12
	var bg := TextureRect.new()
	bg.texture = preload("res://assets/maps/courtyard.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = Vector2(640, 360)
	bg.modulate = Color("263251")
	add_child(bg)
	_label(self, Vector2(20, 10), "英雄大厅", 23, GOLD)
	_label(self, Vector2(127, 21), "选择英雄  /  调整战斗设置", 11, MUTED)
	if Roster.load_all().is_empty():
		_label(self, Vector2(20, 80), "没有可用的英雄，请检查资源配置。")
		return
	_build_filters()
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(20, 91)
	scroll.size = Vector2(310, 254)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	cards.columns = 2
	cards.add_theme_constant_override("h_separation", 10)
	cards.add_theme_constant_override("v_separation", 10)
	scroll.add_child(cards)
	details.position = Vector2(339, 48)
	details.size = Vector2(281, 295)
	add_child(details)
	_refresh_cards()

func _build_filters() -> void:
	var tags: Array[Hero.Category] = []
	for hero in Roster.heroes:
		for tag in hero.categories:
			if tag.visible and tag not in tags:
				tags.append(tag)
	tags.sort_custom(func(a, b): return a.order < b.order)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(20, 48)
	scroll.size = Vector2(310, 41)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var row := HBoxContainer.new()
	scroll.add_child(row)
	var all := _button(row, Rect2(0, 0, 46, 26), "全部")
	all_filter = all
	all.size_flags_vertical = SIZE_SHRINK_BEGIN
	all.pressed.connect(func():
		filters.clear()
		for child in row.get_children():
			child.set_pressed_no_signal(false)
		_refresh_cards()
	)
	for tag in tags:
		var chip := _button(row, Rect2(0, 0, 46, 26), tag.title)
		chip.size_flags_vertical = SIZE_SHRINK_BEGIN
		chip.tooltip_text = tag.group
		chip.toggle_mode = true
		chip.toggled.connect(func(on: bool):
			if on:
				filters[tag] = true
			else:
				filters.erase(tag)
			_refresh_cards()
		)

func _matches(hero: Hero) -> bool:
	var groups := {}
	for tag: Hero.Category in filters:
		groups[tag.group] = groups.get(tag.group, false) or tag in hero.categories
	return not groups.values().has(false)

func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _refresh_cards() -> void:
	_clear(cards)
	previews.clear()
	for hero in Roster.heroes:
		if not _matches(hero):
			continue
		var card := _button(cards, Rect2(0, 0, 142, 235), "", hero.accent)
		card.toggle_mode = true
		card.clip_contents = true
		card.pressed.connect(_select.bind(hero))
		var tags := PackedStringArray()
		for tag in hero.categories:
			if tag.visible:
				tags.append(tag.title)
		_label(card, Vector2(12, 181), hero.title, 17, hero.accent)
		var caption := _label(card, Vector2(12, 208), "  ·  ".join(tags), 11, MUTED)
		caption.size.x = 118
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if hero.use_rig:
			var rig := hero.create_rig()
			rig.position = Vector2(78, 171)
			rig.scale = Vector2.ONE * hero.preview_scale
			card.add_child(rig)
			previews[hero] = rig
		else:
			var sprite := Sprite2D.new()
			card.add_child(sprite)
			previews[hero] = sprite
	if previews.is_empty():
		_label(cards, Vector2.ZERO, "没有匹配的英雄", 12, MUTED)
		details.hide()
		return
	_select(selected if previews.has(selected) else previews.keys()[0])

func _slider(y: int, title: String, low: float, high: float, step: float, value: float) -> HSlider:
	_label(details, Vector2(16, y), title)
	var readout := _label(details, Vector2(216, y), "", 12, GOLD)
	var slider := HSlider.new()
	slider.position = Vector2(94, y)
	slider.size = Vector2(112, 18)
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value_changed.connect(func(v): readout.text = "%.2f 秒" % v)
	slider.value = value
	readout.text = "%.2f 秒" % slider.value
	details.add_child(slider)
	return slider

func _select(hero: Hero) -> void:
	selected = hero
	preview_key = &""
	for item in previews:
		previews[item].get_parent().set_pressed_no_signal(item == hero)
	_clear(details)
	details.show()
	details.add_theme_stylebox_override("panel", _style(Color("0c1529f5"), hero.accent))
	_label(details, Vector2(16, 10), hero.title, 19, hero.accent)
	_label(details, Vector2(16, 38), "生命 %d     攻击 %d     移速 %d" % [hero.max_hp, hero.power, hero.speed], 11, MUTED)
	var x := 16
	for key: StringName in hero.bindings().values():
		var skill := hero.skills[key]
		var icon := _button(details, Rect2(x, 62, 44, 39), "", hero.accent)
		icon.icon = skill.icon
		icon.expand_icon = true
		icon.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.tooltip_text = skill.title + " · 点击预览动作"
		icon.pressed.connect(func():
			preview_key = hero.combo[0] if key == &"attack" else key
			preview_elapsed = 0
		)
		_label(details, Vector2(x + 9, 103), skill.title, 11, MUTED)
		x += 51
	var prefs := hero.preferences()
	window = _slider(133, "防反窗口", 0.1, 0.5, 0.05, prefs.window)
	immunity = _slider(161, "成功后无敌", 0.1, 2, 0.1, prefs.immunity)
	automatic = CheckBox.new()
	automatic.position = Vector2(12, 185)
	automatic.text = "自动反击"
	automatic.button_pressed = prefs.auto
	details.add_child(automatic)
	_button(details, Rect2(119, 186, 74, 25), "恢复默认").pressed.connect(func():
		window.value = hero.parry_window
		immunity.value = hero.immunity
		automatic.button_pressed = hero.auto_counter
	)
	_button(details, Rect2(199, 186, 66, 25), "保存").pressed.connect(_save)
	var hint := "按住 %s 防御，关闭自动反击时按 %s 反击" % [HUD.key_label(&"guard"), HUD.key_label(&"attack")]
	message = _label(details, Vector2(16, 219), hint, 11, MUTED)
	var start := _button(details, Rect2(16, 246, 121, 34), "训练场")
	start.pressed.connect(_start.bind(false))
	var campaign := _button(details, Rect2(144, 246, 121, 34), "开始闯关    →")
	campaign.add_theme_stylebox_override("normal", _style(GOLD, GOLD))
	campaign.add_theme_color_override("font_color", Color("172036"))
	campaign.pressed.connect(_start.bind(true))

func _save() -> bool:
	var err := selected.save_preferences(window.value, immunity.value, automatic.button_pressed)
	message.text = "已保存当前英雄的战斗设置" if err == OK else "保存失败：" + error_string(err)
	return err == OK

func _start(campaign: bool) -> void:
	if not visible or not _save():
		return
	hide()
	arena = Stage.instantiate() if campaign else Training.instantiate()
	arena.selected = Roster.heroes.find(selected)
	arena.back_requested.connect(_return)
	get_parent().add_child(arena)

func _return() -> void:
	var last: Hero = arena.hero.data
	arena.queue_free()
	show()
	if not previews.has(last):
		all_filter.pressed.emit()
	_select(last)

func _process(dt: float) -> void:
	if not visible or previews.is_empty():
		return
	clock += dt
	preview_elapsed += dt
	if preview_key != &"" and preview_elapsed >= selected.skills[preview_key].duration:
		preview_key = &""
	for hero: Hero in previews:
		var active := hero == selected and preview_key != &""
		var key := preview_key if active else &"idle"
		var t := preview_elapsed / hero.skills[key].duration if active else 0.0
		var clip := hero.animation_for(hero.skills[key].clip_at(key, t) if active else key)
		if hero.use_rig:
			var rig: Rig = previews[hero]
			if active:
				rig.current_skill = hero.skills[key]
				rig.combat(dt, clip, t, preview_elapsed, 0, hero.skills[key].contact)
			else:
				rig.locomotion(dt, 0, 0)
		else:
			var sprite: Sprite2D = previews[hero]
			var idle := hero.frame_data(&"idle")
			var zoom := 190.0 * idle.rows / idle.texture.get_height()
			var animation := hero.frame_data(clip)
			var frame := hero.skills[key].frame_at(t, animation) if active else animation.frame_at(clock, 0.16)
			animation.apply(sprite, frame, Vector2(71, 96), 1, zoom)
