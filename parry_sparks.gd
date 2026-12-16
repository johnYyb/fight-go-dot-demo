extends Node2D

const LIFETIME := 0.6
const GOLD := Color("ffb637")
const CORE := Color("fff9cd")
var age := LIFETIME

func burst(point: Vector2) -> void:
	position = point
	age = 0
	show()
	queue_redraw()

func advance(dt: float) -> void:
	if age >= LIFETIME:
		return
	age += dt
	if age >= LIFETIME:
		hide()
	queue_redraw()

func _draw() -> void:
	if age >= LIFETIME:
		return
	var t := age / LIFETIME
	var fade := 1 - smoothstep(0.18, 1, t)
	var radius := 14 + 52 * (1 - pow(1 - t, 3))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 72, Color(GOLD, fade), 2, true)
	for i in 12:
		var spoke := Vector2.from_angle(i * TAU / 12)
		draw_line(spoke * (radius - (9 if i % 3 == 0 else 5)), spoke * radius, Color(CORE, fade), 1.6, true)
	for i in 24:
		var direction := Vector2.from_angle(i * 2.4)
		var reach := 19.0 + (46 + i * 37 % 68) * (1 - pow(1 - t, 4))
		var tip := direction * reach + Vector2.DOWN * (t * t * 36)
		var tail := tip - direction * (9 + i % 6 * 5) * fade
		draw_line(tail, tip, Color(GOLD, fade * 0.45), 4, true)
		draw_line(tail, tip, Color(CORE, fade), 1.4, true)
	var flash := 1 - smoothstep(0, 0.42, t)
	if flash <= 0:
		return
	for i in 4:
		var axis := Vector2.from_angle(i * PI / 4 + 0.18)
		var end := axis * (78 if i % 2 == 0 else 37) * flash
		var side := axis.orthogonal() * 6
		draw_colored_polygon(PackedVector2Array([-end, side, end, -side]), Color(CORE, flash))
