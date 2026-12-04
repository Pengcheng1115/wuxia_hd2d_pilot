shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// R6-Grade Jiangnan 360-Degree Seamless Architectural Cutaway Wall Shader
// - Strictly opaque Early-Z (zero Bayer dither, zero ALPHA sorting artifacts)
// - Solid dark-slate masonry cross-section core on cut backfaces (!FRONT_FACING when u_cut_enabled > 0.5)
//   + thickened 0.16m charcoal-stone section rim -> cures hollow cardboard wall cutaway!
// - Authentic Jiangnan weathered lime-stucco tonal drift, 0..1.4m damp moss base & under-eave overhang AO

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float world_tile_m : hint_range(0.0, 16.0) = 2.4;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float normal_strength : hint_range(0.0, 2.2) = 1.12;
uniform float roughness_min : hint_range(0.24, 0.98) = 0.36;
uniform float specular_strength : hint_range(0.0, 0.50) = 0.34;
uniform float metallic_scale : hint_range(0.0, 1.0) = 0.0;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform vec3 emissive_color : source_color = vec3(1.0, 0.78, 0.46);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.12;
uniform float shadow_warmth : hint_range(0.0, 1.0) = 0.055;
uniform float fade_opacity : hint_range(0.0, 1.0) = 1.0;

uniform float u_cut_enabled = 0.0;
uniform float u_cut_world_y = 999.0;
uniform float u_cut_rim_band : hint_range(0.0, 0.40) = 0.15;
uniform vec3 u_cut_rim_color : source_color = vec3(0.22, 0.23, 0.25);
uniform float double_sided : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_uv_y;

float wuxia_ihash21(ivec2 ip) {
	uint x = uint(ip.x) * 374761393u + uint(ip.y) * 668265263u;
	x = (x ^ (x >> 13u)) * 1274126177u;
	x = x ^ (x >> 16u);
	return float(x & 0x00FFFFFFu) / 16777216.0;
}

float wuxia_noise2(vec2 p) {
	vec2 pf = floor(p);
	ivec2 ip = ivec2(pf);
	vec2 f = p - pf;
	f = f * f * (3.0 - 2.0 * f);
	float a = wuxia_ihash21(ip);
	float b = wuxia_ihash21(ip + ivec2(1, 0));
	float c = wuxia_ihash21(ip + ivec2(0, 1));
	float d = wuxia_ihash21(ip + ivec2(1, 1));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = MODEL_NORMAL_MATRIX * NORMAL;
	v_world_normal = length(wn) > 0.0001 ? normalize(wn) : vec3(0.0, 1.0, 0.0);
	v_uv_y = UV.y;
}

void fragment() {
	// Precompute derivatives in uniform control flow before any discard
	vec3 wnorm = normalize(v_world_normal);
	vec2 uv = UV * uv_scale;
	if (world_tile_m > 0.001) {
		vec3 wn_abs = abs(wnorm);
		if (wn_abs.y >= wn_abs.x && wn_abs.y >= wn_abs.z) {
			uv = v_world_pos.xz / world_tile_m;
		} else if (wn_abs.x >= wn_abs.z) {
			uv = vec2(v_world_pos.z, v_world_pos.y) / world_tile_m;
		} else {
			uv = vec2(v_world_pos.x, v_world_pos.y) / world_tile_m;
		}
	}

	float grad_aa = clamp(length(fwidth(wnorm)) * 1.25 + length(fwidth(uv)) * 0.30, 0.0, 0.42);
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float nrm_dist_atten = mix(1.0, 0.52, smoothstep(24.0, 68.0, cam_dist));

	if (fade_opacity <= 0.005) {
		discard;
	}

	bool cut_active = (u_cut_enabled > 0.5);
	bool is_double_sided = (double_sided > 0.5);
	// When uncut single-sided wall, behave identically to cull_back so intact walls never leak interior backfaces
	if (!FRONT_FACING && !cut_active && !is_double_sided) {
		discard;
	}

	float cut_rim_mix = 0.0;
	float cut_edge_dark = 0.0;
	float below_cut = 999.0;
	if (cut_active) {
		if (v_world_pos.y > u_cut_world_y) {
			discard;
		}
		below_cut = max(0.0, u_cut_world_y - v_world_pos.y);
		if (u_cut_rim_band > 0.0001 && below_cut < u_cut_rim_band) {
			cut_rim_mix = 1.0 - smoothstep(u_cut_rim_band * 0.44, u_cut_rim_band, below_cut);
			cut_edge_dark = 1.0 - smoothstep(0.0, u_cut_rim_band * 0.28, below_cut);
		}
	}

	// Shared PBR sampling for both exterior front faces and lower interior cutaway backfaces
	vec3 eff_wnorm = FRONT_FACING ? wnorm : -wnorm;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}

	vec3 tex_rgb = texture(albedo_tex, uv).rgb * tint.rgb * COLOR.rgb;
	vec2 macro_p = v_world_pos.xz + v_world_pos.y * vec2(0.71, 0.43);
	float macro_lo = wuxia_noise2(macro_p * 0.09 + vec2(1.7, 3.1));
	float macro_hi = wuxia_noise2(macro_p * 0.32 + vec2(5.3, 9.7));
	float macro_tone = wuxia_noise2(macro_p * 0.17 + vec2(11.4, 2.8));
	float mn = macro_lo * 0.62 + macro_hi * 0.38;

	// Subtle warm-ivory to cool-slate plaster patina breaks sterile flat stucco boxes
	vec3 patina = mix(vec3(0.95, 0.96, 0.98), vec3(1.03, 0.99, 0.94), smoothstep(0.25, 0.78, macro_tone));
	vec3 col = tex_rgb * mix(0.88, 1.08, mn) * patina;

	if (FRONT_FACING && abs(eff_wnorm.y) < 0.48) {
		// Jiangnan humid wall-base moss & rising damp (0..1.4m)
		if (v_world_pos.y > -0.4 && v_world_pos.y < 1.48) {
			float damp = (1.0 - smoothstep(0.04, 1.42, v_world_pos.y)) * (0.20 + 0.22 * macro_hi);
			col = mix(col, col * vec3(0.64, 0.72, 0.62), damp);
		}
		// Soft overhang shadow AO directly beneath roof eaves on upper wall courses
		if (v_world_pos.y > 2.2) {
			float eave_ao = smoothstep(0.0, 0.19, v_uv_y);
			col *= mix(0.76, 1.0, eave_ao);
		}
		// Subtle vertical rain-streak weathering on exterior white walls
		float streak_n = wuxia_noise2(vec2((v_world_pos.x + v_world_pos.z) * 1.15, v_world_pos.y * 0.22));
		if (streak_n > 0.66) {
			float st_w = smoothstep(0.66, 0.88, streak_n) * 0.14;
			col *= mix(vec3(1.0), vec3(0.80, 0.83, 0.79), st_w);
		}
	}

	float rough = clamp(texture(rough_tex, uv).r, roughness_min, 0.98);
	rough = clamp(sqrt(rough * rough + grad_aa * 0.32), roughness_min, 0.98);

	// Soft highlight shoulder starting at 0.52 keeps sunlit Jiangnan stucco crisp while preventing lamp blowout
	float col_luma = dot(col, vec3(0.299, 0.587, 0.114));
	if (col_luma > 0.52) {
		float excess = col_luma - 0.52;
		float comp_luma = 0.52 + excess / (1.0 + excess * 1.25);
		col *= comp_luma / max(col_luma, 0.0001);
	}

	if (!FRONT_FACING && !is_double_sided) {
		// Solid architectural dark-slate masonry cross-section on cutaway walls (ZERO bright white paper-thin lip!)
		if (below_cut < 0.24) {
			vec2 core_p = v_world_pos.xz * 4.2 + vec2(v_world_pos.y * 4.8, -v_world_pos.y * 3.1);
			float core_n = wuxia_noise2(core_p) * 0.65 + wuxia_noise2(core_p * 2.6 + vec2(4.1, 7.3)) * 0.35;
			vec3 core_col = vec3(0.085, 0.092, 0.106) * mix(0.84, 1.14, core_n);
			ALBEDO = core_col;
			NORMAL_MAP = texture(normal_tex, uv).rgb;
			NORMAL_MAP_DEPTH = normal_strength * 0.25;
			ROUGHNESS = 0.94;
			METALLIC = 0.0;
			SPECULAR = 0.06;
			RIM = 0.0;
			BACKLIGHT = vec3(0.0);
			EMISSION = vec3(0.0);
		} else {
			vec3 dado_col = col * vec3(0.46, 0.41, 0.36);
			ALBEDO = dado_col;
			NORMAL_MAP = texture(normal_tex, uv).rgb;
			NORMAL_MAP_DEPTH = normal_strength * nrm_dist_atten * 0.72;
			ROUGHNESS = max(rough, 0.78);
			METALLIC = 0.0;
			SPECULAR = specular_strength * 0.35;
			RIM = 0.0;
			RIM_TINT = 0.20;
			BACKLIGHT = vec3(0.0);
			EMISSION = tex_rgb * emissive_color * emissive_strength;
		}
	} else {
		vec3 rim_emit = vec3(0.0);
		if (cut_rim_mix > 0.001) {
			float rim_grain = wuxia_noise2(v_world_pos.xz * 5.2 + vec2(v_world_pos.y * 6.0, 2.1));
			vec3 rim_stone = u_cut_rim_color * mix(0.86, 1.14, rim_grain) * mix(1.0, 0.84, cut_edge_dark);
			col = mix(col, rim_stone, cut_rim_mix * 0.94);
			rough = mix(rough, 0.88, cut_rim_mix);
			rim_emit = rim_stone * (0.11 * cut_rim_mix);
		}

		ALBEDO = col;
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = normal_strength * nrm_dist_atten * (1.0 - cut_rim_mix * 0.72);
		ROUGHNESS = rough;
		METALLIC = metallic_scale * (1.0 - cut_rim_mix);
		SPECULAR = specular_strength * (1.0 - cut_rim_mix * 0.65);

		float sun_face = smoothstep(0.28, 0.88, clamp(dot(eff_wnorm, normalize(-vec3(0.55, -0.45, -0.68))) * 0.5 + 0.5, 0.0, 1.0));
		float horiz_atten = 1.0 - smoothstep(0.65, 0.92, abs(eff_wnorm.y)) * 0.72;
		RIM = rim_strength * (0.40 + 0.50 * sun_face) * horiz_atten * (1.0 - cut_rim_mix);
		RIM_TINT = 0.36;
		BACKLIGHT = col * (shadow_warmth * 0.50) * (1.0 - cut_rim_mix);
		EMISSION = tex_rgb * emissive_color * emissive_strength * (1.0 - cut_rim_mix) + rim_emit;
	}
}
