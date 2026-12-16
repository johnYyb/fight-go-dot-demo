shader_type canvas_item;

varying float world_x;
varying vec4 tint;

void vertex() {
	world_x = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).x;
	tint = COLOR;
}

void fragment() {
	vec2 p = floor(UV * vec2(640.0, 360.0));
	// Keep the towers and battlements on the gameplay plane.
	float wall = 216.0;
	if (abs(p.x - 193.0) < 14.0 || abs(p.x - 322.0) < 14.0 || abs(p.x - 448.0) < 15.0) {
		wall = 200.0;
	}
	float left = p.y < 24.0 ? 98.0 : (p.y < 159.0 ? 91.0 : 96.0);
	float right = p.y < 24.0 ? 553.0 : (p.y < 159.0 ? 562.0 : 560.0);
	if (p.y >= 185.0) {
		left = p.y < 205.0 ? 100.0 : 119.0;
		right = p.y < 205.0 ? 548.0 : 536.0;
	}
	vec2 sample_uv = UV;
	if (p.x >= left && p.x < right && p.y < wall) {
		float scroll = world_x - SCREEN_UV.x * 640.0;
		// Mirror only the mountain edge, never the castle or sun.
		float x = SCREEN_UV.x * 470.0 + 12.0 + clamp(scroll * 0.03, 0.0, 58.0);
		sample_uv.x = (104.0 + abs(x - 104.0)) / 640.0;
		sample_uv.y *= 0.915;
	}
	vec3 base = texture(TEXTURE, sample_uv).rgb;
	float light = dot(base, vec3(0.299, 0.587, 0.114));
	vec3 dusk = mix(vec3(0.048, 0.042, 0.15), vec3(0.11, 0.48, 0.54), smoothstep(0.10, 0.66, light));
	dusk = mix(dusk, vec3(1.0, 0.70, 0.40), smoothstep(0.62, 0.95, light));
	vec3 scene = mix(base * vec3(0.74, 0.84, 1.0), dusk, 0.55);
	float ray = world_x * 0.032 + p.y * 0.023;
	float shafts = pow(max(0.0, sin(ray) * 0.5 + 0.5), 5.0) + 0.38 * pow(abs(cos(ray * 2.7)), 8.0);
	scene += vec3(0.22, 0.19, 0.10) * shafts * (1.0 - smoothstep(30.0, 278.0, p.y));
	vec2 edge = SCREEN_UV * 2.0 - 1.0;
	scene *= 1.0 - 0.27 * dot(edge, edge);
	COLOR = vec4(scene, 1.0) * tint;
}
