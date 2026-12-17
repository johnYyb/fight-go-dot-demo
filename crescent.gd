extends Node2D

const FX = preload("res://combat_fx.gd")
var velocity: Vector2
var damage: int
var tier := Hurtbox.Tier.NORMAL
var cast_id := 0
var ultimate: bool:
	get:
		return tier == Hurtbox.Tier.ULTIMATE
var counter: bool
var attack_box: AttackBox
var effect: HitEffectData
var facing := 1
var launch_x: float
var push := 0
var kind: StringName
var blade: Sprite2D
var custom_art := false
var age := 0.0

func _init(origin: Vector2, speed: Vector2, style: StringName, amount: int, texture: Texture2D = null) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	kind = style
	position = origin
	velocity = speed
	rotation = speed.angle()
	damage = amount
	if texture:
		custom_art = true
		blade = Sprite2D.new()
		blade.texture = texture
		add_child(blade)
		return
	var flat := kind == &"horizontal"
	var size := Vector2(138, 72) if flat else Vector2(110, 140)
	if kind == &"volley":
		size = Vector2(83, 82)
	var offset := Vector2(-size.x * (0.44 if flat else 0.31), 0)
	blade = FX.light(self, FX.STREAK if flat else FX.MOON, offset, size)
	var flare := FX.light(self, FX.STREAK, Vector2(-36, 0), Vector2(90, 20))
	flare.modulate.a = 0.6

## 长条剑气刚出手时，尾部尚未越过发射者，不能扫到身后的敌人。
func forward_part(area: Rect2) -> Rect2:
	if kind != &"horizontal" or not attack_box or attack_box.shape != AttackBox.Shape.RECTANGLE:
		return area
	if facing > 0:
		var right := area.end.x
		area.position.x = maxf(area.position.x, launch_x)
		area.size.x = maxf(0, right - area.position.x)
	else:
		area.size.x = maxf(0, minf(area.end.x, launch_x) - area.position.x)
	return area

func advance(dt: float, effects: FX) -> void:
	var last := age
	age += dt
	position += velocity * dt
	blade.rotation = sin(age * 34) * 0.045
	blade.modulate.a = 0.88 + 0.12 * cos(age * 43)
	if not custom_art and int(age * 20) != int(last * 20):
		effects.petals(get_parent(), position - velocity.normalized() * 32, 1, -velocity * 0.035)
		if kind == &"vertical":
			effects.burst(get_parent(), position + Vector2(0, 51), Vector2(26, 12), 0)

func _draw() -> void:
	if custom_art:
		return
	var radius := 24.0 if ultimate else 42.0
	if kind == &"horizontal":
		draw_line(Vector2(-94, 0), Vector2.ZERO, Color("92052ddd"), 8)
	else:
		draw_arc(Vector2(-radius, 0), radius, -1.35, 1.35, 32, Color("a30032df"), 8)
