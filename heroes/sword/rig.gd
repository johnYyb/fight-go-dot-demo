extends "res://hero_rig.gd"

const PARTS = preload("res://heroes/sword/assets/parts.png")
const Visual = preload("res://hero_visual.gd")
const STRIDE := 90.0
const THIGH := 44.0
const SHIN := 50.0
const HEEL := 15.0
const SEGMENT := 29.0
const BLADE_ANGLE := 2.10
const ART_SCALE := 0.5
const HAIR_RECT := Rect2(90, 0, 52, 118)
const SKIRT_RECT := Rect2(144, 0, 76, 127)
var hips: Bone2D
var spine: Bone2D
var head: Bone2D
var hair: Array[Bone2D]
var train: Array[Bone2D]
var hem: Array[Bone2D]
var locks: Polygon2D
var dress: Polygon2D
var arm: Bone2D
var elbow: Bone2D
var wrist: Bone2D
var far_arm: Bone2D
var far_elbow: Bone2D
var legs: Array[Bone2D] = []
var clock := 0.0
var phase := 0.0
var flow := 0.0
var lean := 0.0
var landing := 0.0
var last_height := 0.0
var stride_weight := 0.0
var in_preview := false

func _bone(parent: Node2D, label: String, pivot: Vector2, length: float) -> Bone2D:
	var joint := Bone2D.new()
	joint.name = label
	joint.position = pivot
	joint.set_autocalculate_length_and_angle(false)
	joint.length = length
	joint.bone_angle = PI / 2
	joint.rest = joint.transform
	parent.add_child(joint)
	return joint

func _part(joint: Bone2D, rect: Rect2, pivot: Vector2, depth: int) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = PARTS
	part.region_enabled = true
	part.region_rect = rect
	part.region_filter_clip_enabled = true
	part.centered = false
	part.offset = -pivot
	part.z_index = depth
	joint.add_child(part)
	return part

func _chain(parent: Bone2D, label: String, pivot: Vector2) -> Array[Bone2D]:
	var chain: Array[Bone2D] = [_bone(parent, label, pivot, SEGMENT)]
	for i in range(1, 4):
		chain.append(_bone(chain[-1], label + str(i), Vector2(0, SEGMENT), SEGMENT))
	return chain

func _strip(parent: Bone2D, rect: Rect2, depth: int) -> Polygon2D:
	var mesh := Polygon2D.new()
	mesh.name = "Fabric"
	mesh.texture = PARTS
	mesh.z_index = depth
	var uv := PackedVector2Array()
	var panels: Array[PackedInt32Array] = []
	for row in 13:
		var y := rect.size.y * row / 12.0
		for side in 2:
			uv.append(rect.position + Vector2(side * rect.size.x, y))
		if row > 0:
			var j := row * 2
			panels.append(PackedInt32Array([j - 2, j - 1, j + 1, j]))
	mesh.uv = uv
	mesh.polygons = panels
	parent.add_child(mesh)
	return mesh

func _skin_edge(points: PackedVector2Array, side: int, chain: Array[Bone2D], pivot: Vector2) -> void:
	# 在父骨骼局部空间混合相邻骨骼，镜像、预览缩放和残影共用同一份变形结果。
	var segment := 0
	var base := chain[0].transform
	for i in range(side, points.size(), 2):
		var point := points[i] - pivot
		var progress := clampf(point.y / SEGMENT - 0.5, 0, chain.size() - 1)
		while segment < floori(progress):
			segment += 1
			base = base * chain[segment].transform
		point.y -= segment * SEGMENT
		if segment + 1 < chain.size():
			var next := chain[segment + 1].transform * (point - Vector2(0, SEGMENT))
			point = point.lerp(next, progress - segment)
		points[i] = base * point

func _deform(mesh: Polygon2D, pivot: Vector2, back: Array[Bone2D], front: Array[Bone2D]) -> void:
	var points := mesh.uv
	_skin_edge(points, 0, back, pivot)
	_skin_edge(points, 1, front, pivot)
	mesh.polygon = points

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var visual := get_parent() as Visual
	in_preview = visual != null and visual.preview
	hips = _bone(self, "Hips", Vector2(0, -103), 16)
	spine = _bone(hips, "Spine", Vector2.ZERO, 54)
	_part(spine, Rect2(42, 0, 46, 59), Vector2(24, 65), 4)
	head = _bone(spine, "Head", Vector2(-3, -54), 32)
	_part(head, Rect2(0, 0, 40, 42), Vector2(19, 39), 5)
	hair = _chain(head, "Hair", Vector2(-9, -18))
	locks = _strip(head, HAIR_RECT, 1)
	train = _chain(hips, "Skirt", Vector2(2, -19))
	hem = _chain(hips, "Hem", Vector2(2, -19))
	dress = _strip(hips, SKIRT_RECT, 6)
	arm = _bone(spine, "SwordArm", Vector2(-13, -44), 24)
	_part(arm, Rect2(222, 0, 22, 42), Vector2(11, 12), 7)
	elbow = _bone(arm, "Elbow", Vector2(-1, 24), 24)
	_part(elbow, Rect2(246, 0, 22, 32), Vector2(10, 5), 7)
	wrist = _bone(elbow, "Wrist", Vector2(6, 23), 102)
	_part(wrist, Rect2(246, 70, 76, 112), Vector2(61, 8), 7)
	far_arm = _bone(spine, "FarArm", Vector2(6, -43), 24)
	far_arm.modulate = Color("bb8790")
	_part(far_arm, Rect2(222, 0, 22, 42), Vector2(11, 12), 2)
	far_elbow = _bone(far_arm, "Elbow", Vector2(-1, 24), 24)
	_part(far_elbow, Rect2(246, 0, 22, 32), Vector2(10, 5), 2)
	_part(far_elbow, Rect2(270, 0, 20, 24), Vector2(-1, -20), 2)
	for index in 2:
		var thigh := _bone(hips, "Leg%d" % index, Vector2.ZERO, THIGH)
		var shin := _bone(thigh, "Knee", Vector2(0, THIGH), SHIN)
		var foot := _bone(shin, "Ankle", Vector2(0, SHIN), HEEL)
		var depth := 3 + index
		if index == 0:
			thigh.modulate = Color("ac8094")
		_part(thigh, Rect2(292, 0, 31, 53), Vector2(15, 5), depth)
		_part(shin, Rect2(326, 0, 30, 63), Vector2(17, 6), depth)
		_part(foot, Rect2(358, 0, 26, 24), Vector2(10, 7), depth)
		legs.append(thigh)
	locomotion(0, 0, 0)

func _drape(wind: float, lift: float, collapse := 0.0) -> void:
	var pulse := phase * TAU * 2
	var waist := Vector2(2, -19).rotated(spine.rotation * 0.65)
	var knee := maxf(-sin(legs[0].rotation), -sin(legs[1].rotation)) * THIGH
	var length_scale := clampf((-hips.position.y - waist.y - 10 - 16 * lift) / 117.0, 0.25, 1)
	var previous := spine.rotation + head.rotation
	for i in hair.size():
		var wave := 0.08 * sin(clock * 3.5 - i * 0.84) + flow * 0.21 * sin(pulse - i * 1.23)
		var angle := 0.17 + wind * (0.74 + 0.1 * i) + wave
		hair[i].rotation = angle - previous
		previous = angle
	# 只在腰部缩放一次，防止下摆的相邻面片在压低重心时交叉。
	for root_bone in [train[0], hem[0]]:
		root_bone.position = waist.lerp(Vector2(13, -3), collapse)
		root_bone.rotation = 1.39 * collapse
		root_bone.scale = Vector2(1 - 0.56 * collapse, lerpf(length_scale, 0.79, collapse))
	for i in range(1, train.size()):
		var ripple := sin(pulse - i * 1.2) * flow
		train[i].position.x = -9 * wind + 3 * ripple
		hem[i].position.x = maxf(knee - 14, 0) * (1.1 if i == 1 else -0.39) - wind * 3
	train[-1].rotation = 0.06 * sin(clock * 3) + wind * 0.08
	hem[-1].rotation = wind * 0.1
	_deform(locks, HAIR_RECT.position + Vector2(39, 10), hair, hair)
	_deform(dress, SKIRT_RECT.position + Vector2(48, 5), train, hem)

func _plant(thigh: Bone2D, goal: Vector2, roll: float) -> void:
	var delta := goal - hips.position
	var distance := minf(delta.length(), THIGH + SHIN)
	var bend := acos(clampf((distance * distance - THIGH * THIGH - SHIN * SHIN) / (2 * THIGH * SHIN), -1, 1))
	thigh.rotation = delta.angle() - PI / 2 - atan2(SHIN * sin(bend), THIGH + SHIN * cos(bend))
	var shin: Bone2D = thigh.get_child(0)
	shin.rotation = bend
	var foot: Bone2D = shin.get_child(0)
	foot.rotation = roll - thigh.rotation - bend

func _step(index: int, cycle: float) -> void:
	# 以实际移动距离抵消支撑脚位移；走路双脚交接，跑步留出腾空期。
	var support := lerpf(0.5, 0.34, lean)
	var swing := clampf((cycle - support) / (1.0 - support), 0, 1)
	var x := STRIDE / ART_SCALE * (support * 0.5 - cycle + smoothstep(0, 1, swing))
	var rise := sin(PI * swing)
	var lift := rise * lerpf(14.0, 32.0 + 16.0 * cos(PI * swing), lean)
	var roll := rise * (0.34 + lean * 0.6 + 0.54 * cos(PI * swing))
	var stance := -17.0 if index == 0 else 14.0
	_plant(legs[index], Vector2(lerpf(stance, x, stride_weight), -HEEL - lift * stride_weight), roll * stride_weight)

func locomotion(dt: float, travel: float, altitude: float) -> void:
	if altitude > 0:
		var falling := altitude < last_height
		_base_pose(dt, 0, altitude)
		var descent := 1.0 - smoothstep(0, 56, altitude) if falling else 0.0
		var rise := smoothstep(0, 45, altitude)
		spine.rotation += rise * 0.24
		head.rotation = -0.62 * spine.rotation + 0.1 * descent
		arm.rotation += rise * 0.49
		far_arm.rotation -= rise * 0.85
		_plant(legs[0], Vector2(-25 - 19 * rise, -HEEL - 36 * rise), rise)
		_plant(legs[1], Vector2(21 + 14 * rise, -HEEL - 22 * rise), rise * 0.28)
		_drape(0.28 + 0.47 * rise + descent, rise)
		return
	phase = fposmod(phase + travel / STRIDE, 1.0)
	var speed := travel / dt if dt > 0 else 0.0
	_base_pose(dt, speed, altitude)
	_step(0, fposmod(phase + 0.5, 1.0))
	_step(1, phase)
	_drape(flow, stride_weight * 0.2 + lean * 0.8)

func _base_pose(dt: float, speed: float, altitude: float) -> void:
	elbow.rotation = 0
	wrist.rotation = 0
	far_arm.scale.y = 1
	if last_height > 0 and altitude <= 0:
		landing = 1
	last_height = altitude
	landing = move_toward(landing, 0, dt * 9)
	clock += dt
	stride_weight = move_toward(stride_weight, 1 if speed > 0 else 0, dt * 14)
	lean = move_toward(lean, smoothstep(100, 165, speed), dt * 14)
	flow = lerpf(flow, 0.32 * stride_weight + 0.68 * lean, 1 - exp(-10 * dt))
	var breath := sin(clock * TAU / 1.8)
	var stride := cos(phase * TAU - 0.3) * stride_weight
	var pulse := phase * TAU * 2
	var height := lerpf(99 - 4 * cos(pulse), 96 - 6 * cos(pulse - 1.45), lean)
	hips.position.y = -lerpf(103 - 1.3 * breath, height, stride_weight) + 10 * landing
	spine.rotation = 0.07 + 0.08 * stride_weight + 0.25 * lean + 0.016 * breath + lean * 0.04 * sin(pulse)
	head.rotation = -0.8 * spine.rotation + 0.015 * sin(clock * 3)
	arm.rotation = 0.15 + 0.18 * lean + 0.22 * stride + 0.03 * breath
	elbow.rotation = -0.13 - 0.17 * stride_weight
	far_arm.rotation = -0.12 - lean * 0.41 - (0.43 + 0.4 * lean) * stride
	far_elbow.rotation = -0.14 - 0.42 * stride_weight - 0.53 * lean

func _swing(key: StringName, t: float, contact: float) -> float:
	var pull := smoothstep(0, contact - 0.17, t)
	var strike := smoothstep(contact - 0.17, contact, t)
	var settle := smoothstep(contact + 0.13, 1, t)
	var weight := (strike - 0.3 * (pull - strike)) * (1 - settle)
	var high := key in [&"attack1", &"horizontal"]
	var thrust := key == &"attack3"
	var arc := smoothstep(contact, contact + 0.2, t)
	spine.rotation += weight * (0.44 if thrust else 0.32)
	arm.rotation += (0.35 * pull - 2.04 * strike) * (1 - settle)
	elbow.rotation -= (0.94 * pull - 0.76 * strike) * (1 - settle)
	if not thrust:
		arm.rotation += (arc - 0.45) * (0.36 if high else -0.88) * weight
		elbow.rotation -= 0.24 * weight
	var aim := 0.12 if thrust else lerpf(-0.29, 0.57, arc) * (1 if high else -1)
	wrist.rotation = lerp_angle(0, aim - BLADE_ANGLE - spine.rotation - arm.rotation - elbow.rotation, strike * (1 - settle))
	far_arm.rotation += weight * 0.9
	return absf(weight)

func defense_duration(key: StringName) -> float:
	match key:
		&"guard_start": return 0.12
		&"guard": return 1.4
		&"guard_hit": return 0.19
		&"parry": return 0.17
	return 0.0

func combat(dt: float, key: StringName, t: float, elapsed: float, altitude: float, contact: float) -> void:
	if in_preview:
		# 卡片内为剑尖留出空间，收招时恢复站姿比例。
		var fit := smoothstep(0, 0.19, t) * (1 - smoothstep(0.78, 1, t))
		scale *= 1 - 0.5 * fit
		position = Vector2(-8, -43) * fit
	_base_pose(dt, 0, altitude)
	var air := smoothstep(0, 40, altitude)
	var crouch := 0.0
	var spread := 0.0
	var wind := flow + air * 0.52
	match key:
		&"guard_start", &"guard", &"guard_hit", &"parry":
			var brace := smoothstep(-0.2, 0.92, t) if key == &"guard_start" else 1.0
			var pulse := 1.0 - smoothstep(0.16, 1, t)
			var recoil := pulse if key == &"guard_hit" else 0.0
			var repel := pulse if key == &"parry" else 0.0
			spread = brace * 0.67
			crouch = brace * 0.34 + recoil * 0.25
			spine.rotation += 0.13 * brace - 0.32 * recoil + 0.30 * repel
			arm.rotation = lerpf(arm.rotation, -0.90 - repel * 0.52, brace)
			elbow.rotation = (-1.19 + repel * 0.68) * brace
			var aim := -0.75 - recoil * 0.34 + repel * 0.61
			wrist.rotation = (aim - BLADE_ANGLE - spine.rotation - arm.rotation - elbow.rotation) * brace
			var grip := arm.transform * elbow.transform * wrist.transform * Vector2(3, 4)
			var reach := grip - far_arm.position
			far_elbow.rotation *= 1 - brace
			far_arm.scale.y = lerpf(1.0, reach.length() / 52.0, brace)
			far_arm.rotation = lerp_angle(far_arm.rotation, reach.angle() - Vector2(6, 52 * far_arm.scale.y).angle(), brace)
			wind += brace * 0.14 + 0.45 * (repel + recoil)
		&"dodge":
			crouch = sin(t * PI)
			spine.rotation += 0.88 * crouch
			arm.rotation += 0.38 * crouch
			wind += crouch
			spread = crouch
		&"attack1", &"attack2", &"attack3", &"horizontal", &"vertical":
			spread = _swing(key, t, contact)
			crouch += spread * 0.48
			wind += spread * 0.56
		&"barrage", &"finish":
			var volley := 0.0
			var recoil := 0.0
			var windup := 0.0
			var slam := 0.0
			var recover := 1.0
			for event in current_skill.timeline:
				var start := (contact if event.start < 0 else event.start) * current_skill.duration
				match event.kind:
					SkillEvent.Kind.VOLLEY:
						var last := start + (event.landings.size() - 1) * event.interval
						volley = smoothstep(start - 0.21, start + 0.01, elapsed) - smoothstep(last + 0.03, last + 0.25, elapsed)
						recoil = sin((elapsed - start) * TAU / event.interval)
					SkillEvent.Kind.DASH:
						var end := (current_skill.active_end if event.end < 0 else event.end) * current_skill.duration
						windup = smoothstep(start - 0.37, start, elapsed)
						slam = smoothstep(start + minf(0.04, (end - start) * 0.5), end, elapsed)
						var recovery := current_skill.duration - end
						if recovery > 0:
							recover = 1 - smoothstep(end + minf(0.1, recovery * 0.5), current_skill.duration, elapsed)
			spine.rotation += 0.28 * volley + (-0.22 * windup + 0.83 * slam) * recover
			arm.rotation -= (1.34 + 0.24 * recoil) * volley + (2.88 * windup - 1.64 * slam) * recover
			elbow.rotation -= 0.36 * air
			wrist.rotation -= 0.25 * volley + 0.84 * windup * recover
			crouch = 0.87 * slam * recover
			spread = crouch
			wind += (0.35 * volley + 0.78 * slam) * recover
		&"hurt":
			spine.rotation -= 0.38 * sin(t * PI)
			arm.rotation -= 0.52 * sin(t * PI)
		&"death":
			var collapse := smoothstep(0, 0.48, t)
			hips.position.y = lerpf(hips.position.y, -22, collapse)
			spine.rotation = lerpf(spine.rotation, 1.42, collapse)
			head.rotation = -0.2 * collapse
			arm.rotation = lerpf(arm.rotation, -1.72, collapse)
			wrist.rotation = -1.68 * collapse
			_plant(legs[0], Vector2(lerpf(-17, -92, collapse), -HEEL), collapse)
			_plant(legs[1], Vector2(lerpf(14, -88, collapse), -HEEL), collapse * 0.8)
			_drape(1.24 * collapse, 0, collapse)
			return
	head.rotation = -0.62 * spine.rotation
	hips.position.y += 25 * crouch
	_plant(legs[0], Vector2(-17 - 29 * spread, -HEEL - 23 * air), 0.65 * air)
	_plant(legs[1], Vector2(14 + 28 * spread, -HEEL - 32 * air), 0.3 * air)
	_drape(minf(wind, 1.24), maxf(air, spread * 0.32))

func echo() -> void:
	# 蒙皮需要同一帧的完整骨架；只复制姿势，不实例化角色脚本。
	var ghost := Skeleton2D.new()
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ghost.texture_filter = texture_filter
	ghost.add_child(hips.duplicate(0))
	get_parent().add_child(ghost)
	ghost.top_level = true
	ghost.global_transform = global_transform
	ghost.modulate = Color(echo_color, 0.32)
	ghost.z_index = -17
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.13)
	tween.tween_callback(ghost.queue_free)
