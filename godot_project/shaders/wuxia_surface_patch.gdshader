shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_mix;

// Upgraded Wuxia Elemental Surface Decal Shader
// surface_mode:
//   0 = shadow / generic ink wash
//   1 = fire (charred carbonized flagstones + pulsing incandescent ember cracks + feibai soot edges)
//   2 = alcohol (glossy reflective amber Shaoxing wine splash puddle)
//   3 = poison (swirling emerald-jade toxic miasma vortex)
//   4 = ice (sharp crystalline frost fracture shards)
//   5 = mist (soft billowing river fog)
//   6 = water_ripple (or ring_mode > 0.5)
//   7 = water (glistening translucent Jiangnan flood / sluice water puddle)

uniform vec4 inner_color : source_color = vec4(0.82, 0.22, 0.04, 0.22);
uniform vec4 rim_color : source_color = vec4(0.96, 0.42, 0.10, 0.78);
uniform float pulse_speed : hint_range(0.0, 8.0) = 2.8;
uniform float ring_mode : hint_range(0.0, 1.0) = 0.0;
uniform int surface_mode : hint_range(0, 7) = 0;

uniform sampler2D scorch_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D scorch_rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool use_scorch_tex = false;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 h22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Voronoi edge distance -> razor-sharp scorched stone / frost fracture lines!
float voronoi_edge(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float md1 = 8.0;
	float md2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = h22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md1) {
				md2 = md1;
				md1 = d;
			} else if (d < md2) {
				md2 = d;
			}
		}
	}
	return sqrt(md2) - sqrt(md1);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(uv.y, uv.x);

	if (ring_mode > 0.5 || surface_mode == 6) {
		float w1 = smoothstep(0.065, 0.0, abs(r - fract(TIME * 0.55)));
		float w2 = smoothstep(0.065, 0.0, abs(r - fract(TIME * 0.55 + 0.5)));
		float fade = smoothstep(1.0, 0.22, r);
		ALBEDO = rim_color.rgb;
		ALPHA = clamp((w1 + w2) * fade * rim_color.a, 0.0, 0.82);

	} else if (surface_mode == 1) {
		// FIRE SEA: Charred carbonized bluestone soot + natural flickering warm-orange Shaoxing liquor flames (NO lava crack grid or yellow hard ring!)
		float lobe1 = n2(vec2(cos(ang) * 2.1 + 3.1, sin(ang) * 2.1 + 1.9));
		float lobe2 = n2(uv * 3.8 + vec2(2.4, 5.1));
		float ash_grain = n2(uv * 11.5 + vec2(0.8, 1.7));
		float warped_r = r + (lobe1 - 0.5) * 0.34 + (lobe2 - 0.5) * 0.18;

		float outer_mask = smoothstep(0.98, 0.44, warped_r);
		if (outer_mask < 0.015) {
			discard;
		}
		float core_heat = smoothstep(0.78, 0.08, warped_r);

		// Subtle charred flagstone seams only (drastically reduced Voronoi weight: 0.22 / 0.12)
		vec2 warp_uv = uv * 3.4 + vec2(lobe2 - 0.5, ash_grain - 0.5) * 0.36;
		float crack1 = 1.0 - smoothstep(0.015, 0.115, voronoi_edge(warp_uv));
		float crack2 = 1.0 - smoothstep(0.012, 0.085, voronoi_edge(warp_uv * 2.0 + vec2(4.2, -1.7)));
		float cracks = clamp(crack1 * 0.22 + crack2 * 0.12, 0.0, 0.34);

		vec3 char_col = vec3(0.042, 0.036, 0.034) * (0.74 + 0.48 * ash_grain);
		float tex_crack_boost = 0.0;
		if (use_scorch_tex) {
			vec2 suv = UV * 2.15;
			vec3 stex = texture(scorch_tex, suv).rgb;
			float srough = texture(scorch_rough_tex, suv).r;
			float stex_luma = dot(stex, vec3(0.299, 0.587, 0.114));
			char_col = mix(char_col, stex * vec3(0.24, 0.21, 0.19), 0.68);
			tex_crack_boost = smoothstep(0.42, 0.14, stex_luma) * smoothstep(0.95, 0.35, srough) * 0.22;
		}

		// Organic undulating alcohol-flame tongues flickering softly over charred flagstones
		float flame_flow1 = n2(uv * 3.4 + vec2(TIME * 0.35, -TIME * 1.10));
		float flame_flow2 = n2(uv * 6.2 + vec2(-TIME * 0.48, -TIME * 1.65));
		float flame_flicker = smoothstep(0.26, 0.84, flame_flow1 * 0.62 + flame_flow2 * 0.38);
		float ember_pulse = 0.78 + 0.22 * sin(TIME * pulse_speed + lobe1 * 4.8 + lobe2 * 5.6);

		float ember_mask = clamp((cracks + tex_crack_boost + flame_flicker * 0.58) * core_heat * ember_pulse, 0.0, 1.0);
		float hot_bed = smoothstep(0.68, 0.08, warped_r) * (0.28 + 0.46 * flame_flicker) * ember_pulse;

		vec3 ember_deep = vec3(0.76, 0.18, 0.025);
		vec3 ember_warm = vec3(0.94, 0.34, 0.05);
		vec3 col = char_col;
		col += ember_deep * hot_bed * 0.42;
		col = mix(col, mix(ember_deep, ember_warm, smoothstep(0.32, 0.88, ember_mask)), clamp(ember_mask * 0.72, 0.0, 0.76));

		// Translucent charred stone + crisp ember veins so bluestone pavers & cyan-jade selection ring read straight through!
		float soot_alpha = smoothstep(0.94, 0.42, warped_r + (ash_grain - 0.5) * 0.14);
		ALPHA = clamp(max(soot_alpha * 0.36, ember_mask * 0.48) * outer_mask, 0.0, 0.46);
		ALBEDO = col;

	} else if (surface_mode == 2) {
		// ALCOHOL: Splashed amber Shaoxing Hua Diao liquor puddle with wet specular sheen
		float lobe1 = n2(vec2(cos(ang) * 2.5 + 1.4, sin(ang) * 2.5 + 4.2));
		float lobe2 = n2(uv * 5.0 + vec2(3.1, 1.7));
		float droplets = smoothstep(0.76, 0.88, n2(uv * 9.5)) * smoothstep(0.98, 0.58, r);
		float warped = r + (lobe1 - 0.5) * 0.36 + (lobe2 - 0.5) * 0.18;
		float puddle = smoothstep(0.86, 0.64, warped);
		float mask = clamp(puddle + droplets * 0.85, 0.0, 1.0);
		if (mask < 0.015) {
			discard;
		}
		float rim_wet = smoothstep(0.56, 0.82, warped) * puddle;
		float sheen = smoothstep(0.56, 0.84, n2(uv * 4.5 + vec2(TIME * 0.12, -TIME * 0.08))) * puddle;
		vec3 wine_base = vec3(0.46, 0.25, 0.07);
		vec3 wine_amber = vec3(0.86, 0.58, 0.20);
		vec3 col = mix(wine_base, wine_amber, clamp(rim_wet * 0.72 + sheen * 0.65, 0.0, 1.0));
		col += vec3(0.45, 0.36, 0.20) * pow(sheen, 2.2);
		ALBEDO = col;
		ALPHA = clamp(mask * (0.36 + 0.16 * rim_wet + 0.12 * sheen), 0.0, 0.50);

	} else if (surface_mode == 3) {
		// POISON: Restrained translucent jade toxic miasma rings (never blurs stone/fire into milky soup!)
		float swirl_a = ang + r * 3.4 - TIME * 1.15;
		float sw = n2(vec2(cos(swirl_a) * 2.6 + 2.0, sin(swirl_a) * 2.6 + 2.0) + r * 2.5);
		float bubbles = smoothstep(0.72, 0.88, n2(uv * 7.8 + vec2(0.0, TIME * 0.65)));
		float warped = r + (sw - 0.5) * 0.28;
		float outer = smoothstep(0.96, 0.58, warped);
		if (outer < 0.015) {
			discard;
		}
		float ring_v = smoothstep(0.45, 0.82, sin(r * 13.0 - TIME * 2.8 + sw * 3.0) * 0.5 + 0.5);
		vec3 col = mix(vec3(0.06, 0.22, 0.09), vec3(0.20, 0.62, 0.24), clamp(ring_v * 0.62 + bubbles * 0.54, 0.0, 1.0));
		ALBEDO = col;
		ALPHA = clamp(outer * (0.24 + 0.22 * ring_v + 0.16 * bubbles), 0.0, 0.44);

	} else if (surface_mode == 4) {
		// ICE: Sharp crystalline frost shards & glowing cyan fracture veins
		float shard_a = abs(sin(ang * 6.0 + n2(uv * 3.0) * 1.2));
		float warped = r - shard_a * 0.16;
		float outer = smoothstep(0.92, 0.64, warped);
		if (outer < 0.015) {
			discard;
		}
		float v_crack = 1.0 - smoothstep(0.015, 0.11, voronoi_edge(uv * 4.8));
		float sparkle = smoothstep(0.78, 0.95, n2(uv * 16.0 + TIME * 0.25));
		vec3 col = mix(vec3(0.46, 0.78, 0.94), vec3(0.90, 0.98, 1.0), clamp(v_crack * 0.85 + sparkle * 0.9, 0.0, 1.0));
		ALBEDO = col * (1.0 + v_crack * 0.35);
		ALPHA = clamp(outer * (0.56 + 0.34 * v_crack), 0.0, 0.88);

	} else if (surface_mode == 7) {
		// WATER: Glistening emerald-teal flood / sluice water puddle with organic ripples & wet specular foam rim
		float lobe1 = n2(vec2(cos(ang) * 2.4 + 2.1, sin(ang) * 2.4 + 3.7));
		float lobe2 = n2(uv * 4.6 + vec2(TIME * 0.22, -TIME * 0.18));
		float warped = r + (lobe1 - 0.5) * 0.30 + (lobe2 - 0.5) * 0.14;
		float puddle = smoothstep(0.94, 0.62, warped);
		if (puddle < 0.015) {
			discard;
		}
		float ripple_w = 0.5 + 0.5 * sin(r * 16.0 - TIME * pulse_speed * 1.45 + lobe2 * 4.2);
		float caustic = smoothstep(0.56, 0.86, n2(uv * 6.5 + vec2(TIME * 0.30, TIME * 0.16))) * puddle;
		float foam_rim = smoothstep(0.62, 0.88, warped) * puddle;
		vec3 col = mix(inner_color.rgb, rim_color.rgb, clamp(ripple_w * 0.36 + caustic * 0.48 + foam_rim * 0.62, 0.0, 1.0));
		col += vec3(0.32, 0.46, 0.48) * pow(caustic, 2.0);
		ALBEDO = col;
		ALPHA = clamp(puddle * (inner_color.a + 0.16 * ripple_w + 0.14 * foam_rim), 0.0, 0.66);

	} else {
		// Generic / Mist / Shadow organic ink splatter
		float lobe1 = n2(vec2(cos(ang) * 1.9 + 2.3, sin(ang) * 1.9 + 5.1));
		float lobe2 = n2(uv * 3.4 + vec2(1.7, 3.2));
		float lobe3 = n2(uv * 7.2 + vec2(TIME * 0.25, -TIME * 0.35));
		float warped = r + (lobe1 - 0.5) * 0.34 + (lobe2 - 0.5) * 0.18;
		float outer = smoothstep(0.96, 0.68, warped);
		float rim = smoothstep(0.46, 0.78, warped) * outer;
		float inner = smoothstep(0.92, 0.12, warped) * (0.55 + 0.45 * lobe3);
		vec3 col = mix(inner_color.rgb, rim_color.rgb, clamp(rim * 1.35 + lobe3 * 0.22, 0.0, 1.0));
		float flicker = 0.84 + 0.16 * sin(TIME * pulse_speed + lobe2 * 6.28);
		ALPHA = clamp((inner * inner_color.a + rim * rim_color.a * flicker) * outer, 0.0, 0.78);
		ALBEDO = col;
	}
}
