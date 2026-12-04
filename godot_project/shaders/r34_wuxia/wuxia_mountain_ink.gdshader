shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx, fog_disabled;

// Song-Dynasty Blue-Green Ink-Wash Layered Mountains (青绿山水皴法 + 山腰烟岚 + 墨线山脊)
uniform vec3 pine_ink : source_color = vec3(0.07, 0.13, 0.12);
uniform vec3 jade_slope : source_color = vec3(0.15, 0.26, 0.23);
uniform vec3 mineral_blue : source_color = vec3(0.19, 0.29, 0.33);
uniform vec3 cliff_ochre : source_color = vec3(0.32, 0.35, 0.33);
uniform vec3 mist_day : source_color = vec3(0.70, 0.76, 0.74);
uniform vec3 mist_dusk : source_color = vec3(0.12, 0.16, 0.24);
uniform float dusk_blend : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_vert_col;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(h31(i), h31(i + vec3(1,0,0)), f.x), mix(h31(i + vec3(0,1,0)), h31(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h31(i + vec3(0,0,1)), h31(i + vec3(1,0,1)), f.x), mix(h31(i + vec3(0,1,1)), h31(i + vec3(1,1,1)), f.x), f.y),
		f.z
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_vert_col = COLOR;
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	float n_macro = n3(v_world_pos * 0.042);
	float n_mid = n3(v_world_pos * 0.14 + vec3(3.1, 7.4, 2.2));
	// Strong Song-dynasty axe-cut (斧劈皴) vertical ink rock striations & terraced mineral cliff bands
	float axe_cut = smoothstep(0.28, 0.76, n3(vec3(v_world_pos.x * 0.36, v_world_pos.y * 0.075, v_world_pos.z * 0.36) + n_macro * 1.8));
	float ridge_band = smoothstep(0.18, 0.82, fract(v_world_pos.y * 0.16 + n_macro * 2.6));
	vec3 ink_dark = vec3(0.06, 0.11, 0.13);
	vec3 cliff = mix(ink_dark, mineral_blue, axe_cut * 0.72);
	cliff = mix(cliff, jade_slope, ridge_band * 0.38);

	// Rich blue-green Song foliage & Mi-dot (米点皴) ink pine dotting along lower & mid slopes
	float tree_mask = clamp((1.0 - smoothstep(11.0, 28.0, v_world_pos.y + n_macro * 6.0)) * smoothstep(0.18, 0.62, wn.y), 0.0, 1.0);
	float pine_dots = smoothstep(0.46, 0.72, n3(v_world_pos * 0.52));
	vec3 foliage = mix(pine_ink * 0.82, jade_slope * 0.92, clamp(n_mid * 0.55 + pine_dots * 0.45, 0.0, 1.0));
	vec3 col = mix(cliff, foliage, tree_mask);

	// Bold ink-wash mountain crest outline so distant peaks read as painted Song silhouettes, NOT smooth beige cones!
	col *= mix(vec3(1.0), clamp(v_vert_col.rgb, vec3(0.42), vec3(1.0)), 0.85);
	float rim_ink = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.9);
	col = mix(col, vec3(0.05, 0.09, 0.11), rim_ink * 0.55 * smoothstep(6.0, 22.0, v_world_pos.y));

	// Restrained Jiangnan valley-waist mist veil (keeps blue-green ink peaks crisply readable across 220m valley!)
	float dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float dist_mist = smoothstep(105.0, 270.0, dist);
	float valley_veil = (1.0 - smoothstep(-1.0, 9.5, v_world_pos.y + (n_macro - 0.5) * 4.0)) * smoothstep(35.0, 105.0, dist);
	float mid_cloud = exp(-pow((v_world_pos.y - 9.0 - n_macro * 3.0) / 3.4, 2.0)) * 0.24 * smoothstep(55.0, 120.0, dist);
	float fog_w = clamp(max(dist_mist * 0.30, max(valley_veil * 0.46, mid_cloud)), 0.0, 0.52);

	vec3 final_mist = mix(mist_day, mist_dusk, dusk_blend);
	col = mix(col, final_mist, fog_w);

	ALBEDO = col;
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	SPECULAR = 0.04;
	EMISSION = final_mist * (fog_w * 0.06);
}
