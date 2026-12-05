shader_type canvas_item;

// Wuxia HD-2D Split-Tone Film Grade & Shadow-Toe Protection
// - True DEPTH_TEXTURE focal-plane DOF is driven natively by CameraAttributesPractical on Camera3D
//   (zero fake screen-space uv.y band blur that smears foreground rooftops or lanterns!)
// - Rich cool cyan-indigo shadow toe protection ensures night battles never crush to pitch black

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

uniform float tilt_shift_enabled : hint_range(0.0, 1.0) = 0.0;
uniform float grade_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float indoor_blend : hint_range(0.0, 1.0) = 0.0;
uniform float battle_blend : hint_range(0.0, 1.0) = 0.0;

uniform float focus_top : hint_range(0.05, 0.22) = 0.20;
uniform float focus_bot : hint_range(0.78, 0.95) = 0.80;
uniform float blur_radius_px : hint_range(0.0, 9.0) = 0.0;
uniform float vignette_outdoor : hint_range(0.0, 0.25) = 0.075;
uniform float vignette_indoor : hint_range(0.0, 0.25) = 0.145;
uniform float vignette_battle : hint_range(0.0, 0.30) = 0.125;
uniform float vignette_extra : hint_range(0.0, 0.40) = 0.0;

// Stage 2 Misty Rain (Yanyu Boat Crossing atmosphere — default 0.0 keeps dry scenes untouched!)
uniform float rain_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float mist_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float lantern_halo : hint_range(0.0, 1.0) = 0.0;
uniform float rain_dusk : hint_range(0.0, 1.0) = 0.0;
uniform float rain_time = 0.0;

// 2026-12-04 美术质感轮（默认 0 = 关，脚本在 _art_polish 时打开）
// clarity: 中间调局部对比（石缝、木纹、布料更立体）；grain: 静态胶片颗粒（压住 CG 塑料感）
// hl_knee: 高光软肩（盐袋、白衣不再一片死白，保留层次）；shadow_desat: 暗部降饱和（夜景不发青发紫）
uniform float clarity : hint_range(0.0, 0.6) = 0.0;
uniform float grain : hint_range(0.0, 0.05) = 0.0;
uniform float hl_knee : hint_range(0.7, 1.0) = 1.0;
uniform float shadow_desat : hint_range(0.0, 0.5) = 0.0;
// 第七轮后：分场景调色。rgb = 色调（按亮度归一，不改明暗），a = 去饱和；scene_grade_amt = 0 关。
// scene_grade_hi_keep：亮部保留原色的比例（夜里灯笼光、人物暖光不被冷调拉走）。
uniform vec4 scene_grade = vec4(1.0, 1.0, 1.0, 0.0);
uniform float scene_grade_amt : hint_range(0.0, 1.0) = 0.0;
uniform float scene_grade_hi_keep : hint_range(0.0, 1.0) = 0.0;
// 第十轮后：亮部保留的亮度区间可调（地窖要把暗部压冷、火光处整片留暖，区间放低到 0.10–0.30）。
uniform vec2 scene_grade_range = vec2(0.22, 0.55);

float pg_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float rain_layer(vec2 uv, float cols, float rows, float speed, float slant, float t_val, float thresh) {
	vec2 p = uv;
	p.x += p.y * slant;
	vec2 g = vec2(p.x * cols, p.y * rows - t_val * speed);
	vec2 cid = floor(g);
	vec2 f = fract(g);
	float rnd = pg_hash12(cid);
	if (rnd < thresh) {
		return 0.0;
	}
	float x_off = 0.20 + 0.60 * pg_hash12(cid + vec2(17.3, 5.1));
	float dx = abs(f.x - x_off);
	float thin = 1.0 - smoothstep(0.0, 0.14, dx);
	float y_tail = smoothstep(0.03, 0.84, f.y) * (1.0 - smoothstep(0.84, 0.99, f.y));
	return thin * y_tail * (0.62 + 0.38 * rnd);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = texture(screen_tex, uv).rgb;
	// Retain uniforms cleanly for runtime shader-param compatibility while Hardware DEPTH_TEXTURE DOF runs on Camera3D
	float _compat_noop = (tilt_shift_enabled + focus_top + focus_bot + blur_radius_px) * 0.0;
	col += vec3(_compat_noop);

	// 3-ring atmospheric warm lantern halation + wet-ground warm vertical reflection smear in rain-mist!
	if (lantern_halo > 0.001) {
		vec3 halo_acc = vec3(0.0);
		float halo_w = 0.0;
		vec2 px = SCREEN_PIXEL_SIZE;
		for (int i = 0; i < 8; i++) {
			float ang = float(i) * 0.785398;
			vec2 dir = vec2(cos(ang), sin(ang));
			for (int r = 1; r <= 3; r++) {
				float rad = (r == 1) ? 10.0 : ((r == 2) ? 24.0 : 42.0);
				float wt = (r == 1) ? 0.55 : ((r == 2) ? 0.30 : 0.15);
				vec3 s = texture(screen_tex, clamp(uv + dir * px * rad, vec2(0.002), vec2(0.998))).rgb;
				float sl = dot(s, vec3(0.299, 0.587, 0.114));
				// Catches warm red lanterns & glowing golden windows while strictly ignoring neutral/white character clothes!
				float warm = smoothstep(0.36, 0.78, s.r) * smoothstep(0.11, 0.30, s.r - s.b) * smoothstep(0.18, 0.62, sl);
				halo_acc += s * warm * wt;
				halo_w += wt;
			}
		}
		halo_acc /= max(halo_w, 0.001);
		vec3 halo_tint = mix(vec3(1.0, 0.78, 0.46), vec3(1.0, 0.62, 0.30), rain_dusk);
		vec3 h_add = halo_acc * halo_tint * lantern_halo * mix(0.85, 1.85, rain_dusk);
		col = col + h_add * (vec3(1.0) - col * 0.88);

		// Soft wet-pavement warm lantern reflection streak on lower half of screen (street/water shimmer!)
		if (uv.y > 0.36 && rain_intensity > 0.15) {
			vec3 wet_ref = vec3(0.0);
			float rip_x = sin(uv.y * 160.0 + uv.x * 24.0) * px.x * 5.0;
			for (int k = 1; k <= 3; k++) {
				vec2 up_uv = clamp(vec2(uv.x + rip_x, uv.y - float(k) * 0.055), vec2(0.002), vec2(0.998));
				vec3 su = texture(screen_tex, up_uv).rgb;
				float w_u = smoothstep(0.38, 0.78, su.r) * smoothstep(0.12, 0.32, su.r - su.b);
				wet_ref += su * w_u * (0.48 / float(k));
			}
			float ground_band = smoothstep(0.36, 0.68, uv.y);
			float dark_pave = 1.0 - smoothstep(0.18, 0.42, dot(col, vec3(0.299, 0.587, 0.114)));
			col += wet_ref * vec3(1.0, 0.66, 0.34) * lantern_halo * rain_intensity * ground_band * dark_pave * 0.52;
		}
	}

	// Layered low-altitude drifting Jiangnan river mist (keeps shadows luminous >= 0.18 while giving atmospheric depth!)
	if (mist_intensity > 0.001) {
		float t_m = (rain_time > 0.001) ? rain_time : TIME;
		float upper_mist = smoothstep(0.74, 0.04, uv.y);
		float water_ribbon = exp(-pow((uv.y - 0.36) / 0.20, 2.0));
		float wisp1 = 0.5 + 0.5 * sin(uv.x * 7.5 + t_m * 0.35 + sin(uv.y * 5.0) * 1.2);
		float wisp2 = 0.5 + 0.5 * cos(uv.x * 13.0 - uv.y * 6.5 - t_m * 0.22);
		float wisp = 0.68 + 0.32 * (wisp1 * 0.6 + wisp2 * 0.4);
		float mist_m = clamp((upper_mist * 0.48 + water_ribbon * 0.48 + 0.10) * wisp * mist_intensity, 0.0, 0.52);
		vec3 mist_day = vec3(0.66, 0.74, 0.77);
		vec3 mist_ngt = vec3(0.24, 0.34, 0.44);
		vec3 mist_col = mix(mist_day, mist_ngt, rain_dusk);
		col = mix(col, mist_col, mist_m * mix(0.48, 0.56, rain_dusk));
	}

	// Multi-layer diagonal screen-space fine Jiangnan rain streaks (clearly legible in BOTH Option A light rain & Option B heavy rain!)
	if (rain_intensity > 0.001) {
		float t_r = (rain_time > 0.001) ? rain_time : TIME;
		float r_near = rain_layer(uv, 130.0, 5.5, 2.8, 0.16, t_r, mix(0.84, 0.62, rain_intensity));
		float r_mid  = rain_layer(uv + vec2(0.37, 0.19), 210.0, 9.0, 2.1, 0.15, t_r, mix(0.80, 0.56, rain_intensity));
		float r_far  = rain_layer(uv + vec2(0.71, 0.53), 300.0, 13.5, 1.5, 0.14, t_r, mix(0.78, 0.52, rain_intensity));
		float rain_a = clamp(r_near * 0.68 + r_mid * 0.42 + r_far * 0.26, 0.0, 1.0) * rain_intensity;
		vec3 rain_col = mix(vec3(0.82, 0.89, 0.93), vec3(0.68, 0.79, 0.90), rain_dusk);
		float local_warm = smoothstep(0.28, 0.78, col.r - col.b * 0.5);
		rain_col = mix(rain_col, vec3(0.96, 0.80, 0.58), local_warm * 0.48 * rain_dusk);
		col = mix(col, rain_col, clamp(rain_a * mix(0.46, 0.62, rain_dusk), 0.0, 0.64));
	}

	if (clarity > 0.001) {
		// 4-tap diagonal box at ~1.6px: detail = sharp - soft, only in mid-tones so UI-free 3D edges don't ring
		vec2 cpx = SCREEN_PIXEL_SIZE * 1.6;
		vec3 soft = texture(screen_tex, uv + vec2(cpx.x, cpx.y)).rgb
			+ texture(screen_tex, uv + vec2(-cpx.x, cpx.y)).rgb
			+ texture(screen_tex, uv + vec2(cpx.x, -cpx.y)).rgb
			+ texture(screen_tex, uv + vec2(-cpx.x, -cpx.y)).rgb;
		soft *= 0.25;
		vec3 raw = texture(screen_tex, uv).rgb;
		vec3 detail = raw - soft;
		float cl = dot(raw, vec3(0.299, 0.587, 0.114));
		float mid_w = smoothstep(0.04, 0.18, cl) * (1.0 - smoothstep(0.72, 0.94, cl));
		col += clamp(detail, vec3(-0.12), vec3(0.12)) * clarity * mid_w;
	}

	if (grade_enabled > 0.001) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		if (shadow_desat > 0.001) {
			float sd_w = 1.0 - smoothstep(0.06, 0.32, luma);
			col = mix(col, vec3(luma), shadow_desat * sd_w);
		}
		vec3 cool_sh = col * vec3(0.93, 0.98, 1.08);
		vec3 warm_hi = col * vec3(1.06, 1.01, 0.92);
		vec3 graded = mix(cool_sh, warm_hi, smoothstep(0.14, 0.76, luma));

		// Protect cool cyan-indigo night shadow legibility (never crush dark stones/river to dead black!)
		float shadow_toe = 1.0 - smoothstep(0.0, 0.24, luma);
		graded += vec3(0.016, 0.024, 0.036) * shadow_toe;

		// Restrained filmic S-curve contrast gated by mid/high luminance so shadows stay open & breathable
		float g_luma = dot(graded, vec3(0.299, 0.587, 0.114));
		graded = mix(vec3(g_luma), graded, 1.05);
		vec3 s_curve = graded * graded * (3.0 - 2.0 * graded);
		float mid_hi_w = smoothstep(0.06, 0.30, g_luma);
		graded = mix(graded, s_curve, 0.11 * mid_hi_w);
		graded = clamp(graded + (graded - vec3(0.5)) * (0.065 * mid_hi_w), vec3(0.0), vec3(1.0));

		if (scene_grade_amt > 0.001) {
			vec3 sg_t = scene_grade.rgb / max(dot(scene_grade.rgb, vec3(0.299, 0.587, 0.114)), 0.001);
			float sg_l = dot(graded, vec3(0.299, 0.587, 0.114));
			vec3 sg = mix(graded * sg_t, vec3(sg_l) * sg_t, scene_grade.a);
			float sg_w = scene_grade_amt * (1.0 - scene_grade_hi_keep * smoothstep(scene_grade_range.x, scene_grade_range.y, sg_l));
			graded = mix(graded, sg, sg_w);
		}

		// Chiaroscuro vignette supporting independent outdoor / indoor / battle framing without crushing night shadows
		vec2 vig_d = (uv - vec2(0.5)) * vec2(1.0, 0.88);
		float vig_t = smoothstep(0.36, 0.85, length(vig_d));
		float vig_base = mix(vignette_outdoor, vignette_indoor, clamp(indoor_blend, 0.0, 1.0));
		float vig_str = mix(vig_base, vignette_battle, clamp(battle_blend, 0.0, 1.0));
		graded *= (1.0 - vig_t * vig_str * smoothstep(0.03, 0.18, g_luma) * vec3(0.90, 0.97, 1.10));
		// Extra scene vignette (cellar): wider falloff, not luma-gated, so dim corners also sink.
		float vig_x = smoothstep(0.16, 0.70, length(vig_d));
		graded *= (1.0 - vig_x * vignette_extra);

		col = mix(col, graded, grade_enabled);
	}

	if (hl_knee < 0.999) {
		// Per-channel exponential shoulder: identity below the knee, rolls off toward 1.0 above it
		float span = 1.0 - hl_knee;
		vec3 over = max(col - vec3(hl_knee), vec3(0.0));
		col = min(col, vec3(hl_knee)) + span * (vec3(1.0) - exp(-over / span));
	}

	if (grain > 0.0001) {
		// Static per-pixel grain (no TIME, so screenshots stay deterministic); weighted to mid-tones like film
		float gn = pg_hash12(floor(FRAGCOORD.xy)) + pg_hash12(floor(FRAGCOORD.xy) + vec2(41.7, 13.3)) - 1.0;
		float gl = dot(col, vec3(0.299, 0.587, 0.114));
		col += vec3(gn * grain * (0.35 + 0.65 * smoothstep(0.02, 0.35, gl) * (1.0 - smoothstep(0.6, 0.95, gl))));
	}

	COLOR = vec4(col, 1.0);
}
