shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

// Upgraded Jiangnan Qingxi Emerald Canal Water Shader (Daytime Translucent Jade + Nighttime Shimmering Reflections)
// - Dual-layer low + high frequency cross-flowing FBM wave ripples with bold 2.8 normal gradient
//   so bridgehead lanterns, moonlight & combat fire seas dance across the water via real PBR Schlick-GGX!
// - 3-stop emerald depth absorption + clear shallow riverbed-pebble refraction + natural bank/pier contact foam
// - u_dusk_blend + Fresnel sky/moon reflection + animated riverside/bridge warm lantern water shimmer

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;

uniform vec3 shallow_col : source_color = vec3(0.11, 0.28, 0.24);
uniform vec3 mid_col : source_color = vec3(0.042, 0.15, 0.165);
uniform vec3 deep_col : source_color = vec3(0.018, 0.068, 0.095);
uniform vec3 foam_col : source_color = vec3(0.82, 0.90, 0.88);
uniform vec3 glint_col : source_color = vec3(1.00, 0.90, 0.66);
uniform float flow_speed = 0.42;
uniform float foam_depth = 0.34;
uniform float u_dusk_blend : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sun_dir_world = vec3(0.62, -0.34, -0.71);
uniform vec3 moon_dir_world = vec3(-0.55, -0.58, 0.60);
// Parameterized canal geometry (defaults keep Chunk(0,0) Qingxi Canal 100% identical!)
uniform float canal_center_x = 0.0;
uniform float canal_center_z = 0.0;
uniform float canal_half_width = 7.5;
uniform float canal_axis_x = 0.0;      // 0.0 = N-S canal (banks on X), 1.0 = E-W sluice (banks on Z)
uniform float sluice_indoor = 0.0;     // 1.0 = indoor recessed Mohist sluice trough
uniform float flower_boat_refl = 0.0;  // 1.0 = Yanyu Grand Canal with Tingyue Flower Boat reflections
uniform int water_style_mode = 2;
// 2026-12-04 美术质感轮：1.0 = 反光柔化。横波笔触（反照率）不变，只让参与打光的法线变缓、粗糙度变高，
// 天空/月光反射不再碎成一块块白斑；夜里再压一点镜面。0.0 = 原样（--polish-off）。
uniform float refl_soften : hint_range(0.0, 1.0) = 0.0;      // Default 2 = Option B (水墨青澜 · 经典 HD-2D 横波叠浪); 0=legacy comparison only
// 2026-12-05 第六轮后（冲 8 分）：水面倒影。ssr_amount>0 时用屏幕空间光线步进反射岸上建筑、桥和亮窗；
// lantern_refl_* 按灯笼世界坐标在水面画夜里的暖色拉长光条；rain_ripple>0 时叠加雨点涟漪。全部默认 0（--polish-off 原样）。
uniform float ssr_amount : hint_range(0.0, 1.0) = 0.0;
uniform float lantern_refl_amount : hint_range(0.0, 3.0) = 0.0;
uniform int lantern_refl_count = 0;
uniform vec4 lantern_refl_pos[16];
uniform float rain_ripple : hint_range(0.0, 1.0) = 0.0;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}

float gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(hash22(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0));
	float b = dot(hash22(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(hash22(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(hash22(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return 0.5 + 0.5 * mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float water_fbm_low(vec2 p) {
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	float v = 0.62 * gnoise(p);
	p = rot * p * 2.02 + vec2(3.7, 1.9);
	v += 0.38 * gnoise(p);
	return v;
}

float sample_wave_height(vec2 xz, float t) {
	vec2 uv_lo = xz * vec2(0.42, 0.26) + vec2(t * 0.14, -t * 0.68);
	vec2 uv_mid = xz * vec2(0.95, 0.68) + vec2(-t * 0.26, -t * 0.44);
	vec2 uv_hi = xz * vec2(2.65, 2.20) + vec2(t * 0.42, -t * 0.96);
	return water_fbm_low(uv_lo) * 0.42 + water_fbm_low(uv_mid) * 0.36 + gnoise(uv_hi) * 0.22;
}

float rr_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Rain-drop ripple rings: one drop per cell, random centre and phase. Returns the ring slope (xz) and a ring mask (z).
vec3 rain_rings(vec2 p, float tt) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float h = rr_hash(cell);
	vec2 c = vec2(rr_hash(cell + 17.3), rr_hash(cell + 41.9)) * 0.5 + 0.25;
	float ph = fract(tt * (0.85 + 0.3 * h) + h);
	vec2 d = f - c;
	float r = length(d);
	float rad = ph * 0.30;
	float fade = (1.0 - ph) * (1.0 - ph);
	float ring = exp(-pow((r - rad) / 0.030, 2.0)) * fade;
	float wave = sin((r - rad) * 95.0) * ring;
	return vec3(d / max(r, 0.0001) * wave, ring);
}

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * flow_speed;
	float dusk = clamp(u_dusk_blend, 0.0, 1.0);

	// ── STAGE 2 NEW WATER OPTIONS (water_style_mode 1 & 2): ZERO daytime sunset noise! ──
	if (water_style_mode >= 1) {
		// Reconstruct true vertical water depth from DEPTH_TEXTURE
		float raw_d2 = texture(depth_tex, SCREEN_UV).r;
		float wdepth2 = 2.4;
		if (raw_d2 > 0.00001) {
			vec3 ndc2 = vec3(SCREEN_UV * 2.0 - 1.0, raw_d2);
			vec4 vb2 = INV_PROJECTION_MATRIX * vec4(ndc2, 1.0);
			vb2.xyz /= max(abs(vb2.w), 0.0001) * sign(vb2.w);
			vec3 wb2 = (INV_VIEW_MATRIX * vec4(vb2.xyz, 1.0)).xyz;
			wdepth2 = clamp(wp.y - wb2.y, 0.0, 6.0);
		}
		float is_sluice2 = clamp(sluice_indoor, 0.0, 1.0);
		float is_yanyu2 = clamp(flower_boat_refl, 0.0, 1.0);
		float is_qingxi2 = (1.0 - is_yanyu2) * (1.0 - is_sluice2);
		float eff_d2 = mix(wdepth2, max(wdepth2 + 1.85, 2.05), is_sluice2);

		float bank_d2 = mix(abs(wp.x - canal_center_x), abs(wp.z - canal_center_z), clamp(canal_axis_x, 0.0, 1.0));
		float along_z2 = mix(wp.z - canal_center_z, wp.x - canal_center_x, clamp(canal_axis_x, 0.0, 1.0));
		float chw2 = max(canal_half_width, 0.5);
		float bnorm2 = clamp(bank_d2 / chw2, 0.0, 1.25);

		// Low-frequency pixel-grid quantized coordinates for stylized HD-2D ripples
		float ppu_w = (water_style_mode == 1) ? 10.5 : 11.5;
		vec2 q_xz = floor(wp.xz * ppu_w) / ppu_w;
		float h_lo = 0.0;
		float h_x = 0.0;
		float h_z = 0.0;
		float crest_stroke = 0.0;
		float trough_dark = 0.0;

		if (water_style_mode == 1) {
			// Option A: 清溪碧玉 — distinct low-frequency pixel-grid cellular ripples (never flat frosted glass!)
			vec2 p1 = q_xz * vec2(0.46, 0.34) + vec2(t * 0.10, -t * 0.44);
			vec2 p2 = q_xz * vec2(0.92, 0.72) + vec2(-t * 0.16, -t * 0.30);
			h_lo = water_fbm_low(p1) * 0.56 + water_fbm_low(p2) * 0.44;
			float e1 = 0.18;
			h_x = water_fbm_low(p1 + vec2(e1 * 0.46, 0.0)) * 0.56 + water_fbm_low(p2 + vec2(e1 * 0.92, 0.0)) * 0.44;
			h_z = water_fbm_low(p1 + vec2(0.0, e1 * 0.34)) * 0.56 + water_fbm_low(p2 + vec2(0.0, e1 * 0.72)) * 0.44;
			float band = floor(h_lo * 5.0) / 5.0;
			crest_stroke = clamp(smoothstep(0.55, 0.74, h_lo) * 0.85 + step(0.66, band) * 0.25, 0.0, 1.0);
			trough_dark = smoothstep(0.48, 0.24, h_lo);
		} else {
			// Option B: 水墨青澜 — anisotropic horizontal stepped pixel-wave strokes (HD-2D classic)
			// Polish: finer stroke grid so the pixel strokes stay but no longer read as big flat blocks.
			float gx = mix(6.8, 18.0, step(0.5, refl_soften));
			float gz = mix(13.0, 26.0, step(0.5, refl_soften));
			vec2 q_str = vec2(floor(wp.x * gx) / gx, floor(wp.z * gz) / gz);
			vec2 ps1 = q_str * vec2(0.30, 0.72) + vec2(0.0, -t * 0.48);
			vec2 ps2 = q_str * vec2(0.58, 1.25) + vec2(t * 0.08, -t * 0.32);
			float w1 = gnoise(ps1);
			float w2 = gnoise(ps2);
			h_lo = w1 * 0.56 + w2 * 0.44;
			float e2 = 0.18;
			h_x = gnoise(ps1 + vec2(e2 * 0.30, 0.0)) * 0.56 + gnoise(ps2 + vec2(e2 * 0.58, 0.0)) * 0.44;
			h_z = gnoise(ps1 + vec2(0.0, e2 * 0.72)) * 0.56 + gnoise(ps2 + vec2(0.0, e2 * 1.25)) * 0.44;
			float h_step = floor(h_lo * 5.0) / 5.0;
			float row_line = smoothstep(0.60, 0.72, w2) * smoothstep(0.44, 0.64, w1);
			crest_stroke = clamp(row_line * 0.96 + step(0.68, h_step) * 0.26, 0.0, 1.0);
			trough_dark = smoothstep(0.46, 0.22, h_lo);
		}

		vec2 sl2 = vec2(h_lo - h_x, h_lo - h_z);
		float rsw = clamp(refl_soften, 0.0, 1.0);
		// Night tweaks for the Qingxi river only; the ch1 flower-boat river keeps the earlier look (GPU check: it went grey).
		float dn = dusk * (1.0 - clamp(flower_boat_refl, 0.0, 1.0));
		if (rsw > 0.0) {
			// Lighting normal from smooth (unquantized) waves plus two layers of fine moving ripples:
			// the sun/sky now breaks into small glints instead of whole flat cells lighting up (blocky reflections).
			vec2 sp1 = wp.xz * vec2(0.30, 0.72) + vec2(0.0, -t * 0.48);
			vec2 sp2 = wp.xz * vec2(0.58, 1.25) + vec2(t * 0.08, -t * 0.32);
			float es = 0.12;
			float s0 = gnoise(sp1) * 0.56 + gnoise(sp2) * 0.44;
			float sx = gnoise(sp1 + vec2(es * 0.30, 0.0)) * 0.56 + gnoise(sp2 + vec2(es * 0.58, 0.0)) * 0.44;
			float sz = gnoise(sp1 + vec2(0.0, es * 0.72)) * 0.56 + gnoise(sp2 + vec2(0.0, es * 1.25)) * 0.44;
			vec2 fr1 = wp.xz * vec2(3.1, 4.6) + vec2(t * 0.55, -t * 1.10);
			vec2 fr2 = wp.xz * vec2(5.3, 3.7) + vec2(-t * 0.80, -t * 0.62);
			float ef = 0.05;
			float f0 = gnoise(fr1) * 0.5 + gnoise(fr2) * 0.5;
			float fx = gnoise(fr1 + vec2(ef * 3.1, 0.0)) * 0.5 + gnoise(fr2 + vec2(ef * 5.3, 0.0)) * 0.5;
			float fz = gnoise(fr1 + vec2(0.0, ef * 4.6)) * 0.5 + gnoise(fr2 + vec2(0.0, ef * 3.7)) * 0.5;
			// Night: fine ripples mostly off; under the moon they turned every tiny facet into a white dot.
			vec2 sl_smooth = vec2(s0 - sx, s0 - sz) + vec2(f0 - fx, f0 - fz) * mix(0.55, 0.30, dn);
			sl2 = mix(sl2, sl_smooth, rsw);
		}
		float rain_ring_m = 0.0;
		if (rain_ripple > 0.001) {
			vec3 rr1 = rain_rings(wp.xz * 1.6, TIME * 1.10);
			vec3 rr2 = rain_rings(wp.xz * 2.3 + vec2(7.1, 3.3), TIME * 1.35 + 0.37);
			sl2 += (rr1.xy + rr2.xy * 0.8) * 0.055 * rain_ripple;
			rain_ring_m = max(rr1.z, rr2.z * 0.8) * rain_ripple;
		}
		// True DEPTH_TEXTURE + canal-center depth gradient (shallow emerald bank -> rich deep ink-teal center; strictly darker than sunlit stone!)
		float center_deep_boost = (1.0 - smoothstep(0.18, 0.92, bnorm2)) * 1.35 * (1.0 - is_sluice2);
		float depth_grad = eff_d2 + center_deep_boost;

		vec3 day_sh = (water_style_mode == 1) ? vec3(0.15, 0.33, 0.30) : vec3(0.13, 0.31, 0.32);
		vec3 day_md = (water_style_mode == 1) ? vec3(0.055, 0.175, 0.195) : vec3(0.040, 0.145, 0.180);
		vec3 day_dp = (water_style_mode == 1) ? vec3(0.022, 0.082, 0.118) : vec3(0.015, 0.062, 0.105);

		vec3 ngt_sh = vec3(0.055, 0.130, 0.180);
		vec3 ngt_md = vec3(0.026, 0.072, 0.118);
		vec3 ngt_dp = vec3(0.012, 0.038, 0.072);

		vec3 sh_c2 = mix(day_sh, ngt_sh, dusk);
		vec3 md_c2 = mix(day_md, ngt_md, dusk);
		vec3 dp_c2 = mix(day_dp, ngt_dp, dusk);

		vec3 wcol2 = mix(sh_c2, md_c2, smoothstep(0.12, 0.95, depth_grad));
		wcol2 = mix(wcol2, dp_c2, smoothstep(0.90, 2.55, depth_grad));

		// Subtle clean shallow bank refraction ONLY in genuinely shallow edges (zero muddy seabed bleed under Yanyu Flower Boat!)
		float boat_mask_suppress = 1.0;
		if (is_yanyu2 > 0.01) {
			float fb_z_sup = abs(along_z2);
			boat_mask_suppress = mix(1.0, 0.08, smoothstep(26.0, 15.0, fb_z_sup));
		}
		float trans2 = exp(-depth_grad * 2.55) * (1.0 - is_sluice2 * 0.90) * boat_mask_suppress;
		vec2 tiny_refr = clamp(SCREEN_UV + sl2 * 0.006 * smoothstep(0.0, 0.50, eff_d2), vec2(0.002), vec2(0.998));
		vec3 bed2 = texture(screen_tex, tiny_refr).rgb;
		float bed_l = dot(bed2, vec3(0.299, 0.587, 0.114));
		vec3 bed_clean = mix(vec3(bed_l) * vec3(0.62, 0.80, 0.78), sh_c2 * 1.15, 0.55);
		vec3 col2 = mix(wcol2, bed_clean, clamp(trans2 * 0.34, 0.0, 0.34));

		// Crisp stylized pixel wave crests & dark current troughs (gives vivid living water texture!)
		vec3 wave_hi_c = mix(vec3(0.28, 0.47, 0.48), vec3(0.14, 0.27, 0.40), dusk);
		col2 = mix(col2, wave_hi_c, crest_stroke * mix(0.42, 0.50, float(water_style_mode == 2)));
		col2 *= mix(1.0, 0.74, trough_dark * (1.0 - dusk * 0.30));

		if (is_sluice2 > 0.01) {
			float sl_ao = mix(1.0, 0.28, smoothstep(0.48, 0.96, bnorm2));
			col2 *= mix(1.0, sl_ao, is_sluice2);
		}

		// Polish: broad slow tone patches so large water areas are not one flat teal.
		float macro_tone = gnoise(wp.xz * vec2(0.075, 0.060) + vec2(t * 0.020, -t * 0.035));
		// Night (Qingxi river): smaller tone swing, the big patches read as blotches on GPU.
		col2 *= mix(1.0, 0.86 + 0.26 * macro_tone, rsw * mix(0.70, 0.30, dn));
		// GPU checks: lifting the night river read as grey ice (0.45), then still brighter than the lantern pools (0.33).
		// Keep it slightly below the lanterns, with a faint blue-teal bias.
		col2 = mix(col2, col2 * vec3(0.88, 0.96, 0.96), rsw * dn);
		// 第十轮后：运河近岸那条平的亮青浅水带：靠岸墙一侧被石岸压暗、颜色由青过渡到深墨绿，
		// 再叠一层缓慢流动的深浅斑，近岸不再是一条均匀的亮带（只在运河上、且开了美术增强时）。
		float near_bank = smoothstep(chw2 * 0.62, chw2 * 0.97, bank_d2) * (1.0 - is_sluice2) * is_yanyu2 * rsw;
		float nb_mott = gnoise(wp.xz * vec2(0.55, 0.32) + vec2(t * 0.05, -t * 0.12));
		vec3 nb_deep = mix(vec3(0.030, 0.105, 0.110), vec3(0.020, 0.050, 0.085), dusk);
		col2 = mix(col2, nb_deep * (0.70 + 0.6 * nb_mott), near_bank * 0.80);
		col2 *= mix(1.0, 0.58 + 0.24 * nb_mott, near_bank * smoothstep(chw2 * 0.85, chw2 * 0.99, bank_d2));

		// Organic broken pixel-styled shoreline, pier & boat-hull foam (NO rigid straight 1px outline!)
		float f_noise2 = gnoise(q_xz * vec2(1.45, 1.30) + vec2(0.0, -t * 0.44));
		float f_macro = gnoise(q_xz * vec2(0.42, 0.38) + vec2(4.3, -t * 0.22));
		float foam_break = smoothstep(0.36, 0.74, f_noise2 * 0.58 + f_macro * 0.42);
		float depth_foam2 = (1.0 - smoothstep(0.04, 0.52, eff_d2 + (f_noise2 - 0.5) * 0.26)) * (1.0 - is_sluice2 * 0.72) * boat_mask_suppress;
		float edge_w2 = max(0.55, chw2 * 0.085);
		float bank_foam2 = smoothstep(chw2 - edge_w2, chw2 - 0.05, bank_d2 + (f_macro - 0.5) * 0.65) * 0.82;
		float boat_foam2 = 0.0;
		float night_boat_glow_w = 0.0;

		if (is_yanyu2 > 0.01) {
			float fb_x2 = abs(wp.x - canal_center_x);
			float fb_z2 = abs(along_z2);
			float tap2 = clamp((fb_z2 - 11.2) / 8.0, 0.0, 1.0);
			float hhw2 = (fb_z2 <= 19.4) ? (7.25 * pow(max(1.0 - tap2, 0.0), 0.74)) : 0.0;
			float hgap2 = max(fb_x2 - hhw2, max(fb_z2 - 19.0, 0.0));
			// Crisp dark hull contact shadow on deep canal water
			float hull_ao2 = smoothstep(0.0, 2.8, hgap2);
			col2 *= mix(0.52, 1.0, mix(1.0, hull_ao2, smoothstep(22.0, 15.0, fb_z2)));
			// Broken pixel waterline collar hugging boat hull
			float hring2 = (1.0 - smoothstep(0.05, 0.82, hgap2 + (f_noise2 - 0.5) * 0.32)) * smoothstep(20.5, 16.5, fb_z2);
			boat_foam2 = hring2 * smoothstep(0.30, 0.72, f_noise2) * 0.92 * is_yanyu2;
			// Localized boat lantern reflection zone (tightly hugs illuminated boat hull at night only — ZERO wide orange sunset wash!)
			night_boat_glow_w = exp(-pow(max(hgap2 - 0.1, 0.0) / 1.9, 1.8)) * smoothstep(20.5, 15.0, fb_z2) * is_yanyu2;
		}

		// Polish: depth-based foam only counts near the banks; open water with a shallow or unreliable depth read stays clear.
		depth_foam2 *= mix(1.0, smoothstep(0.72, 0.94, bnorm2), rsw);
		float foam_raw = max(max(depth_foam2 * 0.85, bank_foam2), boat_foam2);
		float foam_m2 = smoothstep(0.34, 0.68, foam_raw * foam_break);
		vec3 foam_c2 = mix(vec3(0.84, 0.90, 0.90), vec3(0.50, 0.62, 0.72), dusk * 0.58);
		col2 = mix(col2, foam_c2, foam_m2 * mix(0.54, 0.70, rsw));
		// Polish: thin bright lace right at the waterline (stone banks, steps, piers).
		float lace = (1.0 - smoothstep(0.02, 0.16, eff_d2 + (f_noise2 - 0.5) * 0.10)) * (1.0 - is_sluice2) * boat_mask_suppress;
		lace *= smoothstep(0.40, 0.62, gnoise(wp.xz * vec2(3.4, 3.0) + vec2(0.0, -t * 0.7)));
		lace *= smoothstep(0.84, 0.97, bnorm2);
		col2 = mix(col2, foam_c2 * 1.04, clamp(lace * rsw * 0.62, 0.0, 0.62));

		// Clean stylized ripple normal (expressive facets without noisy muddy blobs)
		float n_amp = (water_style_mode == 1) ? 2.6 : 2.9;
		n_amp *= mix(1.0, 0.80, clamp(refl_soften, 0.0, 1.0));
		vec3 wn2 = normalize(vec3(sl2.x * n_amp, 1.0, sl2.y * n_amp));
		vec3 vn2 = normalize((VIEW_MATRIX * vec4(wn2, 0.0)).xyz);
		NORMAL = vn2;

		// Restrained True Day/Night Sky Fresnel Reflection (Day = crisp Jiangnan sky-celadon; Night = cool moonlit indigo!)
		float ndv2 = clamp(dot(vn2, normalize(VIEW)), 0.0, 1.0);
		float fres2 = pow(1.0 - ndv2, 3.2);
		vec3 sky_day2 = mix(vec3(0.44, 0.56, 0.59), vec3(0.08, 0.16, 0.18), is_sluice2);
		vec3 sky_ngt2 = mix(vec3(0.16, 0.28, 0.44), vec3(0.05, 0.10, 0.15), is_sluice2);
		vec3 refl_sky2 = mix(sky_day2, sky_ngt2, dusk);
		col2 = mix(col2, refl_sky2, clamp(fres2 * mix(0.28, 0.46, dusk) * mix(1.0, 0.25, is_sluice2), 0.0, 0.48));

		// Crisp day/night directional sun/moon glint on wave crests (Day = cool silver-white; Night = cool moonlight silver-blue!)
		vec3 ldir2 = normalize(mix(sun_dir_world, moon_dir_world, dusk));
		vec3 vw2 = normalize(CAMERA_POSITION_WORLD - wp);
		vec3 hw2 = normalize(-ldir2 + vw2);
		float sp_w2 = pow(max(dot(wn2, hw2), 0.0), 42.0);
		float spk2 = smoothstep(0.20, 0.68, sp_w2) * (0.40 + 0.60 * crest_stroke) * mix(1.0, 0.25, is_sluice2);
		// Polish: the broad glint lobe lit whole patches white (the blocky reflections). Keep only tight sparkles.
		float sp_tight = pow(max(dot(wn2, hw2), 0.0), 220.0);
		// Night: tight sparkles became a field of white dots under the moon; use a soft broad moon sheen instead
		// (normals are smooth now, so the broad lobe gives soft streaks, not the old blocks).
		float spk_pol = mix(smoothstep(0.35, 0.90, sp_tight) * 0.55, smoothstep(0.10, 0.60, sp_w2) * 0.06, dn) * mix(1.0, 0.25, is_sluice2);
		spk2 = mix(spk2, spk_pol, clamp(refl_soften, 0.0, 1.0));
		vec3 glint2 = mix(vec3(0.88, 0.94, 0.94), vec3(0.62, 0.78, 0.98), dusk);

		// Night-ONLY crisp narrow pixel-crest lantern shimmer right next to banks & boat windows (NO smudgy sunset noise!)
		float night_gate = smoothstep(0.25, 0.85, dusk);
		float bank_l = smoothstep(chw2 * 0.74, chw2 * 0.99, bank_d2) * (1.0 - is_sluice2);
		float crest_sharp = pow(crest_stroke, 1.65);
		vec3 night_lantern_emit = vec3(0.96, 0.66, 0.28) * night_gate * (bank_l * 0.24 + night_boat_glow_w * 0.42) * crest_sharp;
		vec3 night_boat_red = vec3(0.68, 0.20, 0.14) * night_gate * night_boat_glow_w * 0.14 * crest_sharp;
		vec3 body_sheen2 = mix(vec3(0.0), vec3(0.026, 0.060, 0.104), night_gate) * (0.35 + 0.65 * fres2) * mix(1.0, 0.35, is_sluice2);

		// ── 第六轮后：屏幕空间倒影（岸上建筑、桥、亮窗、灯笼本体）──
		vec3 ssr_add = vec3(0.0);
		if (ssr_amount > 0.001) {
			// 第六轮后：倒影和灯笼光条会给河面加亮，这里把夜河底色压暗约 36%（第七轮显卡夜河 0.318，目标约 0.25 且低于灯笼区），
			// 船战河面压 4.5%（0.491 → 约 0.483）。
			// 第八轮后：显卡夜河 0.276（灯笼区 0.307），底色再压约 25%（0.64→0.47），倒影加强后整体约 -9%；船战河 0.490 → 0.483 再压 1.4%。
			// 第九轮后：显卡夜河 0.267（目标 0.25）、运河白天 0.240（目标 0.232）、船战河 0.489（目标 0.483）：再各压一档。
			col2 *= mix(1.0, 0.37, dusk * (1.0 - clamp(flower_boat_refl, 0.0, 1.0))) * mix(1.0, mix(0.74, 0.91, dusk), clamp(flower_boat_refl, 0.0, 1.0));
		}
		if (ssr_amount > 0.001 && is_sluice2 < 0.5) {
			vec3 rn_w = normalize(vec3(sl2.x * n_amp * 0.32, 1.0, sl2.y * n_amp * 0.32));
			vec3 rn_v = normalize((VIEW_MATRIX * vec4(rn_w, 0.0)).xyz);
			vec3 rdir = reflect(normalize(VERTEX), rn_v);
			vec3 rp = VERTEX + rdir * 0.05;
			vec3 rp_prev = rp;
			float stp = 0.22;
			float travel = 0.0;
			bool hit = false;
			vec2 huv = vec2(0.0);
			for (int si = 0; si < 26; si++) {
				rp_prev = rp;
				rp += rdir * stp;
				travel += stp;
				vec4 cp = PROJECTION_MATRIX * vec4(rp, 1.0);
				if (cp.w <= 0.0) { break; }
				vec2 suv = cp.xy / cp.w * 0.5 + 0.5;
				if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) { break; }
				float rdz = textureLod(depth_tex, suv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
				vec3 sndc = vec3(suv * 2.0 - 1.0, rdz * 2.0 - 1.0);
#else
				vec3 sndc = vec3(suv * 2.0 - 1.0, rdz);
#endif
				vec4 sv = INV_PROJECTION_MATRIX * vec4(sndc, 1.0);
				float sz = sv.z / sv.w;
				float dz = sz - rp.z;
				if (dz > 0.0 && dz < 0.55 + stp * 1.6) {
					// refine between the last two samples
					vec3 lo = rp_prev;
					vec3 hi = rp;
					for (int bi = 0; bi < 4; bi++) {
						vec3 mid = (lo + hi) * 0.5;
						vec4 cm = PROJECTION_MATRIX * vec4(mid, 1.0);
						vec2 muv = cm.xy / cm.w * 0.5 + 0.5;
						float mdz = textureLod(depth_tex, muv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
						vec3 mndc = vec3(muv * 2.0 - 1.0, mdz * 2.0 - 1.0);
#else
						vec3 mndc = vec3(muv * 2.0 - 1.0, mdz);
#endif
						vec4 mv = INV_PROJECTION_MATRIX * vec4(mndc, 1.0);
						if (mv.z / mv.w - mid.z > 0.0) { hi = mid; } else { lo = mid; }
					}
					vec4 ch = PROJECTION_MATRIX * vec4(hi, 1.0);
					huv = ch.xy / ch.w * 0.5 + 0.5;
					hit = true;
					break;
				}
				stp *= 1.20;
			}
			if (hit) {
				float edge_f = smoothstep(0.0, 0.07, huv.x) * smoothstep(1.0, 0.93, huv.x) * smoothstep(0.0, 0.09, huv.y) * smoothstep(1.0, 0.91, huv.y);
				float dist_f = 1.0 - smoothstep(16.0, 30.0, travel);
				// ripples smear the mirror image into vertical streaks (lantern and window reflections stretch)
				// 第九轮后：倒影更清楚：波纹横向抖动减半、竖向拖影缩短，中心样本权重加大。
				vec2 suv0 = huv + vec2(sl2.x * 0.010, 0.0);
				float sy = 0.0035 + 0.003 * dusk;
				vec3 rc = textureLod(screen_tex, clamp(suv0, vec2(0.001), vec2(0.999)), 0.0).rgb * 0.46;
				rc += textureLod(screen_tex, clamp(suv0 + vec2(0.0, sy), vec2(0.001), vec2(0.999)), 0.0).rgb * 0.18;
				rc += textureLod(screen_tex, clamp(suv0 - vec2(0.0, sy), vec2(0.001), vec2(0.999)), 0.0).rgb * 0.18;
				rc += textureLod(screen_tex, clamp(suv0 + vec2(0.0, sy * 2.2), vec2(0.001), vec2(0.999)), 0.0).rgb * 0.09;
				rc += textureLod(screen_tex, clamp(suv0 - vec2(0.0, sy * 2.2), vec2(0.001), vec2(0.999)), 0.0).rgb * 0.09;
				// water tints and darkens what it mirrors
				// 第八轮后：运河房屋和桥的倒影要看得清：倒影权重加大约三成，夜里亮窗/灯笼倒影少压一点。
				rc *= mix(vec3(0.66, 0.80, 0.82), vec3(0.80, 0.82, 0.90), dusk);
				float ssr_w = min(ssr_amount * edge_f * dist_f * mix(0.56, 0.80, fres2) * (1.0 - foam_m2 * 0.8) * (1.0 + 0.45 * near_bank), 0.88);
				col2 *= (1.0 - ssr_w);
				ssr_add = rc * ssr_w;
			}
		}

		// ── 第六轮后：夜里灯笼在水面的暖色拉长光条（按灯笼世界坐标算镜像点，沿视线方向拉长，横向波纹打碎）──
		vec3 lan_streak = vec3(0.0);
		if (lantern_refl_amount > 0.001 && lantern_refl_count > 0 && is_sluice2 < 0.5) {
			vec3 cam_w = CAMERA_POSITION_WORLD;
			for (int li = 0; li < 16; li++) {
				if (li >= lantern_refl_count) { break; }
				vec4 lq = lantern_refl_pos[li];
				float hgt = lq.y - wp.y;
				if (hgt < 0.25) { continue; }
				vec3 lm = vec3(lq.x, wp.y - hgt, lq.z);
				float kk = (cam_w.y - wp.y) / max(cam_w.y - lm.y, 0.01);
				vec2 sxz = cam_w.xz + (lm.xz - cam_w.xz) * kk;
				vec2 fwd = normalize(lm.xz - cam_w.xz + vec2(0.0001));
				vec2 dl = wp.xz - sxz;
				float al = dot(dl, fwd);
				float ac = dot(dl, vec2(-fwd.y, fwd.x));
				// Streak = the stretch from the mirror point S to just past the lantern's foot, then a tail out
				// across the water away from the camera, so lanterns on the near bank still lay a streak on the water.
				float al_l = dot(lq.xz - sxz, fwd);
				// (the bank and the lantern body hide the first ~5 m behind the lantern, so the tail runs ~9 m)
				float over = (al < 0.0) ? (-al / (2.4 + hgt * 1.6)) : ((al > al_l) ? ((al - al_l) / (3.0 + hgt * 2.4)) : 0.0);
				// 第七轮后：光条不再随距离变宽（之前越远越宽，成了带硬边的楔形光晕），底光也压低，只留被波纹打碎的亮段。
				float wid = 0.20 + 0.008 * abs(al - al_l);
				float g = exp(-(ac * ac) / (wid * wid)) * exp(-pow(over, 1.6));
				if (g > 0.003) {
					float dash = smoothstep(0.42, 0.70, gnoise(vec2(ac * 2.2 + float(li) * 3.1, al * 6.0 - TIME * 1.3)));
					lan_streak += vec3(1.0, 0.60, 0.24) * g * (0.08 + 0.92 * dash) * lq.w;
				}
			}
			lan_streak *= lantern_refl_amount * night_gate;
		}

		// 第十轮后：船战河面近白像素多半来自白沫/亮波峰的反照率：运河上把最亮通道软压到约 0.66 以下。
		float al_mx = max(col2.r, max(col2.g, col2.b));
		float al_cap = 0.56 + 0.10 * (1.0 - exp(-max(al_mx - 0.56, 0.0) / 0.10));
		col2 *= mix(1.0, min(1.0, al_cap / max(al_mx, 0.0001)), is_yanyu2);
		ALBEDO = col2;
		float rs2 = clamp(refl_soften, 0.0, 1.0);
		// Polish: engine specular mostly off (it mirrored the bright sky into big white patches);
		// sky colour comes from the Fresnel mix above and sparkle from the small emissive glints.
		// Night (Qingxi river only): slightly smoother and a touch more specular for a faint moon sheen.
		ROUGHNESS = mix(mix(0.15, mix(0.46, 0.46, dn), rs2), 0.50, foam_m2);
		METALLIC = 0.02;
		SPECULAR = mix(0.54, mix(mix(0.12, 0.08, dusk), 0.08, dn), rs2);
		EMISSION = glint2 * (spk2 * mix(0.22, 0.52, dusk)) + night_lantern_emit + night_boat_red + body_sheen2
			+ ssr_add + lan_streak + refl_sky2 * (rain_ring_m * 0.10);
		// 第九轮后：船战河面中心有近白像素、每轮在涨：运河上的自发光软封顶（约 0.62 起压）。
		float em_mx = max(EMISSION.r, max(EMISSION.g, EMISSION.b));
		float em_cap = 0.50 + 0.16 * (1.0 - exp(-max(em_mx - 0.50, 0.0) / 0.16));
		EMISSION *= mix(1.0, min(1.0, em_cap / max(em_mx, 0.0001)), clamp(flower_boat_refl, 0.0, 1.0));
	} else {
		float h = sample_wave_height(wp.xz, t);
	float eps = 0.11;
	float hx = sample_wave_height(wp.xz + vec2(eps, 0.0), t);
	float hz = sample_wave_height(wp.xz + vec2(0.0, eps), t);
	vec2 slope = vec2(h - hx, h - hz);

	// Reconstruct true vertical water depth safely from opaque depth buffer
	float raw_d = texture(depth_tex, SCREEN_UV).r;
	float wdepth = 2.4;
	if (raw_d > 0.00001) {
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_d);
		vec4 view_bed = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		view_bed.xyz /= max(abs(view_bed.w), 0.0001) * sign(view_bed.w);
		vec3 world_bed = (INV_VIEW_MATRIX * vec4(view_bed.xyz, 1.0)).xyz;
		wdepth = clamp(wp.y - world_bed.y, 0.0, 6.0);
	}
	float is_sluice = clamp(sluice_indoor, 0.0, 1.0);
	float is_yanyu = clamp(flower_boat_refl, 0.0, 1.0);
	// Indoor stone sluice trough sits directly over floor slab -> add virtual deep-trough depth so it reads as deep moody canal water, never flat pastel cyan!
	float eff_depth = mix(wdepth, max(wdepth + 1.85, 2.05), is_sluice);

	// Local canal coordinates (supports N-S canals at any X AND E-W sluice channels!)
	float bank_dist = mix(abs(wp.x - canal_center_x), abs(wp.z - canal_center_z), clamp(canal_axis_x, 0.0, 1.0));
	float along_z = mix(wp.z - canal_center_z, wp.x - canal_center_x, clamp(canal_axis_x, 0.0, 1.0));
	float canal_hw = max(canal_half_width, 0.5);
	float bank_norm = clamp(bank_dist / canal_hw, 0.0, 1.25);

	// 3-stop Jiangnan emerald absorption (deeper ink-jade at dusk)
	vec3 sh_c = mix(shallow_col, shallow_col * vec3(0.58, 0.72, 0.86), dusk);
	vec3 md_c = mix(mid_col, mid_col * vec3(0.55, 0.70, 0.90), dusk);
	vec3 dp_c = mix(deep_col, deep_col * vec3(0.65, 0.80, 1.10), dusk);
	vec3 wcol = mix(sh_c, md_c, smoothstep(0.10, 0.95, eff_depth));
	wcol = mix(wcol, dp_c, smoothstep(0.90, 2.50, eff_depth));

	// Organic pebble-bed refraction in shallow outdoor water (attenuated in deep indoor sluice)
	vec2 refr_uv = clamp(SCREEN_UV + slope * 0.045 * smoothstep(0.0, 0.90, eff_depth), vec2(0.002), vec2(0.998));
	vec3 bed_col = texture(screen_tex, refr_uv).rgb;
	float trans = exp(-eff_depth * 0.95) * (1.0 - is_sluice * 0.82);
	vec3 bed_tint = mix(vec3(0.52, 0.78, 0.74), vec3(0.92, 0.97, 0.95), trans);
	vec3 col = mix(wcol, bed_col * bed_tint, clamp(trans * 0.76, 0.0, 0.76));

	// Subtle flowing silk-ink current ribbons + fine dark-emerald wave troughs
	float ribbon = smoothstep(0.50, 0.78, h) * smoothstep(0.08, 0.60, eff_depth);
	float trough = smoothstep(0.48, 0.24, h);
	vec3 rib_col = mix(vec3(0.24, 0.46, 0.40), vec3(0.11, 0.23, 0.33), dusk);
	rib_col = mix(rib_col, vec3(0.08, 0.22, 0.22), is_sluice);
	col = mix(col, rib_col, ribbon * mix(0.34, 0.28, is_sluice));
	col *= mix(1.0, 0.74, trough * (1.0 - dusk * 0.35));

	// Indoor recessed stone sluice wall-edge shadow & ambient occlusion (gives dramatic depth to Watergate channel!)
	if (is_sluice > 0.01) {
		float sluice_edge_ao = mix(1.0, 0.24, smoothstep(0.46, 0.96, bank_norm));
		float sluice_center_depth = mix(0.68, 0.96, smoothstep(0.0, 0.55, bank_norm));
		col *= mix(1.0, sluice_edge_ao * sluice_center_depth, is_sluice);
	}

	// Soft feathered shoreline, shoal & bridge-pier contact foam (parameterized to canal_half_width!)
	float foam_noise = gnoise(wp.xz * vec2(1.4, 1.2) + vec2(0.0, -t * 0.55));
	float is_qingxi = (1.0 - is_yanyu) * (1.0 - is_sluice);
	float bridge_pier_soft = mix(1.0, mix(0.30, 1.0, smoothstep(1.2, 4.4, abs(along_z))), is_qingxi);
	float depth_shore = (1.0 - smoothstep(0.03, foam_depth + 0.18, eff_depth + (h - 0.5) * 0.20)) * bridge_pier_soft * (1.0 - is_sluice * 0.75);
	float edge_band = max(0.32, canal_hw * 0.06);
	float bank_edge = smoothstep(canal_hw - edge_band, canal_hw, bank_dist + (foam_noise - 0.5) * min(0.52, canal_hw * 0.22)) * mix(0.44, 0.28, is_sluice) * bridge_pier_soft;

	// Tingyue Flower Boat curved hull contact shadow, gentle waterline ripple collar & crimson/lantern reflections!
	float boat_foam = 0.0;
	vec3 boat_refl_albedo = vec3(0.0);
	vec3 boat_refl_emit = vec3(0.0);
	if (is_yanyu > 0.01) {
		float fb_x = abs(wp.x - canal_center_x);
		float fb_z = abs(along_z);
		float taper_t = clamp((fb_z - 11.2) / 8.0, 0.0, 1.0);
		float hull_hw = (fb_z <= 19.4) ? (7.25 * pow(max(1.0 - taper_t, 0.0), 0.74)) : 0.0;
		float hull_gap = max(fb_x - hull_hw, max(fb_z - 19.0, 0.0));

		// Grounded dark hull reflection shadow hugging the curved hull waterline
		float hull_ao = smoothstep(0.0, 2.8, hull_gap);
		col *= mix(0.46, 1.0, mix(1.0, hull_ao, smoothstep(21.5, 15.0, fb_z)));

		// Delicate broken waterline ripple foam right along curved hull edge
		float hull_ring = (1.0 - smoothstep(0.04, 0.78, hull_gap + (foam_noise - 0.5) * 0.28)) * smoothstep(20.2, 16.5, fb_z);
		boat_foam = hull_ring * smoothstep(0.38, 0.76, foam_noise) * 0.65 * is_yanyu;

		// Vivid wave-broken crimson lacquer column + warm golden palace-lantern & window reflections on open canal water!
		float refl_env = exp(-pow(max(hull_gap - 0.15, 0.0) / 4.8, 1.35)) * smoothstep(23.0, 14.5, fb_z);
		float wave_break = clamp(0.34 + slope.x * 3.8 + slope.y * 2.4 + (h - 0.42) * 1.15, 0.0, 1.0);
		float streak_hi = smoothstep(0.34, 0.78, wave_break);
		// Alternating window-amber and red-pillar shimmer columns distorted organically by water ripples
		float z_warped = along_z + slope.x * 2.1 + (h - 0.5) * 1.4;
		float gold_cols = smoothstep(0.18, 0.85, 0.5 + 0.5 * cos(z_warped * 1.38));
		float red_cols = smoothstep(0.12, 0.82, 0.5 + 0.5 * sin(z_warped * 1.12 + 0.9));
		// Extra rich bow-lantern & plaque reflection pool near +Z bow (+11..+20) and -Z stern
		float bow_pool = exp(-pow((fb_z - 15.0) / 4.6, 2.0)) * exp(-pow(fb_x / 7.5, 2.0));
		float refl_w = clamp((refl_env * 0.95 + bow_pool * 0.85) * is_yanyu, 0.0, 1.35);

		vec3 red_tint = vec3(0.76, 0.17, 0.10);
		vec3 gold_tint = vec3(1.00, 0.68, 0.24);
		boat_refl_albedo = (red_tint * (0.48 + 0.52 * red_cols) * 0.55 + gold_tint * (0.42 + 0.58 * gold_cols) * 0.68) * refl_w * (0.38 + 0.62 * streak_hi);
		boat_refl_emit = (red_tint * (0.35 + 0.65 * red_cols) * 0.34 + gold_tint * (0.35 + 0.65 * gold_cols) * 0.68) * refl_w * pow(wave_break, 1.55) * mix(0.68, 1.32, dusk);
		col = mix(col, col * 0.52 + boat_refl_albedo, clamp(refl_w * (0.32 + 0.42 * streak_hi), 0.0, 0.72));
	}

	float foam_w = clamp(max(max(depth_shore * 0.72, bank_edge), boat_foam) * smoothstep(0.42, 0.78, foam_noise + depth_shore * 0.18 + boat_foam * 0.25), 0.0, 1.0);
	vec3 eff_foam = mix(foam_col * vec3(0.88, 0.93, 0.92), vec3(0.54, 0.66, 0.74), dusk * 0.55);
	col = mix(col, eff_foam, foam_w * 0.24);

	// Crisp 4.4x analytical finite-difference water normal -> rich dancing ripples & broken reflections!
	vec3 wn = normalize(vec3(slope.x * 4.4, 1.0, slope.y * 4.4));
	vec3 view_n = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	NORMAL = view_n;

	// Restrained ink-celadon Fresnel sky / moonlit reflection (heavily suppressed indoors in Watergate sluice!)
	float ndv = clamp(dot(view_n, normalize(VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.2);
	vec3 day_sky = mix(vec3(0.30, 0.44, 0.42), vec3(0.08, 0.16, 0.17), is_sluice);
	vec3 night_sky = mix(vec3(0.18, 0.30, 0.46), vec3(0.06, 0.11, 0.16), is_sluice);
	vec3 refl_sky = mix(day_sky, night_sky, dusk);
	col = mix(col, refl_sky, clamp(fres * mix(0.24, 0.50, dusk) * mix(1.0, 0.28, is_sluice), 0.0, 0.52));

	// Directional sun / moon specular wave sparkle
	vec3 light_dir = normalize(mix(sun_dir_world, moon_dir_world, dusk));
	vec3 view_world = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 half_w = normalize(-light_dir + view_world);
	float spec_wave = pow(max(dot(wn, half_w), 0.0), mix(40.0, 32.0, dusk));
	float sparkle = smoothstep(0.16, 0.68, spec_wave) * smoothstep(0.46, 0.74, h) * mix(1.0, 0.35, is_sluice);
	vec3 sky_glint = mix(glint_col, vec3(0.64, 0.80, 1.00), dusk);

	// Parameterized riverside & bridge-span warm amber lantern shimmer ribbons in water
	float near_banks = smoothstep(canal_hw * 0.427, canal_hw * 0.96, bank_dist);
	float under_arch_atten = mix(1.0, mix(0.24, 1.0, smoothstep(1.3, 3.0, abs(along_z))), is_qingxi);
	float qingxi_bridges = exp(-pow(along_z / 7.5, 2.0)) * under_arch_atten
		+ 0.75 * exp(-pow((along_z - 44.0) / 6.0, 2.0))
		+ 0.75 * exp(-pow((along_z + 44.0) / 6.0, 2.0))
		+ 0.70 * exp(-pow((along_z - 25.0) / 8.5, 2.0));
	float yanyu_bridges = 0.80 * exp(-pow((along_z - 44.0) / 6.5, 2.0))
		+ 0.80 * exp(-pow((along_z + 44.0) / 6.5, 2.0));
	float bridge_glow = mix(qingxi_bridges, yanyu_bridges, is_yanyu) * (1.0 - is_sluice);
	float lantern_zone = clamp(near_banks * mix(0.42, 0.64, is_yanyu) + bridge_glow * (0.45 + 0.55 * near_banks), 0.0, 1.15);
	// Warm indoor torchlight glints catching Watergate sluice ripples along center current
	float sluice_torch = is_sluice * (1.0 - smoothstep(0.55, 0.98, bank_norm)) * 0.42;
	float ripple_catch = pow(clamp(0.45 + slope.x * 3.8 + slope.y * 2.2, 0.0, 1.0), 2.4) * smoothstep(0.44, 0.74, h);
	vec3 lantern_shimmer = vec3(1.0, 0.62, 0.24) * ((lantern_zone * mix(0.28, 0.90, dusk) * under_arch_atten + sluice_torch) * ripple_catch);

	// Gentle moonlit/celadon water-body sheen ensures night water always reads as luminous liquid
	vec3 water_body_glow = mix(vec3(0.018, 0.048, 0.054), vec3(0.042, 0.092, 0.145), dusk) * (0.35 + 0.65 * fres) * mix(1.0, 0.45, is_sluice);

	ALBEDO = col;
	ROUGHNESS = mix(0.10, 0.44, foam_w);
	METALLIC = 0.04;
	SPECULAR = 0.68;
	EMISSION = sky_glint * (sparkle * mix(0.42, 0.62, dusk)) + lantern_shimmer + boat_refl_emit + water_body_glow + eff_foam * (foam_w * 0.015);
	}
}
