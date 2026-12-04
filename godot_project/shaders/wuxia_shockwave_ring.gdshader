shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix;

// Soft Feathered Guofeng Calligraphic Shockwave Ring Shader
// - Smooth radial feathering across UV.y (0..1) eliminates hard plastic ring cutouts
// - Seamless angular brush-bristle variation along UV.x (0..1) + subtle dark-ink rim

uniform vec4 ring_color : source_color = vec4(0.92, 0.72, 0.28, 0.48);
uniform vec4 ink_color : source_color = vec4(0.06, 0.05, 0.045, 0.55);
uniform float seed = 0.0;

const float TAU_V = 6.28318530;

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
	float ang = UV.x * TAU_V;
	vec2 dir = vec2(cos(ang), sin(ang));
	float v = UV.y;

	// Seamless angular dry-brush bristle texture
	float b1 = n2(dir * 3.8 + vec2(seed * 1.7, v * 4.5));
	float b2 = n2(dir * 9.5 + vec2(-seed * 2.1, v * 11.0));
	float brush = clamp(0.46 + 0.42 * b1 + 0.24 * b2, 0.14, 1.08);

	// Soft inner and outer radial feathering (ZERO sharp plastic edges!)
	float radial = smoothstep(0.0, 0.40, v) * smoothstep(1.0, 0.46, v);
	float ink_rim = smoothstep(0.08, 0.34, v) * smoothstep(0.62, 0.30, v) * 0.55;
	float core_wisp = smoothstep(0.32, 0.58, v) * smoothstep(0.96, 0.58, v);

	float alpha = radial * brush * ring_color.a;
	if (alpha < 0.015) {
		discard;
	}

	vec3 col = mix(ink_color.rgb, ring_color.rgb, clamp(core_wisp * 1.15 + 0.25 - ink_rim * 0.5, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.66);
}
