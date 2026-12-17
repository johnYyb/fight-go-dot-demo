extends "res://hero_rig.gd"

const PARTS = preload("res://heroes/sword/assets/parts.png")
const STRIDE := 1040.0
const THIGH := 260.0
const SHIN := 300.0
var hips: Bone2D
var spine: Bone2D
var head: Bone2D
var hair: Bone2D
var skirt: Bone2D
var fabric := Polygon2D.new()
var arm: Bone2D
var elbow: Bone2D
var wrist: Bone2D
var far_arm: Bone2D
var legs: Array[Bone2D] = []
var clock := 0.0
var phase := 0.0
var flow := 0.0
var lean := 0.0
var landing := 0.0
var was_airborne := false
var parts: Array[Sprite2D] = []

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

func _part(joint: Bone2D, rect: Rect2, pivot: Vector2, factor: float, depth: int) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = PARTS
	part.region_enabled = true
	part.region_rect = rect
	part.region_filter_clip_enabled = true
	part.centered = false
	part.offset = rect.position - pivot
	part.scale = Vector2.ONE * factor
	part.z_index = depth
	joint.add_child(part)
	parts.append(part)
	return part

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hips = _bone(self, "Hips", Vector2(0, -640), 100)
	spine = _bone(hips, "Spine", Vector2.ZERO, 340)
	_part(spine, Rect2(390, 60, 300, 390), Vector2(548, 510), 0.79, 4)
	head = _bone(spine, "Head", Vector2(-22, -320), 170)
	_part(head, Rect2(17, 132, 348, 346), Vector2(177, 489), 0.54, 5)
	hair = _bone(head, "Hair", Vector2(-53, -102), 570)
	_part(hair, Rect2(710, 21, 320, 763), Vector2(954, 73), 0.87, 1)
	skirt = _bone(hips, "Skirt", Vector2.ZERO, 690)
	var uv := PackedVector2Array()
	var panels: Array[PackedInt32Array] = []
	for row in 15:
		var y := 710 + row * 55
		uv.append(Vector2(6, y))
		uv.append(Vector2(446, y))
		var i := row * 2
		if row > 0:
			panels.append(PackedInt32Array([i - 2, i - 1, i + 1, i]))
	fabric.texture = PARTS
	fabric.uv = uv
	fabric.polygon = uv
	fabric.polygons = panels
	fabric.z_index = 6
	skirt.add_child(fabric)
	arm = _bone(spine, "SwordArm", Vector2(-78, -264), 353)
	_part(arm, Rect2(620, 710, 103, 210), Vector2(671, 770), 1.06, 7)
	elbow = _bone(arm, "Elbow", Vector2(-6, 143), 146)
	_part(elbow, Rect2(623, 889, 96, 154), Vector2(665, 905), 1.06, 7)
	wrist = _bone(elbow, "Wrist", Vector2(37, 137), 510)
	_part(wrist, Rect2(448, 1001, 327, 479), Vector2(700, 1034), 1.06, 7)
	far_arm = _bone(spine, "FarArm", Vector2(35, -257), 326)
	_part(far_arm, Rect2(621, 715, 97, 328), Vector2(671, 770), 1.04, 2).modulate = Color("bb8790")
	_part(far_arm, Rect2(468, 774, 110, 140), Vector2(472, 538), 1.04, 2).modulate = Color("bb8790")
	for index in 2:
		var thigh := _bone(hips, "Leg%d" % index, Vector2.ZERO, THIGH)
		var shin := _bone(thigh, "Knee", Vector2(0, THIGH), SHIN)
		var foot := _bone(shin, "Ankle", Vector2(0, SHIN), 80)
		var depth := 3 + index
		var tint := Color("ac8094") if index == 0 else Color.WHITE
		_part(thigh, Rect2(840, 796, 150, 272), Vector2(912, 814), 1.08, depth).modulate = tint
		_part(shin, Rect2(840, 1026, 150, 350), Vector2(929, 1050), 1.0, depth).modulate = tint
		_part(foot, Rect2(842, 1326, 177, 157), Vector2(913, 1352), 0.68, depth).modulate = tint
		legs.append(thigh)
	advance(0, 0)

func _drape(run: float) -> void:
	var vertices := fabric.uv
	var knee_x := 0.0
	for thigh in legs:
		knee_x = maxf(knee_x, -sin(thigh.rotation) * THIGH)
	for i in vertices.size():
		var point := (vertices[i] - Vector2(291, 725)) * 0.96
		var v := float(i >> 1) / 14.0
		if i % 2 == 1:
			var fold := sin(PI * v)
			point.x += run * (knee_x + 38) * fold * fold
		else:
			point.x -= flow * 110 * v
		point.y -= flow * v * (54 + 21 * sin(phase * TAU * 2 - v * 3))
		vertices[i] = point
	fabric.polygon = vertices

func _step(thigh: Bone2D, cycle: float, run: float, stance: float) -> void:
	# During contact the foot travels backwards at exactly the ground speed.
	var swing := clampf((cycle - 0.36) / 0.64, 0, 1)
	var x := STRIDE * (0.18 - cycle + smoothstep(0, 1, swing))
	var rise := sin(PI * swing)
	var goal := Vector2(lerpf(stance, x, run), -80 - run * rise * (130 + 56 * cos(PI * swing)))
	var delta := goal - hips.position
	var distance := minf(delta.length(), THIGH + SHIN)
	var bend := acos(clampf((distance * distance - THIGH * THIGH - SHIN * SHIN) / (2 * THIGH * SHIN), -1, 1))
	thigh.rotation = delta.angle() - PI / 2 - atan2(SHIN * sin(bend), THIGH + SHIN * cos(bend))
	var shin: Bone2D = thigh.get_child(0)
	shin.rotation = bend
	var foot: Bone2D = shin.get_child(0)
	foot.rotation = -thigh.rotation - bend + run * rise * (0.48 + 0.55 * cos(PI * swing))

func locomotion(dt: float, travel: float, altitude: float) -> void:
	if altitude > 0 or was_airborne or landing > 0:
		combat(dt, &"jump" if altitude > 0 else &"idle", 0, 0, altitude, 0)
	else:
		advance(dt, travel * STRIDE / (90 * dt) if dt > 0 else 0.0)

func advance(dt: float, speed: float) -> void:
	elbow.rotation = 0
	wrist.rotation = 0
	far_arm.scale.y = 1
	skirt.scale.y = 1
	clock += dt
	phase = fposmod(phase + dt * speed / STRIDE, 1)
	var run := clampf(speed / 1950, 0, 1)
	lean = lerpf(lean, run, 1 - exp(-18 * dt))
	flow = lerpf(flow, lean, 1 - exp(-8 * dt))
	var breath := sin(clock * 3.4)
	var stride := sin(phase * TAU)
	var bounce := sin(phase * TAU * 2 - 0.45)
	hips.position.y = -628 + lerpf(3 * breath, 27 + 19 * bounce, run)
	spine.rotation = 0.05 + 0.31 * lean + 0.012 * breath + run * 0.025 * bounce
	head.rotation = -0.68 * spine.rotation + 0.015 * sin(clock * 3)
	arm.rotation = 0.08 + lean * 0.25 + run * 0.24 * stride + 0.028 * breath
	far_arm.rotation = -0.23 - lean * 0.44 - run * 0.42 * stride
	hair.rotation = 0.13 + flow * 0.65 + 0.048 * sin(clock * 3.4 - 1) + flow * 0.065 * bounce
	skirt.position = Vector2(12, -117).rotated(spine.rotation)
	skirt.rotation = 0.025 + flow * 0.115 + 0.019 * breath + run * 0.052 * stride
	_step(legs[0], fposmod(phase + 0.5, 1), run, -70)
	_step(legs[1], phase, run, 48)
	_drape(run)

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
	var aim := 0.0 if thrust else lerpf(-0.42, 0.67, arc) * (1 if high else -1)
	wrist.rotation = lerp_angle(0, aim - 2.19 - spine.rotation - arm.rotation - elbow.rotation, strike * (1 - settle))
	far_arm.rotation += weight * 0.9
	hair.rotation += 0.27 * weight
	skirt.rotation += 0.1 * weight
	return absf(weight)

func defense_duration(key: StringName) -> float:
	match key:
		&"guard_start": return 0.12
		&"guard": return 1.4
		&"guard_hit": return 0.19
		&"parry": return 0.17
	return 0.0

func combat(dt: float, key: StringName, t: float, elapsed: float, altitude: float, contact: float) -> void:
	advance(dt, 0)
	var air := smoothstep(0, 40, altitude)
	if was_airborne and altitude <= 0:
		landing = 1
	was_airborne = altitude > 0
	landing = maxf(0, landing - dt * 6)
	var crouch := 0.37 * landing
	var spread := 0.0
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
			wrist.rotation = (aim - 2.19 - spine.rotation - arm.rotation - elbow.rotation) * brace
			var grip := arm.transform * elbow.transform * wrist.transform * Vector2(20, 24)
			var reach := grip - far_arm.position
			far_arm.scale.y = lerpf(1.0, reach.length() / 310.0, brace)
			far_arm.rotation = lerp_angle(far_arm.rotation, reach.angle() - Vector2(40, 310 * far_arm.scale.y).angle(), brace)
			hair.rotation += brace * 0.14 + 0.45 * (repel + recoil)
		&"jump":
			spine.rotation += air * 0.24
			arm.rotation += air * 0.49
			far_arm.rotation -= air * 0.85
		&"dodge":
			crouch = sin(t * PI)
			spine.rotation += 0.88 * crouch
			arm.rotation += 0.38 * crouch
			hair.rotation += 0.77 * crouch
			spread = crouch
		&"attack1", &"attack2", &"attack3", &"horizontal", &"vertical":
			spread = _swing(key, t, contact)
			crouch += spread * 0.48
		&"barrage", &"finish":
			var volley := 0.0
			var recoil := 0.0
			var wind := 0.0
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
						wind = smoothstep(start - 0.37, start, elapsed)
						slam = smoothstep(start + minf(0.04, (end - start) * 0.5), end, elapsed)
						var recovery := current_skill.duration - end
						if recovery > 0:
							recover = 1 - smoothstep(end + minf(0.1, recovery * 0.5), current_skill.duration, elapsed)
			spine.rotation += 0.28 * volley + (-0.22 * wind + 0.83 * slam) * recover
			arm.rotation -= (1.34 + 0.24 * recoil) * volley + (2.88 * wind - 1.64 * slam) * recover
			elbow.rotation -= 0.36 * air
			wrist.rotation -= 0.25 * volley + 0.84 * wind * recover
			crouch = 0.87 * slam * recover
			spread = crouch
		&"hurt":
			spine.rotation -= 0.38 * sin(t * PI)
			arm.rotation -= 0.52 * sin(t * PI)
		&"death":
			crouch = smoothstep(0, 0.48, t)
			spine.rotation += crouch * 0.92
			arm.rotation += crouch * 0.42
			spread = crouch
	head.rotation = -0.62 * spine.rotation
	hair.rotation += air * 0.42
	hips.position.y += 180 * crouch
	skirt.position = Vector2(12, -117).rotated(spine.rotation)
	skirt.scale.y = 1 - 0.34 * crouch
	skirt.rotation += 0.31 * (air + crouch)
	_step(legs[0], 0.61, air, -70 - 198 * spread)
	_step(legs[1], 0.08, air, 48 + 180 * spread)
	_drape(maxf(air, spread))

func echo() -> void:
	var ghost := Node2D.new()
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_parent().add_child(ghost)
	ghost.top_level = true
	ghost.global_transform = global_transform
	ghost.modulate = Color(echo_color, 0.32)
	ghost.z_index = -17
	var layers: Array[Node2D] = [fabric]
	layers.append_array(parts)
	for part in layers:
		var copy := part.duplicate() as Node2D
		ghost.add_child(copy)
		copy.global_transform = part.global_transform
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.13)
	tween.tween_callback(ghost.queue_free)
