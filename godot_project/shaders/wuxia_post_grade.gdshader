shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float tilt_shift_strength : hint_range(0.0, 1.0) = 0.72;
uniform float vignette_strength : hint_range(0.0, 0.5) = 0.16;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;

	// Classic HD-2D sharp center band [0.22..0.82], gentle miniature tilt-shift blur at top/bottom
	float top_blur = smoothstep(0.24, 0.0, uv.y);
	float bot_blur = smoothstep(0.80, 1.0, uv.y);
	float blur_amt = max(top_blur, bot_blur) * tilt_shift_strength;

	vec3 col = texture(screen_tex, uv).rgb;
	if (blur_amt > 0.005) {
		float r = mix(0.0, 4.2, blur_amt);
		vec3 acc = col * 0.20;
		acc += texture(screen_tex, uv + vec2( r,  0.0) * px).rgb * 0.10;
		acc += texture(screen_tex, uv + vec2(-r,  0.0) * px).rgb * 0.10;
		acc += texture(screen_tex, uv + vec2(0.0,  r) * px).rgb * 0.10;
		acc += texture(screen_tex, uv + vec2(0.0, -r) * px).rgb * 0.10;
		acc += texture(screen_tex, uv + vec2( r * 0.72,  r * 0.72) * px).rgb * 0.10;
		acc += texture(screen_tex, uv + vec2(-r * 0.72,  r * 0.72) * px).rgb * 0.10;
		acc += texture(screen_tex, uv + vec2( r * 0.72, -r * 0.72) * px).rgb * 0.10;
		acc += texture(screen_tex, uv + vec2(-r * 0.72, -r * 0.72) * px).rgb * 0.10;
		col = acc;
	}

	// Warm Jianghu golden sunlight highlight + cool jade-slate shadow toe
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 split_tint = mix(vec3(0.95, 0.99, 1.04), vec3(1.05, 1.01, 0.94), smoothstep(0.18, 0.78, luma));
	col *= split_tint;
	col += vec3(0.012, 0.016, 0.020) * (1.0 - smoothstep(0.0, 0.22, luma));

	// Gentle vignette protecting darks
	vec2 d = (uv - 0.5) * vec2(1.0, 1.15);
	float vig = 1.0 - dot(d, d) * vignette_strength * smoothstep(0.05, 0.25, luma);
	col *= clamp(vig, 0.75, 1.0);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
