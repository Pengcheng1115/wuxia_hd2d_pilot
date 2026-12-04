shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix;

// Authentic Guofeng Sumi-e Flying-White (Feibai) Sword / Blade Slash Arc Shader
// - 75%+ stroke body is dense charred-ink Sumi black with crisp dry-brush bristle splits & forked tail
// - ONLY the outermost cutting edge (v in [0.82..0.96]) carries a razor-thin frost-silver / vermilion glint
// - Controlled hdr_boost (1.18..1.35) -> ZERO muddy orange/yellow plastic band; inner cavity stays transparent so hero/enemy stay readable!

uniform vec4 core_color : source_color = vec4(0.86, 0.95, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.015, 0.015, 0.020, 0.97);
uniform float progress : hint_range(0.0, 1.5) = 0.72;
uniform float arc_width : hint_range(0.15, 1.0) = 0.44;
uniform float hdr_boost : hint_range(1.0, 1.6) = 1.26;
uniform float seed = 0.0;

const float PI_V = 3.14159265;

float h21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.23);
	return fract(p.x * p.y);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x),
		mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	float u = UV.x;
	float v = UV.y;

	// Sweeping leading tip & dry-brush forked tail along UV.x
	float head = progress;
	float tail_len = 0.78;
	float ahead = smoothstep(head + 0.025, head - 0.035, u);
	float tail_t = clamp((u - (head - tail_len)) / tail_len, 0.0, 1.0);
	float tail_mask = smoothstep(0.0, 0.28, tail_t);
	float end_taper = pow(sin(clamp(u, 0.0, 1.0) * PI_V), 0.72);

	// High-frequency calligraphic dry-brush bristle splits (Feibai streaks running along arc u)
	float br1 = n2(vec2(u * 3.8 + seed, v * 28.0 + seed * 0.7));
	float br2 = n2(vec2(u * 8.5 - seed * 1.4, v * 58.0));
	float br3 = n2(vec2(u * 17.0 + seed * 2.3, v * 96.0));
	float bristles = br1 * 0.45 + br2 * 0.35 + br3 * 0.20;

	// Splayed dry-brush fork streaks near the trailing wake
	float fork_wave = sin(v * 34.0 + br1 * 5.0 + seed * 2.0) * 0.5 + 0.5;
	float feibai_cut = mix(0.68, 0.22, tail_t) + (1.0 - v) * 0.28;
	float feibai_strands = smoothstep(feibai_cut - 0.14, feibai_cut + 0.14, bristles * 0.72 + fork_wave * 0.28);

	// Bold calligraphic Sumi-e crescent width with unmistakable black ink core framed cleanly against dark night backgrounds
	float eff_w = clamp(arc_width * end_taper * (0.58 + 0.52 * tail_t), 0.08, 0.78);
	float inner_bound = 1.0 - eff_w;
	float stroke_v = clamp((v - inner_bound) / max(eff_w, 0.001), 0.0, 1.0);

	// High-contrast dry-brush Feibai (飞白) bristle channels running along arc u inside the black ink body
	float feibai_groove = smoothstep(0.60, 0.78, bristles * 0.68 + fork_wave * 0.32)
		* smoothstep(0.14, 0.72, stroke_v) * smoothstep(0.88, 0.45, stroke_v)
		* smoothstep(0.08, 0.85, 1.0 - tail_t * 0.45);

	// 1. Thick jet-black charred Sumi ink calligraphy stroke (covers ~80% of visible ribbon width!)
	float ink_env = smoothstep(inner_bound, inner_bound + 0.06, v) * smoothstep(0.955, 0.88, v);
	float ink_body = ink_env * mix(feibai_strands, 1.0, 0.68 * smoothstep(0.22, 0.86, tail_t));

	// 2. Crisp thin luminous Xuan-paper / moon-silver silhouette rim framing BOTH edges of the black ink stroke so it POPS at night!
	float inner_rim = smoothstep(inner_bound - 0.032, inner_bound + 0.015, v) * smoothstep(inner_bound + 0.065, inner_bound + 0.020, v)
		* smoothstep(0.16, 0.70, tail_t) * end_taper;
	float edge_line = smoothstep(0.905, 0.945, v) * smoothstep(0.992, 0.958, v) * smoothstep(0.12, 0.65, tail_t) * end_taper;
	float edge_glint = smoothstep(0.925, 0.955, v) * smoothstep(0.985, 0.955, v) * smoothstep(0.45, 0.95, tail_t);

	// 3. Scattered charred-ink droplets trailing behind the dry brush sweep
	float spatter_n = n2(vec2(u * 26.0 + seed * 3.1, v * 22.0 - seed * 1.7));
	float spatter = smoothstep(0.76, 0.88, spatter_n) * smoothstep(0.82, 0.12, tail_t)
		* smoothstep(max(0.08, inner_bound - 0.18), inner_bound + 0.12, v) * smoothstep(0.85, 0.50, v);

	float raw_alpha = clamp((ink_body * 0.98 + edge_line * 0.94 + inner_rim * 0.72 + spatter * 0.88) * ahead * tail_mask, 0.0, 1.0);
	float global_fade = smoothstep(1.42, 0.96, progress);
	float alpha = raw_alpha * global_fade * core_color.a;
	if (alpha < 0.018) {
		discard;
	}

	// Compose authentic Sumi-e Feibai: 78% charred ink black + sharp silver-paper Feibai dry-brush veins + razor outer blade accent
	vec3 ink_core = ink_color.rgb;
	vec3 feibai_paper = mix(vec3(0.78, 0.82, 0.84), core_color.rgb, 0.35) * 0.92;
	vec3 sharp_edge = core_color.rgb * clamp(hdr_boost, 1.0, 1.32);
	sharp_edge = mix(sharp_edge, vec3(0.98, 0.96, 0.92) * 1.24, edge_glint * 0.45);

	vec3 col = mix(ink_core, feibai_paper, feibai_groove * 0.72);
	col = mix(col, mix(vec3(0.74, 0.78, 0.82), core_color.rgb, 0.48), inner_rim * 0.78);
	float edge_mix = clamp(edge_line * 0.96 + edge_glint * 0.55 - ink_body * 0.38, 0.0, 1.0);
	col = mix(col, sharp_edge, smoothstep(0.22, 0.68, edge_mix));

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.97);
}
