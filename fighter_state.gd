extends RefCounted

enum State { MOVE, GUARD, COMBO, SKILL, DODGE, HURT, DEATH }

var actor: FighterController
var state := State.MOVE
var action: StringName
var pending: StringName
var pending_direction := 0
var buffered: StringName
var buffer_time := 0.0
var buffer_direction := 0
var queued := false
var queued_direction := 0
var combo_left := 0.0
var guard_held := false
var skill_slot: StringName
var follow_slot: StringName
var follow_source: SkillData
var follow_age := 0.0
var stage := 0

func _init(fighter: FighterController) -> void:
	actor = fighter

func reset() -> void:
	actor._end_cast()
	state = State.MOVE
	action = &""
	pending = &""
	buffered = &""
	queued = false
	combo_left = 0.0
	guard_held = false
	skill_slot = &""
	_clear_follow()

func _clear_follow() -> void:
	if follow_source and buffered == follow_slot:
		buffered = &""
	follow_slot = &""
	follow_source = null
	follow_age = 0.0
	stage = 0

func follow_ready() -> bool:
	return follow_source != null and follow_age + 0.000001 >= follow_source.follow_open

func can_input_follow() -> bool:
	return follow_source != null and follow_age + actor.data.input_buffer + 0.000001 >= follow_source.follow_open

func transition(next: State, key: StringName = &"", slot: StringName = &"") -> void:
	actor._end_cast()
	combo_left = 0.0
	if state == State.COMBO and next == State.MOVE and not actor.countering and actor.combo + 1 < actor.data.combo.size():
		combo_left = actor.data.input_buffer
	var was_guarding := actor.guarding
	if was_guarding:
		if actor.parry_left > 0:
			actor.retry = actor.data.retry_delay
		actor.parry_left = 0
	if next == State.SKILL:
		skill_slot = slot if slot != &"" else key
		var part := actor.skills[key]
		if not (actor.height > 0 and part.preserve_follow and follow_source and actor.skills[follow_source.follow_up].allow_air):
			stage = stage + 1 if slot != &"" else 1
			follow_slot = skill_slot
			follow_source = part if part.follow_up != &"" else null
			follow_age = 0.0
	elif next != State.MOVE:
		_clear_follow()
		skill_slot = &""
	state = next
	action = key
	actor.countering = false
	queued = false
	actor._reset_action_pose()
	if next == State.DEATH:
		guard_held = false
	if was_guarding or actor.guarding:
		actor._sync_guard_fx()
	if next in [State.MOVE, State.GUARD]:
		return
	buffered = &""
	if pending == &"guard":
		pending = &""
	actor._enter_action(key)

func can_cancel(command: StringName = &"") -> bool:
	match state:
		State.MOVE, State.GUARD:
			return true
		State.COMBO, State.SKILL:
			var skill := actor.skills[action]
			var point := skill.cancel_point(command, skill_slot == actor.data.ultimate)
			# 单段普攻命中后可在移动取消点接段，但不能截断本段判定或多段时间轴。
			if command == &"attack" and state == State.COMBO and not actor.countering and actor.hits > 0 \
					and actor.start_height == 0 and actor.combo + 1 < actor.data.combo.size() and skill.timeline.is_empty():
				point = minf(point, maxf(skill.active_end, skill.cancel_point(&"move", false)))
			return actor.elapsed + 0.000001 >= skill.duration * point
		_:
			return false

func release_guard() -> void:
	guard_held = false
	if actor.guarding:
		transition(State.MOVE)
	if buffered == &"guard":
		buffered = &""
	if pending == &"guard":
		pending = &""

func request(key: StringName, direction: int) -> void:
	if key == &"jump":
		actor.jump_held = true
	if key == &"guard":
		if guard_held or actor.get_tree().paused or state == State.DEATH:
			return
		guard_held = true
	execute(key, direction, actor.hitstop)

func _needs_ground(key: StringName) -> bool:
	if key == &"jump":
		return true
	if key == actor.data.skill_one or key == actor.data.skill_two or key == actor.data.ultimate:
		return not actor.skills[key].allow_air
	return false

func _buffer(key: StringName, direction: int) -> void:
	queued = false
	buffered = key
	buffer_direction = direction
	buffer_time = actor.data.input_buffer

func _consume_buffer() -> void:
	var command := buffered
	buffered = &""
	execute(command, buffer_direction)

func on_landed() -> void:
	if actor.hitstop or (follow_source and buffered == follow_slot):
		return
	if _needs_ground(buffered) and can_cancel(buffered):
		_consume_buffer()

func execute(key: StringName, direction: int, defer_for_hitstop := false) -> void:
	if actor.get_tree().paused or state == State.DEATH:
		return
	if key == &"guard" and (actor.guarding or actor.guard_broken or actor.guard <= 0):
		return
	var following := follow_source != null and key == follow_slot
	var ultimate := key == actor.data.ultimate
	if not following and (actor.cooldowns.get(key, 0.0) > 0 or (ultimate and actor.rage < 100)):
		return
	if key == &"dodge" and state in [State.HURT, State.DODGE]:
		return
	if following and not can_input_follow():
		return
	var landing := not following and actor.height > 0 and actor.lift_speed < 0 and _needs_ground(key)
	if landing:
		if state == State.HURT or actor.data.input_buffer <= 0:
			return
	elif (actor.height > 0 or actor.lift_speed > 0) and key not in [&"attack", &"dodge"]:
		var part := actor.skills.get(follow_source.follow_up if following else key) as SkillData
		if not part or not part.allow_air:
			return
	# 顿帧只缓存可用指令；已经按下的手动反击优先，恢复时仍重新校验。
	if defer_for_hitstop:
		if pending != &"attack" or actor.counter_left <= 0:
			pending = key
			pending_direction = direction
		return
	if landing:
		_buffer(key, direction)
		return
	if following:
		if not follow_ready():
			buffered = key
			buffer_direction = direction
			return
		if direction != 0:
			actor.facing = direction
		transition(State.SKILL, follow_source.follow_up, key)
		return
	if not can_cancel(key):
		if key == &"attack" and state == State.COMBO and actor.combo + 1 < actor.data.combo.size():
			queued = true
			queued_direction = direction
			buffered = &""
			return
		if state != State.HURT and actor.data.input_buffer > 0:
			_buffer(key, direction)
		return
	if direction != 0:
		actor.facing = direction
	if key == &"jump":
		if not follow_source or not actor.skills[follow_source.follow_up].allow_air:
			_clear_follow()
		transition(State.MOVE)
		combo_left = 0.0
		actor.lift_speed = actor.data.jump_speed
		return
	if key == &"guard":
		if actor.retry <= 0 and actor.immune <= 0:
			actor.parry_left = actor.settings.window
		transition(State.GUARD)
		return
	if key == &"attack":
		var retaliate := actor.counter_left > 0
		if retaliate:
			actor.begin_counter()
			actor.combo = actor.data.combo.size() - 1
		elif state == State.COMBO or combo_left > 0:
			actor.combo = (actor.combo + 1) % actor.data.combo.size()
		else:
			actor.combo = 0
		var key_to_play := actor.data.counter_skill if retaliate and actor.data.counter_skill != &"" else actor.data.combo[actor.combo]
		transition(State.COMBO, key_to_play)
		actor.countering = retaliate
		actor.counter_left = 0
		return
	if ultimate:
		actor.rage = 0
	if actor.skills[key].cooldown > 0:
		actor.cooldowns[key] = actor.skills[key].cooldown
	transition(State.DODGE if key == &"dodge" else State.SKILL, key)

func process_commands(dt: float, direction: int) -> void:
	combo_left = maxf(0, combo_left - dt)
	if pending != &"":
		var held := pending
		pending = &""
		execute(held, pending_direction)
	actor._tick_defense(dt)
	if buffered != &"":
		var waiting_for_ground := actor.height > 0 and _needs_ground(buffered)
		if follow_source and buffered == follow_slot:
			if follow_ready():
				execute(buffered, buffer_direction)
		elif not waiting_for_ground and can_cancel(buffered):
			_consume_buffer()
		else:
			buffer_time -= dt
			# 本帧稍后才结算落地，恰好到达窗口末端的输入仍然有效。
			if buffer_time < -0.000001 or (not waiting_for_ground and buffer_time <= 0):
				buffered = &""
	if queued and can_cancel(&"attack"):
		execute(&"attack", queued_direction)
	elif action != &"" and direction != 0 and not queued and buffered == &"" and can_cancel(&"move"):
		transition(State.MOVE)

func advance(dt: float, direction: int, running: bool) -> void:
	match state:
		State.MOVE, State.GUARD:
			actor._tick_move(dt, direction, running)
		State.COMBO, State.SKILL, State.DODGE, State.HURT, State.DEATH:
			actor._tick_action(dt, direction)
	# 动作结束的同一步先消费新按下的防御，不能让长按恢复吞掉防反窗口。
	if guard_held and state == State.MOVE and actor.height == 0 and actor.lift_speed <= 0 and actor.immune <= 0 and not actor.guard_broken and actor.guard > 0:
		if buffered == &"guard":
			_consume_buffer()
		else:
			transition(State.GUARD)
	if follow_source:
		follow_age += dt
		if buffered == follow_slot and follow_ready():
			if not actor.hitstop:
				execute(buffered, buffer_direction)
		elif follow_age > follow_source.follow_close + 0.000001:
			_clear_follow()

func complete() -> void:
	if queued:
		if queued_direction != 0:
			actor.facing = queued_direction
		actor.combo += 1
		transition(State.COMBO, actor.data.combo[actor.combo])
	else:
		var was_death := state == State.DEATH
		transition(State.MOVE)
		if was_death:
			actor.defeated.emit()
