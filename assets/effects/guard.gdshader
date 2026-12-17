shader_type canvas_item;
render_mode unshaded;

uniform bool parry = false;
uniform float age = 0.0;

float band(float d, float width) {
	return 1.0 - smoothstep(width - 0.4, width + 0.4, abs(d));
}

void fragment() {
	vec2 p = UV * vec2(80.0, 128.0) - vec2(0.0, 64.0);
	float pulse = 0.5 + 0.5 * sin(age * 4.0);
	float flare = 1.0 - smoothstep(0.0, 0.18, age);
	vec3 shadow = parry ? vec3(0.9, 0.23, 0.025) : vec3(0.10, 0.22, 0.85);
	vec3 light = parry ? vec3(1.0, 0.76, 0.15) : vec3(0.12, 0.85, 1.0);
	vec3 core = parry ? vec3(1.0, 1.0, 0.79) : vec3(0.85, 1.0, 1.0);

	// The two circles meet at the tips, leaving the fighter visible through the hollow.
	vec2 q = p - vec2(4.0, 0.0);
	float radius = 51.0 + 2.0 * flare;
	float outer = length(q) - radius;
	float inner = length(q + vec2(20.0, 0.0)) - length(vec2(radius, 20.0));
	float edge = max(outer, -inner);
	float along = atan(q.y, max(q.x, 0.01));
	float sweep = pow(0.5 + 0.5 * cos(4.0 * along + age * 5.0), 8.0);
	float facet = clamp(inner / max(inner - outer, 0.1), 0.0, 1.0);
	float body = 1.0 - smoothstep(-0.45, 0.45, edge);
	float halo = exp(-max(edge, 0.0) * 0.24) * (0.28 + 0.12 * pulse + 0.15 * flare);
	halo *= smoothstep(0.0, 13.0, p.x) * (1.0 - smoothstep(54.0, 64.0, abs(p.y)));
	vec3 tint = mix(shadow, light, facet);
	tint = mix(tint, core, smoothstep(0.68, 0.96, facet) + 0.24 * sweep * (1.0 - facet));
	float rim = band(edge, 0.65);
	float wing = band(outer - 4.0, 0.78) * smoothstep(0.14, 0.32, abs(along))
		* (1.0 - smoothstep(0.65, 1.20, abs(along)));
	float shine = max(rim, wing * (0.65 + 0.35 * sweep));
	float alpha = max(halo, body * (0.60 + 0.36 * facet + 0.15 * sweep));
	vec3 color = mix(light, tint, body);

	// A faceted jewel anchors the middle of the crescent.
	vec2 gem = abs(q - vec2(radius - 2.0, 0.0));
	float diamond = gem.x + gem.y * 0.54;
	float bezel = 1.0 - smoothstep(6.9, 7.6, diamond);
	color = mix(color, shadow, bezel);
	color = mix(color, light, 1.0 - smoothstep(4.0, 4.8, diamond));
	shine = max(shine * (1.0 - bezel), max(band(diamond - 6.7, 0.65), 1.0 - smoothstep(1.8, 2.8, diamond)));
	float star = max(0.0, 1.0 - gem.x * gem.y * 0.8) * (1.0 - smoothstep(2.0, 14.0, length(gem)));
	shine = max(shine, star * (0.45 + pulse * 0.4 + flare));
	COLOR = vec4(mix(color, core, min(1.0, shine)), min(1.0, max(max(alpha * 0.65, bezel), shine)));
}
