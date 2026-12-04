shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Soft Fresnel-faded Volumetric Jianghu Morning Mist God-Ray
uniform vec3 ray_color : source_color = vec3(1.0, 0.84, 0.56);
uniform float intensity : hint_range(0.0, 0.5) = 0.13;

void fragment() {
	float fade_top = smoothstep(0.0, 0.28, UV.y);
	float fade_bot = smoothstep(1.0, 0.62, UV.y);
	float fres = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.75);
	float shimmer = 0.88 + 0.12 * sin(TIME * 0.8 + UV.x * 12.56);
	float alpha = fade_top * fade_bot * fres * intensity * shimmer;
	ALBEDO = ray_color * alpha;
	ALPHA = alpha;
}
