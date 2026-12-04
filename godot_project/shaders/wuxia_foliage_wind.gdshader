shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Upgraded Volumetric Radial-Normal Jiangnan Foliage Wind Shader
// - Softened inner-dark / outer-lush canopy volume shading hides crossed alpha-card boundaries
// - Natural Jiangnan mineral-jade willow & bamboo hue variation across world space
// - Warm translucent sunlit BACKLIGHT + subtle waxy leaf catchlight

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float alpha_scissor : hint_range(0.1, 0.9) = 0.38;
uniform float wind_speed : hint_range(0.2, 4.0) = 1.45;
uniform float wind_strength : hint_range(0.0, 0.45) = 0.14;
uniform vec3 tint_color : source_color = vec3(0.76, 0.86, 0.68);
uniform float saturation_boost : hint_range(0.5, 1.8) = 0.96;
uniform float value_scale : hint_range(0.5, 1.3) = 0.80;
uniform float backlight_strength : hint_range(0.0, 0.9) = 0.24;
uniform float roughness_val : hint_range(0.5, 1.0) = 0.82;

varying float v_tip_weight;
varying float v_canopy_ao;
varying float v_cluster_var;
varying vec3 v_radial_world_n;

void vertex() {
	float w = clamp(COLOR.r, 0.0, 1.0);
	float ao = (COLOR.g > 0.05) ? clamp(COLOR.g, 0.44, 1.0) : mix(0.62, 1.0, w);
	v_tip_weight = w;
	v_canopy_ao = ao;

	// Outward radial canopy normal blended with upward sky normal eliminates flat crossed-plane lighting seams
	vec3 radial_local = normalize(VERTEX - vec3(0.0, 3.1, 0.0) + vec3(0.0, 0.45, 0.0));
	vec3 blended_n = normalize(mix(radial_local, vec3(0.0, 1.0, 0.0), 0.36));
	v_radial_world_n = normalize((MODEL_MATRIX * vec4(blended_n, 0.0)).xyz);

	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_cluster_var = 0.5 + 0.5 * sin(world_pos.x * 0.31 + world_pos.z * 0.27 + world_pos.y * 0.55);

	float phase = TIME * wind_speed + world_pos.x * 0.45 + world_pos.z * 0.38;
	float gust = sin(phase) * 0.65 + sin(phase * 2.13 + world_pos.y * 0.7) * 0.35;
	float sway = gust * wind_strength * w * w;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.55;
	VERTEX.y -= abs(sway) * 0.16;
}

void fragment() {
	// Always use radial canopy normal (never flip backface normal -> seamless soft tree volume)
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(v_radial_world_n), 0.0)).xyz);

	vec4 tex = texture(albedo_tex, UV);
	float cam_dist = length(CAMERA_POSITION_WORLD - (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float eff_alpha = clamp(tex.a + 0.12 * smoothstep(14.0, 48.0, cam_dist) * step(0.08, tex.a), 0.0, 1.0);
	if (eff_alpha < alpha_scissor) {
		discard;
	}

	// Feather subtle leaf fringe darkening near alpha cutoff + richer inner-crown depth
	float edge_soft = smoothstep(alpha_scissor, min(0.95, alpha_scissor + 0.24), eff_alpha);
	vec3 mineral_shift = mix(vec3(0.90, 0.98, 0.90), vec3(1.08, 1.04, 0.88), v_cluster_var);
	vec3 col = tex.rgb * tint_color * mineral_shift * value_scale;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = clamp(mix(vec3(luma), col, saturation_boost), vec3(0.0), vec3(1.0));
	// Inner-dark to outer-bright volumetric crown shading
	float vol_shade = mix(0.46, 1.12, smoothstep(0.44, 1.0, v_canopy_ao)) * mix(0.84, 1.04, edge_soft);
	col *= vol_shade;

	ALBEDO = col;
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
	SPECULAR = 0.14;
	RIM = 0.18 * v_canopy_ao;
	RIM_TINT = 0.70;
	BACKLIGHT = col * vec3(1.06, 1.18, 0.66) * backlight_strength * mix(0.38, 1.15, v_canopy_ao);
}
