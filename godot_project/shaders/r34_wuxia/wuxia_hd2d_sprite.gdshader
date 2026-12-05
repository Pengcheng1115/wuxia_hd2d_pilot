shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// R7 Clinical-Grade HD-2D Volumetric Pixel Sprite Shader for 《青溪寒刃》
// - Orthographic directional shadow pass (PROJECTION_MATRIX[3][3] > 0.5): grounded 1.15x widened
//   upright Y-billboard anchored firmly at VERTEX.y=0 so cast shadows never pinch or detach at ankles.
// - Perspective main camera pass: boot-sole anchored Ray-Slid Camera-Plane Billboard with uniform
//   pitch_scale (X == Y) -> ZERO aspect squashing at steep tactical angles + clean 3D depth sort.
// - True HD-2D hemisphere-wrapped diffuse (normal_depth=0.28) with camera-angle-safe directional
//   sun floor (min 0.28), crisp directional OmniLight3D fire/lantern response + natural light-aligned
//   1px rim inside light(), ZERO unlit neon cutout halos, capped non-plastic specular/metallic,
//   dark albedo toe protection (Black-Faced Cao readability), night_blend, stealth_blend & hue_shift_deg.

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_nearest, repeat_disable;

uniform int hframes = 4;
uniform int vframes = 8;
uniform int frame_col = 0;
uniform int frame_row = 0;
uniform bool flip_h = false;
uniform bool billboard_y = true;
uniform bool use_normal_map = true;
uniform bool use_orm = false;

uniform float alpha_scissor : hint_range(0.1, 0.9) = 0.5;
uniform float normal_depth : hint_range(0.0, 2.0) = 0.28;
uniform float billboard_tilt_deg : hint_range(0.0, 10.0) = 0.0;
uniform float height_comp : hint_range(1.0, 1.45) = 1.0;
uniform float pitch_scale : hint_range(0.75, 1.15) = 1.0;
uniform float action_lean : hint_range(-0.6, 0.6) = 0.0;
uniform float action_squash : hint_range(-0.3, 0.3) = 0.0;
uniform float stagger_kneel : hint_range(0.0, 1.0) = 0.0;

uniform float foot_ground_ao : hint_range(0.0, 0.5) = 0.24;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform float backlight_wrap : hint_range(0.0, 0.6) = 0.14;
uniform float rim_strength : hint_range(0.0, 0.8) = 0.24;
uniform float ambient_lift : hint_range(0.0, 0.35) = 0.026;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

uniform vec3 aura_color : source_color = vec3(1.0, 0.82, 0.30);
uniform float aura_strength : hint_range(0.0, 1.5) = 0.0;
uniform vec3 env_rim_color : source_color = vec3(0.68, 0.82, 1.0);
// 第七轮后：环境轮廓光只在日光/月光的背光侧、1 像素宽（在 light() 里按光向算）；灯笼旁由场景把它调成 0。0 = 关。
uniform float env_rim_amt : hint_range(0.0, 0.6) = 0.0;

uniform float night_blend : hint_range(0.0, 1.0) = 0.0;
uniform float stealth_blend : hint_range(0.0, 1.0) = 0.0;
uniform float hue_shift_deg : hint_range(-180.0, 180.0) = 0.0;
// 2026-12-04 美术质感轮：1.0 = 夜间反照率压缩改为中性灰、强度 ×0.7。冷色只由月光（平行光）带入，
// 灯笼/火把点光照到的人物能显出暖色，不再整个人发青。0.0 = 原样（--polish-off）。
uniform float night_albedo_keep : hint_range(0.0, 1.0) = 0.0;
// 第八轮后：离灯笼多近（0 远，1 在灯下 2.5 米内），由场景按灯笼位置逐人设置。
uniform float lantern_near : hint_range(0.0, 1.0) = 0.0;

float sample_cell_alpha(sampler2D stex, vec2 cell_uv, vec2 delta, float hf, float vf, float col_i, float row_i) {
	vec2 nuv = cell_uv + delta;
	if (nuv.x < 0.0 || nuv.x > 1.0 || nuv.y < 0.0 || nuv.y > 1.0) {
		return 0.0;
	}
	vec2 full_uv = (vec2(col_i, row_i) + nuv) / vec2(hf, vf);
	return textureLod(stex, full_uv, 0.0).a;
}

vec3 apply_outfit_hue_shift(vec3 col, float deg) {
	if (abs(deg) < 0.5) {
		return col;
	}
	float cmax = max(col.r, max(col.g, col.b));
	float cmin = min(col.r, min(col.g, col.b));
	float sat = (cmax > 0.001) ? ((cmax - cmin) / cmax) : 0.0;
	// STRICT skin/warm-tone shield: NEVER hue-rotate warm human skin, wood, leather, or crimson/gold trim!
	// Only allow subtle clamped rotation (-14..+14 deg) on distinctly cool garments (blue/teal/green/indigo).
	float warm_shield = smoothstep(0.0, 0.06, col.r - col.b) * smoothstep(0.14, 0.28, col.r);
	float cool_cloth = smoothstep(0.03, 0.14, max(col.b, col.g) - col.r);
	float mask = smoothstep(0.16, 0.38, sat) * cool_cloth * (1.0 - warm_shield);
	if (mask < 0.005) {
		return col;
	}
	float rad = radians(clamp(deg, -14.0, 14.0));
	float cos_a = cos(rad);
	float sin_a = sin(rad);
	vec3 k = vec3(0.57735027);
	vec3 rot = col * cos_a + cross(k, col) * sin_a + k * dot(k, col) * (1.0 - cos_a);
	return mix(col, clamp(rot, vec3(0.0), vec3(1.0)), mask);
}

void vertex() {
	// Boot-sole anchored procedural combat & stealth posture deformations (VERTEX.y == 0 at sole)
	float st_b = clamp(stealth_blend, 0.0, 1.0);
	VERTEX.y *= (1.0 - action_squash);
	VERTEX.x *= (1.0 + action_squash * 0.55);
	VERTEX.y *= (1.0 - stagger_kneel * 0.16) * (1.0 - st_b * 0.12);
	VERTEX.x *= (1.0 + st_b * 0.05);
	VERTEX.x += stagger_kneel * 0.09 * smoothstep(0.0, 1.8, VERTEX.y);
	VERTEX.x += action_lean * max(VERTEX.y, 0.0);

	if (billboard_y) {
		vec3 obj_pos = MODEL_MATRIX[3].xyz;
		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		float sz = length(MODEL_MATRIX[2].xyz);

		if (PROJECTION_MATRIX[3][3] > 0.5) {
			// Orthographic sun/moon shadow pass: widen X by 1.15x and anchor boot sole firmly at ground Y=0
			vec3 cam_back = INV_VIEW_MATRIX[2].xyz;
			vec3 cam_horiz = vec3(cam_back.x, 0.0, cam_back.z);
			vec3 to_cam;
			if (dot(cam_horiz, cam_horiz) >= 0.0001) {
				to_cam = normalize(cam_horiz);
			} else {
				vec3 cam_right = vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z);
				if (dot(cam_right, cam_right) >= 0.0001) {
					to_cam = normalize(cross(cam_right, vec3(0.0, 1.0, 0.0)));
				} else {
					to_cam = vec3(0.0, 0.0, 1.0);
				}
			}

			vec3 up0 = vec3(0.0, 1.0, 0.0);
			vec3 right = normalize(cross(up0, to_cam));
			vec3 fwd = normalize(cross(right, up0));
			vec3 grounded_pos = obj_pos - vec3(0.0, 0.032, 0.0);

			mat4 bb_model = mat4(
				vec4(right * (sx * 1.15), 0.0),
				vec4(up0 * sy, 0.0),
				vec4(fwd * sz, 0.0),
				vec4(grounded_pos, 1.0)
			);
			mat4 bb_rot = mat4(
				vec4(right, 0.0),
				vec4(up0, 0.0),
				vec4(fwd, 0.0),
				vec4(0.0, 0.0, 0.0, 1.0)
			);
			MODELVIEW_MATRIX = VIEW_MATRIX * bb_model;
			MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX * bb_rot);
		} else {
			// Perspective main camera: R6 Ray-Slid Camera-Plane Billboard (0 aspect distortion, clean depth sort)
			float p_scale = clamp(pitch_scale, 0.75, 1.15);
			vec3 foot_view = (VIEW_MATRIX * vec4(obj_pos, 1.0)).xyz;
			vec3 p_plane = foot_view + vec3(VERTEX.x * sx * p_scale, VERTEX.y * sy * p_scale, 0.0);
			float up_z = max(VIEW_MATRIX[1].z, 0.0);
			float z_target = min(-0.60, foot_view.z + max(VERTEX.y * sy, 0.0) * up_z * 0.78);
			float ray_scale = z_target / min(-0.60, p_plane.z);
			VERTEX = p_plane * ray_scale;
			MODELVIEW_MATRIX = mat4(1.0);
			MODELVIEW_NORMAL_MATRIX = mat3(1.0);
		}
		NORMAL = vec3(0.0, 0.0, 1.0);
		TANGENT = vec3(1.0, 0.0, 0.0);
		BINORMAL = vec3(0.0, -1.0, 0.0);
	}
}

void fragment() {
	if (!billboard_y && !FRONT_FACING) {
		NORMAL = -NORMAL;
	}

	float hf = float(max(hframes, 1));
	float vf = float(max(vframes, 1));
	vec2 cell_uv = UV;
	if (flip_h) {
		cell_uv.x = 1.0 - cell_uv.x;
	}

	vec2 tex_px = max(vec2(textureSize(sprite_tex, 0)), vec2(1.0));
	vec2 cell_px = max(tex_px / vec2(hf, vf), vec2(1.0));
	vec2 inset = vec2(0.14) / cell_px;
	cell_uv = clamp(cell_uv, inset, vec2(1.0) - inset);

	float col_i = float(frame_col);
	float row_i = float(frame_row);
	vec2 uv = (vec2(col_i, row_i) + cell_uv) / vec2(hf, vf);
	vec4 tex = textureLod(sprite_tex, uv, 0.0) * tint;
	if (tex.a < alpha_scissor) {
		discard;
	}

	// Smooth 1px silhouette edge mask (NO jagged 1.5px binary cutout halo!)
	vec2 px = vec2(1.0) / cell_px;
	float a_l = sample_cell_alpha(sprite_tex, cell_uv, vec2(-px.x, 0.0), hf, vf, col_i, row_i);
	float a_r = sample_cell_alpha(sprite_tex, cell_uv, vec2( px.x, 0.0), hf, vf, col_i, row_i);
	float a_u = sample_cell_alpha(sprite_tex, cell_uv, vec2(0.0, -px.y), hf, vf, col_i, row_i);
	float a_d = sample_cell_alpha(sprite_tex, cell_uv, vec2(0.0,  px.y), hf, vf, col_i, row_i);
	float avg_nb = (a_l + a_r + a_u + a_d) * 0.25;
	float min_nb = min(min(a_l, a_r), min(a_u, a_d));
	float edge_raw = 1.0 - smoothstep(alpha_scissor * 0.72, alpha_scissor + 0.18, min_nb);
	float soft_edge = clamp(edge_raw * (0.45 + 0.55 * (1.0 - avg_nb)), 0.0, 1.0);
	float upper_body = smoothstep(0.08, 0.72, 1.0 - cell_uv.y);

	// Optional subtle secondary outfit hue shift for background NPCs
	vec3 base_rgb = apply_outfit_hue_shift(tex.rgb, hue_shift_deg);
	float tex_luma = dot(base_rgb, vec3(0.299, 0.587, 0.114));

	// Lift very dark albedo toe (stronger at night so Black-Faced Cao & Guard B stay readable and never crush black!)
	float nb_pre = clamp(night_blend, 0.0, 1.0);
	float dark_toe_mask = smoothstep(0.016, 0.062, tex_luma) * (1.0 - smoothstep(0.13, 0.32, tex_luma));
	base_rgb += vec3(0.044, 0.043, 0.050) * mix(0.92, 1.65, nb_pre) * dark_toe_mask;
	float adj_luma = dot(base_rgb, vec3(0.299, 0.587, 0.114));

	// Gentle filmic highlight shoulder above 0.62 + nocturnal highlight dampening (prevents white/celadon robes from glowing like noon at night!)
	float hi_t = smoothstep(0.62, 1.0, adj_luma);
	float comp_luma = 0.62 + (adj_luma - 0.62) * 0.62;
	vec3 hue_comp = base_rgb * (comp_luma / max(adj_luma, 0.001));
	vec3 soft_alb = mix(base_rgb, hue_comp, hi_t);
	vec3 over_hi = max(soft_alb - vec3(0.76), vec3(0.0));
	soft_alb = min(soft_alb, vec3(0.76)) + (over_hi * 0.14) / (over_hi + vec3(0.14));
	float bright_robe_mask = smoothstep(0.22, 0.56, adj_luma);
	if (nb_pre > 0.001) {
		// Nocturnal desaturation + balanced ink-moonlight compression (prevents cobalt-blue/white robes from popping out at night!)
		float n_luma = dot(soft_alb, vec3(0.299, 0.587, 0.114));
		float extra_hi = smoothstep(0.26, 0.62, n_luma);
		float blue_hi = smoothstep(0.04, 0.18, soft_alb.b - soft_alb.r);
		float damp_m = max(extra_hi, blue_hi);
		float ln_k = clamp(lantern_near, 0.0, 1.0);
		vec3 desat_n = mix(soft_alb, vec3(n_luma), (0.42 + 0.34 * damp_m) * nb_pre * (1.0 - 0.55 * ln_k));
		float nak = clamp(night_albedo_keep, 0.0, 1.0);
		vec3 night_mul = mix(vec3(0.45, 0.49, 0.56), vec3(0.52, 0.51, 0.50), nak);
		vec3 night_robe = desat_n * night_mul * mix(1.0, 0.68, damp_m);
		soft_alb = mix(soft_alb, night_robe, nb_pre * (0.56 + 0.42 * max(bright_robe_mask, blue_hi)) * mix(1.0, 0.70, nak));
		// 灯下的人：浅色/白衣不再被夜色压成灰蓝，整体偏一点暖（亮度基本不变）。
		// 第九轮后：显卡上胖妇人 1.91 仍偏冷，男孩 2.06、头巾妇人 2.32：本来就偏暖的布料（橙围裙、肤色）少加，
		// 白/灰/冷色布料多加，三个人往 2.1–2.3 收拢。
		float warm0 = (base_rgb.r - base_rgb.b) / max(adj_luma, 0.05);
		float cool_w = 1.0 - smoothstep(0.08, 0.50, warm0);
		soft_alb *= mix(vec3(1.0), vec3(1.14, 0.98, 0.74), ln_k * nb_pre * mix(0.50, 1.0, bright_robe_mask) * mix(0.55, 1.20, cool_w));
		soft_alb *= mix(vec3(1.0), vec3(1.12, 0.97, 0.76), ln_k * nb_pre * smoothstep(0.30, 0.62, adj_luma) * cool_w);
	}

	float orm_flag = float(use_orm);
	vec3 orm = textureLod(orm_tex, uv, 0.0).rgb;
	float ao = mix(1.0, orm.b, orm_flag);
	// Grounded boot-sole contact darkening
	float foot_ao = mix(1.0 - foot_ground_ao, 1.0, smoothstep(0.0, 0.16, 1.0 - cell_uv.y));
	vec3 grounded_rgb = soft_alb * mix(0.86, 1.0, ao) * foot_ao;

	// Ink-outline protection mask
	float ink_keep = smoothstep(0.045, 0.20, tex_luma);
	float hf_v = clamp(hit_flash, 0.0, 1.0);
	float au_v = clamp(aura_strength, 0.0, 1.5);
	float au_active = smoothstep(0.05, 0.16, au_v) * au_v;
	float nb = clamp(night_blend, 0.0, 1.0);
	float st_b = clamp(stealth_blend, 0.0, 1.0);

	// Hit flash + strictly gated interactive aura glow (hovered / selected / counter / broken ONLY!)
	vec3 flash_interior = mix(grounded_rgb, vec3(0.78, 0.36, 0.24), 0.28);
	vec3 lit_rgb = mix(grounded_rgb, flash_interior, hf_v * 0.36 * ink_keep);
	lit_rgb = mix(lit_rgb, vec3(0.95, 0.42, 0.24), soft_edge * hf_v * 0.50);
	lit_rgb = mix(lit_rgb, mix(lit_rgb, aura_color, 0.38), soft_edge * clamp(au_active * 0.26, 0.0, 0.38));

	// Dark-indigo stealth cloak veil when sneaking
	if (st_b > 0.001) {
		vec3 stealth_veil = mix(lit_rgb * vec3(0.44, 0.50, 0.68), vec3(0.09, 0.13, 0.22), 0.24);
		lit_rgb = mix(lit_rgb, stealth_veil, st_b);
	}

	ALBEDO = lit_rgb;
	if (use_normal_map) {
		vec3 nm = textureLod(normal_tex, uv, 0.0).rgb;
		if (flip_h) {
			nm.r = 1.0 - nm.r;
		}
		NORMAL_MAP = nm;
		NORMAL_MAP_DEPTH = normal_depth;
	}

	// Strictly cap METALLIC <= 0.12 and SPECULAR <= 0.14 (eliminates blocky white plastic specular bands!)
	float eff_metal = clamp(orm.g * orm_flag * 0.22, 0.0, 0.12);
	ROUGHNESS = mix(0.90, clamp(orm.r, 0.62, 0.96), orm_flag);
	METALLIC = eff_metal;
	SPECULAR = clamp(mix(0.04, 0.14, smoothstep(0.18, 0.70, orm.g) * orm_flag), 0.0, 0.14);

	float hi_atten = 1.0 - smoothstep(0.38, 0.78, adj_luma) * 0.80;
	// Pack soft wrap (r) + smooth 1px directional rim mask (g) for physically light-aligned rim inside light()!
	BACKLIGHT = vec3(
		backlight_wrap * hi_atten * 0.65,
		soft_edge * (0.28 + 0.72 * upper_body) * clamp(rim_strength * 2.2, 0.0, 1.0),
		hi_atten
	);
	RIM = 0.0;
	RIM_TINT = 0.35;

	// ZERO unlit neon cutout outline on idle/combat units!
	// Cool moonlit ambient tone in dusk/night so fire OmniLights pop warmly, plus gated aura / hit / stealth veil.
	vec3 ambient_col = mix(vec3(1.0), vec3(0.50, 0.64, 0.90), nb * 0.84);
	float eff_ambient_lift = ambient_lift * mix(1.0, 0.38, nb) * hi_atten;
	vec3 night_toe_emit = vec3(0.008, 0.013, 0.024) * nb * ink_keep * (1.0 - st_b * 0.5) * (1.0 - bright_robe_mask * 0.75);
	vec3 aura_emit = min(aura_color * (au_active * (0.008 * ink_keep + 0.16 * soft_edge)), vec3(0.14));
	vec3 hit_emit = grounded_rgb * (hf_v * 0.14 * ink_keep) + vec3(0.95, 0.36, 0.20) * (soft_edge * hf_v * 0.24);
	vec3 stealth_rim = vec3(0.24, 0.38, 0.68) * (soft_edge * st_b * 0.15);
	float night_em_damp = mix(1.0, 0.26, nb * bright_robe_mask);
	EMISSION = grounded_rgb * ambient_col * (min(emissive_strength, 0.28) * night_em_damp + eff_ambient_lift)
		+ night_toe_emit + aura_emit + hit_emit + stealth_rim;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float nb = clamp(night_blend, 0.0, 1.0);
	vec3 light_irrad = ATTENUATION * LIGHT_COLOR / 3.14159265;

	// Outward 2D silhouette direction in view space (left edge=-X, right edge=+X, head=+Y)
	vec2 rim_dir = normalize(NORMAL.xy * 2.2 + vec2((UV.x - 0.5) * 0.9, (0.45 - UV.y) * 0.5) + vec2(0.0001));
	float light_xy_len = length(LIGHT.xy);
	vec2 light_xy_dir = (light_xy_len > 0.001) ? (LIGHT.xy / light_xy_len) : vec2(0.0, 1.0);
	float side_align = dot(rim_dir, light_xy_dir);
	float rim_face = smoothstep(0.08, 0.72, side_align) * clamp(light_xy_len * 1.45, 0.0, 1.0);

	vec3 raw_add;
	if (LIGHT_IS_DIRECTIONAL) {
		// True HD-2D hemisphere-wrapped diffuse + camera-angle-safe ambient sun floor (min 0.28 in day -> ZERO back-facing black crush!)
		float wrap_n = clamp((ndotl + 0.58) / 1.58, 0.0, 1.0);
		float min_floor = mix(0.28, 0.18, nb);
		float diff_f = mix(min_floor, 1.0, wrap_n);
		// Cool moonlit atmospheric tinting when night_blend > 0 so night characters match moonlit bridge naturally
		vec3 dir_tint = mix(vec3(1.0), vec3(0.66, 0.80, 1.06), nb * 0.68) * mix(1.0, 0.76, nb);
		float wrap_back = clamp(0.5 - ndotl * 0.5, 0.0, 1.0) * BACKLIGHT.r;
		float dir_rim = BACKLIGHT.g * rim_face * 0.22;
		raw_add = light_irrad * dir_tint * (diff_f + wrap_back + dir_rim);
		if (env_rim_amt > 0.001) {
			// 1px silhouette edge on the side the sun/moon comes from, stronger when it shines from behind the figure.
			float edge1 = clamp(BACKLIGHT.g * 2.0, 0.0, 1.0);
			float back_k = 0.30 + 0.70 * smoothstep(-0.20, 0.60, -dot(LIGHT, VIEW));
			SPECULAR_LIGHT += env_rim_color * (edge1 * rim_face * back_k * env_rim_amt) * ATTENUATION;
		}
	} else {
		// Crisp directional response to nearby fire seas, campfires & lantern-lit halls (keeps dark-cloaked bosses readable, ZERO black silhouette crush!)
		float local_wrap = clamp((ndotl + 0.62) / 1.62, 0.24, 1.0);
		float side_t = clamp(side_align * 0.5 + 0.5, 0.0, 1.0);
		float side_mod = mix(0.55, 1.48, side_t);
		float local_diff = local_wrap * mix(1.0, side_mod, clamp(light_xy_len * 1.15, 0.0, 0.72));
		float alb_luma = dot(ALBEDO, vec3(0.299, 0.587, 0.114));
		float dark_fire_comp = mix(1.12, 2.45, (1.0 - smoothstep(0.08, 0.36, alb_luma)) * max(nb, 0.35));
		float local_boost = mix(1.24, 1.68, nb) * dark_fire_comp;
		// Polish: at night, nearby lanterns read clearly on characters (warm pool on the figure).
		float lan_k = clamp(night_albedo_keep, 0.0, 1.0) * nb;
		local_boost *= 1.0 + 0.40 * lan_k;
		float fire_rim = BACKLIGHT.g * rim_face * mix(0.32, 0.64, nb);
		raw_add = light_irrad * (local_diff * local_boost + fire_rim);
		// Albedo-independent warm grazing fire sheen on dark cloaks facing nearby flames (authentic HD-2D firelight!)
		float graze_fire = clamp(side_align, 0.0, 1.0) * (0.24 + 0.58 * BACKLIGHT.g) * max(nb, 0.30) * (1.0 - smoothstep(0.18, 0.48, alb_luma));
		SPECULAR_LIGHT += min(light_irrad * graze_fire * 0.42, vec3(0.24));
		// Polish: the diffuse knee below squashes lantern light on figures that the moon already lit,
		// so the warm pool never showed on GPU. Add a capped warm albedo term outside the knee.
		// GPU check: R-B on figures by lanterns rose only 0.02-0.06; push the warm term ~2.2x and tilt it warmer.
		// 第七轮后：显卡上灯笼旁人物红/蓝比 2.00/2.25/1.90 掉到 1.70/1.97/1.79（冷色描边所致，已在灯笼旁关掉），
		// 目标 2.1–2.3：暖光项再加约 12%、上限放宽，偏得更暖。
		// 第八轮后：显卡上男孩 1.88、胖妇人 1.81，白衣只变亮不变暖：逐通道上限先卡住红色、蓝色还在涨。
		// 改成按亮度取色（白衣也吃灯笼的颜色）、更偏橙，整体等比上限（红到顶时蓝绿一起停）。
		// 不用负的蓝光去抵：兼容渲染器每盏灯单独一遍、负值被截掉，和显卡结果对不上。
		float alb_l = dot(ALBEDO, vec3(0.299, 0.587, 0.114));
		vec3 alb_w = mix(ALBEDO, vec3(alb_l), 0.50);
		vec3 lan_warm = alb_w * light_irrad * vec3(1.30, 0.80, 0.30) * local_wrap * 5.0 * lan_k;
		lan_warm *= min(1.0, 0.95 / max(lan_warm.r, 0.0001));
		SPECULAR_LIGHT += lan_warm;
	}

	// Order-independent soft irradiance knee: preserves fire-bounce headroom up to 0.98 without white-robe bloom blowout
	float knee_t = 0.58;
	float ceil_m = 0.98;
	float span_s = ceil_m - knee_t;
	float c0 = max(DIFFUSE_LIGHT.r, max(DIFFUSE_LIGHT.g, DIFFUSE_LIGHT.b));
	float e0 = (c0 <= knee_t) ? c0 : (knee_t - span_s * log(max(1.0 - (c0 - knee_t) / span_s, 0.0005)));
	float d_luma = max(raw_add.r, max(raw_add.g, raw_add.b));
	float e1 = e0 + d_luma;
	float c1 = (e1 <= knee_t) ? e1 : (knee_t + span_s * (1.0 - exp(-(e1 - knee_t) / span_s)));
	float comp_scale = (d_luma > 0.00001) ? clamp((c1 - c0) / d_luma, 0.0, 1.0) : 0.0;
	DIFFUSE_LIGHT += raw_add * comp_scale;

	// Restrained matte fabric/armor micro-specular (ZERO blocky white plastic bands!)
	float diff_n = clamp(ndotl, 0.0, 1.0);
	vec3 hv_sum = LIGHT + VIEW;
	vec3 half_v = (dot(hv_sum, hv_sum) > 0.0001) ? normalize(hv_sum) : NORMAL;
	float ndoth = clamp(dot(NORMAL, half_v), 0.0, 1.0);
	float shininess = mix(22.0, 5.0, ROUGHNESS);
	float spec_norm = (shininess + 2.0) / 8.0;
	float spec_pow = pow(ndoth, shininess) * spec_norm * diff_n;
	vec3 spec_col = mix(vec3(min(SPECULAR_AMOUNT, 0.14)), ALBEDO, min(METALLIC, 0.12));
	vec3 spec_add = spec_col * spec_pow * light_irrad * 0.14;
	float sp_luma = max(SPECULAR_LIGHT.r, max(SPECULAR_LIGHT.g, SPECULAR_LIGHT.b));
	float sp_room = max(0.0, 1.0 - sp_luma / 0.28);
	SPECULAR_LIGHT += spec_add * sp_room;
}
