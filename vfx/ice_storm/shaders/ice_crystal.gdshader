shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 core_color : source_color = vec4(0.18, 0.58, 0.92, 0.88);
uniform vec4 surface_color : source_color = vec4(0.64, 0.90, 1.0, 0.84);
uniform vec4 rim_color : source_color = vec4(0.88, 0.97, 1.0, 1.0);
uniform vec4 emission_color : source_color = vec4(0.16, 0.56, 1.0, 1.0);
uniform float emission_energy : hint_range(0.0, 2.0) = 0.44;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.10;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.12;
uniform float specular_val : hint_range(0.0, 1.0) = 0.85;
uniform float fresnel_power : hint_range(0.5, 6.0) = 2.4;

varying float v_local_y;

void vertex() {
	v_local_y = VERTEX.y;
}

void fragment() {
	// Uses true hard face normals from flat-shaded ArrayMesh geometry (no dFdx/dFdy).
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);

	float ndotv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, fresnel_power);

	// Facet sheen & refraction-like internal highlight driven by hard face normal.
	vec3 pseudo_refract_dir = normalize(n + v * 0.42);
	float facet_catch = pow(clamp(dot(pseudo_refract_dir, normalize(vec3(0.32, 0.86, 0.39))), 0.0, 1.0), 3.0);
	float facet_contrast = clamp(abs(dot(n, vec3(0.65, 0.35, -0.67))), 0.0, 1.0);

	// Vertical frost gradient: deeper glacial blue at root, crisp luminous ice at tip.
	float tip_factor = clamp(v_local_y / 2.4, 0.0, 1.0);
	vec3 base_ice = mix(core_color.rgb, surface_color.rgb, 0.35 + tip_factor * 0.65);

	// Combine facet contrast, refraction-like highlight, and Fresnel rim.
	vec3 col = mix(base_ice, rim_color.rgb, clamp(fresnel * 0.62 + facet_catch * 0.38, 0.0, 1.0));
	col *= (0.86 + facet_contrast * 0.28);

	ALBEDO = col;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	SPECULAR = specular_val;
	EMISSION = emission_color.rgb * (emission_energy + fresnel * 0.32 + facet_catch * 0.26);
	ALPHA = clamp(mix(core_color.a, rim_color.a, fresnel * 0.5 + tip_factor * 0.2), 0.0, 1.0);
}
