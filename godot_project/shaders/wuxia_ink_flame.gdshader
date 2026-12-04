shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix;

// Multi-Tongue Roaring Wuxia Ink-Ember Flame Shader
// - Turbulent rising heat distortion & asymmetric forked flame licks (ZERO identical cartoon teardrops!)
// - White-hot HDR core -> blazing orange -> deep vermilion -> rolling charcoal-black smoke tips
// - Per-cluster width_scale, skew_bias, speed, and phase_seed for rich natural fire-sea silhouettes

uniform float phase_seed = 0.0;
uniform float speed = 4.2;
uniform float width_scale : hint_range(0.5, 1.8) = 1.0;
uniform float skew_bias : hint_range(-0.6, 0.6) = 0.0;
uniform float heat_boost : hint_range(0.8, 2.5) = 1.72;

varying vec4 v_inst_custom;

void vertex() {
	v_inst_custom = INSTANCE_CUSTOM;
}

vec2 h2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}

float gn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return 0.5 + 0.5 * mix(
		mix(dot(h2(i), f), dot(h2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)), u.x),
		mix(dot(h2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)), dot(h2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float flame_fbm(vec2 p) {
	float v = 0.0;
	v += 0.54 * gn(p);
	v += 0.30 * gn(p * 2.15 + vec2(2.7, -1.9));
	v += 0.16 * gn(p * 4.40 + vec2(-3.1, 4.3));
	return v;
}

void fragment() {
	float eff_phase = (v_inst_custom.y > 0.01) ? v_inst_custom.x : phase_seed;
	float eff_speed = (v_inst_custom.y > 0.01) ? v_inst_custom.y : speed;
	float eff_width = (v_inst_custom.z > 0.01) ? v_inst_custom.z : width_scale;
	float eff_skew = (v_inst_custom.y > 0.01) ? v_inst_custom.w : skew_bias;

	float h = 1.0 - UV.y;
	float t = TIME * eff_speed + eff_phase * 2.3;

	// Rising turbulent wind & convection sway
	float sway = sin(t * 1.05 + h * 5.2 + eff_phase) * 0.18 * h
		+ cos(t * 1.85 - h * 3.6 + eff_phase * 0.7) * 0.09 * h * h
		+ eff_skew * h * 0.65;
	float x = ((UV.x - 0.5) * 2.0) / max(eff_width, 0.45) + sway;

	// Upward-advected domain-warped turbulence
	float warp_x = (gn(vec2(x * 2.4 + eff_phase, h * 3.2 - t * 1.15)) - 0.5) * 0.58 * h;
	float n_main = flame_fbm(vec2((x + warp_x) * 2.3 + eff_phase * 0.6, h * 3.1 - t * 1.05));
	float n_fine = gn(vec2(x * 6.4 - eff_phase, h * 7.2 - t * 1.95));

	// Three asymmetric licking flame tongues (main tall tongue + 2 offset darting side-licks)
	float s_off1 = 0.32 + 0.14 * sin(eff_phase * 3.1);
	float s_off2 = -0.30 + 0.14 * cos(eff_phase * 2.7);

	float taper_main = pow(max(1.0 - h, 0.0), 0.58) * smoothstep(0.0, 0.14, h);
	float d_main = abs(x + warp_x * 0.55) / max(0.56 * taper_main + 0.18 * n_main, 0.04) + h * 0.35 - n_main * 0.62;

	float h_side1 = clamp(h * 1.24, 0.0, 1.0);
	float taper_s1 = pow(max(1.0 - h_side1, 0.0), 0.72) * smoothstep(0.0, 0.16, h);
	float d_side1 = abs(x - s_off1 + warp_x * 0.75) / max(0.36 * taper_s1 + 0.12 * n_fine, 0.04) + h_side1 * 0.48 - n_fine * 0.52;

	float h_side2 = clamp(h * 1.32, 0.0, 1.0);
	float taper_s2 = pow(max(1.0 - h_side2, 0.0), 0.78) * smoothstep(0.0, 0.18, h);
	float d_side2 = abs(x - s_off2 - warp_x * 0.65) / max(0.34 * taper_s2 + 0.12 * n_main, 0.04) + h_side2 * 0.52 - n_main * 0.50;

	float field = min(d_main, min(d_side1, d_side2));
	float mask = smoothstep(0.76, 0.24, field) * smoothstep(0.0, 0.08, h) * smoothstep(1.0, 0.74, h);

	// Light charcoal smoke wisps above crisp flame tips (NO milky yellow fog!)
	float smoke_field = abs(x * 0.85 + warp_x * 0.9) + (1.0 - n_main) * 0.55;
	float smoke_wisp = smoothstep(0.78, 0.28, smoke_field) * smoothstep(0.54, 0.78, h) * smoothstep(1.0, 0.86, h) * 0.45;

	float alpha = clamp(max(mask * 0.72, smoke_wisp * 0.22), 0.0, 0.74);
	if (alpha < 0.03) {
		discard;
	}

	// Crisp sharp-edged B2-style ember-orange flames (ZERO blurry yellow haze!)
	float core_t = smoothstep(0.34, -0.06, field) * smoothstep(0.46, 0.06, h);
	float mid_t = smoothstep(0.68, 0.18, field) * smoothstep(0.76, 0.10, h);
	float tip_smoke_t = clamp(smoothstep(0.62, 0.90, h) * 0.78 + smoothstep(0.62, 0.88, field) * 0.44, 0.0, 1.0);

	vec3 c_smoke = vec3(0.07, 0.055, 0.05);
	vec3 c_crimson = vec3(0.80, 0.13, 0.02);
	vec3 c_orange = vec3(0.96, 0.38, 0.04);
	vec3 c_amber_core = vec3(1.00, 0.74, 0.24);

	vec3 col = mix(c_crimson, c_orange, clamp(mid_t + n_fine * 0.22, 0.0, 1.0));
	col = mix(col, c_amber_core, clamp(core_t * 0.82, 0.0, 1.0));
	col = mix(col, c_smoke, clamp(tip_smoke_t + (smoke_wisp * (1.0 - mask)), 0.0, 0.92));

	ALBEDO = col;
	ALPHA = alpha;
}
