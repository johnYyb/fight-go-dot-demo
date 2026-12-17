extends SceneTree

const StageScene = preload("res://stage.tscn")
const StageData = preload("res://stage_data.gd")
const Wave = preload("res://wave_data.gd")
const Spawn = preload("res://spawn_data.gd")
const EnemyData = preload("res://enemy_data.gd")
const Attack = preload("res://enemy_attack.gd")
const Enemy = preload("res://enemy.gd")
const Hurtbox = preload("res://hurtbox.gd")
const Roster = preload("res://roster.gd")
var stage
var arena
var hero

func _initialize() -> void:
	call_deferred("run")

func advance(frames: int) -> void:
	for i in frames:
		stage.tick(1.0 / 60)
		arena._physics_process(1.0 / 60)

func press_key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	root.push_input(key)
	key.pressed = false
	root.push_input(key)

func boot(config: StageData = null, hero_id := "knight") -> void:
	stage = StageScene.instantiate()
	if config:
		stage.stage = config
	stage.selected = Roster.load_all().find_custom(func(item): return item.id == hero_id)
	root.add_child(stage)
	stage.set_physics_process(false)
	arena = stage.arena
	arena.set_physics_process(false)
	hero = arena.hero
	hero.settings = {"window": 0.3, "immunity": 0.8, "auto": false}

func shutdown() -> void:
	root.remove_child(stage)
	stage.free()
	for enemy in group_nodes(Enemy.GROUP):
		enemy.free()

func group_nodes(group: StringName) -> Array[Node]:
	return root.get_tree().get_nodes_in_group(group)

func foe(id := "grunt") -> EnemyData:
	return load("res://enemies/%s.tres" % id) as EnemyData

func add_enemy(config: EnemyData, x: float) -> Enemy:
	var enemy := Enemy.make(config)
	enemy.position = Vector2(x, hero.position.y)
	enemy.bounds = Vector2(44, 2356)
	enemy.rng.seed = 7
	arena.add_child(enemy)
	arena.actors.append(enemy)
	enemy.state = &"idle"
	return enemy

func custom_stage(triggers: Array, length := 2400.0) -> StageData:
	var config := StageData.new()
	config.id = "test"
	config.title = "测试关"
	config.backdrop = load("res://assets/maps/courtyard.png")
	config.length = length
	for x in triggers:
		var wave := Wave.new()
		wave.trigger_x = x
		var spawn := Spawn.new()
		spawn.enemy = foe()
		wave.spawns.append(spawn)
		config.waves.append(wave)
	return config

func run() -> void:
	check_resources()
	check_enemy_combat()
	check_parry_and_unblockable()
	check_combo_parry()
	check_armor_and_slots()
	check_launch()
	await check_camera_and_waves()
	await check_full_run()
	await check_defeat_and_retry()
	print("Stage checks passed")
	quit()

func check_launch() -> void:
	boot()
	assert(not arena.debug_panel)
	var effect := HitEffectData.new()
	effect.knockup = 360
	var grunt := add_enemy(foe(), 400)
	var boss := add_enemy(foe("warlord"), 520)
	assert(grunt.take_hit(1, 0, hero, effect) and boss.take_hit(1, 0, hero, effect))
	advance(10)
	assert(grunt.state == &"airborne" and grunt.hurtbox.position.y < -20)
	assert(boss.hp == boss.data.max_hp - 1 and boss.hurtbox.position.y == 0)
	advance(35)
	assert(grunt.state == &"down" and not grunt.take_hit(1))
	advance(22)
	assert(grunt.state == &"rising" and not grunt.take_hit(1))
	advance(16)
	assert(grunt.is_alive() and grunt.take_hit(1))
	shutdown()

func check_resources() -> void:
	var castle := load("res://stages/castle_gate.tres") as StageData
	assert(castle and castle.valid() and castle.waves.size() == 4)
	for id in ["grunt", "brute", "warlord"]:
		assert(foe(id).valid())
	var warlord := foe("warlord")
	assert(warlord.show_name and warlord.armor and warlord.attacks.any(func(a): return a.hit_count == 3 and not a.unblockable))
	assert(warlord.attacks.any(func(a): return a.unblockable))
	var late := custom_stage([700, 600])
	assert(not late.valid())
	var beyond := custom_stage([2200])
	assert(not beyond.valid())
	assert(custom_stage([700, 1200]).valid())
	var empty := EnemyData.new()
	assert(not empty.valid())
	var unblocked := StageData.new()
	assert(not unblocked.valid())

func check_enemy_combat() -> void:
	boot()
	assert(not arena.dummy or not is_instance_valid(arena.dummy) or not arena.dummy.is_inside_tree())
	assert(not arena.hud.counter.visible and not arena.hud.selector.visible)
	hero.position.x = 300
	var enemy := add_enemy(foe(), 346)
	for frame in 200:
		advance(1)
		if hero.hp < hero.data.max_hp:
			break
	assert(hero.hp == hero.data.max_hp - 60 and hero.grace > 0 and hero.action == &"hurt")
	assert(enemy.state in [&"strike", &"recover"])
	assert(hero.position.x < 300)
	var wounded: int = hero.hp
	enemy.attack = enemy.data.attacks[0]
	enemy._strike()
	assert(hero.hp == wounded)
	assert(enemy.facing == -1)
	var hits := [0]
	enemy.defeated.connect(func(_who): hits[0] += 1)
	advance(25)
	assert(hero.action == &"" and hero.grace > 0)
	enemy.state = &"idle"
	enemy.cooldown = 5
	enemy.position.x = hero.position.x + 40
	enemy.state_time = 0
	var health := enemy.hp
	hero.facing = 1
	hero.request(&"attack", 1)
	advance(9)
	assert(enemy.hp == health - 100 and enemy.state == &"hurt")
	var wounded_hurtbox := Hurtbox.opponents(root.get_tree(), 0)
	assert(wounded_hurtbox.size() == 1 and wounded_hurtbox[0].receiver == enemy)
	assert(enemy.take_hit(5000, 0, hero))
	assert(enemy.state == &"dead" and hits[0] == 1 and Hurtbox.opponents(root.get_tree(), 0).is_empty())
	assert(not enemy.take_hit(10, 0, hero))
	advance(60)
	assert(not is_instance_valid(enemy) or enemy.is_queued_for_deletion())
	assert(arena.total >= 100)
	hero.hp = hero.data.max_hp
	hero.grace = 0
	var jumper := add_enemy(foe(), hero.position.x + 40)
	jumper.attack = jumper.data.attacks[0]
	hero.hurtbox.position.y = -140
	jumper._strike()
	assert(hero.hp == hero.data.max_hp)
	hero.hurtbox.position.y = 0
	jumper.state = &"windup"
	jumper._strike()
	assert(hero.hp == hero.data.max_hp - 60 and hero.position.x < jumper.position.x)
	shutdown()

func check_parry_and_unblockable() -> void:
	boot()
	hero.position.x = 300
	var enemy := add_enemy(foe(), 340)
	enemy.cooldown = 0
	for frame in 90:
		advance(1)
		if enemy.state == &"windup":
			break
	assert(enemy.state == &"windup")
	advance(18)
	hero.request(&"guard", 0)
	assert(hero.guarding and hero.parry_left > 0)
	advance(20)
	assert(hero.hp == hero.data.max_hp and hero.immune > 0 and enemy.state == &"hurt")
	assert(enemy.attack == null and not enemy.unblockable and hero.counter_left > 0)
	assert(arena.sparks.visible and arena.combat_speed() < 0.3)
	var before := enemy.state_time
	advance(12)
	assert(enemy.state_time - before < 0.06 and arena.hud.counter_prompt.visible)
	hero.request(&"attack", -1)
	assert(hero.countering and hero.facing == 1 and arena.combat_speed() == 1)
	advance(16)
	assert(not enemy.is_alive() and arena.total == hero.data.power * hero.data.counter_ratio)
	assert(not arena.hud.counter_prompt.visible and hero.counter_left == 0)
	shutdown()

	boot()
	hero.position.x = 300
	var slam := foe("warlord").duplicate(true) as EnemyData
	slam.attacks.assign([slam.attacks[1]])
	slam.max_hp = 100000
	var boss := add_enemy(slam, 360)
	boss.cooldown = 0
	for frame in 120:
		advance(1)
		if boss.state == &"windup":
			break
	assert(boss.state == &"windup" and boss.unblockable)
	advance(30)
	hero.request(&"guard", 0)
	advance(60)
	assert(hero.hp == hero.data.max_hp - 160 and hero.immune == 0)
	var counts := {}
	boss.rng.seed = 11
	var warlord := foe("warlord")
	boss.data = warlord
	for i in 300:
		var pick := boss._choose()
		counts[pick.title] = counts.get(pick.title, 0) + 1
	assert(counts["斩击"] > counts["震地"] and counts["震地"] > 40)
	hero.hp = hero.data.max_hp
	hero.grace = 0
	hero.request(&"dodge", 1)
	boss.attack = slam.attacks[0]
	boss.position.x = hero.position.x + 40
	boss._strike()
	assert(hero.hp == hero.data.max_hp)
	shutdown()

func start_combo() -> Enemy:
	boot()
	hero.position.x = 300
	var config := foe("warlord").duplicate(true) as EnemyData
	config.attacks.assign(config.attacks.filter(func(a): return a.hit_count == 3))
	var boss := add_enemy(config, 350)
	for frame in 100:
		advance(1)
		if boss.state == &"windup" and boss.state_time >= boss.attack.windup - 0.1:
			break
	assert(boss.state == &"windup")
	return boss

func check_combo_parry() -> void:
	var boss := start_combo()
	var parries := []
	hero.parried.connect(func():
		assert(hero.motion == &"parry" and hero.visual.clock == 0)
		parries.append(boss.hit_index)
	)
	hero.request(&"guard", 1)
	advance(10)
	assert(parries == [1] and hero.chain_hits == 1 and arena.hud.counter_prompt.visible)
	hero.take_hit(100, 0, add_enemy(foe(), 520))
	assert(parries == [1] and hero.hp == hero.data.max_hp)
	advance(90)
	assert(parries == [1, 2, 3] and boss.state == &"hurt" and not boss.attack)
	assert(hero.hp == hero.data.max_hp and hero.guard == hero.data.guard_max)
	assert(hero.rage == 3 * hero.data.parry_rage and hero.counter_left > 0 and hero.chain_hits == 0)
	hero.request(&"attack", 1)
	advance(30)
	assert(arena.total == hero.data.power * hero.data.counter_ratio)
	shutdown()

	boss = start_combo()
	hero.request(&"guard", 1)
	advance(8)
	assert(hero.hitstop and hero.chain_hits == 1)
	hero.request(&"attack", 1)
	advance(30)
	assert(boss.state == &"hurt" and boss.hit_index == 1 and arena.total == hero.data.power * hero.data.counter_ratio)
	shutdown()

	boss = start_combo()
	hero.settings.immunity = 0.1
	hero.request(&"guard", 1)
	advance(50)
	assert(hero.chain_hits == 2 and boss.hit_index == 2)
	hero.request(&"attack", 1)
	advance(25)
	assert(boss.state == &"hurt" and boss.hit_index == 2 and arena.total == hero.data.power * hero.data.counter_ratio)
	shutdown()

	boss = start_combo()
	hero.request(&"guard", 1)
	advance(250)
	assert(boss.cast_id >= 2 and hero.guarding and hero.guard < hero.data.guard_max)
	assert(hero.rage == 3 * hero.data.parry_rage and hero.chain_hits == 0)
	shutdown()

	boss = start_combo()
	var released_hits := []
	hero.parried.connect(func(): released_hits.append(boss.hit_index))
	hero.request(&"guard", 1)
	advance(10)
	hero.release_guard()
	advance(80)
	assert(released_hits == [1] and hero.hp < hero.data.max_hp and boss.hit_index == 3)
	shutdown()

	boss = start_combo()
	hero.request(&"guard", 1)
	hero.tick(hero.settings.window, 0)
	var damage := roundi(boss.attack.damage * (1 - hero.data.reduction))
	advance(80)
	assert(hero.guarding and hero.rage == 0 and hero.hp == hero.data.max_hp - 3 * damage)
	shutdown()

func check_armor_and_slots() -> void:
	boot()
	hero.position.x = 300
	var brute := add_enemy(foe("brute"), 500)
	brute.attack = brute.data.attacks[0]
	brute.state = &"windup"
	brute.state_time = 0.2
	var before := brute.hp
	assert(brute.take_hit(50, 30, hero))
	assert(brute.hp == before - 50 and brute.state == &"windup" and brute.knockback == 0)
	assert(brute.recoil == 0 and brute.damage_trail == before)
	brute.stagger(0.8)
	assert(brute.state == &"hurt" and brute.attack == null)
	brute.state = &"idle"
	assert(brute.take_hit(50, 30, hero) and brute.state == &"hurt" and brute.knockback == 30)
	assert(brute.recoil > 0)
	brute.tick(0.2)
	assert(brute.recoil == 0 and brute.damage_trail < before)
	assert(brute.take_hit(10, -10, hero) and brute.recoil < 0)
	brute.air.height = 56
	assert(brute.take_hit(brute.hp, -20, hero))
	brute.tick(0.3)
	assert(not brute.is_alive() and brute.air.height == 56 and not brute.is_queued_for_deletion())
	brute.free()
	arena.actors.clear()
	shutdown()

	boot()
	hero.position.x = 300
	hero.data = hero.data
	var first := add_enemy(foe(), 340)
	var second := add_enemy(foe(), 352)
	first.max_attackers = 1
	second.max_attackers = 1
	hero.hp = 100000
	var peak := 0
	var attacked := {}
	for frame in 400:
		advance(1)
		hero.grace = 0
		var count := 0
		for item: Enemy in [first, second]:
			if item.state in [&"windup", &"strike"]:
				count += 1
				attacked[item.get_instance_id()] = true
		peak = maxi(peak, count)
	assert(peak == 1 and attacked.size() == 2)
	shutdown()

func check_camera_and_waves() -> void:
	boot(custom_stage([1500, 1900]))
	assert(is_equal_approx(stage.cam_x, 320) and hero.bounds.x == 44 and hero.bounds.y == 2356)
	hero.position.x = 900
	advance(1)
	assert(stage.cam_x == 900 and arena.camera.position.x == 900 and hero.bounds.x == 624)
	hero.position.x = 600
	advance(1)
	assert(stage.cam_x == 900 and not stage.locked)
	hero.position.x = 2300
	advance(1)
	assert(stage.active and stage.locked and stage.cam_x == 2080 and stage.lock_x == 2080)
	shutdown()

	boot(custom_stage([800]))
	hero.position.x = 840
	advance(1)
	assert(stage.active and stage.locked and stage.lock_x == 840)
	assert(hero.bounds == Vector2(840 - 276, 840 + 276))
	assert(stage.wave_index == 1 and stage.queue.is_empty() and stage.alive_enemies() == 1)
	var enemy: Enemy = group_nodes(Enemy.GROUP)[0]
	assert(enemy.position.x == 840 + 280 and enemy.facing == -1 and enemy.bounds.x == 840 - 296)
	for frame in 40:
		advance(1)
	assert(stage.active and enemy.is_alive())
	hero.position.x = 840 + 276
	hero.request(&"dodge", 1)
	advance(20)
	assert(hero.position.x <= 840 + 276)
	enemy.take_hit(9999, 0, hero)
	advance(1)
	assert(not stage.active and not stage.locked and stage.go_label.visible == false and stage.state == &"clearing")
	advance(80)
	assert(stage.state == &"won" and is_instance_valid(stage.overlay))
	var returned := [false]
	stage.back_requested.connect(func(): returned[0] = true)
	assert(stage.result_buttons[0].has_focus())
	press_key(KEY_RIGHT)
	assert(stage.result_buttons[1].has_focus())
	press_key(KEY_LEFT)
	assert(stage.result_buttons[0].has_focus())
	press_key(KEY_DOWN)
	press_key(KEY_ENTER)
	assert(returned[0])
	await process_frame
	shutdown()

func check_full_run() -> void:
	boot()
	var castle: StageData = stage.stage
	var peak_cam: float = stage.cam_x
	var seen_boss := false
	for index in castle.waves.size():
		var wave: Wave = castle.waves[index]
		hero.position.x = wave.trigger_x + 4
		hero.hp = hero.data.max_hp
		hero.grace = 0
		advance(1)
		assert(stage.active == wave and stage.locked)
		assert(stage.cam_x >= peak_cam)
		peak_cam = stage.cam_x
		if not wave.banner.is_empty():
			assert(stage.banner_label.visible and stage.banner_label.text == wave.banner)
		var guard := 0
		while stage.active and guard < 3000:
			guard += 1
			for enemy: Enemy in group_nodes(Enemy.GROUP):
				seen_boss = seen_boss or enemy.data.show_name
				assert(enemy.position.x >= stage.lock_x - 320 and enemy.position.x <= stage.lock_x + 320)
				if enemy.state != &"spawn":
					enemy.take_hit(99999, 0, hero)
			advance(6)
		assert(not stage.active and guard < 3000)
		assert(stage.go_label.visible == (index < castle.waves.size() - 1))
		assert(hero.bounds.y == castle.length - 44 or stage.state == &"clearing")
	assert(seen_boss and stage.state == &"clearing")
	advance(80)
	assert(stage.state == &"won" and arena.process_mode == Node.PROCESS_MODE_DISABLED)
	assert(stage.overlay.get_child_count() >= 4)
	var returned := [false]
	stage.back_requested.connect(func(): returned[0] = true)
	press_key(KEY_ESCAPE)
	assert(returned[0])
	shutdown()

func check_defeat_and_retry() -> void:
	boot()
	hero.position.x = 524
	advance(1)
	assert(stage.active)
	hero.take_hit(99999)
	advance(100)
	assert(stage.state == &"lost" and is_instance_valid(stage.overlay))
	assert(stage.wave_index == 1)
	press_key(KEY_R)
	await process_frame
	arena = stage.arena
	arena.set_physics_process(false)
	hero = arena.hero
	assert(stage.state == &"playing" and stage.wave_index == 0 and not stage.locked and stage.active == null)
	assert(hero.hp == hero.data.max_hp and hero.position.x == stage.stage.spawn_x and stage.alive_enemies() == 0)
	assert(arena.process_mode == Node.PROCESS_MODE_INHERIT and not is_instance_valid(stage.overlay) or stage.overlay.is_queued_for_deletion())
	hero.position.x = 524
	advance(1)
	assert(stage.active and stage.wave_index == 1)
	shutdown()
