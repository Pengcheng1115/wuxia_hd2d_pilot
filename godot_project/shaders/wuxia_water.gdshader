shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec3 shallow_col : source_color = vec3(0.19, 0.48, 0.44);
uniform vec3 deep_col : source_color = vec3(0.06, 0.22, 0.24);
uniform vec3 foam_col : source_color = vec3(0.86, 0.93, 0.90);
uniform float flow_speed = 0.55;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 q = floor(wp.xz * 7.0) / 7.0; // subtle HD-2D pixel-quantized ripple feel
	float t = TIME * flow_speed;
	float n1 = vnoise(q * 0.55 + vec2(t * 0.65, t * 0.22));
	float n2 = vnoise(q * 1.15 - vec2(t * 0.40, t * 0.52));
	float wave = n1 * 0.6 + n2 * 0.4;

	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float depth_t = smoothstep(0.02, 0.22, edge);
	vec3 col = mix(shallow_col, deep_col, depth_t);

	// Pixel sparkle highlights + bank foam
	float sparkle = step(0.76, wave);
	col = mix(col, vec3(0.95, 0.92, 0.76), sparkle * 0.28);
	float foam = smoothstep(0.06, 0.0, edge - wave * 0.035);
	col = mix(col, foam_col, foam * 0.55);

	ALBEDO = col;
	ROUGHNESS = mix(0.18, 0.34, wave);
	METALLIC = 0.05;
	SPECULAR = 0.65;
}
