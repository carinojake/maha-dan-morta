shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 seal_color : source_color = vec4(0.60, 0.90, 1.0, 0.95);
uniform vec4 core_color : source_color = vec4(0.90, 0.98, 1.0, 1.0);
uniform float emission_strength : hint_range(0.0, 2.0) = 0.95;
uniform float fresnel_boost : hint_range(0.0, 1.0) = 0.22;
uniform float pulse_speed : hint_range(0.0, 4.0) = 1.6;

float band(float value, float inner_edge, float outer_edge, float feather) {
	float enter = smoothstep(inner_edge - feather, inner_edge + feather, value);
	float exit = smoothstep(outer_edge - feather, outer_edge + feather, value);
	return clamp(enter - exit, 0.0, 1.0);
}

// Regular hexagon SDF
float hex_dist(vec2 p) {
	p = abs(p);
	float c = dot(p, normalize(vec2(1.0, 1.7320508)));
	return max(c, p.x);
}

// Equilateral triangle SDF pointing upward (+Y)
float tri_dist(vec2 p, float radius) {
	const float k = 1.7320508;
	p.x = abs(p.x) - radius;
	p.y = p.y + radius / k;
	if (p.x + k * p.y > 0.0) {
		p = vec2(p.x - k * p.y, -k * p.x - p.y) * 0.5;
	}
	p.x -= clamp(p.x, -2.0 * radius, 0.0);
	return -length(p) * sign(p.y);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float a = atan(uv.y, uv.x);

	float circle_clip = 1.0 - smoothstep(0.95, 0.995, r);

	// Framing circle & dashed energy orbit
	float outer_ring = band(r, 0.815, 0.848, 0.009);
	float dash_mask = step(0.42, fract((a + PI) / (TAU / 18.0)));
	float dashed_orbit = band(r, 0.720, 0.742, 0.007) * dash_mask * 0.65;

	// Hexagram Seal: two interlocking equilateral triangles
	float t1 = abs(tri_dist(uv, 0.67));
	float t2 = abs(tri_dist(vec2(uv.x, -uv.y), 0.67));
	float tri_stroke1 = 1.0 - smoothstep(0.011, 0.023, t1);
	float tri_stroke2 = 1.0 - smoothstep(0.011, 0.023, t2);
	float hexagram = clamp(tri_stroke1 + tri_stroke2, 0.0, 1.0);

	// Dual rotated hexagonal inner frames
	float h1 = hex_dist(uv);
	float hex_outer = band(h1, 0.585, 0.612, 0.009);

	float ca = cos(PI / 6.0);
	float sa = sin(PI / 6.0);
	vec2 uv_rot = vec2(uv.x * ca - uv.y * sa, uv.x * sa + uv.y * ca);
	float h2 = hex_dist(uv_rot);
	float hex_inner = band(h2, 0.365, 0.392, 0.009);

	// 6 radial frost crystal spokes
	float ray_mask = 1.0 - smoothstep(0.018, 0.055, abs(sin(a * 3.0)) * r);
	float rays = ray_mask * band(r, 0.12, 0.78, 0.02) * 0.62;

	// Luminous hexagonal center core
	float core_hex = band(h1, 0.135, 0.160, 0.010);
	float core_glow = (1.0 - smoothstep(0.02, 0.24, r)) * 0.55;

	// Subtle Fresnel & breathing pulse
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.0) * fresnel_boost;
	float pulse = 0.90 + 0.10 * sin(TIME * pulse_speed);

	float line_mask = clamp(outer_ring + dashed_orbit + hexagram * 0.95 + hex_outer * 0.85 + hex_inner * 0.80 + rays + core_hex * 0.9, 0.0, 1.0);
	float mask = clamp((line_mask + core_glow) * circle_clip, 0.0, 1.0);

	vec3 col = mix(seal_color.rgb, core_color.rgb, clamp(core_glow * 1.1 + hexagram * 0.35 + fresnel, 0.0, 1.0));
	ALBEDO = col * emission_strength * pulse;
	ALPHA = mask * seal_color.a;
}
