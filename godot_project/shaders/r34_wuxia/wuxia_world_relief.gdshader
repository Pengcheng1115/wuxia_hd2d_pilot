shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// R6-Grade Jiangnan HD-2D World Architectural Relief, Wet-Bank Sheen & PBR Shader
// - Strictly opaque Early-Z (zero ALPHA assignment -> locked 90-120 FPS)
// - Full PBR normal relief (up to 1.50), specular response (up to 0.50), worn low roughness (down to 0.26)
// - Toksvig geometric-normal Specular AA prevents highlight shimmer on 1024px Poly Haven scans
// - Automatic Jiangnan canal wet-bank darkening & glossy reflection band near Qingxi creek (|x| < 11.2, y < 0.45)

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float world_tile_m : hint_range(0.0, 16.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float normal_strength : hint_range(0.0, 1.50) = 1.08;
uniform float specular_strength : hint_range(0.0, 0.50) = 0.36;
uniform float roughness_min : hint_range(0.20, 0.98) = 0.26;
uniform float metallic_scale : hint_range(0.0, 1.0) = 0.0;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform vec3 emissive_color : source_color = vec3(1.0, 0.86, 0.56);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.16;
uniform float shadow_warmth : hint_range(0.0, 1.0) = 0.09;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float parallax_depth : hint_range(0.0, 0.08) = 0.028;
uniform int ground_style_mode = 0; // 0=旧版路径（草地/屋顶/墙裙/侧边石台等全部非铺装部件）；2=方案B沧州古砌，仅由 Batcher.get_paved_ground_mat() 在铺装地面材质上开启；1=方案A（预览贴图已清理，不再使用）
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;
// 2026-12-05 第六轮后（冲 8 分）：雨地质感。rain_polish=1 时地面整体更湿更深、积水更平更亮（反天光、夜里映灯笼暖光条）、
// 积水里有雨点涟漪、地面有细小溅水亮点。0 = 原样（--polish-off）。
uniform float rain_polish : hint_range(0.0, 1.0) = 0.0;
// 第七轮后：铺装地面磨损遮平铺。1 = 大块冷暖明暗起伏 + 每约 4.5 米一块随机朝向的磨亮/污渍斑；0 = 原样。
uniform float ground_wear : hint_range(0.0, 1.0) = 0.0;
uniform float rain_dusk : hint_range(0.0, 1.0) = 0.0;
uniform int lantern_refl_count = 0;
uniform vec4 lantern_refl_pos[16];

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float r33_hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float r33_noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(r33_hash21(i), r33_hash21(i + vec2(1.0, 0.0)), f.x),
		mix(r33_hash21(i + vec2(0.0, 1.0)), r33_hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

vec2 pixel_aa_uv_grad(vec2 uv_in, vec2 tex_size, vec2 duv_x, vec2 duv_y) {
	vec2 px = uv_in * tex_size;
	vec2 fw = max((abs(duv_x) + abs(duv_y)) * tex_size, vec2(0.0001));
	vec2 i = floor(px);
	vec2 f = fract(px);
	vec2 half_w = 0.5 * clamp(fw, vec2(0.001), vec2(1.0));
	vec2 f_aa = clamp(f / (2.0 * half_w), vec2(0.0), vec2(0.5))
		+ clamp((f - (1.0 - half_w)) / (2.0 * half_w), vec2(0.0), vec2(0.5));
	return (i + f_aa) / tex_size;
}

// Rain-drop ripple rings: one drop per cell, random centre and phase. xy = ring slope, z = ring mask, w = splash flash.
vec4 rr_rings(vec2 p, float tt) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float h = r33_hash21(cell);
	vec2 c = vec2(r33_hash21(cell + 17.3), r33_hash21(cell + 41.9)) * 0.5 + 0.25;
	float ph = fract(tt * (0.85 + 0.3 * h) + h);
	vec2 d = f - c;
	float r = length(d);
	float rad = ph * 0.30;
	float fade = (1.0 - ph) * (1.0 - ph);
	float ring = exp(-pow((r - rad) / 0.032, 2.0)) * fade;
	float wave = sin((r - rad) * 90.0) * ring;
	float splash = exp(-r * r / 0.010) * (1.0 - smoothstep(0.0, 0.10, ph));
	return vec4(d / max(r, 0.0001) * wave, ring, splash);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = MODEL_NORMAL_MATRIX * NORMAL;
	v_world_normal = length(wn) > 0.0001 ? normalize(wn) : vec3(0.0, 1.0, 0.0);
}

void fragment() {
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

	vec2 tsize = max(vec2(textureSize(albedo_tex, 0)), vec2(1.0));
	vec2 duv_x = dFdx(uv);
	vec2 duv_y = dFdy(uv);
	float grad_aa = clamp(length(fwidth(wnorm)) * 1.15 + length(fwidth(uv)) * 0.24, 0.0, 0.38);

	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float r_flag = textureLod(rough_tex, uv, 5.0).a;

	bool is_stone_relief = (r_flag >= 0.66 && r_flag <= 0.88);
	bool is_grass_stochastic = (r_flag >= 0.38 && r_flag <= 0.62);
	bool use_pixel_aa = (tsize.x < 512.0);

	vec3 sun_dir = normalize(-vec3(0.62, -0.34, -0.71));
	float sun_face = smoothstep(0.28, 0.88, clamp(dot(wnorm, sun_dir) * 0.5 + 0.5, 0.0, 1.0));
	vec2 wp2 = v_world_pos.xz + vec2(v_world_pos.y * 0.43, v_world_pos.y * 0.71);
	float macro_lo = r33_noise2(wp2 * 0.11 + vec2(1.3, 4.7));
	float macro_hi = (cam_dist < 40.0) ? r33_noise2(wp2 * 0.34 + vec2(9.1, 2.5)) : 0.5;
	float mn = macro_lo * 0.64 + macro_hi * 0.36;

	vec4 tex;
	vec3 nrm_rgb;
	float eff_nrm_depth;
	float eff_rough;
	float eff_spec;
	vec3 bevel_rim_add = vec3(0.0);

	if (is_stone_relief) {
		vec2 uv_eff = uv;
		if (cam_dist < 18.0 && parallax_depth > 0.0005) {
			vec3 n_vs = normalize(NORMAL);
			vec3 t_fb = normalize(cross(n_vs, abs(n_vs.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
			vec3 t_vs = length(TANGENT) > 0.001 ? normalize(TANGENT) : t_fb;
			vec3 b_vs = length(BINORMAL) > 0.001 ? normalize(BINORMAL) : normalize(cross(n_vs, t_vs));
			vec3 view_ts = vec3(dot(VIEW, t_vs), dot(VIEW, b_vs), dot(VIEW, n_vs));

			if (view_ts.z > 0.24) {
				float p_fade = 1.0 - smoothstep(10.0, 18.0, cam_dist);
				float p_scale = parallax_depth * p_fade * smoothstep(0.24, 0.48, view_ts.z);
				if (p_scale > 0.0006) {
					vec2 p_dir = clamp(view_ts.xy / max(view_ts.z, 0.34), vec2(-1.35), vec2(1.35)) * p_scale;
					float layer_depth = 0.50;
					float cur_layer = 0.0;
					float prev_d = 1.0;
					vec2 delta_uv = p_dir * layer_depth;
					vec2 cur_uv = uv;
					float d_cur = 1.0 - textureGrad(rough_tex, cur_uv, duv_x, duv_y).g;
					for (int si = 0; si < 2; si++) {
						if (cur_layer < d_cur) {
							prev_d = d_cur - cur_layer;
							cur_uv -= delta_uv;
							cur_layer += layer_depth;
							d_cur = 1.0 - textureGrad(rough_tex, cur_uv, duv_x, duv_y).g;
						}
					}
					float after_d = d_cur - cur_layer;
					float denom_d = prev_d - after_d;
					float interp_w = (after_d < 0.0 && denom_d > 0.0001) ? clamp(-after_d / denom_d, 0.0, 1.0) : 0.0;
					vec2 final_uv = mix(cur_uv, cur_uv + delta_uv, interp_w);
					vec2 max_off = vec2(max(parallax_depth, 0.028) * 1.35);
					uv_eff = uv + clamp(final_uv - uv, -max_off, max_off);
				}
			}
		}

		vec2 s_uv = use_pixel_aa ? pixel_aa_uv_grad(uv_eff, tsize, duv_x, duv_y) : uv_eff;
		tex = textureGrad(albedo_tex, s_uv, duv_x, duv_y) * tint * COLOR;
		nrm_rgb = textureGrad(normal_tex, s_uv, duv_x, duv_y).rgb;
		vec4 r_sample = textureGrad(rough_tex, s_uv, duv_x, duv_y);

		// World-space multi-scale weathering + Jiangnan damp slate (legacy mode=0 keeps original mortar moss; mode>=1 removes giant blotches!)
		float mortar_mask = 1.0 - smoothstep(0.28, 0.76, r_sample.b);
		float moss_n = r33_noise2(wp2 * 0.17 + vec2(4.2, -7.8)) * 0.65 + r33_noise2(wp2 * 0.52 + vec2(-2.1, 3.4)) * 0.35;
		float damp_n = r33_noise2(wp2 * 0.13 + vec2(-8.3, 5.1));
		float flat_up = smoothstep(0.65, 0.92, wnorm.y);
		float moss_patch = smoothstep(0.56, 0.80, moss_n) * flat_up;
		float damp_patch = smoothstep(0.58, 0.84, damp_n) * flat_up;
		tex.rgb *= mix(0.84, 1.10, mn);
		tex.rgb *= mix(0.66, 1.05, smoothstep(0.28, 0.96, r_sample.b));
		if (ground_style_mode == 0) {
			// Legacy 1024px ground path preserved verbatim until user confirms new ground option
			tex.rgb = mix(tex.rgb, tex.rgb * vec3(0.84, 0.88, 0.90), damp_patch * 0.42);
			tex.rgb = mix(tex.rgb, vec3(0.22, 0.29, 0.17), moss_patch * (0.14 + 0.46 * mortar_mask));
		}

		float zone_rough_mod = 0.0;
		if (ground_style_mode >= 1 && flat_up > 0.35) {
			// V2 Calibrated HD-2D Zoned Ground:
			// - Grounded damp Jiangnan bluestone brightness (target luma 0.25-0.34, matching stone bridge!)
			// - Genuine structural contrast: 3.4:1 wide running-bond strip slabs (Main Roads) vs square/45-deg plaza tiles (Plazas) vs Voronoi gravel (Wall/Alley Fringes)
			// - Dark weathered segmented curbstones (0.26m wide, subtle edge AO, ZERO white road-paint look!)
			// - Soft mortar contrast (12-18%), water-stain dark edge on canal lip, strictly crevice-only localized moss
			bool in_yanyu = (v_world_pos.x >= 110.0);
			float lx = in_yanyu ? (v_world_pos.x - 220.0) : v_world_pos.x;
			float lz = v_world_pos.z;
			float opt_b = (ground_style_mode == 2) ? 1.0 : 0.0;

			bool is_ew_road = false;
			bool is_ns_road = false;
			bool is_plaza = false;
			float curb_w = 0.0;
			float curb_ao_w = 0.0;
			float bank_edge_w = 0.0;
			float wall_edge_w = 0.0;
			float gravel_fringe_w = 0.0;
			float curb_axis_pos = lx;

			// Organic jitter for natural gravel fringe edge (breaks straight lines!)
			float fringe_jit = (r33_noise2(v_world_pos.xz * 1.15 + vec2(3.7, -5.2)) - 0.5) * 0.65;

			if (!in_yanyu) {
				// Qingxi Town: E-W central avenue (|z|<=3.55), W/E main streets (|x+/-22|<=3.55), N/S cross streets
				is_ew_road = (abs(lz) <= 3.55) || (abs(abs(lz) - 44.0) <= 2.95);
				is_ns_road = (abs(abs(lx) - 22.0) <= 3.55);
				bool in_w_plaza = (lx >= -26.1 && lx <= -8.1 && lz >= -11.6 && lz <= 13.6);
				bool in_e_plaza = (lx >= 8.1 && lx <= 26.1 && lz >= -13.1 && lz <= 13.1);
				// 收口修（青溪广场左下直缝）：两座桥头广场内不再让南北街条石切出冷色窄带，广场外缘（|x|≈25.86，贴草地）画一圈路缘石
				bool in_bridge_plaza = in_w_plaza || in_e_plaza;
				if (in_bridge_plaza) {
					is_ns_road = false;
				}
				bool in_inn_plaza = (lx >= -53.2 && lx <= -28.8 && lz >= -11.3 && lz <= -3.2);
				bool in_n_plaza = (lx >= -33.2 && lx <= -10.8 && lz >= -84.2 && lz <= -63.8);
				is_plaza = (in_w_plaza || in_e_plaza || in_inn_plaza || in_n_plaza) && !is_ew_road && !is_ns_road;

				// Narrow grounded curbstones (0.26m wide) framing main road edges & outer plaza lip
				float d_ew_curb = abs(abs(lz) - 3.68);
				float d_ns_curb = in_bridge_plaza ? abs(abs(lx) - 25.86) : abs(abs(abs(lx) - 22.0) - 3.68);
				float d_wplaza_edge = min(abs(lz + 11.45), abs(lz - 13.45));
				float d_eplaza_edge = min(abs(lz + 12.95), abs(lz - 12.95));
				float d_curb_ew = min(d_ew_curb, min(d_wplaza_edge, d_eplaza_edge));
				float d_curb_min = min(d_curb_ew, d_ns_curb);
				curb_axis_pos = (d_ns_curb < d_curb_ew) ? lz : lx;
				curb_w = 1.0 - smoothstep(0.11, 0.25, d_curb_min);
				curb_ao_w = (1.0 - smoothstep(0.24, 0.42, d_curb_min)) * (1.0 - curb_w);

				// Canal wet-stain & tight moss lip (<= 0.60m from water embankment)
				float d_bank = abs(abs(lx) - 8.10);
				bank_edge_w = (1.0 - smoothstep(0.08, 0.65, d_bank)) * step(v_world_pos.y, 0.36);
				wall_edge_w = 1.0 - smoothstep(0.06, 0.55, min(d_wplaza_edge, d_eplaza_edge));

				// Visible Voronoi gravel transition strip along north/south plaza outer wall roots & side alley edges (1.0-1.6m wide)
				float d_plaza_outer = min(abs(lz + 11.1), abs(lz - 13.1));
				gravel_fringe_w = (1.0 - smoothstep(0.55, 1.55, d_plaza_outer + fringe_jit)) * step(abs(lx), 26.0) * step(9.5, abs(lx));
			} else {
				// Yanyu Boat Crossing: Continuous E-W Strip Avenue (|z|<=3.60, NEVER cut off!) + Waterfront Strip Promenade vs Pawnshop/Teahouse Plaza
				is_ew_road = (abs(lz) <= 3.60);
				is_ns_road = (lx >= -21.2 && lx <= -13.6) || (lx >= 13.6 && lx <= 22.8);
				is_plaza = (lx >= -46.5 && lx < -21.2 && lz >= -13.8 && lz <= 14.8) && !is_ew_road;

				float d_ew_curb = abs(abs(lz) - 3.74);
				float d_prom_split = abs(lx + 21.35);
				float d_plaza_outer = min(abs(lz + 13.3), abs(lz - 14.3));
				float d_curb_ew = min(d_ew_curb, d_plaza_outer);
				float d_curb_min = min(d_curb_ew, d_prom_split);
				curb_axis_pos = (d_prom_split < d_curb_ew) ? lz : lx;
				curb_w = 1.0 - smoothstep(0.11, 0.26, d_curb_min);
				curb_ao_w = (1.0 - smoothstep(0.25, 0.44, d_curb_min)) * (1.0 - curb_w);

				float d_bank = abs(abs(lx) - 13.75);
				bank_edge_w = (1.0 - smoothstep(0.10, 0.72, d_bank)) * step(v_world_pos.y, 0.36);
				wall_edge_w = 1.0 - smoothstep(0.08, 0.62, min(d_plaza_outer, abs(lx + 44.5)));

				// Visible Voronoi gravel strip along Pawnshop/Teahouse north/south wall bases & west alley mouth (1.1-1.8m wide!)
				float d_yanyu_wall = min(min(abs(lz + 11.8), abs(lz - 12.6)), abs(lx + 42.8));
				gravel_fringe_w = (1.0 - smoothstep(0.65, 1.85, d_yanyu_wall + fringe_jit)) * step(-46.5, lx) * step(lx, -21.8) * step(3.9, abs(lz));
			}

			// Compute structurally distinct paving pattern per zone
			float joint_line = 0.0;
			float bevel_hi_z = 0.0;
			float tile_rnd = 0.5;
			float tile_rnd2 = 0.5;
			vec3 zone_col = tex.rgb;

			if (curb_w > 0.35) {
				// Grounded weathered curbstones (路缘石): dark slate (A) or weathered warm-gray granite (B), NEVER white!
				float c_seg = curb_axis_pos / 0.92;
				float c_id = floor(c_seg);
				float c_f = fract(c_seg);
				float c_joint = 1.0 - smoothstep(0.025, 0.085, min(c_f, 1.0 - c_f));
				float c_rnd = r33_hash21(vec2(c_id, floor(lx * 0.25) + 7.1));
				// Keep curbstone brightness <= plaza brightness so it reads as solid carved stone, not road paint
				vec3 curb_tint = mix(
					mix(vec3(0.74, 0.80, 0.83), vec3(0.86, 0.90, 0.92), c_rnd),
					mix(vec3(0.84, 0.82, 0.76), vec3(0.98, 0.94, 0.86), c_rnd),
					opt_b
				);
				zone_col = tex.rgb * curb_tint;
				// Subtle chiseled chamfer highlight + restrained joint cut
				zone_col *= mix(1.0, 0.78, c_joint);
				zone_col *= mix(0.86, 1.02, curb_w);
				joint_line = c_joint;
			} else if (is_ew_road || is_ns_road) {
				// MAIN ROADS: Wide 3.4:1 elongated running-bond strip slabs (条石铺法 — clearly distinct scale & proportion from plaza!)
				// Horizontal strips crossing E-W road (0.58m along X, 2.05m across Z) or crossing N-S street (2.05m across X, 0.58m along Z)
				vec2 r_uv = is_ns_road ? vec2(lx / 2.05, lz / 0.58) : vec2(lz / 2.05, lx / 0.58);
				// Tiny hand-hewn stone wobble so slabs never look like laser-cut bathroom tiles
				float r_wob = (r33_noise2(v_world_pos.xz * 2.4 + vec2(1.9, 6.3)) - 0.5) * 0.045;
				float r_row = floor(r_uv.y + r_wob);
				vec2 r_st = vec2(r_uv.x + mod(r_row, 2.0) * 0.5 + r_wob * 0.4, r_uv.y + r_wob);
				vec2 r_id = floor(r_st);
				vec2 r_f = fract(r_st);
				float edge_long = min(r_f.y, 1.0 - r_f.y);
				float edge_short = min(r_f.x, 1.0 - r_f.x) * 3.2;
				float r_edge = min(edge_long, edge_short);
				// Soft realistic mortar contrast (14-18%, never harsh black grid!)
				joint_line = 1.0 - smoothstep(0.025, 0.105, r_edge);
				bevel_hi_z = smoothstep(0.09, 0.19, r_edge) * (1.0 - smoothstep(0.19, 0.31, r_edge));
				tile_rnd = r33_hash21(r_id + vec2(3.1, 17.7));
				tile_rnd2 = r33_hash21(r_id + vec2(41.7, 13.3));
				// Clearly darker & cooler than plaza (luma ~0.06-0.08 lower than plaza!)
				vec3 road_a = mix(vec3(0.68, 0.75, 0.80), vec3(0.84, 0.89, 0.92), tile_rnd);
				vec3 road_b = mix(vec3(0.58, 0.68, 0.76), vec3(0.80, 0.87, 0.93), tile_rnd) * mix(0.90, 1.09, step(0.50, tile_rnd2));
				zone_col = tex.rgb * mix(road_a, road_b, opt_b);
				zone_col *= (1.0 + bevel_hi_z * mix(0.04, 0.09, opt_b));
				zone_col *= mix(1.0, mix(0.84, 0.78, opt_b), joint_line);
				zone_rough_mod = -0.04;
			} else if (is_plaza) {
				// PLAZAS: Square Flagstones (方砖铺法)
				// Option A = calm cool-slate aligned square tiles (0.86m)
				// Option B = distinctly warm weathered 45-degree diagonal courtyard tiles (0.94m) for unmistakable A vs B choice!
				vec2 p_coord = v_world_pos.xz;
				if (opt_b > 0.5) {
					// 45-degree rotated courtyard flagstones in Option B
					p_coord = vec2(p_coord.x * 0.7071 - p_coord.y * 0.7071, p_coord.x * 0.7071 + p_coord.y * 0.7071);
				}
				float tile_sz = mix(0.86, 0.94, opt_b);
				float p_wob = (r33_noise2(v_world_pos.xz * 2.1 + vec2(8.3, -2.7)) - 0.5) * 0.035;
				vec2 p_uv = p_coord / tile_sz + vec2(p_wob, -p_wob * 0.8);
				vec2 p_id = floor(p_uv);
				vec2 p_f = fract(p_uv);
				float p_edge = min(min(p_f.x, 1.0 - p_f.x), min(p_f.y, 1.0 - p_f.y));
				joint_line = 1.0 - smoothstep(0.022, 0.082, p_edge);
				bevel_hi_z = smoothstep(0.075, 0.16, p_edge) * (1.0 - smoothstep(0.16, 0.27, p_edge));
				tile_rnd = r33_hash21(p_id + vec2(7.1, 29.3));
				tile_rnd2 = r33_hash21(p_id + vec2(53.9, 11.7));
				float checker = mod(p_id.x + p_id.y, 2.0);
				// Option A: calm Song mist-slate square tiles; Option B: warm weathered ochre-gray diagonal courtyard tiles
				vec3 sq_a = mix(vec3(0.86, 0.91, 0.92), vec3(1.01, 1.03, 1.01), tile_rnd) * mix(0.98, 1.02, checker);
				vec3 sq_b = mix(vec3(0.92, 0.88, 0.78), vec3(1.12, 1.04, 0.90), tile_rnd) * mix(0.93, 1.06, checker);
				if (opt_b > 0.5) {
					sq_b *= mix(0.93, 1.07, step(0.50, tile_rnd2));
				}
				zone_col = tex.rgb * mix(sq_a, sq_b, opt_b);
				zone_col *= (1.0 + bevel_hi_z * mix(0.04, 0.10, opt_b));
				zone_col *= mix(1.0, mix(0.86, 0.80, opt_b), joint_line);
			} else {
				// Side stone pads / alleys: restrained mixed cobble-slab tone
				vec2 a_uv = v_world_pos.xz / 0.76;
				vec2 a_id = floor(a_uv);
				vec2 a_f = fract(a_uv);
				float a_edge = min(min(a_f.x, 1.0 - a_f.x), min(a_f.y, 1.0 - a_f.y));
				joint_line = 1.0 - smoothstep(0.024, 0.088, a_edge);
				tile_rnd = r33_hash21(a_id + vec2(3.7, 19.1));
				zone_col = tex.rgb * mix(vec3(0.76, 0.80, 0.80), vec3(0.92, 0.93, 0.90), tile_rnd);
				zone_col *= mix(1.0, mix(0.85, 0.79, opt_b), joint_line);
			}

			// Contact AO shadow hugging both sides of curbstones (grounds curbstones into paving!)
			zone_col *= mix(1.0, 0.74, curb_ao_w);

			// True 2D Voronoi scattered gravel & cobble pebbles along wall roots & plaza outer fringes (碎石分区)
			if (gravel_fringe_w > 0.04 && curb_w < 0.35) {
				float g_scale = mix(5.2, 4.0, opt_b);
				vec2 gv = v_world_pos.xz * g_scale;
				vec2 gi = floor(gv);
				vec2 gf = fract(gv);
				float md1 = 8.0;
				float md2 = 8.0;
				float m_id = 0.0;
				for (int oy = -1; oy <= 1; oy++) {
					for (int ox = -1; ox <= 1; ox++) {
						vec2 nb = vec2(float(ox), float(oy));
						vec2 cell = gi + nb;
						vec2 pt = vec2(r33_hash21(cell + vec2(1.7, 9.2)), r33_hash21(cell + vec2(8.3, 2.8)));
						float d = length(nb + pt - gf);
						if (d < md1) {
							md2 = md1;
							md1 = d;
							m_id = r33_hash21(cell + vec2(31.1, 14.7));
						} else if (d < md2) {
							md2 = d;
						}
					}
				}
				float peb_body = smoothstep(0.06, 0.17, md2 - md1) * step(0.18, m_id);
				vec3 dirt_c = mix(vec3(0.22, 0.22, 0.20), vec3(0.25, 0.23, 0.19), opt_b);
				vec3 peb_c = mix(
					mix(vec3(0.32, 0.35, 0.36), vec3(0.42, 0.43, 0.40), m_id),
					mix(vec3(0.35, 0.35, 0.33), vec3(0.50, 0.45, 0.37), m_id),
					opt_b
				) * clamp(1.12 - md1 * 0.45, 0.72, 1.08);
				vec3 grav_col = mix(dirt_c, peb_c, peb_body);
				// 收口修：画舫渡最左水井角（局部 lx≈-41.5, lz≈-8.5）西巷口碎石带偏亮 -> 屏幕亮度压暗约 12%
				// （线性 albedo x0.76 ≈ sRGB 屏幕亮度 -12%），lx>-38 起向东 5m 渐隐
				if (in_yanyu) {
					float well_corner_w = 1.0 - smoothstep(-38.0, -33.0, lx);
					grav_col *= mix(1.0, 0.76, well_corner_w);
				}
				float g_blend = smoothstep(0.08, 0.75, gravel_fringe_w) * mix(0.84, 0.92, opt_b);
				zone_col = mix(zone_col, grav_col, g_blend);
				zone_rough_mod = mix(zone_rough_mod, 0.18, g_blend);
			}

			// Dark damp water-stain band right along canal lip (non-green wet stone erosion!)
			if (bank_edge_w > 0.02) {
				zone_col *= mix(vec3(1.0), vec3(0.64, 0.70, 0.73), bank_edge_w * 0.75);
				zone_rough_mod -= bank_edge_w * 0.24;
			}

			// Strictly localized moss ONLY in tight crevices along riverbanks, wall roots & outer step seams (ZERO broad blotches!)
			float edge_habitat = clamp(max(bank_edge_w * 0.95, max(wall_edge_w * 0.85, curb_ao_w * 0.55)), 0.0, 1.0);
			float fine_moss_speck = smoothstep(0.45, 0.78, r33_noise2(floor(v_world_pos.xz * 20.0) * 0.38 + vec2(11.2, -4.9)));
			float crevice_only = clamp(max(mortar_mask * 0.55, joint_line), 0.0, 1.0);
			float tight_moss = edge_habitat * crevice_only * fine_moss_speck * mix(0.32, 0.50, opt_b);
			zone_col = mix(zone_col, vec3(0.15, 0.22, 0.14), tight_moss);

			if (ground_wear > 0.001) {
				// Big soft tonal drift (4-12 m) so the repeat of the slab texture is not readable across a plaza.
				float wn1 = r33_noise2(v_world_pos.xz * 0.085 + vec2(2.3, 8.1));
				float wn2 = r33_noise2(v_world_pos.xz * 0.27 + vec2(-6.4, 1.9));
				float tone = (wn1 - 0.58) * 0.20 + (wn2 - 0.55) * 0.10;
				zone_col *= 1.0 + tone * ground_wear;
				zone_col = mix(zone_col, zone_col * vec3(1.03, 1.0, 0.94), smoothstep(0.55, 0.80, wn1) * 0.5 * ground_wear);
				// Wear decals: one randomly rotated oval per ~4.5 m cell, either foot-polished (lighter, smoother) or a damp/oil stain.
				// 第十轮后：斑块不再规整地一格一块：查格子前坐标先用低频噪声扭约 2 米，分布成团、疏密不均。
				vec2 gw_xz = v_world_pos.xz + (vec2(r33_noise2(v_world_pos.xz * 0.11 + vec2(3.3, -1.4)), r33_noise2(v_world_pos.xz * 0.11 + vec2(-7.7, 5.2))) - 0.5) * 4.5;
				float gclus = r33_noise2(v_world_pos.xz * 0.045 + vec2(11.2, -4.6));
				vec2 wcp = gw_xz / 4.5;
				vec2 wci = floor(wcp);
				vec2 wcf = fract(wcp);
				float wh1 = r33_hash21(wci + vec2(3.1, 7.7));
				float wh2 = r33_hash21(wci + vec2(9.7, 1.3));
				float wh3 = r33_hash21(wci + vec2(21.3, 5.9));
				vec2 wcc = vec2(wh1, wh2) * 0.5 + 0.25;
				float wang = wh3 * 6.2832;
				vec2 wd = wcf - wcc;
				wd = vec2(wd.x * cos(wang) - wd.y * sin(wang), wd.x * sin(wang) + wd.y * cos(wang)) * vec2(1.0, 1.7);
				// 第八轮后：显卡上正常镜头距离看不见，加大对比、边缘做成不规则的污渍/磨亮斑。
				float wrag = r33_noise2(v_world_pos.xz * 1.9 + wci * 3.7) - 0.5;
				float wspot = 1.0 - smoothstep(0.12, 0.30 + 0.10 * wh1, length(wd) + (wn2 - 0.5) * 0.12 + wrag * 0.16);
				wspot *= step(0.30, r33_hash21(wci + vec2(13.3, 2.2)) * 0.55 + gclus * 0.75 - 0.10);
				float wcore = 1.0 - smoothstep(0.04, 0.16 + 0.06 * wh2, length(wd) + wrag * 0.10);
				float wkind = step(0.62, wh3);
				float wz = (is_plaza ? 1.0 : 0.65) * ground_wear;
				// 第十轮后：对比翻倍（深斑 0.60→0.30 起、亮斑 1.20→1.38 起），正常镜头距离一眼能看见。
				vec3 w_dark = mix(vec3(0.34, 0.32, 0.28), vec3(0.24, 0.22, 0.19), wcore);
				vec3 w_lite = mix(vec3(1.38, 1.34, 1.25), vec3(1.55, 1.50, 1.38), wcore);
				// 油渍和磨亮处石纹被盖住一部分，斑块边界才读得出来
				vec3 w_flat = vec3(dot(zone_col, vec3(0.299, 0.587, 0.114))) * vec3(1.02, 1.0, 0.96);
				vec3 w_base = mix(zone_col, w_flat, 0.60 * wspot);
				zone_col = mix(zone_col, w_base * mix(w_dark, w_lite, wkind), wspot * wz);
				zone_rough_mod += wspot * wz * mix(0.08, -0.08, wkind);
				// 第九轮后：显卡上正常镜头距离仍看不出 → 大块污渍（约 9 米一格、一半格子有一块 2–4 米的不规则深色水渍/油渍），
				// 石缝加深并带一点泥色，铺地的结构感更强。
				vec2 bcp = gw_xz / 9.0 + vec2(0.53, 0.19);
				vec2 bci = floor(bcp);
				vec2 bd = fract(bcp) - (vec2(r33_hash21(bci + vec2(4.4, 9.1)), r33_hash21(bci + vec2(7.3, 2.6))) * 0.4 + 0.3);
				float bang = r33_hash21(bci + vec2(1.1, 6.6)) * 6.2832;
				bd = vec2(bd.x * cos(bang) - bd.y * sin(bang), bd.x * sin(bang) + bd.y * cos(bang)) * vec2(1.0, 1.6);
				float brag = r33_noise2(v_world_pos.xz * 0.9 + bci * 5.1) - 0.5;
				float bstain = (1.0 - smoothstep(0.08, 0.24, length(bd) + brag * 0.22)) * step(0.50, r33_hash21(bci + vec2(8.8, 3.3)) * 0.6 + gclus * 0.6 - 0.05);
				float bmott = r33_noise2(v_world_pos.xz * 3.1 + bci * 2.3);
				zone_col *= mix(vec3(1.0), vec3(0.36, 0.34, 0.30) * mix(0.80, 1.20, bmott), bstain * wz);
				// 石缝：对比翻倍，并且深浅不一（有的缝填满泥、有的浅），不是整齐的一张网。
				float jvar = r33_noise2(v_world_pos.xz * 0.7 + vec2(2.2, 9.9));
				zone_col *= mix(vec3(1.0), vec3(0.44, 0.40, 0.34), joint_line * wz * mix(0.55, 1.0, jvar));
				// 第二层小斑（约 2.6 米一格、四成格子有）：脚印磨亮和小水渍，让斑块不只是稀疏的几大块。
				vec2 wcp2 = gw_xz / 2.6 + vec2(0.37, 0.71);
				vec2 wci2 = floor(wcp2);
				vec2 wd2 = fract(wcp2) - (vec2(r33_hash21(wci2 + vec2(5.5, 2.1)), r33_hash21(wci2 + vec2(1.9, 8.8))) * 0.5 + 0.25);
				float wspot2 = (1.0 - smoothstep(0.08, 0.20, length(wd2 * vec2(1.0, 1.4)) + wrag * 0.12)) * step(0.60, r33_hash21(wci2 + vec2(17.1, 4.4)));
				float wk2 = step(0.5, r33_hash21(wci2 + vec2(2.7, 33.1)));
				zone_col *= mix(vec3(1.0), mix(vec3(0.40, 0.38, 0.34), vec3(1.34, 1.30, 1.20), wk2), wspot2 * wz * (1.0 - wspot));
			}

			tex.rgb = mix(tex.rgb, zone_col, flat_up);
		}

		float nrm_fade_stone = 1.0 - smoothstep(36.0, 72.0, cam_dist);
		eff_nrm_depth = clamp(max(normal_strength, 1.05), 0.0, 1.50) * mix(0.38, 1.0, nrm_fade_stone);
		float r_min_eff = clamp(roughness_min, 0.26, 0.98);
		eff_rough = clamp(r_sample.r + zone_rough_mod, r_min_eff, 0.98);
		eff_rough = mix(eff_rough, max(0.24, eff_rough * 0.72), damp_patch * 0.45);
		// Worn raised bevel edges polish slightly smoother so lanterns & moonlight catch flagstone ridges
		float bevel_hi = smoothstep(0.60, 0.94, r_sample.g);
		eff_rough = mix(eff_rough, max(0.26, eff_rough * 0.78), bevel_hi * 0.45);
		eff_spec = clamp(specular_strength, 0.0, 0.50) * mix(0.60, 1.0, nrm_fade_stone);

		if (cam_dist < 30.0) {
			float top_rim = bevel_hi * (0.35 + 0.65 * sun_face) * nrm_fade_stone;
			bevel_rim_add = tex.rgb * vec3(0.11, 0.095, 0.072) * top_rim;
		}
	} else if (is_grass_stochastic) {
		vec2 s_uv_a = use_pixel_aa ? pixel_aa_uv_grad(uv, tsize, duv_x, duv_y) : uv;
		vec4 tex_a = textureGrad(albedo_tex, s_uv_a, duv_x, duv_y);
		nrm_rgb = textureGrad(normal_tex, s_uv_a, duv_x, duv_y).rgb;
		eff_rough = clamp(textureGrad(rough_tex, s_uv_a, duv_x, duv_y).r, 0.68, 0.98);

		float stoch_fade = 1.0 - smoothstep(14.0, 24.0, cam_dist);
		if (cam_dist < 24.0 && stoch_fade > 0.01) {
			float c37 = 0.7986355;
			float s37 = 0.6018150;
			vec2 uv_rot = vec2(uv.x * c37 - uv.y * s37, uv.x * s37 + uv.y * c37) * 0.61 + vec2(0.37, 0.71);
			vec2 duv_bx = vec2(duv_x.x * c37 - duv_x.y * s37, duv_x.x * s37 + duv_x.y * c37) * 0.61;
			vec2 duv_by = vec2(duv_y.x * c37 - duv_y.y * s37, duv_y.x * s37 + duv_y.y * c37) * 0.61;
			vec2 s_uv_b = use_pixel_aa ? pixel_aa_uv_grad(uv_rot, tsize, duv_bx, duv_by) : uv_rot;
			float stoch_w = smoothstep(0.22, 0.78, r33_noise2(v_world_pos.xz * 0.22 + vec2(1.7, 4.3))) * stoch_fade;
			vec4 tex_b = textureGrad(albedo_tex, s_uv_b, duv_bx, duv_by);
			tex = mix(tex_a, tex_b, stoch_w) * tint * COLOR;
		} else {
			tex = tex_a * tint * COLOR;
		}

		float meadow_n = r33_noise2(v_world_pos.xz * 0.085) * 0.68
			+ r33_noise2(v_world_pos.xz * 0.22 + vec2(7.1, 13.3)) * 0.32;
		if (ground_style_mode >= 1) {
			// Dry packed gravel earth (restrained warm-cool pebble variation, zero green blotch wash!)
			tex.rgb *= mix(vec3(0.90, 0.89, 0.86), vec3(1.09, 1.07, 1.02), smoothstep(0.22, 0.82, meadow_n));
		} else {
			tex.rgb *= mix(vec3(0.80, 0.88, 0.76), vec3(1.16, 1.13, 0.94), smoothstep(0.18, 0.84, meadow_n));
		}

		float nrm_fade_g = 1.0 - smoothstep(26.0, 56.0, cam_dist);
		eff_nrm_depth = clamp(normal_strength * 0.72, 0.38, 0.95) * mix(0.30, 1.0, nrm_fade_g);
		eff_spec = clamp(specular_strength * 0.45, 0.0, 0.22) * mix(0.50, 1.0, nrm_fade_g);
	} else {
		// Full-fidelity PBR path for 1024px Poly Haven stone/timber/carpet/pebble maps (A=255)
		vec2 s_uv = use_pixel_aa ? pixel_aa_uv_grad(uv, tsize, duv_x, duv_y) : uv;
		tex = textureGrad(albedo_tex, s_uv, duv_x, duv_y) * tint * COLOR;
		tex.rgb *= mix(0.89, 1.09, mn);

		nrm_rgb = textureGrad(normal_tex, s_uv, duv_x, duv_y).rgb;
		vec4 r_sample = textureGrad(rough_tex, s_uv, duv_x, duv_y);
		if (abs(r_sample.b - r_sample.r) > 0.035) {
			tex.rgb *= mix(0.70, 1.05, smoothstep(0.28, 0.96, r_sample.b));
		}

		float nrm_fade_leg = 1.0 - smoothstep(34.0, 68.0, cam_dist);
		eff_nrm_depth = clamp(normal_strength, 0.0, 1.50) * mix(0.36, 1.0, nrm_fade_leg);
		eff_rough = clamp(r_sample.r, clamp(roughness_min, 0.26, 0.98), 0.98);
		eff_spec = clamp(specular_strength, 0.0, 0.50) * mix(0.60, 1.0, nrm_fade_leg);

		// Subtle micro-bevel glint on carved planks & stone edges
		float slope_edge = length(nrm_rgb.xy - vec2(0.5));
		if (cam_dist < 28.0) {
			bevel_rim_add = tex.rgb * vec3(0.08, 0.07, 0.055) * smoothstep(0.18, 0.45, slope_edge) * (0.35 + 0.65 * sun_face) * nrm_fade_leg;
		}
	}

	// Jiangnan riverside damp-sheen band along Qingxi canal (|x| < 11.2, y < 0.45)
	float wet_sheen = 0.0;
	if (!is_grass_stochastic && abs(v_world_pos.x) < 11.6 && v_world_pos.y < 0.55 && v_world_pos.y > -2.8) {
		float wet_n = r33_noise2(v_world_pos.xz * 0.42 + vec2(3.1, 7.7));
		float canal_x_w = 1.0 - smoothstep(7.3, 11.2, abs(v_world_pos.x) - (wet_n - 0.5) * 1.25);
		float canal_y_w = 1.0 - smoothstep(-0.32, 0.45, v_world_pos.y - (wet_n - 0.5) * 0.18);
		float wet_w = clamp(canal_x_w * canal_y_w, 0.0, 1.0);
		if (wet_w > 0.005) {
			tex.rgb *= mix(vec3(1.0), vec3(0.62, 0.68, 0.71), wet_w * 0.86);
			eff_rough = mix(eff_rough, 0.26, wet_w * 0.92);
			eff_spec = mix(eff_spec, max(eff_spec, 0.48), wet_w);
			wet_sheen = wet_w;
		}
	}

	float warm_wet = 0.0;
	float puddle_flat = 0.0;
	float rain_ring_m = 0.0;
	float rain_splash = 0.0;
	float rain_ground = 0.0;
	// Rain-slicked street darkening & glossy puddle reflection (strictly outdoor upward surfaces, protects indoor floors!)
	if (rain_wetness > 0.005 && roughness_min < 0.70) {
		float up_m = smoothstep(0.45, 0.85, wnorm.y);
		if (up_m > 0.01) {
			float pud_lo = r33_noise2(v_world_pos.xz * 0.20 + vec2(4.7, -3.1));
			float pud_hi = r33_noise2(v_world_pos.xz * 0.58 + vec2(-9.2, 6.4));
			float pud_m = smoothstep(0.28, 0.70, pud_lo * 0.62 + pud_hi * 0.38);
			float rw = clamp(rain_wetness * up_m, 0.0, 1.0);
			float puddle_w = rw * (0.55 + 0.45 * pud_m);
			// Authentic rain-soaked bluestone darkening (albedo ~0.60-0.68x in puddles) + mirror-slick specular sheen
			tex.rgb *= mix(vec3(1.0), vec3(0.58, 0.65, 0.72), puddle_w * 0.85);
			eff_rough = mix(eff_rough, mix(0.28, 0.13, pud_m), puddle_w * 0.94);
			eff_spec = mix(eff_spec, max(eff_spec, 0.76), puddle_w * 0.94);
			wet_sheen = max(wet_sheen, puddle_w);
			// 收口修：画舫渡东西主街（x>=110, |z|<=3.6）烟雨湿面暖灯反光补强：仅积水斑块处叠加琥珀色掠射反光
			float ave_w = step(110.0, v_world_pos.x) * (1.0 - smoothstep(3.2, 3.9, abs(v_world_pos.z)));
			warm_wet = puddle_w * ave_w * (0.35 + 0.65 * pud_m);
			eff_spec = mix(eff_spec, max(eff_spec, 0.84), warm_wet * 0.6);
			if (rain_polish > 0.001) {
				// Whole street reads soaked: darker, a little cooler; puddles larger, flatter and glassier.
				// 第十轮后：水洼本身更暗，整条街的通湿压暗相应减轻，街道整体亮度不掉。
				tex.rgb *= mix(vec3(1.0), vec3(0.99, 0.995, 1.0), rw * 0.85 * rain_polish);
				float ground_m = smoothstep(0.90, 0.97, wnorm.y) * (1.0 - smoothstep(0.55, 0.90, v_world_pos.y));
				// 第十一轮后：木码头、木板上不积水（偏暖偏黄的表面当成木头），只在青石地面上画水洼。
				float tex_l0 = max(dot(tex.rgb, vec3(0.299, 0.587, 0.114)), 0.04);
				ground_m *= 1.0 - smoothstep(0.45, 0.70, (tex.r - tex.b) / tex_l0);
				// 第七轮后：积水只铺约两成（之前约四成，白天成片灰白像积雪）。
				// 第十轮后：水洼形状不规则：取样坐标先用一层低频噪声扭一下（约 1.5 米），不再是圆滚滚的斑点；
				// 水洼再暗约两成，边缘一圈细的天光反光边。
				vec2 pw_xz = v_world_pos.xz + (vec2(r33_noise2(v_world_pos.xz * 0.27 + vec2(1.7, 4.2)), r33_noise2(v_world_pos.xz * 0.27 + vec2(-5.3, 0.9))) - 0.5) * 3.0;
				float pb_n = r33_noise2(pw_xz * 0.20 + vec2(4.7, -3.1)) * 0.70 + r33_noise2(pw_xz * 0.58 + vec2(-9.2, 6.4)) * 0.30;
				float pud_big = smoothstep(0.605, 0.640, pb_n) * ground_m * rw * rain_polish;
				// 第十一轮后：显卡上反光边是一圈圈米白实线（像粉笔描边）：只留背向镜头那一侧半圈（映天光的一侧），
				// 线更细、只有原来约四分之一的强度，而且画进反照率（会被人物、摊位的影子盖住），不再自发光。
				vec2 cam_fwd = normalize(v_world_pos.xz - CAMERA_POSITION_WORLD.xz + vec2(0.0001));
				vec2 pw2 = pw_xz + cam_fwd * 0.30;
				float pb_n2 = r33_noise2(pw2 * 0.20 + vec2(4.7, -3.1)) * 0.70 + r33_noise2(pw2 * 0.58 + vec2(-9.2, 6.4)) * 0.30;
				float far_side = smoothstep(0.0, 0.006, pb_n - pb_n2);
				float pud_rim = (smoothstep(0.596, 0.606, pb_n) - smoothstep(0.608, 0.616, pb_n)) * far_side * ground_m * rw * rain_polish;
				// A water film hides most of the stone grain: flatten toward the stone's mean tone, then darken.
				float st_l = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
				tex.rgb = mix(tex.rgb, vec3(st_l) * vec3(0.92, 0.97, 1.04), pud_big * 0.80);
				tex.rgb *= mix(vec3(1.0), vec3(0.40, 0.44, 0.50), pud_big);
				// 第八轮后：再撒一层小块深色水洼（约 0.6–1.2 米一块），只压暗、不发白。
				// 第九轮后：显卡上小水洼几乎看不见，改成几块明显的深色水洼（约 1–2.5 米，边缘清楚，水面压平几乎看不到石纹）。
				float pud_s_n = r33_noise2(pw_xz * 0.62 + vec2(2.3, 8.9)) * 0.78 + r33_noise2(pw_xz * 2.2 + vec2(-6.1, 3.3)) * 0.22;
				float pud_small = smoothstep(0.685, 0.705, pud_s_n) * (1.0 - pud_big) * ground_m * rw * rain_polish;
				vec2 pw3 = pw_xz + cam_fwd * 0.18;
				float pud_s_n2 = r33_noise2(pw3 * 0.62 + vec2(2.3, 8.9)) * 0.78 + r33_noise2(pw3 * 2.2 + vec2(-6.1, 3.3)) * 0.22;
				float far_s = smoothstep(0.0, 0.006, pud_s_n - pud_s_n2);
				pud_rim = max(pud_rim, (smoothstep(0.676, 0.684, pud_s_n) - smoothstep(0.686, 0.693, pud_s_n)) * far_s * (1.0 - pud_big) * ground_m * rw * rain_polish);
				tex.rgb = mix(tex.rgb, vec3(st_l) * vec3(0.88, 0.95, 1.05), pud_small * 0.92);
				tex.rgb *= mix(vec3(1.0), vec3(0.32, 0.36, 0.42), pud_small);
				tex.rgb = mix(tex.rgb, mix(vec3(0.46, 0.50, 0.52), vec3(0.16, 0.20, 0.28), rain_dusk), pud_rim * 0.26);
				pud_big = max(pud_big, pud_small * 0.85);
				rain_ground = ground_m * rw * rain_polish;
				puddle_flat = pud_big;
				eff_nrm_depth *= (1.0 - 0.85 * pud_big);
				// 第七轮后：反光不靠直射光（显卡上 0.05 粗糙度 + 0.9 高光把太阳打成成片白斑、被楼影切出硬边），
				// 粗糙度只降到 0.20、高光压到 0.40，倒影改由下面的环境色自发光给出。
				eff_rough = mix(eff_rough, 0.20, pud_big);
				eff_spec = mix(eff_spec, 0.30, pud_big);
				// Rain-drop rings in the puddles, tiny splash crowns everywhere on the ground.
				vec4 ra = rr_rings(v_world_pos.xz * 2.1, TIME * 1.15);
				vec4 rb = rr_rings(v_world_pos.xz * 2.9 + vec2(5.3, 1.7), TIME * 1.40 + 0.41);
				vec2 ring_sl = (ra.xy + rb.xy * 0.8);
				nrm_rgb.xy += ring_sl * 0.10 * pud_big;
				rain_ring_m = max(ra.z, rb.z * 0.8) * pud_big;
				rain_splash = max(ra.w, rb.w) * ground_m * rw * rain_polish;
				wet_sheen = max(wet_sheen, max(pud_big, rw * 0.6));
			}
		}
	}

	// Toksvig geometric-normal Specular AA keeps high-res speculars crisp without crawl
	eff_rough = clamp(sqrt(eff_rough * eff_rough + grad_aa * 0.22 * (1.0 - puddle_flat)), mix(0.24, 0.20, puddle_flat), 0.98);
	tex.rgb *= mix(0.88, 1.0, clamp(fade_alpha, 0.0, 1.0));

	ALBEDO = tex.rgb + bevel_rim_add;
	NORMAL_MAP = nrm_rgb;
	NORMAL_MAP_DEPTH = eff_nrm_depth;
	ROUGHNESS = eff_rough;
	METALLIC = metallic_scale;
	SPECULAR = eff_spec;

	RIM = rim_strength * (0.35 + 0.65 * sun_face);
	RIM_TINT = 0.62;
	BACKLIGHT = tex.rgb * shadow_warmth;

	float ndv_inv = max(0.0, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	float fres = ndv_inv * ndv_inv * ndv_inv;
	vec3 warm_rim_add = vec3(1.0, 0.86, 0.62) * (fres * rim_strength * sun_face * 0.045);
	vec3 wet_rim_add = vec3(0.32, 0.48, 0.54) * (fres * wet_sheen * 0.09);
	vec3 warm_wet_add = vec3(1.0, 0.72, 0.42) * (warm_wet * (0.012 + 0.16 * fres));
	vec3 rain_add = vec3(0.0);
	if (rain_polish > 0.001 && (puddle_flat > 0.001 || rain_splash > 0.001 || rain_ground > 0.001)) {
		// Puddles mirror the overcast / night sky (Fresnel) and catch the falling drops.
		// 第七轮后：倒影颜色取周围（压暗的石色 + 一点阴天/夜空），不依赖直射光，也不发白。
		vec3 sky_c = mix(vec3(0.20, 0.24, 0.25), vec3(0.035, 0.055, 0.10), rain_dusk);
		vec3 surround_c = mix(sky_c, tex.rgb * 1.6, 0.45);
		float pf = 0.55 + 0.45 * fres;
		rain_add += surround_c * puddle_flat * pf * mix(0.15, 0.46, rain_dusk);
		rain_add += surround_c * rain_ring_m * 0.30;
		rain_add += mix(tex.rgb * 1.2 + vec3(0.04), vec3(0.16, 0.20, 0.28), rain_dusk) * rain_splash * 0.16;
		// Night: lantern light lies on the wet stones as long warm streaks running toward the viewer.
		if (rain_dusk > 0.5 && lantern_refl_count > 0) {
			vec3 cam_w = CAMERA_POSITION_WORLD;
			vec3 lan = vec3(0.0);
			for (int li = 0; li < 16; li++) {
				if (li >= lantern_refl_count) { break; }
				vec4 lq = lantern_refl_pos[li];
				float hgt = lq.y - v_world_pos.y;
				if (hgt < 0.25) { continue; }
				float lm_y = v_world_pos.y - hgt;
				float kk = (cam_w.y - v_world_pos.y) / max(cam_w.y - lm_y, 0.01);
				vec2 sxz = cam_w.xz + (lq.xz - cam_w.xz) * kk;
				vec2 fwd = normalize(lq.xz - cam_w.xz + vec2(0.0001));
				vec2 dl = v_world_pos.xz - sxz;
				float al = dot(dl, fwd);
				float ac = dot(dl, vec2(-fwd.y, fwd.x));
				float al_l = dot(lq.xz - sxz, fwd);
				// 第七轮后：光条锚在灯脚下，从灯脚往镜头方向竖着拉，不再在街心散成不规则亮斑。
				// 第八轮后：每盏灯一条竖向长光条：灯脚到镜头方向拉长约 2.5+1.4×灯高 米，宽约 0.2 米，
				// 湿石面上就有（不再只在积水里），积水里更亮；沿光条有细碎的断续感。
				// 第九轮后：显卡上 5 道光条又长又亮像探照灯光柱：长度缩到约三分之一（0.9+0.45×灯高 米），
				// 横向被雨滴波纹打成一段段亮片（随时间晃动），不再是连续的光柱。
				float over = (al < 0.0) ? (-al / (0.9 + hgt * 0.45)) : ((al > al_l) ? ((al - al_l) / 0.40) : 0.0);
				float wid = 0.16 + 0.020 * abs(al - al_l);
				float g = exp(-(ac * ac) / (wid * wid)) * exp(-pow(over, 1.5));
				if (g < 0.003) { continue; }
				float rip = r33_noise2(vec2(al * 5.5 - TIME * 0.9, ac * 3.0) + lq.xz * 0.37);
				float rip2 = r33_noise2(vec2(al * 11.0 + TIME * 1.3, ac * 7.0) + lq.zx * 0.21);
				g *= 0.15 + 0.85 * smoothstep(0.38, 0.62, rip * 0.65 + rip2 * 0.35);
				lan += vec3(1.0, 0.58, 0.24) * g * lq.w;
			}
			float lan_w = max(rain_ground, puddle_flat);
			rain_add += lan * lan_w * mix(0.36, 0.70, puddle_flat) * (1.0 + rain_ring_m * 0.8);
		}
	}
	EMISSION = tex.rgb * emissive_color * emissive_strength + warm_rim_add + wet_rim_add + warm_wet_add + rain_add;
}
