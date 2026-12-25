shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 rune_color : source_color = vec4(0.38, 0.80, 1.0, 0.92);
uniform vec4 accent_color : source_color = vec4(0.82, 0.96, 1.0, 1.0);
uniform float emission_strength : hint_range(0.0, 2.0) = 0.88;
uniform float fresnel_boost : hint_range(0.0, 1.0) = 0.25;
uniform float pulse_speed : hint_range(0.0, 4.0) = 1.2;

// Safe smoothstep band (always edge0 < edge1 per GLSL spec).
float band(float value, float inner_edge, float outer_edge, float feather) {
	float enter = smoothstep(inner_edge - feather, inner_edge + feather, value);
	float exit = smoothstep(outer_edge - feather, outer_edge + feather, value);
	return clamp(enter - exit, 0.0, 1.0);
}

// Sharp line centered at target_val with half-width.
float stroke(float value, float target_val, float half_width, float feather) {
	float d = abs(value - target_val);
	return 1.0 - smoothstep(half_width, half_width + feather, d);
}

// Procedural geometric rune glyph inside each of the 12 radial sectors.
float rune_glyph(vec2 local_p, float sector_id) {
	// local_p.x in [-0.5, 0.5], local_p.y in [-0.5, 0.5]
	float g = 0.0;
	// Central spine stroke
	g += stroke(local_p.x, 0.0, 0.055, 0.03) * (1.0 - smoothstep(0.32, 0.38, abs(local_p.y)));
	// Vary diagonal & cross strokes by sector index so glyphs feel distinct
	float v = mod(sector_id, 4.0);
	if (v < 0.5) {
		g += stroke(local_p.y - local_p.x * 0.75, 0.14, 0.045, 0.025) * step(abs(local_p.x), 0.28);
		g += stroke(local_p.y + local_p.x * 0.65, -0.14, 0.045, 0.025) * step(abs(local_p.x), 0.26);
	} else if (v < 1.5) {
		g += stroke(local_p.y, 0.16, 0.045, 0.025) * step(abs(local_p.x), 0.28);
		g += stroke(local_p.y + abs(local_p.x) * 0.9, 0.06, 0.045, 0.025) * step(abs(local_p.x), 0.28);
	} else if (v < 2.5) {
		g += stroke(local_p.y - abs(local_p.x) * 0.85, -0.05, 0.045, 0.025) * step(abs(local_p.x), 0.28);
		g += stroke(local_p.x, 0.18, 0.04, 0.025) * step(abs(local_p.y), 0.26);
	} else {
		g += stroke(local_p.y - local_p.x * 0.95, 0.0, 0.045, 0.025) * step(abs(local_p.x), 0.28);
		g += stroke(local_p.y, -0.22, 0.04, 0.025) * step(abs(local_p.x), 0.22);
		g += stroke(local_p.y, 0.22, 0.04, 0.025) * step(abs(local_p.x), 0.22);
	}
	return clamp(g, 0.0, 1.0);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float a = atan(uv.y, uv.x);

	// Soft circular clip to guarantee zero opaque quad corners.
	float circle_clip = 1.0 - smoothstep(0.96, 0.995, r);

	// Outer double boundary rings
	float ring_outer = band(r, 0.885, 0.915, 0.008);
	float ring_inner = band(r, 0.720, 0.748, 0.008);
	float hairline = band(r, 0.935, 0.946, 0.006) * 0.55;

	// 12 radial sector dividers + compass ticks
	float sector_angle = TAU / 12.0;
	float sector_phase = (a + PI) / sector_angle;
	float sector_idx = floor(sector_phase);
	float sector_local_x = fract(sector_phase) - 0.5;
	float divider_dist = abs(sector_local_x) * sector_angle * r;
	float dividers = (1.0 - smoothstep(0.007, 0.015, divider_dist)) * band(r, 0.748, 0.885, 0.006);

	// 24 outer compass ticks
	float tick_phase = abs(fract((a + PI) / (TAU / 24.0)) - 0.5) * (TAU / 24.0) * r;
	float ticks = (1.0 - smoothstep(0.006, 0.014, tick_phase)) * band(r, 0.915, 0.962, 0.005);

	// 12 procedural rune glyphs between r=0.76 and r=0.875
	float radial_local_y = (r - 0.816) / 0.115;
	float glyph_box = step(abs(radial_local_y), 0.45) * step(abs(sector_local_x), 0.36);
	float glyphs = rune_glyph(vec2(sector_local_x, radial_local_y), sector_idx) * glyph_box;

	// Six-pointed energy arcs & subtle wave lattice inside outer ring
	float star_r = 0.625 + 0.085 * cos(a * 6.0);
	float energy_star = stroke(r, star_r, 0.007, 0.008) * 0.72;
	float arc_wave = stroke(r, 0.640 - 0.055 * cos(a * 6.0), 0.005, 0.007) * 0.42;

	// 12 anchor diamond nodes around ring_inner
	float node_r = 0.734;
	float node_ang = (sector_idx + 0.5) * sector_angle - PI;
	vec2 node_pos = vec2(cos(node_ang), sin(node_ang)) * node_r;
	float node_glow = 1.0 - smoothstep(0.010, 0.032, length(uv - node_pos));

	// Fresnel rim shimmer for angled isometric view
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.2) * fresnel_boost;
	float pulse = 0.92 + 0.08 * sin(TIME * pulse_speed + a * 3.0);

	float primary_mask = clamp(ring_outer + ring_inner + hairline + dividers * 0.75 + ticks * 0.7 + glyphs * 0.95 + energy_star + arc_wave, 0.0, 1.0);
	float final_mask = clamp((primary_mask + node_glow * 0.85) * circle_clip, 0.0, 1.0);

	vec3 col = mix(rune_color.rgb, accent_color.rgb, clamp(glyphs * 0.55 + node_glow * 0.8 + fresnel, 0.0, 1.0));
	ALBEDO = col * emission_strength * pulse;
	ALPHA = final_mask * rune_color.a;
}
