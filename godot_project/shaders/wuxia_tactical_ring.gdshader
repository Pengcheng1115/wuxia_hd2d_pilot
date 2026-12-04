shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix;

// Restrained Guofeng Wuxia Calligraphic Ink Ground Ring Shader
// mode = 0 : Character Foot Ink Ring (single organic dry-brush stroke + 4 brush notches + broken amber fracture marks)
// mode = 1 : Movement / Skill Range Ring (single Xuan-paper gold + soft ink dry-brush circle + 4 ink compass dots, alpha <= 0.52, ZERO sci-fi radar!)
// mode = 2 : Knockback Landing Warning Seal (rotating vermilion / cyan creek-plunge seal)

uniform int mode : hint_range(0, 2) = 0;
uniform vec4 main_color : source_color = vec4(0.88, 0.78, 0.56, 0.62);
uniform vec4 ink_color : source_color = vec4(0.05, 0.045, 0.04, 0.80);
uniform float pulse_speed : hint_range(0.0, 10.0) = 2.0;
uniform float broken_state : hint_range(0.0, 1.0) = 0.0;
uniform float danger_mode : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 2.0) = 1.0;
uniform float use_clip_bounds : hint_range(0.0, 1.0) = 0.0;
uniform vec4 clip_xz_bounds = vec4(-999.0, 999.0, -999.0, 999.0);
uniform float use_exclude_bounds : hint_range(0.0, 1.0) = 0.0;
uniform vec4 exclude_xz_bounds = vec4(0.0, 0.0, 0.0, 0.0);
uniform int unit_count : hint_range(0, 12) = 0;
uniform vec4 unit_feet[12];

const float PI_V = 3.14159265;
const float TAU_V = 6.28318530;

float hash21(vec2 p) {
	p = fract(p * vec2(127.31, 311.73));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

varying vec3 v_world_pos;

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	if (mode == 1) {
		float anchor_x = MODEL_MATRIX[3].x;
		float anchor_y = MODEL_MATRIX[3].y;
		// Outdoors near Qingxi Canal bridges: smoothly conform high-subdiv range ring over bridge deck without sinking indoor/boat 1F floors!
		if (anchor_y > -0.6 && anchor_y < 2.3 && abs(anchor_x) < 15.0) {
			bool on_center_b = abs(wp.x) <= 9.35 && abs(wp.z) <= 2.75;
			bool on_ns_b = abs(wp.x) <= 8.75 && (abs(wp.z + 44.0) <= 2.55 || abs(wp.z - 44.0) <= 2.55);
			if (on_center_b) {
				float bt = clamp((wp.x + 9.2) / 18.4, 0.0, 1.0);
				wp.y = 0.06 + sin(bt * PI_V) * 1.52 + 0.085;
			} else if (on_ns_b) {
				float bt2 = clamp((wp.x + 8.6) / 17.2, 0.0, 1.0);
				wp.y = 0.06 + sin(bt2 * PI_V) * 1.15 + 0.085;
			} else if (abs(wp.x) > 8.1) {
				wp.y = 0.155;
			}
			VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
		} else if (anchor_y > -0.6 && anchor_y < 2.3 && abs(anchor_x - 220.0) < 15.0 && abs(MODEL_MATRIX[3].z) > 36.0) {
			// Outdoors near Yanyu North (Z=-44) & South (Z=+44) Canal Bridges
			float lx = wp.x - 220.0;
			bool on_yn_n = abs(lx) <= 13.0 && abs(wp.z + 44.0) <= 2.55;
			bool on_yn_s = abs(lx) <= 13.0 && abs(wp.z - 44.0) <= 2.55;
			if (on_yn_n) {
				float bt_yn = clamp((lx + 13.0) / 26.0, 0.0, 1.0);
				wp.y = 0.06 + sin(bt_yn * PI_V) * 0.85 + 0.085;
			} else if (on_yn_s) {
				float bt_ys = clamp((lx + 13.0) / 26.0, 0.0, 1.0);
				wp.y = 0.06 + sin(bt_ys * PI_V) * 0.52 + 0.085;
			} else if (abs(lx) > 12.2) {
				wp.y = 0.155;
			}
			VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
		}
	}
	v_world_pos = wp.xyz;
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float aa_r = max(fwidth(r) * 1.45, 0.009);
	if (r > 1.0 + aa_r) {
		discard;
	}
	float outer_aa = smoothstep(1.0 + aa_r * 0.4, max(0.0, 1.0 - aa_r * 1.4), r);

	// Strictly clip tactical rings off open Qingxi & Yanyu canal water, bridge balustrades, stone wells, and bridgehead lantern pedestals!
	if (mode == 1 || mode == 0) {
		bool in_qingxi_canal_x = abs(v_world_pos.x) < 9.10;
		if (in_qingxi_canal_x) {
			bool on_center_z = abs(v_world_pos.z) <= 1.38;
			bool on_north_z = abs(v_world_pos.z + 44.0) <= 1.38;
			bool on_south_z = abs(v_world_pos.z - 44.0) <= 1.38;
			if (!on_center_z && !on_north_z && !on_south_z) {
				discard;
			}
		}
		bool in_yanyu_canal_x = abs(v_world_pos.x - 220.0) < 12.95;
		if (in_yanyu_canal_x && v_world_pos.y < 2.2) {
			bool on_boat_deck = abs(v_world_pos.x - 220.0) <= 6.85 && abs(v_world_pos.z) <= 13.15;
			bool on_gangway = abs(v_world_pos.z) <= 2.35;
			bool on_yn_north = abs(v_world_pos.z + 44.0) <= 2.20;
			bool on_yn_south = abs(v_world_pos.z - 44.0) <= 2.20;
			if (!on_boat_deck && !on_gangway && !on_yn_north && !on_yn_south) {
				discard;
			}
		}
		if (mode == 1) {
			// Strict indoor / cellar room wall clipping so tactical range ring NEVER pokes outside walls or across cellar strongbox!
			if (use_clip_bounds > 0.5) {
				if (v_world_pos.x < clip_xz_bounds.x || v_world_pos.x > clip_xz_bounds.y ||
					v_world_pos.z < clip_xz_bounds.z || v_world_pos.z > clip_xz_bounds.w) {
					discard;
				}
				// Also clip off Cheng iron strongbox dais in underground cellar (-23.8, 26.6)
				if (v_world_pos.y < -1.4 && abs(v_world_pos.x + 23.8) < 1.25 && abs(v_world_pos.z - 26.6) < 0.95) {
					discard;
				}
			}
			// Exclude 2F stairwell opening + carved wood balustrades so tactical range ring NEVER floats across stairwell!
			if (use_exclude_bounds > 0.5) {
				if (v_world_pos.x >= exclude_xz_bounds.x && v_world_pos.x <= exclude_xz_bounds.y &&
					v_world_pos.z >= exclude_xz_bounds.z && v_world_pos.z <= exclude_xz_bounds.w) {
					discard;
				}
			}
			// Never slice through StoneWell_West (-13.8, -5.8), StoneWell_North (-15.5, -68.0), bridgehead stone lanterns (+/-9.15, +/-2.85), or courtyard wall!
			if (use_clip_bounds < 0.5) {
				if (length(v_world_pos.xz - vec2(-13.8, -5.8)) < 1.38) {
					discard;
				}
				if (length(v_world_pos.xz - vec2(-15.5, -68.0)) < 1.38) {
					discard;
				}
				if (abs(abs(v_world_pos.x) - 9.15) < 0.78 && abs(abs(v_world_pos.z) - 2.85) < 0.78) {
					discard;
				}
				if (v_world_pos.z < -11.9 && v_world_pos.x > -17.6 && v_world_pos.x < -7.5) {
					discard;
				}
			}
		}
	}
	float ang = atan(uv.y, uv.x);
	float aa_ang = max(fwidth(ang) * 1.25, 0.012);

	float bristle1 = noise2(vec2(cos(ang) * 4.2 + 1.3, sin(ang) * 4.2 + 2.7) + uv * 3.2);
	float bristle2 = noise2(vec2(cos(ang) * 10.5 - 3.1, sin(ang) * 10.5 + 4.9) + r * 11.0);
	float feibai = clamp(0.52 + 0.54 * bristle1 - 0.30 * (1.0 - bristle2), 0.12, 1.15);

	vec3 final_col = main_color.rgb;
	float final_alpha = 0.0;

	if (mode == 0) {
		// Character Foot Calligraphic Ring (fwidth-antialiased single dry-brush stroke + 4 subtle compass gaps; crisp & jaggy-free on dark cellar floors!)
		float rot = TIME * (0.20 + broken_state * 0.35);
		float a_rot = ang + rot;
		float quad_ang = abs(sin(a_rot * 2.0));
		float notch_gap = smoothstep(max(0.0, 0.05 - aa_ang * 0.6), 0.17 + aa_ang, quad_ang);

		// Organic bold brush stroke along the perimeter with screen-space derivative edge softening
		float thick_mod = 0.058 + 0.020 * sin(ang * 3.0 + 0.6) + 0.014 * (bristle1 - 0.5);
		float d_ring = abs(r - 0.80);
		float main_stroke = smoothstep(thick_mod + aa_r * 1.35, max(0.0, thick_mod * 0.22 - aa_r * 0.70), d_ring) * notch_gap * feibai;
		float ink_halo = smoothstep(thick_mod + 0.048 + aa_r * 1.75, max(0.0, thick_mod * 0.26 - aa_r * 0.55), d_ring) * notch_gap * 0.82;

		float breath = 0.84 + 0.16 * sin(ang * 2.0 - TIME * pulse_speed);
		vec3 stroke_col = main_color.rgb * clamp(intensity, 0.6, 1.48);
		float stroke_mask = clamp(main_stroke, 0.0, 1.0);

		if (broken_state > 0.5) {
			// Preserve active hero's jade-cyan outer ring contrast when selected while adding fracture notches
			float frac_pulse = 0.76 + 0.24 * sin(TIME * 5.8);
			float jagged = abs(fract((ang + sin(r * 12.0) * 0.20) / (TAU_V / 6.0)) - 0.5);
			float aa_jag = max(fwidth(jagged) * 1.25, 0.008);
			float cracks = smoothstep(0.072 + aa_jag, max(0.0, 0.016 - aa_jag * 0.5), jagged) * smoothstep(0.54 - aa_r, 0.66 + aa_r, r) * smoothstep(0.92 + aa_r, 0.80 - aa_r, r) * feibai;
			vec3 brk_col = mix(main_color.rgb, vec3(1.0, 0.72, 0.22), 0.55);
			stroke_col = mix(stroke_col, brk_col, cracks * broken_state);
			stroke_mask = clamp(stroke_mask * 0.92 + cracks * 0.75 * frac_pulse, 0.0, 1.0);
			breath = 0.86 + 0.14 * frac_pulse;
		}

		final_col = mix(ink_color.rgb, stroke_col, smoothstep(0.16, 0.68, stroke_mask));
		final_alpha = clamp(max(ink_halo * ink_color.a * 0.84, stroke_mask * main_color.a * breath), 0.0, 0.92) * outer_aa;

	} else if (mode == 1) {
		// Guofeng Xuan-Paper Gold + Pale Ink Single Dry-Brush Range Circle (fwidth-antialiased!)
		float slow_a = ang + TIME * 0.035;
		float pressure = 0.020 + 0.005 * sin(slow_a * 3.0 + 1.1) + 0.003 * (bristle1 - 0.5);
		float d_range = abs(r - 0.942);
		float dry_gap = smoothstep(0.06, 0.24, bristle1 * 0.65 + bristle2 * 0.35);
		float single_ring = smoothstep(pressure + aa_r * 1.35, max(0.0, pressure * 0.22 - aa_r * 0.55), d_range) * mix(0.68, 1.0, dry_gap) * clamp(feibai + 0.18, 0.55, 1.10);
		float ink_under = smoothstep(pressure + 0.022 + aa_r * 1.65, max(0.0, pressure * 0.26 - aa_r * 0.45), d_range) * 0.52;

		// 4 subtle round calligraphic ink dots at cardinal compass points (N/E/S/W)
		vec2 d_n = uv - vec2(0.0, 0.942);
		vec2 d_s = uv - vec2(0.0, -0.942);
		vec2 d_e = uv - vec2(0.942, 0.0);
		vec2 d_w = uv - vec2(-0.942, 0.0);
		float dot_d = min(min(length(d_n), length(d_s)), min(length(d_e), length(d_w)));
		float aa_dot = max(fwidth(dot_d) * 1.35, 0.006);
		float card_dots = smoothstep(0.028 + aa_dot, max(0.0, 0.012 - aa_dot * 0.5), dot_d) * 0.82;

		// Soft coherent translucent reach wash inside the ring
		float soft_wash = smoothstep(0.94 + aa_r, 0.80, r) * smoothstep(0.18, 0.92, r) * 0.065;
		float breath = 0.90 + 0.10 * sin(TIME * pulse_speed + ang * 2.0);

		float stroke = clamp(single_ring + card_dots, 0.0, 1.0);
		vec3 xuan_col = main_color.rgb * clamp(intensity, 0.72, 1.08);
		final_col = mix(ink_color.rgb, xuan_col, smoothstep(0.18, 0.66, stroke));
		final_alpha = clamp(max(ink_under * 0.34, stroke * main_color.a * breath) + soft_wash, 0.0, 0.52) * outer_aa;

	} else {
		// Mode 2: Knockback Landing Warning Seal (vermilion impact or jade-cyan creek drop ripples)
		float spin = ang - TIME * 1.85;
		float quad_s = abs(fract(spin / (TAU_V / 4.0)) - 0.5);
		float d_seal = abs(r - 0.84);
		float outer_ring = smoothstep(0.048 + aa_r * 1.35, max(0.0, 0.014 - aa_r * 0.55), d_seal) * feibai;
		float ink_under = smoothstep(0.085 + aa_r * 1.65, max(0.0, 0.022 - aa_r * 0.45), d_seal) * 0.72;

		float arrow_w = clamp((r - 0.42) * 0.42, 0.01, 0.20);
		float arrows = smoothstep(arrow_w + 0.02 + aa_ang * 0.4, max(0.0, arrow_w - 0.02 - aa_ang * 0.4), quad_s) * smoothstep(0.42 - aa_r, 0.48 + aa_r, r) * smoothstep(0.75 + aa_r, 0.65 - aa_r, r);
		float cross_a = min(abs(uv.x), abs(uv.y));
		float cross_m = smoothstep(0.040 + aa_r, max(0.0, 0.014 - aa_r * 0.5), cross_a) * smoothstep(0.30 + aa_r, 0.20 - aa_r, r);

		float pulse = 0.78 + 0.22 * sin(TIME * 5.6);
		vec3 seal_col = mix(vec3(0.96, 0.30, 0.16), vec3(0.28, 0.86, 0.94), danger_mode) * 1.15 * intensity;

		float ripple_mask = 0.0;
		if (danger_mode > 0.5) {
			float w1 = smoothstep(0.068 + aa_r, max(0.0, 0.012 - aa_r * 0.5), abs(r - fract(TIME * 0.78)));
			float w2 = smoothstep(0.068 + aa_r, max(0.0, 0.012 - aa_r * 0.5), abs(r - fract(TIME * 0.78 + 0.5)));
			ripple_mask = (w1 + w2) * smoothstep(1.0, 0.18, r) * 0.82;
		}

		float seal_m = clamp(outer_ring + arrows * 0.90 + cross_m * 0.85 + ripple_mask, 0.0, 1.0);
		final_col = mix(ink_color.rgb, seal_col, smoothstep(0.18, 0.60, seal_m));
		final_alpha = clamp(max(ink_under * ink_color.a, seal_m * main_color.a * pulse), 0.0, 0.86) * outer_aa;
	}

	if (mode == 1) {
		if (use_clip_bounds > 0.5) {
			float dx_e = min(v_world_pos.x - clip_xz_bounds.x, clip_xz_bounds.y - v_world_pos.x);
			float dz_e = min(v_world_pos.z - clip_xz_bounds.z, clip_xz_bounds.w - v_world_pos.z);
			float edge_fade = smoothstep(0.0, 0.42, min(dx_e, dz_e));
			final_alpha *= edge_fade;
		}
		if (use_exclude_bounds > 0.5) {
			float ex_dx = max(exclude_xz_bounds.x - v_world_pos.x, v_world_pos.x - exclude_xz_bounds.y);
			float ex_dz = max(exclude_xz_bounds.z - v_world_pos.z, v_world_pos.z - exclude_xz_bounds.w);
			float ex_dist = length(max(vec2(ex_dx, ex_dz), vec2(0.0)));
			final_alpha *= smoothstep(0.0, 0.36, ex_dist);
		}
		// Elegantly fade range arc around every standing combatant's boots & foot ring so it NEVER cuts across character legs!
		for (int ui = 0; ui < 12; ui++) {
			if (ui >= unit_count) {
				break;
			}
			vec4 uf = unit_feet[ui];
			if (abs(v_world_pos.y - uf.y) < 1.35) {
				float du = length(v_world_pos.xz - uf.xz);
				final_alpha *= smoothstep(uf.w * 0.65, uf.w * 1.18, du);
			}
		}
	}
	if (final_alpha < 0.004) {
		discard;
	}
	ALBEDO = final_col;
	ALPHA = final_alpha;
}
