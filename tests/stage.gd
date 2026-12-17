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
	check_enemy_footwork()
	check_group_spacing()
	check_rejected_hit_fx()
	check_interrupted_recovery()
	check_parry_and_unblockable()
	check_combo_parry()
	check_armor_and_slots()
	check_slot_after_parry()
	check_interrupt_tiers()
	check_boss_phase()
	check_ultimate_lock()
	check_delayed_ultimate()
	check_skill_edges()
	check_projectile_order()
	check_last_enemy_trade()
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
		var config := foe(id)
		assert(config.sprite_sheet and config.valid())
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
	var invalid := foe().duplicate(true) as EnemyData
	invalid.sprite_sheet = ImageTexture.create_from_image(Image.create(128, 128, false, Image.FORMAT_RGBA8))
	assert(not invalid.valid())
	invalid.sprite_sheet = null
	assert(invalid.valid())
	invalid.backoff_ratio = invalid.approach_ratio + 0.1
	assert(not invalid.valid())
	invalid.backoff_ratio = 0
	invalid.attacks[0].retreat_distance = -1
	assert(not invalid.valid())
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

func check_enemy_footwork() -> void:
	boot()
	hero.position.x = 300
	hero.debug_invincible = true
	for side in [-1, 1]:
		var guard := add_enemy(foe(), 300 + side * 40)
		guard.tick(0.16)
		guard.tick(0.01)
		assert(guard.state == &"windup" and guard.facing == -side)
		guard.tick(0.44)
		assert(guard.hit_index == 0)
		guard.tick(0.011)
		assert(guard.hit_index == 1)
		guard.tick(Enemy.STRIKE_FLASH)
		guard.tick(0.2)
		assert(guard.state == &"recover" and absf(guard.position.x - 300) > 40)
		if side == -1:
			var interrupted := guard.position.x
			assert(guard.take_hit(1))
			guard.tick(0.3)
			assert(guard.position.x == interrupted)
		else:
			guard.tick(0.3)
			assert(guard.state == &"idle" and is_equal_approx(guard.position.x, 370))
	var brute := add_enemy(foe("brute"), 350)
	brute.tick(0.16)
	brute.tick(0.1)
	assert(brute.state == &"approach" and brute.position.x < 350)
	brute.tick(0.1)
	brute.tick(0.01)
	assert(brute.state == &"windup")
	var planted := brute.position.x
	brute.tick(brute.attack.windup)
	brute.tick(Enemy.STRIKE_FLASH)
	brute.tick(1.0)
	assert(brute.state == &"recover" and brute.position.x == planted)
	assert(brute.take_hit(1) and brute.state == &"hurt")
	shutdown()

func check_group_spacing() -> void:
	for side in [-1, 1]:
		boot()
		hero.position.x = 300
		hero.debug_invincible = true
		var group: Array[Enemy] = []
		for i in 3:
			group.append(add_enemy(foe(), 300 + side * (80 + i * 30)))
		for tick in 360:
			advance(1)
			for i in group.size():
				if group[i].is_attacking():
					for j in i:
						if group[j].is_attacking():
							assert(absf(group[i].position.x - group[j].position.x) >= 18)
		for unit in group:
			assert(unit.cast_id > 0)
		shutdown()
	boot()
	hero.position.x = 300
	var left := add_enemy(foe(), 260)
	var right := add_enemy(foe(), 340)
	advance(13)
	assert(left.is_attacking() and right.is_attacking())
	shutdown()

func check_rejected_hit_fx() -> void:
	boot(null, "sword")
	hero.position.x = 260
	var enemy := add_enemy(foe(), 320)
	enemy.state = &"spawn"
	hero.request(&"attack", 1)
	hero.tick(0.1, 0)
	assert(arena.total == 0 and hero.effects.sparks_created == 0)
	hero.tick(0.2, 0)
	enemy.state = &"idle"
	hero.request(&"attack", 1)
	hero.tick(0.1, 0)
	assert(arena.total > 0 and hero.effects.sparks_created == 1)
	shutdown()

func check_interrupted_recovery() -> void:
	boot()
	hero.position.x = 300
	var enemy := add_enemy(foe(), 330)
	enemy.facing = 1
	enemy.attack = enemy.data.attacks[0]
	enemy._strike()
	enemy.tick(Enemy.STRIKE_FLASH)
	assert(enemy.state == &"recover")
	assert(enemy.take_hit(10) and enemy.state == &"hurt")
	for i in 70:
		enemy.tick(1.0 / 60)
		assert(enemy.state != &"windup")
	for i in 4:
		enemy.tick(1.0 / 60)
	assert(enemy.state == &"windup")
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
	assert(boss.take_hit(1600) and boss.phase_two and boss.state == &"windup")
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
	hero.request(hero.data.ultimate, -1)
	assert(hero.pending == &"attack")
	hero.request(&"dodge", -1)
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
	assert(brute.state == &"windup" and brute.attack.heavy)
	assert(brute.take_hit(50, 30, hero, null, Hurtbox.Tier.HEAVY))
	assert(brute.state == &"windup" and brute.knockback == 0)
	assert(brute.take_hit(50, 30, hero, null, Hurtbox.Tier.ULTIMATE))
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
	assert(stage.alive_enemies() == 0)
	advance(1)
	assert(arena.actors.is_empty())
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

func check_slot_after_parry() -> void:
	boot()
	hero.position.x = 300
	var waiting := add_enemy(foe(), 340)
	waiting.max_attackers = 1
	waiting.state = &"approach"
	waiting.next_attack = waiting.data.attacks[0]
	var striker := add_enemy(foe(), 330)
	striker.state = &"windup"
	striker.attack = striker.data.attacks[0]
	striker.state_time = striker.attack.windup
	hero.request(&"guard", 1)
	advance(1)
	assert(striker.state == &"hurt" and hero.immune > 0)
	assert(waiting.state == &"windup" and waiting.cast_id == 1)
	shutdown()

func check_interrupt_tiers() -> void:
	boot()
	hero.position.x = 300
	var grunt := add_enemy(foe(), 350)
	grunt.attack = grunt.data.attacks[0]
	grunt.state = &"windup"
	var launch := HitEffectData.new()
	launch.knockup = 400
	assert(grunt.take_hit(20, 30, hero, launch))
	assert(grunt.hp == grunt.data.max_hp - 20 and grunt.state == &"windup")
	assert(grunt.air.phase == &"" and grunt.knockback == 0)
	hero.request(hero.data.skill_one, 1)
	advance(12)
	assert(grunt.state == &"hurt" and grunt.attack == null)
	shutdown()

	boot()
	hero.position.x = 300
	var boss := add_enemy(foe("warlord"), 360)
	boss.attack = boss.data.attacks[0]
	boss.state = &"windup"
	hero.request(&"attack", 1)
	hero.request(&"attack", 0)
	advance(18)
	assert(boss.hp == boss.data.max_hp - 220 and boss.state == &"windup")
	hero.request(&"attack", 0)
	advance(16)
	assert(boss.hp == boss.data.max_hp - 380 and boss.state == &"hurt" and boss.attack == null)
	shutdown()

	boss = start_combo()
	boss.attack = boss.attack.duplicate() as Attack
	boss.attack.heavy = true
	hero.request(&"guard", 1)
	advance(8)
	assert(hero.immune > 0 and hero.counter_left > 0 and hero.rage == hero.data.parry_rage)
	hero.request(&"attack", 1)
	advance(23)
	assert(boss.attack != null and boss.hit_index == 1 and boss.hp < boss.data.max_hp)
	advance(70)
	assert(boss.hit_index == 3)
	shutdown()

func check_boss_phase() -> void:
	var config := custom_stage([480])
	config.waves[0].spawns[0].enemy = foe("warlord")
	boot(config)
	hero.position.x = 480
	advance(1)
	var boss: Enemy = arena.actors[0]
	var normal := add_enemy(boss.data, 580)
	var changes := []
	boss.phase_two_started.connect(func(unit): changes.append(unit.hp))
	boss.attack = boss.data.attacks[2]
	boss.state = &"windup"
	boss.state_time = 0.2
	assert(boss.take_hit(1599) and not boss.phase_two)
	assert(boss.take_hit(1) and boss.phase_two and changes == [1600])
	assert(stage.banner_label.visible and stage.banner_label.text.contains("第二阶段"))
	assert(boss.state == &"windup" and boss.state_time == 0.2 and boss.attack.damage == 55)
	assert(boss.take_hit(1) and changes.size() == 1)
	hero.counter_left = 0.2
	arena.hud.refresh(hero, 0)
	stage.tick(0.01)
	assert(arena.hud.counter_prompt.visible and not stage.banner_label.visible)
	hero.counter_left = 0
	arena.hud.refresh(hero, 0)
	stage.tick(0.01)
	assert(stage.banner_label.visible)
	var swings: Array[int] = []
	for i in 180:
		var previous := boss.hit_index
		boss.tick(1.0 / 60)
		if boss.hit_index > previous:
			swings.append(i + 1)
		if boss.state == &"idle":
			break
	assert(swings.size() == 3 and swings[0] in [30, 31])
	assert(swings[1] - swings[0] in [28, 29] and swings[2] - swings[1] in [28, 29])
	assert(is_equal_approx(boss.cooldown, 0.65))
	assert(not normal.phase_two and normal.data.cooldown == 1.0)
	var counts := [0, 0]
	for unit: Enemy in [normal, boss]:
		unit.rng.seed = 11
		for i in 1000:
			if unit._choose().hit_count == 3:
				counts[int(unit.phase_two)] += 1
	assert(counts[0] > 190 and counts[0] < 310 and counts[1] > 440 and counts[1] < 560)
	assert(normal.take_hit(normal.hp) and not normal.phase_two)
	shutdown()

func check_ultimate_lock() -> void:
	boot()
	hero.position.x = 300
	var boss := add_enemy(foe("warlord"), 354)
	boss.attack = boss.data.attacks[1]
	boss.state = &"windup"
	boss.unblockable = true
	boss.hp = 1770
	var other := add_enemy(foe("brute"), 258)
	var distant := add_enemy(foe(), 560)
	var start := boss.position
	hero.rage = 100
	hero.request(hero.data.ultimate, 1)
	advance(5)
	assert(boss.state == &"windup" and not boss.hurtbox.controlled)
	advance(12)
	assert(boss.state == &"controlled" and boss.attack == null and not boss.unblockable)
	assert(other.hurtbox.controlled and not distant.hurtbox.controlled)
	var distant_start := distant.position.x
	assert(other.take_hit(9999, 0, hero) and other.state == &"dead" and not other.hurtbox.controlled)
	assert(not boss.phase_two and boss.take_hit(10, 100, hero))
	assert(boss.hp == 1680 and not boss.phase_two)
	for i in 30:
		advance(1)
		if boss.phase_two:
			break
	assert(boss.hp == 1600 and boss.phase_two and boss.hurtbox.controlled and boss.state == &"controlled")
	advance(80)
	assert(distant.position.x < distant_start)
	assert(boss.position == start and boss.hurtbox.controlled and boss.hp < 1600)
	for i in 180:
		advance(1)
		if hero.action == &"":
			break
	assert(hero.action == &"" and not boss.hurtbox.controlled and boss.state == &"idle")
	assert(boss.hp == 1770 - 970 and boss.position == start)
	shutdown()

func check_delayed_ultimate() -> void:
	boot()
	var custom := hero.data.duplicate(true) as Roster.Hero
	var skill := custom.skills[custom.ultimate]
	var shot := SkillEvent.new()
	shot.kind = SkillEvent.Kind.PROJECTILE
	skill.timeline.assign([shot])
	skill.speed = 400
	skill.duration = 0.2
	skill.contact = 0.2
	assert(custom.valid())
	hero.select_hero(custom)
	hero.position.x = 300
	var boss := add_enemy(foe("warlord"), 480)
	boss.attack = boss.data.attacks[1]
	boss.state = &"windup"
	hero.rage = 100
	hero.request(custom.ultimate, 1)
	advance(15)
	assert(hero.action == &"" and hero.waves.size() == 1)
	hero.rage = 100
	hero.request(custom.ultimate, 1)
	for i in 12:
		advance(1)
		if boss.hp < boss.data.max_hp:
			break
	assert(hero.action == custom.ultimate and boss.state == &"hurt")
	assert(boss.hp < boss.data.max_hp and not boss.hurtbox.controlled)
	shutdown()

func check_skill_edges() -> void:
	for facing in [-1, 1]:
		boot()
		hero.position.x = 310
		var boss := add_enemy(foe("warlord"), 310 + facing * 88)
		var grunt := add_enemy(foe(), 310 - facing * 88)
		hero.rage = 100
		hero.request(hero.data.ultimate, facing)
		hero.tick(0.13, 0)
		assert(boss.hp == boss.data.max_hp - 80 and boss.hurtbox.controlled)
		assert(grunt.hp == grunt.data.max_hp and not grunt.hurtbox.controlled)
		shutdown()
	boot()
	hero.position.x = 200
	var ground := add_enemy(foe(), 380)
	var high := add_enemy(foe(), 360)
	high.hurtbox.position.y = -90
	hero.request(hero.data.skill_two, 1)
	hero.tick(0.8, 0)
	assert(ground.hp == 0 and high.hp == high.data.max_hp)
	shutdown()

func check_projectile_order() -> void:
	for facing in [-1, 1]:
		boot(null, "sword")
		hero.position.x = 300
		# 两个受击框在同一物理步被扫到，较远的目标先入场。
		var far := add_enemy(foe(), 300 + facing * 70)
		var near := add_enemy(foe(), 300 + facing * 67)
		hero.request(hero.data.skill_one, facing)
		for i in 30:
			hero.tick(1.0 / 60, 0)
		assert(near.hp == near.data.max_hp - 250 and far.hp == far.data.max_hp)
		shutdown()

func check_last_enemy_trade() -> void:
	for same_tick in [false, true]:
		boot(custom_stage([480]), "sword")
		hero.position.x = 481
		advance(1)
		var last: Enemy = arena.actors[0]
		last.state = &"idle"
		last.position.x = hero.position.x + 70
		last.hp = 1
		if same_tick:
			last.take_hit(1, 0, hero)
		else:
			hero.request(hero.data.skill_one, 1)
			advance(14)
			assert(hero.waves.size() == 1 and last.is_alive())
		hero.take_hit(hero.hp)
		advance(10)
		assert(hero.hp == 0 and stage.alive_enemies() == 0 and hero.action == &"death")
		advance(100)
		assert(stage.state == &"lost" and stage.result_buttons.size() == 2)
		shutdown()

func check_camera_and_waves() -> void:
	boot(custom_stage([1500]))
	hero.position.x = 400
	arena._move_input(68, 1, true)
	advance(5)
	assert(hero.position.x > 400 and is_equal_approx(arena.camera.position.x, hero.position.x))
	arena._move_input(68, 1, false)
	advance(2)
	assert(is_equal_approx(arena.camera.position.x, hero.position.x))
	shutdown()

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
