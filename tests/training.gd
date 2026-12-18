extends SceneTree

const Arena = preload("res://training.gd")
const Cutin = preload("res://skill_cutin.gd")
const Roster = preload("res://roster.gd")
const Event = preload("res://skill_event.gd")
var arena: Arena

func _initialize() -> void:
	call_deferred("run")

func advance(frames: int) -> void:
	for i in frames:
		arena._physics_process(1.0 / 60)

func run() -> void:
	check_effect_reuse()
	var heroes := Roster.load_all()
	var knight := heroes.find_custom(func(hero): return hero.id == "knight")
	var sword := heroes.find_custom(func(hero): return hero.id == "sword")
	assert(knight >= 0 and sword >= 0)
	arena = preload("res://training.tscn").instantiate()
	arena.selected = knight
	arena.extra_dummies = 0
	root.add_child(arena)
	arena.set_physics_process(false)
	var hero := arena.hero
	arena.hud.buttons[&"spin"].button_down.emit()
	assert(hero.action == &"")
	arena.hud.buttons[&"shield"].button_down.emit()
	advance(28)
	assert(arena.total == 150 and hero.disc.visible)
	advance(40)
	assert(arena.total == 300 and not hero.disc.visible)
	hero.request(&"shield", 0)
	assert(hero.action == &"" and arena.hud.buttons[&"shield"].disabled)
	hero.request(&"thrust", 0)
	advance(40)
	assert(arena.total == 550 and is_equal_approx(hero.position.x, 372))
	hero.request(&"attack", 0)
	advance(12)
	hero.request(&"attack", 0)
	advance(22)
	hero.request(&"attack", 0)
	advance(55)
	assert(arena.total == 930 and hero.rage == 72)
	var before_dodge := hero.position.x
	assert(before_dodge > 372)
	hero.request(&"dodge", -1)
	hero.take_hit(100)
	advance(20)
	assert(hero.hp == 1000 and is_equal_approx(hero.position.x, before_dodge - 112))
	hero.take_hit(100)
	advance(25)
	assert(hero.hp == 900)
	hero.position.x = 455
	hero.rage = 100
	hero.request(&"spin", 0)
	advance(230)
	assert(hero.rage == 0 and arena.total == 1890 and hero.action == &"")
	advance(120)
	assert(not arena.hud.buttons[&"shield"].disabled)
	hero.request(&"shield", -1)
	advance(75)
	assert(arena.total == 2190 and not hero.disc.visible)
	arena.hud.counter.button_pressed = true
	advance(150)
	assert(hero.hp == 800)
	advance(20)
	hero.tick(0.1, -1, true)
	assert(hero.position.x == 437 and hero.body.flip_h)
	arena.hud.counter.button_pressed = false
	switch_to(sword)
	assert(hero.data.id == "sword" and hero.rig.visible and not hero.body.visible and arena.total == 0)
	for direction in [1, -1]:
		var start := hero.position.x
		var phase: float = hero.rig.get("phase")
		for i in 31:
			hero.tick(1.0 / 60, direction, true)
			if i == 15:
				assert(is_equal_approx(absf(hero.rig.get("phase") - phase), 0.5) and absf(hero.position.x - start) == 45)
		assert(is_zero_approx(sin((hero.rig.get("phase") - phase) * TAU)) and absf(hero.position.x - start) == 90)
		advance(2)
		assert(hero.motion == &"idle")
	hero.position.x = 596
	hero.tick(1.0 / 60, 1)
	assert(hero.motion == &"idle")
	hero.select_hero(hero.data)
	var head := hero.rig.get_node("Hips/Spine/Head") as Bone2D
	var wrist := hero.rig.get_node("Hips/Spine/SwordArm/Elbow/Wrist") as Bone2D
	var idle_head := head.global_position
	advance(20)
	assert(head.global_position != idle_head)
	hero.position.x = 218
	hero.facing = 1
	arena.hud.buttons[&"horizontal"].button_down.emit()
	advance(16)
	assert(arena.total == 0 and hero.waves.size() == 1)
	await process_frame
	advance(36)
	assert(arena.total == 250 and hero.waves.is_empty())
	hero.request(&"vertical", 1)
	advance(55)
	assert(arena.total == 550 and hero.rage == 24)
	hero.request(&"barrage", 1)
	assert(hero.action == &"")
	hero.rage = 100
	hero.request(&"barrage", 1)
	assert(paused and hero.elapsed == 0 and hero.waves.is_empty())
	var intro := hero.get_child(-1) as Cutin
	intro._physics_process(0.5)
	assert(paused and intro.title.modulate.a == 1)
	assert(not intro.banner.clip_contents)
	var image := intro.portrait.texture.get_image()
	assert(image.get_pixel(300, 120).a > 0.95 and image.get_pixel(640, 100).a < 0.05)
	var bounds := intro.portrait.get_global_transform_with_canvas() * intro.portrait.get_rect()
	assert(bounds.end.y < arena.hud.left.position.y)
	assert(intro.banner.get_rect().end.x < 320 and intro.banner.get_rect().position.y > 180)
	intro._physics_process(0.16)
	assert(not paused)
	advance(25)
	assert(hero.rig.position.y < -93 and hero.waves[0].velocity.y > 0)
	assert(hero.seal.visible and arena.get_node("Background").modulate.g < 0.5)
	advance(6)
	assert(hero.waves.size() >= 2 and hero.waves[0].velocity.x > hero.waves[1].velocity.x)
	advance(55)
	assert(hero.launched == 8 and hero.motion == &"finish")
	var before_finish := arena.total
	assert(before_finish > 550 and before_finish < 1510)
	assert(arena.dummy.hurtbox.controlled)
	advance(80)
	assert(not arena.dummy.hurtbox.controlled)
	assert(arena.total == before_finish + 450 and hero.rage == 0 and hero.rig.position.y == 0)
	var after_finish := arena.total
	assert(not hero.seal.visible and wrist.rotation == 0.0)
	hero.position.x = 460
	hero.request(&"attack", -1)
	advance(5)
	assert(wrist.global_position.x < hero.position.x and arena.dummy.rotation < 0)
	hero.request(&"attack", 0)
	advance(22)
	hero.request(&"attack", 0)
	advance(55)
	assert(arena.total == after_finish + 390 and hero.rig.transform.x.x < 0)
	assert(hero.rig.position == Vector2.ZERO and wrist.rotation == 0)
	advance(60)
	hero.position.x = arena.dummy.position.x + 65
	hero.request(&"horizontal", 1)
	advance(24)
	assert(arena.total == after_finish + 390 and hero.waves.size() == 1)
	switch_to(knight)
	assert(hero.rig == null and hero.body.visible and not wrist.is_inside_tree())
	assert(hero.data.id == "knight" and hero.waves.is_empty() and hero.body.hframes == 6 and arena.hud.buttons.has(&"shield"))
	for index in [knight, sword]:
		arena.select_hero(index)
		hero.position.x = 100
		hero.request(&"dodge", 1)
		advance(16)
		assert(arena.hud.buttons[&"dodge"].disabled)
		hero.request(&"dodge", -1)
		advance(1)
		assert(hero.action == &"" and hero.position.x == 212)
		assert(not arena.hud.buttons[&"dodge"].disabled)
		hero.request(&"dodge", -1)
		assert(hero.action == &"dodge")
		advance(17)
		assert(hero.position.x == 100)
		hero.request(&"jump", 0)
		advance(10)
		for direction in [1, -1]:
			var altitude := hero.height
			var vertical_speed := hero.lift_speed
			var start_x := hero.position.x
			assert(altitude > 0 and vertical_speed * direction > 0)
			hero.request(&"dodge", direction)
			for i in 17:
				advance(1)
				assert(hero.height == altitude and hero.lift_speed == vertical_speed)
			assert(hero.position.x == start_x + direction * 112)
			advance(1)
			assert((hero.height - altitude) * direction > 0)
			advance(20)
		assert(hero.height == 0)
		for action in [&"skill_one", &"skill_two"]:
			var key: StringName = arena.hud.keys[action]
			hero.request(key, -1)
			advance(179)
			assert(arena.hud.buttons[key].disabled)
			advance(2)
			assert(not arena.hud.buttons[key].disabled)
		check_walk_run()
		check_pause_keeps_direction()
		check_movement()
		check_defense(index)
		check_cancel(index)
	check_custom_hero(knight)
	check_timeline(knight)
	check_volley(sword)
	check_ultimate_timing(sword)
	check_ultimate_interrupt(knight)
	check_cutin(knight)
	check_animation_modes(knight, sword)
	check_frame_clips(knight)
	check_input_map(knight)
	check_action_control(knight)
	check_hit_chain(knight)
	check_jump_control()
	check_landing_input(knight)
	check_air_hit_slow(knight)
	check_hitstop_input(knight)
	check_follow_up(sword)
	check_multi_target(knight, sword)
	var liulan := heroes.find_custom(func(item): return item.id == "liulan")
	assert(liulan >= 0)
	check_landing_interrupt(liulan)
	await check_library(liulan, knight)
	check_liulan(liulan)
	check_agility(liulan)
	check_multi_strikes(liulan)
	check_air_chain(liulan)
	check_attack_boxes(knight)
	check_moving_boxes(knight)
	check_projectile_edges(sword)
	check_projectile_feedback(sword)
	check_attack_pose(knight, sword)
	check_combat_debug(knight)
	check_guard_direction(knight)
	var tide := heroes.find_custom(func(item): return item.id == "tide")
	assert(tide >= 0)
	check_tide(tide)
	for index in [knight, sword, liulan, tide]:
		check_combat_weight(index)
		check_footwork(index)
		check_dodge_guard(index)
		check_attack_assist(index)
		check_guard_animation(index)
	check_guard_fallback(knight)
	check_held_guard(knight)
	check_parry_feedback(knight)
	check_respawn(knight)
	arena.queue_free()
	await process_frame
	print("Training checks passed")
	quit()

func check_effect_reuse() -> void:
	var parent := Node2D.new()
	root.add_child(parent)
	var effects := Arena.FX.new()
	var previous := get_processed_tweens()
	effects.damage_number(parent, Vector2.ZERO, 500, Color.YELLOW, 34, true)
	effects.burst(parent, Vector2.ZERO, Vector2(48, 32), 1.0)
	effects.petals(parent, Vector2.ZERO, 1, Vector2.UP)
	var number := parent.get_child(0) as Label
	var spark := parent.get_child(1) as Sprite2D
	var petal := parent.get_child(2) as Polygon2D
	for tween in get_processed_tweens():
		if not previous.has(tween):
			tween.custom_step(1.0)
	assert(not number.visible and not spark.visible and not petal.visible)
	effects.damage_number(parent, Vector2.ONE, 20, Color.RED, 30)
	effects.burst(parent, Vector2.ONE, Vector2(128, 64), 0.0)
	effects.petals(parent, Vector2.ONE, 1, Vector2.LEFT)
	assert(parent.get_child_count() == 3)
	assert(number.visible and number.modulate.a == 1 and number.text == "20")
	assert(not number.has_theme_font_size_override("font_size") and number.get_theme_color("font_color") == Color.RED)
	assert(spark.visible and spark.modulate.a == 1 and spark.scale == Vector2(0.5, 0.25) and spark.rotation == 0)
	assert(petal.visible and petal.position == Vector2.ONE and petal.scale == Vector2.ONE)
	parent.free()

func check_liulan(index: int) -> void:
	arena.select_hero(index)
	var hero := arena.hero
	var x := arena.dummy.home_x
	hero.position.x = x - 60
	hero.request(&"attack", 1)
	hero.request(&"attack", 1)
	advance(19)
	assert(hero.motion == &"rise")
	hero.request(&"attack", 1)
	advance(50)
	assert(arena.total == 400 and arena.chain.count == 3)

	arena.select_hero(index)
	hero.position.x = x - 170
	hero.request(hero.data.skill_one, 1)
	advance(22)
	hero.request(hero.data.skill_one, 1)
	assert(hero.motion == &"cleave" and hero.action == &"windfall")
	advance(40)
	assert(arena.total == 440 and hero.cooldowns[hero.data.skill_one] > 0)

	arena.select_hero(index)
	var rear := arena.spawn_dummy(x - 110)
	hero.position.x = x - 55
	hero.request(&"jump", 0)
	advance(5)
	var altitude := hero.height
	hero.request(hero.data.skill_two, 1)
	advance(46)
	assert(hero.height == altitude and arena.total == 800 and arena.chain.count == 8)
	arena.remove_dummy(rear)

	arena.select_hero(index)
	hero.position.x = x + 65
	hero.settings.auto = false
	hero.request(&"guard", -1)
	hero.take_hit(100, 0, arena.dummy)
	hero.request(&"attack", 1)
	advance(65)
	assert(arena.total == 500 and arena.chain.count == 3 and hero.facing == -1)

	arena.select_hero(index)
	hero.position.x = x - 190
	hero.rage = 100
	hero.request(hero.data.ultimate, 1)
	assert(paused and hero.motion == &"eclipse")
	hero.intro._physics_process(0.7)
	advance(105)
	assert(not paused and arena.total == 1050 and arena.chain.count == 6 and hero.rage == 0)

func check_tide(index: int) -> void:
	var hero := arena.hero
	arena.select_hero(index)
	hero.tick(1.0 / 60, 1, false)
	assert(hero.motion == &"walk")
	hero.tick(1.0 / 60, 1)
	assert(hero.motion == &"run")
	hero.request(&"jump", 1)
	advance(3)
	assert(hero.motion == &"jump")
	hero.release_jump()
	advance(15)
	assert(hero.height > 0 and hero.motion == &"fall")
	for facing in [-1, 1]:
		arena.select_hero(index)
		hero.position.x = arena.dummy.position.x - facing * 160
		hero.request(hero.data.skill_one, facing)
		advance(10)
		assert(hero.waves.size() == 1 and hero.waves[0].custom_art)
		assert(hero.waves[0].velocity.x * facing > 0)
		advance(70)
		assert(hero.launched == 3 and hero.waves.is_empty())
		assert(arena.total == 400 and arena.chain.count == 3)

	arena.select_hero(index)
	hero.position.x = arena.dummy.position.x - 50
	var outer := arena.spawn_dummy(hero.position.x - 85)
	hero.request(hero.data.skill_two, 1)
	for i in 80:
		advance(1)
		if arena.chain.count == 6:
			break
	assert(arena.total == 240 and outer.hp == outer.MAX_HP)
	var coil := hero.visual.model.get_node("CoilFront") as Sprite2D
	var bloom := hero.visual.model.get_node("Bloom") as Sprite2D
	assert(coil.visible and not bloom.visible)
	for i in 24:
		advance(1)
		if outer.hp < outer.MAX_HP:
			break
	assert(bloom.visible and not coil.visible)
	assert(outer.hp == outer.MAX_HP - 180 and arena.total == 600)
	advance(45)
	assert(hero.action == &"" and arena.total == 600 and not bloom.visible)
	arena.remove_dummy(outer)

	arena.select_hero(index)
	hero.position.x = arena.dummy.position.x - 50
	hero.request(hero.data.skill_two, 1)
	advance(37)
	var before := arena.total
	assert(before > 0 and before < 240)
	hero.request(&"dodge", -1)
	advance(90)
	assert(arena.total == before and hero.action == &"")

func check_multi_strikes(liulan: int) -> void:
	arena.select_hero(liulan)
	var hero := arena.hero
	var custom := hero.data.duplicate(true) as Roster.Hero
	var rise := custom.skills[&"rise"]
	for start in [0.38, 0.55]:
		var hit := Event.new()
		hit.start = start
		hit.end = start + 0.1
		hit.damage_scale = 0.5
		rise.timeline.append(hit)
	assert(custom.valid())
	hero.select_hero(custom)
	var damage: Array[int] = []
	var heavy_hits: Array[int] = []
	var record := func(_box, amount, _push, _effect, tier, _counter):
		damage.append(amount)
		if tier == Hurtbox.Tier.HEAVY:
			heavy_hits.append(damage.size())
	hero.impact.connect(record)
	hero.position.x = arena.dummy.position.x - 55
	hero.request(&"attack", 1)
	hero.request(&"attack", 1)
	advance(40)
	assert(damage == [100, 60, 60] and arena.chain.count == 3)
	arena.select_hero(liulan)
	hero.select_hero(custom)
	var second := arena.spawn_dummy(arena.dummy.position.x + 12)
	hero.position.x = arena.dummy.position.x - 50
	hero.request(&"attack", 1)
	hero.request(&"attack", 1)
	advance(45)
	assert(arena.dummy.hp == 2780 and second.hp == 2780 and arena.chain.count == 6)
	arena.remove_dummy(second)
	for automatic in [false, true]:
		arena.select_hero(liulan)
		damage.clear()
		heavy_hits.clear()
		hero.settings.auto = automatic
		hero.position.x = arena.dummy.position.x + 75
		hero.request(&"guard", -1)
		hero.take_hit(100, 0, arena.dummy)
		if not automatic:
			hero.request(&"attack", 1)
		advance(7)
		assert(hero.countering and hero.action == &"reversal" and hero.facing == -1)
		for i in 70:
			advance(1)
			if damage.size() == 3:
				break
		assert(hero.motion == &"reversal" and hero.countering)
		advance(25)
		assert(damage == [125, 125, 250] and arena.total == 500)
		assert(heavy_hits == [3])
		assert(hero.counter_left == 0 and not hero.countering)
	arena.select_hero(liulan)
	damage.clear()
	hero.settings.auto = true
	hero.position.x = arena.dummy.position.x - 50
	hero.request(&"guard", 1)
	hero.take_hit(100, 0, arena.dummy)
	for i in 60:
		advance(1)
		if not damage.is_empty():
			break
	hero.request(&"dodge", -1)
	advance(55)
	assert(damage == [125] and not hero.countering)
	hero.impact.disconnect(record)

func check_agility(index: int) -> void:
	arena.select_hero(index)
	var hero := arena.hero
	var dt := 1.0 / 60
	for i in 4:
		hero.tick(dt, 1, true)
	hero.tick(dt, -1, true)
	hero.tick(dt, -1, true)
	assert(hero.speed_x < 0)
	var start := hero.position.x
	var evade := hero.skills[&"dodge"]
	hero.request(&"dodge", 1)
	hero.tick(evade.duration * 0.25, 0)
	assert(hero.position.x > start + evade.distance * 0.45 and hero.visual.rotation == 0)
	hero.tick(evade.duration * 0.75, 0)
	assert(is_equal_approx(hero.position.x, start + evade.distance))
	hero.request(&"jump", 0)
	advance(24)
	hero.request(&"jump", 0)
	advance(10)
	assert(hero.lift_speed < 0 and hero.machine.buffered == &"")
	hero.request(&"jump", 0)
	advance(8)
	assert(hero.height > 0 and hero.lift_speed > 0)

func check_attack_boxes(knight: int) -> void:
	arena.select_hero(knight)
	var hero := arena.hero
	var custom := hero.data.duplicate(true) as Roster.Hero
	var shape := AttackBox.new()
	shape.shape = AttackBox.Shape.CIRCLE
	shape.radius = 20
	shape.center = Vector2(60, -40)
	var area := shape.bounds(Vector2.ZERO, -1)
	assert(not AttackBox.overlaps(area, true, Rect2(-44, -24, 10, 10)))
	assert(AttackBox.overlaps(area, true, Rect2(-46, -30, 10, 10)))
	assert(AttackBox.swept(area, true, Vector2(170, 0), Rect2(42, -36, 10, 10)))
	# 圆形弹道擦过矩形角：半径 20，纵向间距 12，首次接触时横向距离 16。
	var corner := Rect2(0, -28, 10, 10)
	assert(is_equal_approx(AttackBox.sweep_distance(area, true, Vector2(100, 0), corner), 44.0))
	assert(not AttackBox.swept(area, true, Vector2(43, 0), corner))
	assert(AttackBox.sweep_distance(area, true, Vector2.ZERO, Rect2(-50, -35, 5, 5)) == 0)
	var skill := custom.skills[custom.combo[0]]
	skill.distance = 0
	skill.attack_box = shape
	hero.select_hero(custom)
	hero.position.x = arena.dummy.position.x + 60
	hero.request(&"attack", -1)
	advance(12)
	assert(arena.chain.count == 1 and arena.chain.damage == custom.power)
	advance(90)
	assert(arena.chain.count == 0 and arena.total == custom.power)
	shape.center.y = -130
	hero.request(&"attack", -1)
	advance(30)
	assert(arena.total == custom.power)
	# 圆心高出木桩 12 像素时，半径 20 的圆在木桩顶端只能向前覆盖 16 像素。
	shape.center.y = -arena.dummy.hurtbox.size.y - 12
	hero.position.x = arena.dummy.position.x - 60 - 16 - arena.dummy.hurtbox.size.x / 2 - 5
	var start := hero.position.x
	hero.request(&"attack", 1)
	hero.tick(skill.duration * skill.contact + 0.001, 1)
	assert(is_equal_approx(hero.position.x - start, 5) and arena.total == custom.power * 2)

func check_moving_boxes(knight: int) -> void:
	var hero := arena.hero
	for facing: int in [-1, 1]:
		arena.select_hero(knight)
		var custom := hero.data.duplicate(true) as Roster.Hero
		var skill := custom.skills[custom.combo[0]]
		skill.distance = 0
		var shape := AttackBox.new()
		shape.center = Vector2(10, -40)
		shape.size = Vector2(20, 40)
		shape.keyframes[0.5] = Rect2(0, -70, 76, 60)
		shape.keyframes[1.0] = Rect2(0, -40, 68, 40)
		assert(shape.valid())
		assert(shape.bounds(Vector2.ZERO, facing, 0.25).size == Vector2(48, 50))
		skill.attack_box = shape
		var first := skill.contact
		var last := skill.active_end
		if facing < 0:
			var event := Event.new()
			event.start = 0.1
			event.end = 0.3
			skill.timeline.assign([event])
			first = event.start
			last = event.end
		hero.select_hero(custom)
		hero.position.x = arena.dummy.position.x - facing * 80
		hero.request(&"attack", facing)
		hero.tick((first + 0.001) * skill.duration, 0)
		assert(arena.total == 0)
		hero.tick((last - first) * skill.duration * 0.5, 0)
		assert(arena.total == custom.power and arena.dummy.hurtbox.rect().has_point(hero.last_contact))
		hero.tick((last - first) * skill.duration * 0.5, 0)
		assert(arena.chain.count == 1)
		shape.keyframes[0.7] = Rect2(0, -50, 30, 50)
		assert(not shape.valid())

func check_projectile_edges(sword: int) -> void:
	var hero := arena.hero
	for vertical in [false, true]:
		for inside in [false, true]:
			arena.select_hero(sword)
			var top := 101 if vertical else 72
			arena.dummy.hurtbox.position.y = -top + (2 if inside else -2)
			var near_edge := arena.dummy.hurtbox.rect().position.x
			hero.position.x = arena.dummy.position.x - 150
			hero.request(hero.data.skill_two if vertical else hero.data.skill_one, 1)
			for i in 45:
				hero.tick(1.0 / 60, 0)
			assert(arena.chain.count == (1 if inside else 0))
			if inside:
				assert(is_equal_approx(hero.last_contact.x, near_edge))
	arena.select_hero(sword)
	hero.position.x = arena.dummy.position.x + 30
	hero.request(hero.data.skill_one, 1)
	advance(30)
	assert(arena.total == 0)

func check_air_chain(liulan: int) -> void:
	arena.select_hero(liulan)
	var hero := arena.hero
	# 仅在测试副本中把瞬步、回风、斩岚组合成挑飞、悬停、下砸。
	var custom := hero.data.duplicate(true) as Roster.Hero
	var launch := custom.skills[custom.skill_one]
	launch.hit_effect = HitEffectData.new()
	launch.hit_effect.knockup = 420
	launch.follow_close = 2.4
	var hover := custom.skills[custom.skill_two]
	hover.preserve_follow = true
	hover.timeline.resize(1)
	hover.timeline[0].count = 7
	var dive := custom.skills[launch.follow_up]
	dive.allow_air = true
	dive.dive = true
	var slam := dive.timeline.back() as Event
	slam.hit_effect.slam = true
	slam.attack_box = AttackBox.new()
	slam.attack_box.center = Vector2(42, -77)
	slam.attack_box.size = Vector2(96, 154)
	assert(custom.valid())
	hero.select_hero(custom)
	var target := arena.dummy
	hero.position.x = target.position.x - 155
	hero.request(hero.data.skill_one, 1)
	advance(25)
	assert(target.air.phase == &"airborne" and target.hurtbox.position.y < 0)
	hero.request(&"jump", 0)
	advance(10)
	assert(hero.height > 0)
	hero.request(hero.data.skill_two, 0)
	var height := hero.height
	advance(56)
	assert(hero.height == height and hero.machine.follow_ready())
	assert(arena.chain.count == 8 and arena.chain.damage == 740 and arena.chain.rank == "A")
	assert(hero.rage == 99)
	hero.request(hero.data.skill_one, 0)
	assert(hero.action == launch.follow_up)
	advance(13)
	assert(hero.height == 0 and target.air.speed < -500)
	assert(arena.freeze > 0 and arena.shake_left > arena.freeze)
	advance(16)
	assert(target.air.phase == &"down" and not target.take_hit(10))
	assert(arena.chain.count == 9 and arena.chain.damage == 1000)
	hero.take_hit(10)
	assert(arena.chain.count == 0)
	advance(38)
	assert(target.air.phase == &"" and target.hurtbox.position.y == 0)

func check_attack_pose(knight: int, sword: int) -> void:
	for index in [knight, sword]:
		arena.select_hero(index)
		var hero := arena.hero
		hero.position.x = arena.dummy.position.x - 60
		hero.request(&"attack", 1)
		var contact := hero.skills[hero.action].duration * hero.skills[hero.action].contact
		var visual: Node2D = hero.rig if hero.rig else hero.body
		var neutral := visual.position.x
		hero.tick(contact * 0.6, 0)
		assert(visual.position.x < neutral and arena.total == 0)
		hero.tick(contact * 0.4 + 0.001, 0)
		assert(visual.position.x > neutral and arena.total > 0)
		assert(arena.camera.zoom == Vector2.ONE)

func check_projectile_feedback(sword: int) -> void:
	arena.select_hero(sword)
	var hero := arena.hero
	var custom := hero.data.duplicate(true) as Roster.Hero
	var shot := custom.skills[custom.skill_one].timeline[0]
	shot.hit_effect = HitEffectData.new()
	shot.hit_effect.hitstop = 0
	shot.hit_effect.shake_duration = 0.12
	shot.hit_effect.knockback = 0
	shot.hit_effect.hit_flash = 0.17
	shot.hit_effect.zoom_percent = 3.0
	shot.hit_effect.hit_sound = arena.Audio.PARRY
	hero.select_hero(custom)
	hero.position.x = arena.dummy.position.x - 190
	hero.request(custom.skill_one, 1)
	advance(15)
	assert(hero.waves.size() == 1)
	hero.request(&"dodge", -1)
	for i in 24:
		advance(1)
		if arena.chain.count > 0:
			break
	assert(arena.chain.count == 1 and not hero.hitstop and arena.shake_left > 0)
	assert(arena.dummy.knockback == 0 and is_equal_approx(arena.dummy.flash, 0.17))
	assert(arena.audio.voices.any(func(voice): return voice.stream == shot.hit_effect.hit_sound))
	advance(3)
	assert(is_equal_approx(arena.camera.zoom.x, 1.03))
	advance(6)
	assert(arena.camera.offset == Vector2.ZERO)
	advance(6)
	assert(arena.camera.zoom == Vector2.ONE)

func check_combat_debug(knight: int) -> void:
	arena.select_hero(knight)
	assert(arena.audio.music.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	if not OS.is_debug_build():
		assert(not arena.debug_panel)
		return
	var panel := arena.debug_panel
	var toggle := InputEventKey.new()
	toggle.keycode = KEY_F1
	toggle.pressed = true
	panel._input(toggle)
	panel.set_paused(true)
	panel.life.button_pressed = true
	panel.rage.button_pressed = true
	panel.cooldown.button_pressed = true
	var hero := arena.hero
	hero.position.x = 100
	arena._command(hero.data.skill_one)
	advance(4)
	assert(hero.action == &"" and hero.rage == 100 and not hero.take_hit(10))
	panel.step = true
	advance(5)
	assert(is_equal_approx(hero.elapsed, 1.0 / 60) and hero.cooldowns.is_empty())
	panel.set_paused(false)
	panel.divisor = 2
	advance(4)
	assert(is_equal_approx(hero.elapsed, 3.0 / 60))
	arena.select_hero(knight)
	hero.position.x = arena.dummy.position.x - 60
	panel.divisor = 1
	hero.request(&"attack", 1)
	advance(5)
	assert(panel.traces[-1].contacts == [hero.last_contact])
	var first := panel.traces[-1]
	advance(1)
	assert(panel.traces[-1] == first)
	advance(3)
	assert(panel.traces.has(first) and panel.traces[-1].attacks != first.attacks)
	advance(10)
	assert(panel.traces.all(func(trace): return trace.contacts.is_empty()))
	panel._input(toggle)
	assert(not hero.debug_invincible and not panel.visible and panel.traces.is_empty())

func check_pause_keeps_direction() -> void:
	var hero := arena.hero
	hero.position.x = 200
	move_key(KEY_D, true)
	advance(3)
	paused = true
	paused = false
	advance(3)
	assert(hero.speed_x == hero.data.speed)
	paused = true
	move_key(KEY_D, false)
	paused = false
	advance(2)
	assert(hero.speed_x == 0)

func check_input_map(knight: int) -> void:
	arena.select_hero(knight)
	var hero := arena.hero
	hero.position.x = 100
	var key := InputEventKey.new()
	key.physical_keycode = KEY_U
	key.pressed = true
	arena._unhandled_input(key)
	assert(hero.action == hero.data.skill_one)
	arena.select_hero(knight)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_Y
	pad.pressed = true
	arena._unhandled_input(pad)
	assert(hero.action == hero.data.skill_one)
	arena.select_hero(knight)

func check_action_control(knight: int) -> void:
	arena.select_hero(knight)
	var hero := arena.hero
	hero.position.x = 100
	move_key(KEY_D, true)
	advance(4)
	var start := hero.position.x
	hero.request(&"attack", 1)
	var skill := hero.skills[hero.action]
	advance(1)
	assert(hero.position.x > start and hero.speed_x > 0)
	advance(5)
	assert(hero.position.x > start + skill.distance and hero.speed_x == 0)
	assert(hero.machine.can_cancel(&"guard") and not hero.machine.can_cancel(&"jump"))
	advance(3)
	assert(hero.machine.can_cancel(&"move") and not hero.can_cancel())
	advance(1)
	assert(hero.action == &"" and hero.speed_x > 0)
	hero.request(&"attack", 1)
	assert(hero.combo == 1)
	move_key(KEY_D, false)
	arena.select_hero(knight)
	hero.position.x = 100
	move_key(KEY_RIGHT, true)
	hero.request(&"attack", 1)
	hero.request(&"attack", 1)
	advance(13)
	assert(hero.action == &"attack2")
	move_key(KEY_RIGHT, false)
	var custom := hero.data.duplicate(true) as Roster.Hero
	custom.skills[&"attack1"].dodge_cancel_from = 0.4
	hero.select_hero(custom)
	hero.request(&"attack", 1)
	hero.request(&"dodge", -1)
	advance(5)
	assert(hero.action == &"attack1")
	advance(2)
	assert(hero.action == &"dodge" and hero.facing == -1)
	arena.select_hero(knight)

func check_hit_chain(index: int) -> void:
	arena.select_hero(index)
	var hero := arena.hero
	hero.position.x = arena.dummy.position.x - 60
	hero.request(&"attack", 1)
	advance(5)
	assert(hero.hitstop and arena.camera.offset.x > 0)
	hero.request(&"attack", -1)
	advance(6)
	assert(hero.combo == 0 and hero.facing == 1 and hero.queued)
	assert(hero.machine.can_cancel(&"attack") and not hero.can_cancel())
	advance(1)
	assert(hero.combo == 1 and hero.facing == -1 and arena.total == 100)

	arena.select_hero(index)
	hero.position.x = arena.dummy.position.x - 121
	var start := hero.position.x
	hero.request(&"attack", 1)
	hero.request(&"attack", 0)
	advance(10)
	assert(hero.combo == 0 and not hero.machine.can_cancel(&"attack"))
	advance(8)
	assert(hero.combo == 1 and arena.total == 120)
	assert(hero.position.x > start + 26 and hero.position.x <= start + 26 + hero.data.attack_assist)

func check_attack_assist(index: int) -> void:
	var hero := arena.hero
	for facing: int in [-1, 1]:
		for moving: bool in [false, true]:
			arena.select_hero(index)
			var skill := hero.skills[hero.data.combo[0]]
			var edge := skill.distance + skill.reach + arena.dummy.hurtbox.size.x / 2
			var start := arena.dummy.position.x - facing * (edge + 5)
			hero.position.x = start
			hero.facing = facing
			var direction := facing if moving else 0
			hero.request(&"attack", direction)
			hero.tick(skill.duration * skill.contact + 0.001, direction)
			var extra := (hero.position.x - start) * facing - skill.distance
			if moving:
				assert(arena.total > 0 and extra > 5 and extra <= hero.data.attack_assist)
				assert(arena.camera.offset.x * facing > 0)
				assert(arena.motion_fx.bursts.back().direction == facing)
			else:
				assert(arena.total == 0 and is_zero_approx(extra))
	arena.select_hero(index)

func check_combat_weight(index: int) -> void:
	var hero := arena.hero
	for facing: int in [-1, 1]:
		arena.select_hero(index)
		hero.position.x = arena.dummy.position.x - facing * 60
		hero.request(&"attack", facing)
		var skill := hero.skills[hero.action]
		var contact := skill.duration * skill.contact
		hero.tick(contact * 0.6, 0)
		assert(hero.visual.transform.y.x * facing > 0 and arena.total == 0)
		hero.tick(contact * 0.4 + 0.001, 0)
		var pose := hero.visual.transform
		assert(arena.total > 0 and pose.y.x * facing < 0 and pose.y.y < 1)
		assert(hero.hurtbox.position == Vector2.ZERO)
		advance(1)
		assert(hero.visual.transform == pose)
		advance(25)
		assert(hero.visual.transform.y.is_equal_approx(Vector2.DOWN))
		var before := hero.position.x
		assert(hero.take_hit(30, -24 * facing))
		assert(hero.position.x == before - 24 * facing and hero.visual.position.x * facing > 0)
		assert(hero.visual.transform.y.x * facing > 0)
		advance(10)
		assert(hero.visual.transform.y.is_equal_approx(Vector2.DOWN) and is_zero_approx(hero.visual.position.x))

	arena.select_hero(index)
	var custom := hero.data.duplicate() as Roster.Hero
	custom.combat_weight = 0
	hero.select_hero(custom)
	hero.position.x = arena.dummy.position.x - 60
	hero.request(&"attack", 1)
	var first := hero.skills[hero.action]
	hero.tick(first.duration * first.contact + 0.001, 0)
	assert(arena.total > 0 and hero.visual.transform.y.is_equal_approx(Vector2.DOWN))

func check_footwork(index: int) -> void:
	arena.select_hero(index)
	var hero := arena.hero
	hero.position.x = 200
	var dt := 1.0 / 60
	for i in 5:
		hero.tick(dt, 1)
	var stop_x := hero.position.x
	hero.tick(dt, 0)
	assert(hero.visual.transform.y.y < 1 and hero.hurtbox.position == Vector2.ZERO)
	hero.tick(dt, 0)
	assert(hero.speed_x == 0 and hero.position.x - stop_x <= 1)
	for i in 5:
		hero.tick(dt, 1)
	var turn_x := hero.position.x
	hero.tick(dt, -1)
	assert(hero.facing == -1 and hero.position.x < turn_x)
	assert(hero.visual.transform.y.x < 0)
	hero.request(&"guard", -1)
	assert(hero.guarding and hero.visual.transform.y.is_equal_approx(Vector2.DOWN))
	hero.release_guard()
	for side: int in [-1, 1]:
		hero.position.x = hero.bounds.x if side < 0 else hero.bounds.y
		for i in 4:
			hero.tick(dt, side)
		assert(hero.motion == &"idle" and hero.speed_x == 0)
		hero.tick(dt, -side)
		assert(hero.motion == &"run" and hero.speed_x * side < 0)

func check_dodge_guard(index: int) -> void:
	var hero := arena.hero
	for released in [false, true]:
		arena.select_hero(index)
		hero.settings.auto = false
		hero.position.x = 180
		hero.request(&"dodge", 1)
		hero.tick(hero.skills[&"dodge"].duration - 0.06, 0)
		hero.request(&"guard", -1)
		if released:
			hero.release_guard()
		advance(4)
		if released:
			assert(not hero.guarding and hero.parry_left == 0)
		else:
			assert(hero.guarding and hero.facing == -1 and hero.parry_left > 0)
			assert(not hero.take_hit(50) and hero.counter_left > 0)

func check_landing_input(index: int) -> void:
	var hero := arena.hero
	for early in [true, false]:
		arena.select_hero(index)
		var key := hero.data.skill_one
		hero.request(&"jump", 1)
		advance(24 if early else 34)
		assert(hero.lift_speed < 0 and hero.height > 0)
		hero.request(key, -1)
		assert(hero.machine.buffered == key and not hero.cooldowns.has(key))
		for i in 24:
			advance(1)
			if hero.height == 0:
				break
			assert(hero.action == &"")
		assert(hero.height == 0 and hero.machine.buffered == &"")
		if early:
			assert(hero.action == &"" and not hero.cooldowns.has(key))
			assert(hero.visual.transform.y.y < 1)
			advance(8)
			assert(hero.visual.transform.y.is_equal_approx(Vector2.DOWN))
		else:
			assert(hero.action == key and hero.facing == -1 and hero.cooldowns[key] > 0)
			assert(hero.visual.transform.y.is_equal_approx(Vector2.DOWN))
	arena.select_hero(index)
	hero.request(&"jump", 1)
	advance(34)
	hero.request(hero.data.ultimate, 1)
	assert(hero.machine.buffered == &"")
	hero.request(hero.data.skill_one, 1)
	hero.request(&"dodge", -1)
	assert(hero.machine.buffered == &"" and hero.action == &"dodge")

func check_landing_interrupt(index: int) -> void:
	var hero := arena.hero
	for hurt in [false, true]:
		arena.select_hero(index)
		hero.request(&"jump", 1)
		advance(34)
		hero.request(hero.data.skill_one, 1)
		assert(hero.machine.buffered == hero.data.skill_one)
		if hurt:
			hero.take_hit(10)
			assert(hero.action == &"hurt")
		else:
			hero.request(hero.data.skill_two, 1)
			assert(hero.action == hero.data.skill_two and hero.height > 0)
		assert(hero.machine.buffered == &"")
		advance(12)
		assert(not hero.cooldowns.has(hero.data.skill_one))

func check_air_hit_slow(index: int) -> void:
	var hero := arena.hero
	var drops: Array[float] = []
	for gap in [60, 200]:
		arena.select_hero(index)
		hero.position.x = arena.dummy.position.x - gap
		hero.request(&"jump", 1)
		advance(24)
		var start := hero.position.x
		hero.request(&"attack", 1)
		advance(5)
		assert((arena.total > 0) == (gap == 60))
		assert(is_equal_approx(hero.position.x - start, hero.skills[hero.action].distance))
		var contact := hero.height
		for i in 10:
			if not hero.hitstop:
				break
			advance(1)
		assert(not hero.hitstop and hero.height == contact)
		advance(6)
		drops.append(contact - hero.height)
		assert(is_equal_approx(hero.hurtbox.position.y, -hero.height))
		var after := hero.height
		advance(1)
		assert(is_equal_approx(after - hero.height, hero.data.air_attack_fall_speed / 60))
	assert(drops[0] > 0 and is_equal_approx(drops[0], drops[1] * 0.25))

func check_jump_control() -> void:
	var hero := arena.hero
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	for i in Roster.heroes.size():
		arena.select_hero(i)
		var peaks := []
		for held in [false, true]:
			key.pressed = true
			root.push_input(key)
			advance(2)
			if not held:
				key.pressed = false
				root.push_input(key)
			var peak := hero.height
			var apex := 0
			var frames := 2
			while hero.height > 0 and frames < 60:
				advance(1)
				frames += 1
				if hero.height > peak:
					peak = hero.height
					apex = frames
			assert(hero.height == 0 and apex > 0)
			if held:
				assert(frames - apex < apex)
				key.pressed = false
				root.push_input(key)
			peaks.append(peak)
		assert(peaks[0] > 0 and peaks[0] < peaks[1] * 0.7)

func check_hitstop_input(knight: int) -> void:
	arena.select_hero(knight)
	var hero := arena.hero
	hero.position.x = arena.dummy.position.x - 55
	hero.request(&"attack", 1)
	advance(5)
	assert(hero.hitstop and arena.dummy.hp == 2900)
	hero.request(&"dodge", -1)
	hero.cooldowns[hero.data.skill_one] = 1.0
	hero.request(hero.data.skill_one, 1)
	assert(hero.action == &"attack1" and hero.pending == &"dodge")
	advance(2)
	assert(hero.action == &"attack1")
	advance(1)
	assert(hero.action == &"dodge" and not hero.hitstop)
	advance(20)
	arena.select_hero(knight)

func check_follow_up(sword: int) -> void:
	arena.select_hero(sword)
	var hero := arena.hero
	var key := hero.data.skill_one
	var first := hero.skills[key]
	var second := hero.skills[first.follow_up]
	var button := arena.hud.buttons[key]
	hero.position.x = 150
	hero.facing = -1
	button.button_down.emit()
	assert(hero.cooldowns[key] == first.cooldown)
	advance(5)
	hero.request(key, -1)
	advance(9)
	assert(hero.action == key and not button.disabled)
	assert(button.text == "…" and arena.hud.captions[&"skill_one"].text.ends_with("月升·2"))
	button.button_down.emit()
	advance(6)
	assert(hero.action == key)
	advance(1)
	assert(hero.action == first.follow_up and hero.machine.stage == 2)
	assert(arena.hud.captions[&"skill_one"].text.ends_with("贯月·3"))
	advance(32)
	assert(hero.action == &"" and not button.disabled and hero.waves.back().kind == &"vertical")
	var x := hero.position.x
	hero.tick(0.1, 1)
	assert(hero.position.x > x)
	var remaining := hero.cooldowns[key]
	hero.request(key, 1)
	assert(hero.action == second.follow_up and hero.cooldowns[key] == remaining)
	advance(18)
	assert(hero.position.x > x + 60 and hero.waves.back().kind == &"horizontal")
	assert(button.disabled and hero.machine.follow_source == null)
	assert(button.text.is_valid_float() and arena.hud.captions[&"skill_one"].text.ends_with("横月"))
	hero.request(key, 1)
	assert(hero.action == second.follow_up)

	arena.select_hero(sword)
	hero.request(key, -1)
	hero.request(key, -1)
	hero.tick(first.duration, 0)
	assert(hero.action == &"" and hero.machine.stage == 1)
	hero.tick(first.follow_close - first.duration + 0.01, 0)
	hero.request(key, -1)
	assert(hero.action == &"" and hero.cooldowns[key] > 0)
	hero.tick(first.cooldown, 0)
	hero.request(key, -1)
	assert(hero.action == key)
	hero.tick(first.follow_close, 0)
	hero.request(key, -1)
	assert(hero.action == first.follow_up)

	for interrupt in [&"attack", &"dodge", &"guard", &"jump", hero.data.skill_two, &"hurt"]:
		arena.select_hero(sword)
		hero.request(key, -1)
		hero.tick(first.duration, 0)
		if interrupt == &"hurt":
			hero.take_hit(10)
		else:
			hero.request(interrupt, -1)
		assert(hero.machine.follow_source == null and hero.cooldowns[key] > 0)
	arena.select_hero(sword)
	hero.request(key, -1)
	hero.tick(first.follow_open - 0.05, 0)
	hero.request(key, -1)
	hero.request(&"dodge", 1)
	advance(24)
	assert(hero.action == &"" and hero.machine.follow_source == null)
	arena.select_hero(sword)
	hero.position.x = arena.dummy.position.x - 70
	hero.request(key, 1)
	for i in 30:
		advance(1)
		if hero.hitstop:
			break
	assert(hero.hitstop)
	var age := hero.machine.follow_age
	hero.request(key, 1)
	advance(2)
	assert(hero.machine.follow_age == age and hero.action == key)
	advance(8)
	assert(hero.action == first.follow_up)
	arena.select_hero(sword)

func check_multi_target(knight: int, sword: int) -> void:
	arena.select_hero(knight)
	var hero := arena.hero
	var second := arena.spawn_dummy(arena.dummy.position.x + 34)
	hero.position.x = arena.dummy.position.x - 46
	hero.request(&"attack", 1)
	advance(20)
	assert(arena.dummy.hp == 2900 and second.hp == 2900 and arena.total == 200)
	assert(arena.chain.count == 2 and arena.chain.damage == 200)
	assert(arena.hud.chain_label.text.contains("2 HIT") and arena.hud.chain_label.text.contains("200"))
	assert(is_equal_approx(hero.position.x, arena.dummy.home_x - 33))
	arena.select_hero(sword)
	assert(arena.chain.count == 0 and arena.chain.damage == 0)
	assert(not arena.hud.chain_label.visible and arena.hud.chain_bar.size.x == 0)
	hero.position.x = 250
	hero.request(&"horizontal", 1)
	advance(60)
	assert(arena.dummy.hp == 2750 and second.hp == 3000)
	arena.remove_dummy(second)
	arena.select_hero(knight)

func check_respawn(knight: int) -> void:
	arena.select_hero(knight)
	var hero := arena.hero
	hero.position.x = 400
	hero.take_hit(5000)
	assert(hero.action == &"death" and hero.hp == 0)
	advance(90)
	assert(hero.hp == hero.data.max_hp and hero.position.x == arena.spawn_x and hero.action == &"")

func switch_to(index: int) -> void:
	for i in Roster.heroes.size():
		arena.hud.selector.pressed.emit()
		if arena.selected == index:
			return
	assert(false, "无法切换到指定英雄")

func check_animation_modes(knight: int, sword: int) -> void:
	var custom := Roster.heroes[sword].duplicate(true) as Roster.Hero
	var source := Roster.heroes[knight]
	custom.animation_mode = Roster.Hero.AnimationMode.FRAMES
	custom.animations = source.animations
	custom.skills[&"horizontal"].animation = &"thrust"
	custom.skills[&"vertical"].animation = &"shield"
	custom.skills[&"barrage"].animation = &"spin"
	for event in custom.skills[&"barrage"].timeline:
		if event.kind == Event.Kind.CLIP:
			event.clip = &"attack3"
	custom.skills[&"barrage"].cutin = null
	assert(custom.valid())
	var hero := arena.hero
	hero.select_hero(custom)
	assert(not hero.rig and hero.body.texture == source.animations[&"idle"].texture)
	hero.rage = 100
	hero.request(&"barrage", 1)
	advance(25)
	assert(hero.body.position.y < -140 and hero.body.texture == source.animations[&"spin"].texture)
	assert(hero.waves[0].velocity.y > 0)
	advance(64)
	assert(hero.body.texture == source.animations[&"attack3"].texture)
	custom.animation_mode = Roster.Hero.AnimationMode.SKELETON
	hero.select_hero(custom)
	assert(hero.rig.get_script() == custom.rig_script and not hero.body.visible)
	arena.select_hero(knight)

func check_library(liulan: int, knight: int) -> void:
	var custom := Roster.heroes[liulan].duplicate(true) as Roster.Hero
	custom.id = "library_test"
	custom.visual_scene = null
	var swap := Event.new()
	swap.kind = Event.Kind.CLIP
	swap.start = 0.64
	swap.clip = &"cleave"
	custom.skills[custom.counter_skill].timeline.insert(2, swap)
	var clips := custom.animation_library.get_animation_list()
	custom.animation_library = AnimationLibrary.new()
	for key in clips:
		var animation := Animation.new()
		animation.length = 2.0
		if key in [&"idle", &"run"]:
			animation.loop_mode = Animation.LOOP_LINEAR
		var track := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(track, ^"Body:position:y")
		animation.track_insert_key(track, 0, -40.0)
		animation.track_insert_key(track, 2, -80.0)
		custom.animation_library.add_animation(key, animation)
	assert(custom.valid())
	var hero := arena.hero
	arena.select_hero(liulan)
	hero.select_hero(custom)
	var sprite := hero.visual.model.get_node("Body") as Sprite2D
	hero.tick(2.25, 0)
	assert(is_equal_approx(sprite.position.y, -45.0))
	arena.slow_left = 0.5
	advance(6)
	assert(is_equal_approx(sprite.position.y, -45.44))
	arena.slow_left = 0
	hero.position.x = arena.dummy.position.x + 60
	hero.settings.auto = false
	hero.request(&"guard", -1)
	hero.take_hit(10, 0, arena.dummy)
	hero.request(&"attack", 1)
	advance(6)
	assert(hero.motion == &"reversal" and hero.visual.transform.x.x < 0)
	var skill := custom.skills[custom.counter_skill]
	hero.tick(skill.duration * 0.32 - hero.elapsed, 0)
	assert(is_equal_approx(sprite.position.y, -60.0) and arena.total == 125)
	advance(1)
	await process_frame
	assert(is_equal_approx(sprite.position.y, -60.0))
	advance(1)
	assert(not hero.hitstop)
	hero.tick(skill.duration * 0.5, 0)
	assert(hero.motion == &"cleave" and is_equal_approx(sprite.position.y, -60.0))
	assert(arena.total == 500)
	arena.select_hero(knight)
	assert(not sprite.is_inside_tree() and hero.body.visible)

	var model := Node2D.new()
	var part := Sprite2D.new()
	part.name = "Body"
	part.texture = custom.portrait
	model.add_child(part)
	part.owner = model
	var editor_player := AnimationPlayer.new()
	model.add_child(editor_player)
	editor_player.owner = model
	custom.visual_scene = PackedScene.new()
	assert(custom.visual_scene.pack(model) == OK)
	model.free()
	assert(custom.valid())
	Roster.heroes.append(custom)
	var lobby := preload("res://lobby.tscn").instantiate()
	root.add_child(lobby)
	lobby._select(custom)
	lobby.preview_key = custom.combo[0]
	lobby.preview_elapsed = 0
	lobby._process(custom.skills[lobby.preview_key].duration / 2)
	var preview := lobby.previews[custom].model.get_node("Body") as Sprite2D
	assert(preview.texture == custom.portrait and is_equal_approx(preview.position.y, -60.0))
	assert(preview.get_parent().find_children("*", "AnimationPlayer", true, false).is_empty())
	lobby.free()
	Roster.heroes.pop_back()

func check_frame_clips(knight: int) -> void:
	var custom := Roster.heroes[knight].duplicate(true) as Roster.Hero
	var clip := custom.animations[&"attack1"]
	clip.columns = 2
	clip.rows = 2
	clip.frame_count = 3
	clip.offset = Vector2(8, -4)
	clip.scale = 0.75
	clip.flip_h = true
	clip.frame_durations.assign([0.04, 0.12])
	assert(not clip.valid())
	clip.frame_durations.append(0.04)
	clip.loop = true
	assert(clip.frame_at(0.21, 0.1) == 0)
	clip.loop = false
	custom.sheets[&"idle"] = custom.animations[&"idle"].texture
	custom.frames[&"idle"] = custom.animations[&"idle"].columns
	custom.animations.erase(&"idle")
	assert(custom.valid())
	var hero := arena.hero
	hero.select_hero(custom)
	hero.position.x = arena.dummy.position.x + 60
	hero.request(&"attack", -1)
	assert(not hero.body.flip_h and hero.body.position == custom.sprite_offset + Vector2(-8, -4))
	assert(hero.body.scale == Vector2.ONE * 0.75 and hero.body.vframes == 2)
	var damage := arena.total
	hero.tick(0.06, 0)
	assert(hero.body.frame == 1 and arena.total == damage)
	hero.tick(0.08, 0)
	assert(hero.body.frame == 1 and arena.total == damage + custom.power)
	hero.tick(0.1, 0)
	assert(hero.body.frame == 2 and hero.can_cancel())
	hero.tick(0.12, 0)
	hero.tick(0.01, 0)
	assert(hero.body.vframes == 1 and hero.body.flip_h and hero.body.scale == Vector2.ONE)
	assert(hero.body.position == custom.sprite_offset)
	arena.select_hero(knight)

func check_custom_hero(knight: int) -> void:
	var custom := Roster.heroes[knight].duplicate(true) as Roster.Hero
	custom.id = "test_fighter"
	custom.title = "测试英雄"
	custom.max_hp = 1250
	custom.power = 140
	custom.dodge_roll = false
	custom.dodge_burst = 0.0
	custom.combo.assign([&"attack2", &"attack1"])
	assert(custom.valid())
	Roster.heroes.append(custom)
	arena.select_hero(Roster.heroes.size() - 1)
	var hero := arena.hero
	assert(hero.hp == 1250 and arena.hud.portrait.texture == custom.portrait)
	hero.position.x = arena.dummy.position.x - 60
	hero.request(&"attack", 1)
	advance(10)
	assert(hero.action == &"attack2" and arena.total == 168)
	hero.request(&"attack", 1)
	advance(14)
	assert(hero.action == &"attack1")
	hero.request(&"dodge", -1)
	var start := hero.position.x
	var evade := hero.skills[&"dodge"]
	hero.tick(evade.duration * 0.25, 0)
	assert(0 < start - hero.position.x and start - hero.position.x < evade.distance * 0.2)
	assert(hero.body.rotation == 0)
	arena.select_hero(knight)
	Roster.heroes.pop_back()
	assert(hero.hp == 1000 and hero.data.combo.size() == 3)

func check_timeline(knight: int) -> void:
	var custom := Roster.heroes[knight].duplicate(true) as Roster.Hero
	var skill := custom.skills[&"thrust"].duplicate(true) as Roster.Hero.Skill
	custom.skill_one = &"rush_wave"
	custom.skills[custom.skill_one] = skill
	skill.animation = &"thrust"
	skill.speed = 500
	var shot := Event.new()
	shot.kind = Event.Kind.PROJECTILE
	shot.damage_scale = 0.5
	shot.start = 0.9
	skill.timeline.append(shot)
	assert(not custom.valid())
	shot.start = 0.7
	assert(custom.valid())
	var hero := arena.hero
	arena.dummy.home_x = 300
	arena.dummy.reset()
	hero.select_hero(custom)
	hero.position.x = 100
	hero.request(custom.skill_one, 1)
	hero.tick(0.3, 0)
	assert(hero.motion == &"thrust" and hero.position.x > 240)
	assert(arena.total == 250 and hero.waves.is_empty())
	hero.request(&"dodge", -1)
	advance(24)
	assert(hero.waves.is_empty() and arena.total == 250)

	hero.select_hero(custom)
	hero.position.x = 100
	hero.request(custom.skill_one, 1)
	hero.tick(0.36, 0)
	hero.tick(0.01, 0)
	assert(hero.waves.size() == 1 and hero.waves[0].damage == 125)
	assert(arena.total == 500 and is_equal_approx(hero.position.x, 254))
	arena.dummy.home_x = 406
	arena.select_hero(knight)

func check_volley(sword: int) -> void:
	var custom := Roster.heroes[sword].duplicate(true) as Roster.Hero
	var skill := custom.skills[custom.ultimate]
	skill.animation = custom.ultimate
	custom.skills.erase(custom.ultimate)
	custom.ultimate = &"storm"
	custom.skills[custom.ultimate] = skill
	skill.cutin = null
	var volley := Event.new()
	volley.kind = Event.Kind.VOLLEY
	volley.start = 0.1
	volley.interval = 0.04
	skill.timeline.assign([volley])
	assert(not skill.valid_timeline(false))
	volley.landings.assign([50, 100, 150])
	assert(custom.valid())
	var hero := arena.hero
	hero.select_hero(custom)
	hero.rage = 100
	hero.request(custom.ultimate, -1)
	hero.tick(skill.duration * volley.start - 0.01, 0)
	assert(hero.waves.is_empty() and not hero.seal.visible)
	hero.tick(0.1, 0)
	assert(hero.waves.size() == 3 and hero.waves[0].velocity.x < 0)
	hero.tick(0.01, 0)
	assert(hero.launched == 3 and hero.rig.position == Vector2.ZERO)
	arena.select_hero(sword)

func check_ultimate_timing(sword: int) -> void:
	var custom := Roster.heroes[sword].duplicate(true) as Roster.Hero
	custom.skills[custom.ultimate].cutin = null
	var hero := arena.hero
	hero.select_hero(custom)
	hero.position.x = arena.dummy.position.x - 180
	hero.rage = 100
	hero.request(custom.ultimate, 1)
	var start := hero.position.x
	for i in 165:
		hero.tick(0.01, 0)
		if i == 33:
			assert(hero.launched == 0)
		if i == 35:
			assert(hero.launched == 1)
		if i == 107:
			assert(hero.motion == &"barrage" and hero.launched == 8)
		if i == 109:
			assert(hero.motion == &"finish")
		if i == 142:
			assert(hero.position.x == start)
	assert(not hero.can_cancel() and hero.position.x > start)
	var damage := arena.total
	hero.tick(0.02, 0)
	assert(hero.can_cancel() and arena.total == damage + 450)
	hero.tick(0.01, 0)
	assert(arena.total == damage + 450)
	arena.select_hero(sword)

func check_ultimate_interrupt(index: int) -> void:
	var hero := arena.hero
	for interrupt in [&"hurt", &"dodge", &"switch"]:
		arena.select_hero(index)
		var custom := hero.data.duplicate(true) as Roster.Hero
		var skill := custom.skills[custom.ultimate]
		skill.invulnerable = false
		skill.dodge_cancel_from = 0.0
		hero.select_hero(custom)
		hero.position.x = arena.dummy.position.x - 60
		hero.rage = 100
		hero.request(custom.ultimate, 1)
		advance(16)
		assert(arena.dummy.hurtbox.controlled)
		match interrupt:
			&"hurt": hero.take_hit(10)
			&"dodge": hero.request(&"dodge", 1)
			&"switch": hero.select_hero(Roster.heroes[index])
		assert(not arena.dummy.hurtbox.controlled and hero.action != custom.ultimate)
	arena.select_hero(index)

func check_cutin(knight: int) -> void:
	var custom := Roster.heroes[knight].duplicate(true) as Roster.Hero
	var config := Cutin.Data.new()
	config.portrait = custom.portrait
	config.position = Vector2(160, 80)
	config.animation = Cutin.Data.Style.FADE
	config.duration = 0.4
	config.pause_combat = false
	var skill := custom.skills[custom.skill_one]
	skill.cutin = config
	assert(custom.valid())
	var hero := arena.hero
	hero.select_hero(custom)
	hero.position.x = arena.dummy.position.x - 200
	hero.request(custom.skill_one, 1)
	var overlay := hero.intro
	overlay._physics_process(0.2)
	advance(2)
	assert(not paused and hero.elapsed > 0 and overlay.title.text == skill.title)
	assert(overlay.portrait.texture == custom.portrait and overlay.banner.position == config.position)
	assert(overlay.portrait.position == config.portrait_center)
	hero.request(&"dodge", 1)
	assert(not overlay.is_inside_tree())
	config.pause_combat = true
	hero.select_hero(custom)
	hero.request(&"attack", 1)
	advance(10)
	hero.request(custom.skill_one, 1)
	advance(6)
	assert(paused and hero.elapsed == 0 and hero.cooldowns[custom.skill_one] == skill.cooldown)
	hero.select_hero(custom)
	assert(not paused)
	config.enabled = false
	hero.request(custom.skill_one, 1)
	assert(not paused and not is_instance_valid(hero.intro))
	arena.select_hero(knight)

func check_guard_direction(index: int) -> void:
	var hero := arena.hero
	for facing in [-1, 1]:
		for delay in [0, 20]:
			arena.select_hero(index)
			hero.position.x = arena.dummy.position.x + facing * 60
			hero.settings = {"window": 0.3, "immunity": 0.8, "auto": true}
			hero.request(&"guard", facing)
			advance(delay)
			hero.take_hit(100, 0, arena.dummy)
			assert(hero.hp == hero.data.max_hp - 100 and hero.action == &"hurt")
			assert(hero.guard == hero.data.guard_max and hero.immune == 0 and not hero.countering)
		arena.select_hero(index)
		hero.position.x = arena.dummy.position.x - facing * 60
		hero.settings.window = 0.3
		hero.request(&"guard", facing)
		advance(20)
		hero.take_hit(100, 0, arena.dummy)
		assert(hero.guarding and hero.guard < hero.data.guard_max)
		assert(hero.hp == hero.data.max_hp - roundi(100 * (1 - hero.data.reduction)))

func check_guard_animation(index: int) -> void:
	arena.select_hero(index)
	var hero := arena.hero
	hero.position.x = arena.dummy.position.x + 60
	hero.settings = {"window": 0.3, "immunity": 0.8, "auto": false}
	hero.request(&"guard", -1)
	assert(hero.motion == &"guard_start" and hero.guarding)
	advance(90)
	assert(hero.motion == &"guard")
	hero.take_hit(100, 0, arena.dummy)
	assert(hero.motion == &"guard_hit" and hero.guarding)
	advance(16)
	assert(hero.motion == &"guard")
	hero.release_guard()
	assert(hero.motion == &"idle")

	arena.select_hero(index)
	hero.position.x = arena.dummy.position.x - 60
	hero.settings = {"window": 0.3, "immunity": 0.8, "auto": false}
	hero.request(&"guard", 1)
	hero.take_hit(100, 0, arena.dummy)
	advance(2)
	assert(hero.hitstop and not hero.guarding and hero.motion == &"parry" and hero.visual.clock == 0)
	hero.request(&"attack", 1)
	advance(5)
	assert(hero.countering and hero.motion != &"parry")

func check_guard_fallback(index: int) -> void:
	arena.select_hero(index)
	var hero := arena.hero
	var custom := hero.data.duplicate(true) as Roster.Hero
	for key in [&"guard_start", &"guard_hit", &"parry"]:
		custom.animations.erase(key)
	assert(custom.valid())
	hero.select_hero(custom)
	hero.request(&"guard", 1)
	assert(hero.motion == &"guard")
	advance(60)
	hero.take_hit(100)
	assert(hero.motion == &"guard" and hero.guard < custom.guard_max)
	custom.animations.erase(&"guard")
	assert(custom.valid())
	hero.select_hero(custom)
	hero.settings.auto = false
	hero.request(&"guard", 1)
	assert(hero.guarding and hero.motion == &"idle")
	hero.take_hit(100)
	assert(hero.immune > 0 and hero.motion == &"idle")

func check_held_guard(index: int) -> void:
	arena.select_hero(index)
	var hero := arena.hero
	hero.position.x = 200
	var key := InputEventKey.new()
	key.physical_keycode = KEY_L
	key.pressed = true
	root.push_input(key)
	assert(hero.guarding and hero.parry_left > 0)
	hero.tick(0.01, -1)
	assert(hero.facing == -1 and hero.position.x == 200 and hero.guard_fx.scale.x == -1)
	hero.request(&"dodge", 1)
	advance(45)
	assert(hero.guarding and hero.parry_left == 0)
	hero.take_hit(1000)
	assert(hero.motion == &"hurt")
	advance(25)
	assert(hero.guard_broken and not hero.guarding)
	advance(60)
	assert(hero.guarding and not hero.guard_broken and hero.parry_left == 0)
	key.pressed = false
	root.push_input(key)
	advance(2)
	assert(not hero.guarding)

func check_parry_feedback(index: int) -> void:
	arena.select_hero(index)
	var hero := arena.hero
	hero.position.x = arena.dummy.position.x + 70
	hero.settings = {"window": 0.3, "immunity": 0.8, "auto": false}
	hero.request(&"guard", -1)
	hero.take_hit(100, 0, arena.dummy)
	assert(hero.facing == -1 and arena.hud.counter_prompt.visible)
	advance(18)
	assert(arena.combat_speed() < 0.3 and hero.counter_left > 1)
	advance(25)
	assert(arena.combat_speed() == 1 and not arena.sparks.visible)
	advance(6)
	assert(hero.motion == &"idle" and hero.counter_left > 0)
	advance(74)
	assert(not arena.hud.counter_prompt.visible)
	hero.request(&"attack", -1)
	assert(not hero.countering and hero.combo == 0)
	arena.select_hero(index)
	hero.position.x = arena.dummy.position.x - 70
	hero.settings.auto = true
	hero.request(&"guard", 1)
	hero.take_hit(100, 0, arena.dummy)
	assert(hero.countering and not arena.hud.counter_prompt.visible)
	assert(hero.motion != &"parry")
	advance(60)
	assert(arena.total == hero.data.power * hero.data.counter_ratio and arena.total >= 400)
	arena.select_hero(index)
	hero.position.x = arena.dummy.position.x - 70
	hero.settings.auto = false
	hero.request(&"guard", 1)
	hero.take_hit(100, 0, arena.dummy)
	arena.select_hero(index)
	assert(arena.combat_speed() == 1 and not arena.sparks.visible and not arena.hud.counter_prompt.visible)

func check_defense(index: int) -> void:
	arena.select_hero(index)
	var hero := arena.hero
	hero.position.x = 160
	var auto_counter := hero.data.auto_counter
	hero.settings = {"window": 0.3, "immunity": 0.8, "auto": auto_counter}
	arena.hud.guard_button.button_down.emit()
	advance(17)
	hero.take_hit(100)
	assert(hero.hp == hero.data.max_hp and hero.rage == 15 and hero.immune == 0.8)
	assert(hero.countering == auto_counter)
	if not auto_counter:
		hero.request(&"attack", 1)
		assert(hero.pending == &"attack")
	advance(6)
	assert(hero.countering and hero.action == hero.data.combo.back())
	hero.take_hit(100)
	assert(hero.rage == 15 and hero.countering)
	advance(46)
	hero.take_hit(100)
	assert(hero.hp == hero.data.max_hp)
	advance(1)
	assert(hero.guarding and hero.parry_left == 0)
	arena.hud.guard_button.button_up.emit()
	hero.take_hit(100)
	assert(hero.hp == hero.data.max_hp - 100 and hero.action == &"hurt")
	arena.select_hero(index)
	hero.settings.window = 0.3
	hero.request(&"guard", 0)
	advance(18)
	hero.take_hit(100)
	assert(hero.hp == hero.data.max_hp - roundi(100 * (1 - hero.data.reduction)))
	assert(hero.guard < hero.data.guard_max and hero.immune == 0)
	arena.hud.guard_button.button_up.emit()
	hero.request(&"guard", 0)
	assert(hero.guarding and hero.parry_left == 0)
	hero.take_hit(1000)
	assert(hero.guard == 0 and not hero.guarding and hero.action == &"hurt")

func check_cancel(index: int) -> void:
	arena.select_hero(index)
	var hero := arena.hero
	hero.position.x = 100
	hero.request(&"attack", 1)
	advance(6)
	hero.request(hero.data.skill_one, 1)
	assert(hero.action == &"attack1")
	advance(7)
	assert(hero.action == hero.data.skill_one)
	for frame in 60:
		if hero.can_cancel():
			break
		advance(1)
	assert(hero.can_cancel() and hero.action != &"")
	hero.request(&"jump", 0)
	advance(1)
	assert(hero.height > 0 and hero.action == &"")

func move_key(code: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	arena._move_event(event)

func check_walk_run() -> void:
	var hero := arena.hero
	hero.position.x = 200
	move_key(KEY_RIGHT, true)
	advance(3)
	move_key(KEY_RIGHT, true, true)
	assert(hero.speed_x == hero.data.speed)
	move_key(KEY_SHIFT, true)
	advance(3)
	assert(hero.speed_x == hero.data.speed * hero.data.walk_ratio)
	move_key(KEY_RIGHT, false)
	move_key(KEY_A, true)
	advance(3)
	assert(hero.speed_x == -hero.data.speed * hero.data.walk_ratio)
	paused = true
	move_key(KEY_SHIFT, false)
	paused = false
	advance(3)
	assert(hero.speed_x == -hero.data.speed)
	move_key(KEY_A, false)
	arena.hud.right.button_down.emit()
	advance(4)
	assert(hero.speed_x == hero.data.speed)
	arena.hud.right.button_up.emit()
	advance(2)
	assert(hero.speed_x == 0)

func check_movement() -> void:
	var hero := arena.hero
	var dt := 1.0 / 60
	hero.position.x = 100
	for i in 3:
		hero.tick(dt, 1, true)
	assert(hero.speed_x == 180)
	advance(2)
	assert(hero.speed_x == 0)
	hero.request(&"jump", 0)
	advance(30)
	assert(hero.height > 40 and hero.lift_speed < -145)
	var altitude := hero.height
	hero.request(&"attack", 1)
	advance(6)
	assert(hero.height < altitude and altitude - hero.height < 15)
	hero.request(&"attack", 0)
	advance(20)
	assert(hero.combo == 1)
	hero.request(&"dodge", -1)
	assert(hero.action == &"dodge" and not hero.queued)
	hero.take_hit(100)
	assert(hero.hp == 1000)
	advance(65)
	assert(hero.height == 0 and hero.action == &"")
	hero.position.x = 100
	hero.request(&"attack", 1)
	for step in [13, 13, 34]:
		var start := hero.position.x
		var current := hero.action
		if hero.combo < 2:
			hero.request(&"attack", 0)
		for i in 32:
			advance(1)
			if hero.action != current:
				break
		assert(is_equal_approx(hero.position.x - start, step))
	hero.position.x = arena.dummy.position.x - 55
	var hp := arena.dummy.hp
	var x := arena.dummy.position.x
	hero.request(&"attack", 1)
	var strike := hero.skills[hero.action]
	advance(ceili(strike.duration * strike.contact * 60))
	var contact := hero.elapsed
	assert(arena.dummy.hp == hp - 100 and arena.camera.offset != Vector2.ZERO)
	advance(2)
	assert(hero.elapsed == contact and arena.camera.offset == Vector2.ZERO)
	advance(1)
	assert(hero.elapsed > contact and arena.dummy.position.x > x)
	hero.request(&"dodge", -1)
	assert(hero.action == &"dodge")
	advance(70)
