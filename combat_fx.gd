extends RefCounted

enum { MOON, STREAK, IMPACT, SEAL }
const ATLAS = preload("res://assets/effects/combat_fx.png")

static func shadow(node: CanvasItem) -> void:
	node.draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.18))
	node.draw_circle(Vector2.ZERO, 33, Color("14102c99"))
	node.draw_set_transform(Vector2.ZERO)

static func light(parent: Node2D, cell: int, pos: Vector2, size: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = ATLAS
	sprite.hframes = 2
	sprite.vframes = 2
	sprite.frame = cell
	sprite.position = pos
	sprite.scale = size / 256.0
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sprite.material = blend
	parent.add_child(sprite)
	return sprite

static func petals(parent: Node2D, pos: Vector2, count: int, drift: Vector2) -> void:
	for i in count:
		var petal := Polygon2D.new()
		petal.polygon = PackedVector2Array([Vector2(-4, 0), Vector2(0, -2), Vector2(3, -1), Vector2(2, 2), Vector2(-1, 2)])
		petal.color = [Color("ff2859"), Color("ff95ab"), Color("ae113b")][i % 3]
		petal.position = pos
		petal.rotation = randf_range(-PI, PI)
		parent.add_child(petal)
		var spread := Vector2.from_angle(petal.rotation) * randf_range(12, 49)
		var tween := petal.create_tween().set_parallel()
		tween.tween_property(petal, "position", pos + drift + spread, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(petal, "position:y", 29.0, 0.35).as_relative().set_delay(0.34)
		tween.tween_property(petal, "rotation", 5.0, 0.7).as_relative()
		tween.tween_property(petal, "scale", Vector2.ZERO, 0.55).set_delay(0.15)
		tween.chain().tween_callback(petal.queue_free)

static func burst(parent: Node2D, pos: Vector2, size: Vector2, angle: float) -> void:
	var spark := light(parent, IMPACT, pos, size)
	spark.rotation = angle
	spark.z_index = 1
	var tween := spark.create_tween()
	tween.tween_property(spark, "scale", spark.scale * 1.42, 0.055)
	tween.tween_property(spark, "modulate:a", 0.0, 0.13)
	tween.tween_callback(spark.queue_free)

static func echo(body: Sprite2D, tint: Color) -> void:
	var ghost := Sprite2D.new()
	ghost.texture = body.texture
	ghost.hframes = body.hframes
	ghost.vframes = body.vframes
	ghost.frame = body.frame
	ghost.flip_h = body.flip_h
	ghost.modulate = Color(tint, 0.42)
	body.get_parent().get_parent().add_child(ghost)
	ghost.global_transform = body.global_transform
	ghost.get_parent().move_child(ghost, body.get_parent().get_index())
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.13)
	tween.tween_callback(ghost.queue_free)
