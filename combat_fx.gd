extends RefCounted

enum { MOON, STREAK, IMPACT, SEAL }
const ATLAS = preload("res://assets/effects/combat_fx.png")
const MAX_IDLE := 32
static var additive: CanvasItemMaterial
var idle_numbers: Array[Label] = []
var idle_sparks: Array[Sprite2D] = []
var idle_petals: Array[Polygon2D] = []
var numbers_created := 0
var sparks_created := 0

## 在匀速击退上叠加先快后慢的视觉位移，起止点与实际位置一致。
static func knockback_lead(distance: float, remaining: float) -> float:
	if distance == 0 or remaining == 0:
		return 0
	var fraction := clampf(remaining / distance, 0, 1)
	return clampf(distance, -20, 20) * fraction * (1 - fraction)

static func shadow(node: CanvasItem) -> void:
	node.draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.18))
	node.draw_circle(Vector2.ZERO, 33, Color("14102c99"))
	node.draw_set_transform(Vector2.ZERO)

static func control_mark(node: Node2D, size: Vector2, height: float) -> void:
	var center := Vector2(0, -height - size.y * 0.55)
	for side in [-1, 1]:
		var edge := center + Vector2(side * (size.x * 0.5 + 5), 0)
		var bracket := PackedVector2Array([edge + Vector2(side * 6, -12), edge, edge + Vector2(side * 6, 12)])
		node.draw_polyline(bracket, Color("422238"), 5)
		node.draw_polyline(bracket, Color("ffe588"), 2)

static func light(parent: Node2D, cell: int, pos: Vector2, size: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sprite.texture = ATLAS
	sprite.hframes = 2
	sprite.vframes = 2
	sprite.frame = cell
	sprite.position = pos
	sprite.scale = size / 256.0
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not additive:
		additive = CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sprite.material = additive
	parent.add_child(sprite)
	return sprite

## 只限制闲置数量，不抢占仍在播放的效果。节点随所属战斗场景一起释放。
func _recycle(item: CanvasItem, pool: Array) -> void:
	if pool.size() >= MAX_IDLE:
		item.queue_free()
	else:
		item.hide()
		pool.append(item)

func _new_number(parent: Node2D) -> Label:
	numbers_created += 1
	var number := Label.new()
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.add_theme_constant_override("outline_size", 4)
	parent.add_child(number)
	return number

func _new_spark(parent: Node2D) -> Sprite2D:
	sparks_created += 1
	var spark := light(parent, IMPACT, Vector2.ZERO, Vector2.ONE)
	spark.z_index = 1
	return spark

## 趁敌人入场分帧准备，每步最多一组，避免第一次群攻集中创建节点。
func prepare(parent: Node2D, targets: int) -> void:
	# 数字持续 0.5 秒，连续命中时相邻两批会同时显示。
	if numbers_created < mini(targets * 2, MAX_IDLE):
		_recycle(_new_number(parent), idle_numbers)
	if sparks_created < mini(targets, MAX_IDLE):
		_recycle(_new_spark(parent), idle_sparks)

func damage_number(parent: Node2D, pos: Vector2, amount: int, tint: Color, rise: float, counter := false) -> void:
	var number: Label = _new_number(parent) if idle_numbers.is_empty() else idle_numbers.pop_back()
	number.modulate.a = 1
	number.move_to_front()
	number.show()
	number.text = "反击！%d" % amount if counter else str(amount)
	if counter:
		number.add_theme_font_size_override("font_size", 23)
	elif number.has_theme_font_size_override("font_size"):
		number.remove_theme_font_size_override("font_size")
	number.add_theme_color_override("font_color", tint)
	number.position = pos
	var tween := number.create_tween()
	tween.tween_property(number, "position:y", pos.y - rise, 0.5)
	tween.parallel().tween_property(number, "modulate:a", 0.0, 0.3).set_delay(0.2)
	tween.tween_callback(_recycle.bind(number, idle_numbers))

func petals(parent: Node2D, pos: Vector2, count: int, drift: Vector2) -> void:
	for i in count:
		var petal: Polygon2D
		if idle_petals.is_empty():
			petal = Polygon2D.new()
			petal.polygon = PackedVector2Array([Vector2(-4, 0), Vector2(0, -2), Vector2(3, -1), Vector2(2, 2), Vector2(-1, 2)])
			parent.add_child(petal)
		else:
			petal = idle_petals.pop_back()
			petal.scale = Vector2.ONE
			petal.move_to_front()
			petal.show()
		petal.color = [Color("ff2859"), Color("ff95ab"), Color("ae113b")][i % 3]
		petal.position = pos
		petal.rotation = randf_range(-PI, PI)
		var spread := Vector2.from_angle(petal.rotation) * randf_range(12, 49)
		var tween := petal.create_tween().set_parallel()
		tween.tween_property(petal, "position", pos + drift + spread, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(petal, "position:y", 29.0, 0.35).as_relative().set_delay(0.34)
		tween.tween_property(petal, "rotation", 5.0, 0.7).as_relative()
		tween.tween_property(petal, "scale", Vector2.ZERO, 0.55).set_delay(0.15)
		tween.chain().tween_callback(_recycle.bind(petal, idle_petals))

func burst(parent: Node2D, pos: Vector2, size: Vector2, angle: float) -> void:
	var spark: Sprite2D = _new_spark(parent) if idle_sparks.is_empty() else idle_sparks.pop_back()
	spark.position = pos
	spark.scale = size / 256.0
	spark.modulate.a = 1
	spark.show()
	spark.rotation = angle
	var tween := spark.create_tween()
	tween.tween_property(spark, "scale", spark.scale * 1.42, 0.055)
	tween.tween_property(spark, "modulate:a", 0.0, 0.13)
	tween.tween_callback(_recycle.bind(spark, idle_sparks))

static func echo(body: Node2D, tint: Color) -> void:
	var ghost := body.duplicate(0) as Node2D
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ghost.modulate = Color(tint, 0.42)
	var visual := body.get_parent()
	visual.add_child(ghost)
	ghost.top_level = true
	ghost.global_transform = body.global_transform
	visual.move_child(ghost, body.get_index())
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.13)
	tween.tween_callback(ghost.queue_free)
