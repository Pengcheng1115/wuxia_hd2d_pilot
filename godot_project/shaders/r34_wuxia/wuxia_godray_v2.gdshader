shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Round 27 Next-Gen Volumetric Golden-Hour God-Ray Shaft Shader
// - Soft top/bottom/edge/Fresnel falloff so shafts never look like hard geometric cones
// - Gentle golden dust shimmer driven by u_anim_time

uniform vec3 ray_color : source_color = vec3(1.000, 0.792, 0.471); // #FFCA78
uniform float intensity : hint_range(0.0, 1.0) = 0.16;
uniform float dust_shimmer : hint_range(0.0, 1.0) = 0.28;
uniform float u_anim_time = -1.0;

float anim_t() {
	return (u_anim_time >= 0.0) ? u_anim_time : TIME;
}

varying float v_norm_y;

void vertex() {
	// CylinderMesh height = 18.0 -> local Y in [-9, +9] -> exact 0..1 vertical gradient (fixes Godot CylinderMesh side-wall UV 0..0.5 cap!)
	v_norm_y = clamp((VERTEX.y + 9.0) / 18.0, 0.0, 1.0);
}

void fragment() {
	float t = anim_t();

	// Guaranteed 0.0 alpha at BOTH top and bottom ends of cylinder -> ZERO hard beige tube cutoffs!
	float fade_top = smoothstep(1.0, 0.68, v_norm_y);
	float fade_bot = smoothstep(0.0, 0.36, v_norm_y);

	// Strong grazing-angle Fresnel fade dissolves side silhouette cleanly from any camera angle
	float view_align = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fres_soft = pow(clamp(view_align, 0.0, 1.0), 2.45);

	// Gentle dust shimmer streaks inside the shaft
	float rib = 0.5 + 0.5 * sin(UV.x * 25.1327 + t * 0.45);
	float mote = 0.5 + 0.5 * sin(v_norm_y * 14.0 - t * 0.65 + UV.x * 12.566);
	float shimmer = mix(1.0, 0.78 + 0.40 * rib * mote, dust_shimmer);

	float alpha = clamp(fade_top * fade_bot * fres_soft * shimmer * intensity, 0.0, 0.22);
	ALBEDO = ray_color;
	ALPHA = alpha;
}
