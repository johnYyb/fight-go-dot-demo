extends RefCounted

const Skill = preload("res://skill_data.gd")
const Event = preload("res://skill_event.gd")
const FX = preload("res://combat_fx.gd")

var marks_by_event: Array[Dictionary] = []
var counts: Array[int] = []
var controls_movement := false

func reset(skill: Skill) -> void:
	marks_by_event.clear()
	controls_movement = false
	for event in skill.timeline:
		if event.kind in [Event.Kind.DASH, Event.Kind.STEER]:
			controls_movement = true
		marks_by_event.append({})
	counts.resize(skill.timeline.size())
	counts.fill(0)

func advance(actor: FighterController, skill: Skill, previous: float, t: float, direction: int) -> Vector2:
	var offset := Vector2.ZERO
	var targets := actor._opponents()
	for i in skill.timeline.size():
		var event := skill.timeline[i]
		var first := skill.contact if event.start < 0 else event.start
		var last := skill.active_end if event.end < 0 else event.end
		if event.kind == Event.Kind.SEAL:
			actor.seal.show()
			actor.seal.modulate.a = 1 - smoothstep(first, last, t)
			if counts[i] == 0:
				counts[i] = 1
				FX.petals(actor.get_parent(), actor.position, 18, Vector2(0, -55))
			continue
		if t < first:
			continue
		match event.kind:
			Event.Kind.CLIP:
				continue
			Event.Kind.OFFSET:
				if t < last:
					actor._echo()
				offset += Vector2(actor.facing * event.offset.x, event.offset.y) * smoothstep(first, last, t)
				continue
			Event.Kind.VOLLEY:
				var age := actor.elapsed - first * skill.duration
				if counts[i] > 0:
					var since := age - (counts[i] - 1) * event.interval
					offset += Vector2(actor.facing * event.recoil.x, event.recoil.y) * (1 - smoothstep(0, event.recoil_seconds, since))
				while counts[i] < event.landings.size() and age >= counts[i] * event.interval:
					actor._launch(skill, event, offset, event.landings[counts[i]])
					counts[i] += 1
				continue
			Event.Kind.PROJECTILE, Event.Kind.SLASH, Event.Kind.IMPACT:
				if counts[i] == 0:
					counts[i] = 1
					match event.kind:
						Event.Kind.PROJECTILE:
							actor._launch(skill, event, offset)
						Event.Kind.SLASH:
							_slash(actor)
						Event.Kind.IMPACT:
							_impact(actor, skill, event)
				continue
		if previous >= last:
			continue
		var from := clampf((previous - first) / (last - first), 0, 1)
		var progress := clampf((t - first) / (last - first), 0, 1)
		var marks := marks_by_event[i]
		match event.kind:
			Event.Kind.DASH:
				if event.stop_gap >= 0:
					var travel := clampf(actor._front_gap(actor.start_x) - event.stop_gap, 0, event.travel)
					actor._move_to(actor.start_x + actor.facing * travel * smoothstep(0, 1, progress))
					continue
				var delta := smoothstep(0, 1, progress) - smoothstep(0, 1, from)
				actor._move_to(actor.position.x + actor.facing * event.travel * delta)
			Event.Kind.STEER:
				var seconds := (progress - from) * (last - first) * skill.duration
				actor._move_to(actor.position.x + direction * actor.data.speed * event.move_scale * seconds)
			Event.Kind.MELEE:
				_hit_region(actor, skill, event, targets, marks)
			Event.Kind.AREA:
				while counts[i] < event.count and progress >= (counts[i] + 0.5) / event.count:
					counts[i] += 1
					_hit_region(actor, skill, event, targets, {})
			Event.Kind.RETURNING_DISC:
				actor.disc.visible = progress < 1
				var distance := lerpf(40, skill.distance, sin(PI * progress))
				actor.disc.position = Vector2(actor.facing * distance, -58)
				actor.disc.frame = int(actor.elapsed * 16) % actor.disc.hframes
				var peak := skill.distance if from <= 0.5 and progress >= 0.5 else distance
				var shape := event.attack_box if event.attack_box else skill.attack_box
				var region := shape.bounds(actor.disc.global_position, actor.facing) if shape else Rect2(actor.disc.global_position - Vector2(18, 18), Vector2(36, 36))
				var circle := shape != null and shape.shape == AttackBox.Shape.CIRCLE
				actor.attack_region.emit(region, circle)
				var old := lerpf(40, skill.distance, sin(PI * from))
				for box in targets:
					var gap := actor._gap(box)
					if gap < 0:
						continue
					var id := box.get_instance_id()
					var stage: int = marks.get(id, 0)
					var turn := Vector2(actor.facing * (peak - distance), 0)
					var prev := Vector2(actor.facing * (old - distance), 0)
					var outward := AttackBox.swept(Rect2(region.position + prev, region.size), circle, turn - prev, box.rect())
					var inward := AttackBox.swept(region, circle, prev if from > 0.5 else turn, box.rect())
					if not shape:
						outward = peak + 18 >= gap
						inward = distance - 18 <= gap
					if stage == 0 and from <= 0.5 and outward:
						stage = 1
						actor._strike(box, skill, event)
					if stage == 1 and progress > 0.5 and inward:
						stage = 2
						actor._strike(box, skill, event)
					marks[id] = stage
	return offset

func _hit_region(actor: FighterController, skill: Skill, event: Event, targets: Array[Hurtbox], marks: Dictionary) -> void:
	var shape := event.attack_box if event.attack_box else skill.attack_box
	var circle := shape != null and shape.shape == AttackBox.Shape.CIRCLE
	var rear := skill.reach if event.kind == Event.Kind.AREA else (16.0 if event.kind == Event.Kind.MELEE else 0.0)
	var origin := actor.hurtbox.global_position
	var basic := actor.state == FighterController.State.COMBO and event.kind == Event.Kind.MELEE
	var area := Rect2(origin + Vector2(-rear if actor.facing > 0 else -skill.reach, -85), Vector2(skill.reach + rear, 85))
	if shape:
		area = shape.bounds(origin, actor.facing)
	elif basic:
		area = Rect2(origin + Vector2(0, -78), Vector2(actor.facing * skill.reach, 68)).abs()
	actor.attack_region.emit(area, circle)
	for box in targets:
		var id := box.get_instance_id()
		if marks.has(id) or not is_instance_valid(box.receiver):
			continue
		# 旧技能以目标中心距离判定，显式配置后才使用受击框全宽。
		if not basic and not shape and (actor._gap(box) < -rear or actor._gap(box) > skill.reach):
			continue
		if AttackBox.overlaps(area, circle, box.rect()):
			marks[id] = true
			actor._strike(box, skill, event)

func _slash(actor: FighterController) -> void:
	var cut := FX.light(actor, FX.MOON, Vector2(actor.facing * 12, -87), Vector2(224, 268))
	cut.flip_h = actor.facing < 0
	cut.rotation = -actor.facing * 0.8
	var swing := cut.create_tween()
	swing.tween_property(cut, "rotation", actor.facing * 0.68, 0.17)
	swing.tween_property(cut, "modulate:a", 0.0, 0.14)
	swing.tween_callback(cut.queue_free)

func _impact(actor: FighterController, skill: Skill, event: Event) -> void:
	var impact := actor.position + Vector2(actor.facing * 55, -8)
	FX.burst(actor.get_parent(), impact, Vector2(205, 132), 0)
	FX.petals(actor.get_parent(), impact, 22, Vector2(actor.facing * 42, -58))
	_hit_region(actor, skill, event, actor._opponents(), {})
