extends RefCounted

const Effect = preload("res://hit_effect_data.gd")
const GRAVITY := 1050.0
const DOWN_TIME := 0.38
const RISE_TIME := 0.24
var phase: StringName
var height := 0.0
var speed := 0.0
var remaining := 0.0

func protected() -> bool:
	return phase in [&"down", &"rising"]

func hit(effect: Effect) -> void:
	if effect and effect.slam and phase == &"airborne":
		speed = -850
	elif effect and effect.knockup > 0:
		phase = &"airborne"
		speed = effect.knockup
	elif phase == &"airborne":
		speed = maxf(speed, 100)

func tick(dt: float) -> void:
	if phase == &"airborne":
		speed -= GRAVITY * dt
		height = maxf(0, height + speed * dt)
		if height == 0:
			phase = &"down"
			remaining = DOWN_TIME
	elif protected():
		remaining -= dt
		if remaining <= 0:
			if phase == &"down":
				phase = &"rising"
				remaining = RISE_TIME
			else:
				phase = &""

func tilt() -> float:
	match phase:
		&"airborne":
			return 0.28
		&"down":
			return 1.46
		&"rising":
			return 1.46 * smoothstep(0, RISE_TIME, remaining)
	return 0
