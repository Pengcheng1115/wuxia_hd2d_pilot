shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// Macro-weathered Wuxia World-Space Ground & Stone Shader (Zero repeating tile feel)
// mode: 0 = Bluestone Flagstone Plaza/Road, 1 = Mossy Jiangnan Earth/Grass Bank, 2 = Carved Stone Retaining Wall/Curb
uniform int surface_mode = 0;
uniform vec3 col_a : source_color = vec3(0.38, 0.41, 0.40);
uniform vec3 col_b : source_color = vec3(0.49, 0.50, 0.47);
uniform vec3 grout_col : source_color = vec3(0.19, 0.22, 0.21);
uniform vec3 moss_col : source_color = vec3(0.20, 0.30, 0.18);
uniform float tile_scale = 0.85;
uniform float wet_waterline_y = -0.25;
uniform float wetness_boost = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 31.7);
		a *= 0.5;
	}
	return v;
}

float stone_height(vec2 uv) {
	// Staggered Chinese flagstone / cut stone blocks with organic weathered wobble
	vec2 wobble = vec2(vnoise(uv * 1.4), vnoise(uv * 1.4 + 19.3)) * 0.07;
	vec2 p = uv + wobble;
	float row = floor(p.y);
	p.x += mod(row, 2.0) * 0.52;
	vec2 f = fract(p);
	float edge_x = min(f.x, 1.0 - f.x);
	float edge_y = min(f.y, 1.0 - f.y);
	float edge = min(edge_x, edge_y);
	float groove = smoothstep(0.0, 0.075, edge);
	float grain = fbm(uv * 5.2) * 0.25 + vnoise(uv * 16.0) * 0.12;
	return groove * (0.72 + grain);
}

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);

	// Dual-scale macro weathering to break any large-area tiling pattern completely
	float macro_a = fbm(wp.xz * 0.09 + vec2(3.1, 7.4));
	float macro_b = fbm(wp.xz * 0.28 + vec2(11.7, 2.3));
	float wear = clamp(macro_a * 0.65 + macro_b * 0.35, 0.0, 1.0);

	vec3 alb = col_a;
	float rgh = 0.86;
	float h0 = 0.5;
	float hx = 0.5;
	float hz = 0.5;

	if (surface_mode == 0) {
		// Jiangnan bluestone flagstone road/plaza
		vec2 uv = wp.xz * tile_scale;
		float eps = 0.025;
		h0 = stone_height(uv);
		hx = stone_height(uv + vec2(eps, 0.0));
		hz = stone_height(uv + vec2(0.0, eps));

		vec2 cell_id = floor(uv + vec2(mod(floor(uv.y), 2.0) * 0.52, 0.0));
		float cid = hash21(cell_id);
		vec3 slab = mix(col_a, col_b, clamp(cid * 0.72 + (macro_a - 0.5) * 0.45, 0.0, 1.0));
		slab *= mix(0.84, 1.12, wear);

		float grout_m = smoothstep(0.08, 0.34, h0);
		alb = mix(grout_col, slab, grout_m);
		// Subtle moss creeping inside weathered stone crevices
		float moss_mask = (1.0 - grout_m) * smoothstep(0.45, 0.78, macro_b);
		alb = mix(alb, moss_col, moss_mask * 0.58);
		rgh = mix(0.94, 0.76, grout_m) + (macro_b - 0.5) * 0.10;
	} else if (surface_mode == 1) {
		// Organic Jiangnan mossy grass, fallen needles & damp earth bank (ZERO grid repeat!)
		float micro = fbm(wp.xz * 1.45);
		float patch_earth = smoothstep(0.56, 0.82, macro_a * 0.7 + micro * 0.3);
		float dry_leaf = smoothstep(0.64, 0.88, fbm(wp.xz * 0.62 + 23.0));
		vec3 grass_dark = col_a * 0.82;
		vec3 grass_mid = col_b;
		vec3 earth_col = vec3(0.28, 0.24, 0.19);
		vec3 leaf_col = vec3(0.38, 0.34, 0.21);

		alb = mix(grass_dark, grass_mid, clamp(micro * 0.8 + macro_b * 0.4, 0.0, 1.0));
		alb = mix(alb, earth_col, patch_earth * 0.55);
		alb = mix(alb, leaf_col, dry_leaf * 0.28);
		// Steeper riverbanks expose damp dark earth/slate
		float slope_rock = smoothstep(0.82, 0.45, wn.y);
		alb = mix(alb, vec3(0.25, 0.26, 0.24), slope_rock * 0.78);

		float eps = 0.08;
		h0 = micro;
		hx = fbm((wp.xz + vec2(eps, 0.0)) * 1.45);
		hz = fbm((wp.xz + vec2(0.0, eps)) * 1.45);
		rgh = mix(0.94, 0.84, slope_rock);
	} else {
		// Triplanar cut-stone retaining walls, steps & river embankments
		vec3 aw = abs(wn);
		vec2 uv = (aw.y > 0.65) ? wp.xz : ((aw.x > aw.z) ? wp.zy : wp.xy);
		uv *= tile_scale * 1.15;
		float eps = 0.03;
		h0 = stone_height(uv);
		hx = stone_height(uv + vec2(eps, 0.0));
		hz = stone_height(uv + vec2(0.0, eps));
		float grout_m = smoothstep(0.10, 0.38, h0);
		vec3 st = mix(col_a, col_b, clamp(macro_b * 0.7 + vnoise(floor(uv)) * 0.5, 0.0, 1.0));
		st *= mix(0.82, 1.10, wear);
		alb = mix(grout_col, st, grout_m);
		// Moss along damp wall bases and top lip
		float wall_moss = smoothstep(0.45, 0.78, fbm(wp.xz * 0.7 + wp.y * 0.5));
		alb = mix(alb, moss_col, wall_moss * 0.35);
		rgh = mix(0.95, 0.78, grout_m);
	}

	// Damp darkened waterline near creek surface (strong Jiangnan water-town realism)
	float wet_band = smoothstep(wet_waterline_y + 0.85, wet_waterline_y - 0.15, wp.y);
	float wet = clamp(max(wet_band, wetness_boost * smoothstep(0.48, 0.72, macro_b)), 0.0, 1.0);
	alb *= mix(1.0, 0.58, wet);
	rgh = mix(rgh, 0.24, wet);

	// Procedural micro bump normal perturbation
	vec3 bump_n = normalize(vec3((h0 - hx) * 2.2, 1.0, (h0 - hz) * 2.2));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(normalize(wn + (bump_n - vec3(0.0, 1.0, 0.0)) * 0.55), 0.0)).xyz, 0.65));

	ALBEDO = alb;
	ROUGHNESS = clamp(rgh, 0.18, 0.96);
	METALLIC = 0.0;
	SPECULAR = mix(0.42, 0.68, wet);
}
