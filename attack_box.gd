class_name AttackBox
extends Resource

enum Shape { RECTANGLE, CIRCLE }

@export var shape := Shape.RECTANGLE
## 相对脚底或弹体中心，正 X 朝前，负 Y 向上。
@export var center := Vector2(38, -44)
@export var size := Vector2(76, 68)
@export var radius := 48.0

func valid() -> bool:
	if not center.is_finite():
		return false
	if shape == Shape.CIRCLE:
		return is_finite(radius) and radius > 0
	return shape == Shape.RECTANGLE and size.is_finite() and size.x > 0 and size.y > 0

func bounds(origin: Vector2, facing: int) -> Rect2:
	var extent := Vector2.ONE * radius * 2 if shape == Shape.CIRCLE else size
	return Rect2(origin + Vector2(center.x * facing, center.y) - extent / 2, extent)

static func overlaps(area: Rect2, circle: bool, target: Rect2) -> bool:
	if not circle:
		return area.intersects(target)
	var point := area.get_center()
	return point.distance_squared_to(point.clamp(target.position, target.end)) <= area.size.x * area.size.x / 4

## 连续检测高速弹体；圆形扫过的区域为圆角矩形。
static func swept(area: Rect2, circle: bool, travel: Vector2, target: Rect2) -> bool:
	var half := area.size / 2
	var start := area.get_center()
	if not circle:
		return _segment(start, travel, target.grow_individual(half.x, half.y, half.x, half.y))
	if _segment(start, travel, target.grow_individual(half.x, 0, half.x, 0)) or _segment(start, travel, target.grow_individual(0, half.y, 0, half.y)):
		return true
	for x in [target.position.x, target.end.x]:
		for y in [target.position.y, target.end.y]:
			var corner := Vector2(x, y)
			var point := Geometry2D.get_closest_point_to_segment(corner, start, start + travel)
			if point.distance_squared_to(corner) <= half.x * half.x:
				return true
	return false

static func _segment(start: Vector2, travel: Vector2, target: Rect2) -> bool:
	var volume := AABB(Vector3(target.position.x, target.position.y, -1), Vector3(target.size.x, target.size.y, 2))
	var point := Vector3(start.x, start.y, 0)
	return volume.intersects_segment(point, point + Vector3(travel.x, travel.y, 0)) != null
