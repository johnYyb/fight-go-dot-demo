extends Node2D

class Burst:
	var origin: Vector2
	var direction: int
	var color: Color
	var impact_scale: float
	var age := 0.0

var bursts: Array[Burst] = []
var time := 0.0
var scroll := 0.0

func emit(point: Vector2, direction: int, color: Color, impact_scale := 0.0) -> void:
	var burst := Burst.new()
	burst.origin = point
	burst.direction = direction
	burst.color = color
	burst.impact_scale = impact_scale
	bursts.append(burst)
	queue_redraw()

func advance(dt: float, camera_x: float) -> void:
	time += dt
	scroll = camera_x - 320
	for i in range(bursts.size() - 1, -1, -1):
		var burst := bursts[i]
		burst.age += dt / (0.18 if burst.impact_scale > 0 else 0.26)
		if burst.age >= 1:
			bursts.remove_at(i)
	queue_redraw()

func _draw() -> void:
	for i in 42:
		var depth := 0.4 + 0.35 * (i % 3)
		var x := fposmod(i * 173.0 - scroll * depth - time * 14 * depth, 640)
		var y := fposmod(i * 97.0 - time * 11 * depth + sin(i + time) * 5, 254)
		var alpha := (0.4 + 0.3 * sin(i + time * 2)) * sin(PI * y / 254)
		draw_rect(Rect2(roundf(scroll + x), roundf(y + 18), 2 if depth > 1 else 1, 1), Color(1, 0.84, 0.5, alpha))
	for burst in bursts:
		var t := burst.age
		var spread := 1 - (1 - t) * (1 - t)
		for i in 12:
			var side := burst.direction if burst.direction else (1 if i % 2 else -1)
			var delta := Vector2(side * (12 + i * 17 % 39), -(4 + i * 7 % 16))
			var color := burst.color.lerp(Color.WHITE, 0.52)
			if burst.impact_scale > 0:
				delta = Vector2.from_angle(i * 2.4) * (19 + i * 29 % 35)
				delta.x = side * (delta.x + 24)
				delta *= burst.impact_scale
				var tip := burst.origin + delta * (0.18 + spread)
				draw_line(tip, tip - delta * 0.36 * (1 - t), Color(color, 1 - t), 1 + burst.impact_scale)
			else:
				var point := burst.origin + delta * spread
				point.y += t * t * 5
				draw_rect(Rect2(point.round(), Vector2(6, 3) * (1 - t)), Color(color, 0.7 * (1 - t)))
