class_name AttackBox
extends Resource

enum Shape { RECTANGLE, CIRCLE }

@export var shape := Shape.RECTANGLE
## 相对脚底或弹体中心，正 X 朝前，负 Y 向上。
@export var center := Vector2(38, -44)
@export var size := Vector2(76, 68)
@export var radius := 48.0
## 近战有效区间内的进度 → 朝右时相对脚底的矩形（左上角、宽高）。0 使用 center 和 size。
@export var keyframes: Dictionary[float, Rect2] = {}

func valid() -> bool:
	if not center.is_finite():
		return false
	if shape == Shape.CIRCLE:
		return keyframes.is_empty() and is_finite(radius) and radius > 0
	var previous := 0.0
	for at in keyframes:
		var frame := keyframes[at]
		if not (previous < at and at <= 1 and frame.is_finite() and frame.has_area()):
			return false
		previous = at
	return shape == Shape.RECTANGLE and size.is_finite() and size.x > 0 and size.y > 0

func bounds(origin: Vector2, facing: int, progress := 0.0) -> Rect2:
	var extent := Vector2.ONE * radius * 2 if shape == Shape.CIRCLE else size
	var area := Rect2(center - extent / 2, extent)
	if progress > 0 and not keyframes.is_empty():
		var previous := 0.0
		for at in keyframes:
			var frame := keyframes[at]
			if progress <= at:
				var weight := (progress - previous) / (at - previous)
				area = Rect2(area.position.lerp(frame.position, weight), area.size.lerp(frame.size, weight))
				break
			area = frame
			previous = at
	if facing < 0:
		area.position.x = -area.end.x
	area.position += origin
	return area

static func contact_point(area: Rect2, circle: bool, target: Rect2) -> Vector2:
	if circle:
		return area.get_center().clamp(target.position, target.end)
	# 扫掠首次接触时交集可能只有一条边，Rect2.intersection 会返回空矩形。
	return (area.position.max(target.position) + area.end.min(target.end)) * 0.5

static func overlaps(area: Rect2, circle: bool, target: Rect2) -> bool:
	if not circle:
		return area.intersects(target)
	var point := area.get_center()
	return point.distance_squared_to(point.clamp(target.position, target.end)) <= area.size.x * area.size.x / 4

## 连续检测高速弹体；圆形扫过的区域为圆角矩形。
static func swept(area: Rect2, circle: bool, travel: Vector2, target: Rect2) -> bool:
	return sweep_distance(area, circle, travel, target) < INF

## 沿本帧运动方向到首次接触的距离；起点重叠为 0，未命中为 INF。
static func sweep_distance(area: Rect2, circle: bool, travel: Vector2, target: Rect2) -> float:
	var half := area.size / 2
	var start := area.get_center()
	if not circle:
		return _segment_distance(start, travel, target.grow_individual(half.x, half.y, half.x, half.y))
	if overlaps(area, true, target):
		return 0.0
	if travel == Vector2.ZERO:
		return INF
	var nearest := minf(
		_segment_distance(start, travel, target.grow_individual(half.x, 0, half.x, 0)),
		_segment_distance(start, travel, target.grow_individual(0, half.y, 0, half.y)))
	for x in [target.position.x, target.end.x]:
		for y in [target.position.y, target.end.y]:
			var t := Geometry2D.segment_intersects_circle(start, start + travel, Vector2(x, y), half.x)
			if t >= 0:
				nearest = minf(nearest, t * travel.length())
	return nearest

static func _segment_distance(start: Vector2, travel: Vector2, target: Rect2) -> float:
	var volume := AABB(Vector3(target.position.x, target.position.y, -1), Vector3(target.size.x, target.size.y, 2))
	var point := Vector3(start.x, start.y, 0)
	if volume.has_point(point):
		return 0.0
	var hit: Variant = volume.intersects_segment(point, point + Vector3(travel.x, travel.y, 0))
	return point.distance_to(hit) if hit != null else INF
