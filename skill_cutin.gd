extends CanvasLayer

const Data = preload("res://cutin_data.gd")
var config: Data
var owns_pause := false
var banner := Control.new()
var elapsed := 0.0
var portrait := Sprite2D.new()
var title := Label.new()

func _init(data: Data, skill_title: String) -> void:
	config = data
	title.text = config.title if not config.title.is_empty() else skill_title

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED if config.pause_combat else Node.PROCESS_MODE_PAUSABLE
	banner.size = Vector2(256, 100)
	banner.position = config.position
	add_child(banner)
	portrait.texture = config.portrait
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	banner.modulate.a = 0
	banner.add_child(portrait)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Microsoft YaHei", "Noto Sans CJK SC"])
	title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", config.font_size)
	title.add_theme_color_override("font_color", config.title_color)
	title.add_theme_constant_override("outline_size", 3)
	title.modulate.a = 0
	banner.add_child(title)
	if config.pause_combat and not get_tree().paused:
		owns_pause = true
		get_tree().paused = true

func _exit_tree() -> void:
	_resume()

func _resume() -> void:
	if owns_pause:
		owns_pause = false
		get_tree().paused = false

func _physics_process(dt: float) -> void:
	elapsed += dt
	var t := minf(1.0, elapsed / config.duration)
	var enter := smoothstep(0, 0.2, t)
	var leave := smoothstep(0.76, 1, t)
	portrait.scale = Vector2.ONE * config.portrait_scale
	portrait.position = config.portrait_center
	title.position = config.title_offset
	match config.animation:
		Data.Style.SLIDE_FADE:
			portrait.scale *= 1.0 + 0.08 * t
			portrait.position.x += -42 * (1 - enter) + 14 * t + 24 * leave
			title.position.x += 38 * (1 - smoothstep(0.08, 0.4, t))
		Data.Style.ZOOM_FADE:
			portrait.scale *= lerpf(0.75, 1.0, enter) + 0.1 * leave
	portrait.modulate = Color(1.4, 1.25, 1.15).lerp(Color.WHITE, enter)
	title.modulate.a = smoothstep(0.08, 0.32, t)
	banner.modulate.a = enter * (1 - leave)
	if t >= 1:
		_resume()
		queue_free()
