shader_type spatial;
render_mode cull_disabled, unshaded, depth_test_inverted, depth_draw_never, blend_mix;

// R6 Depth-Inverted Ray-Slid Occlusion X-Ray Silhouette Shader for Wuxia 8-Dir Sprites
// - Matches wuxia_hd2d_sprite.gdshader Ray-Slid Camera-Plane Billboard + combat lean/squash/stagger pixel-for-pixel!
// - Renders crisp warm-gold ink edge ONLY on pixels occluded behind eaves/pillars/walls.

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform int hframes = 4;
uniform int vframes = 8;
uniform int frame_col = 0;
uniform int frame_row = 0;
uniform bool flip_h = false;
uniform bool billboard_y = true;

uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform float billboard_tilt_deg : hint_range(0.0, 10.0) = 0.0;
uniform float height_comp : hint_range(1.0, 1.45) = 1.0;
uniform float pitch_scale : hint_range(0.75, 1.15) = 1.0;
uniform float action_lean : hint_range(-0.6, 0.6) = 0.0;
uniform float action_squash : hint_range(-0.3, 0.3) = 0.0;
uniform float stagger_kneel : hint_range(0.0, 1.0) = 0.0;
uniform float stealth_blend : hint_range(0.0, 1.0) = 0.0;

uniform float rim_alpha : hint_range(0.0, 1.0) = 0.48;
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.09;
uniform vec4 silhouette_color : source_color = vec4(0.92, 0.78, 0.44, 0.36);

float sample_cell_alpha(sampler2D stex, vec2 cell_uv, vec2 delta, float hf, float vf, float col_i, float row_i) {
	vec2 nuv = cell_uv + delta;
	if (nuv.x < 0.0 || nuv.x > 1.0 || nuv.y < 0.0 || nuv.y > 1.0) {
		return 0.0;
	}
	vec2 full_uv = (vec2(col_i, row_i) + nuv) / vec2(hf, vf);
	return textureLod(stex, full_uv, 0.0).a;
}

void vertex() {
	// Exact match with wuxia_hd2d_sprite.gdshader procedural posture deformations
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
			vec3 cam_back = INV_VIEW_MATRIX[2].xyz;
			vec3 cam_horiz = vec3(cam_back.x, 0.0, cam_back.z);
			vec3 to_cam;
			if (dot(cam_horiz, cam_horiz) >= 0.0001) {
				to_cam = normalize(cam_horiz);
			} else {
				vec3 cam_right = vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z);
				to_cam = (dot(cam_right, cam_right) >= 0.0001) ? normalize(cross(cam_right, vec3(0.0, 1.0, 0.0))) : vec3(0.0, 0.0, 1.0);
			}
			vec3 up0 = vec3(0.0, 1.0, 0.0);
			vec3 right = normalize(cross(up0, to_cam));
			vec3 fwd = normalize(cross(right, up0));
			mat4 bb_model = mat4(
				vec4(right * sx, 0.0),
				vec4(up0 * sy, 0.0),
				vec4(fwd * sz, 0.0),
				vec4(obj_pos, 1.0)
			);
			MODELVIEW_MATRIX = VIEW_MATRIX * bb_model;
		} else {
			float p_scale = clamp(pitch_scale, 0.75, 1.15);
			vec3 foot_view = (VIEW_MATRIX * vec4(obj_pos, 1.0)).xyz;
			vec3 p_plane = foot_view + vec3(VERTEX.x * sx * p_scale, VERTEX.y * sy * p_scale, 0.0);
			float up_z = max(VIEW_MATRIX[1].z, 0.0);
			float z_target = min(-0.60, foot_view.z + max(VERTEX.y * sy, 0.0) * up_z * 0.78);
			float ray_scale = z_target / min(-0.60, p_plane.z);
			VERTEX = p_plane * ray_scale;
			MODELVIEW_MATRIX = mat4(1.0);
		}
		NORMAL = vec3(0.0, 0.0, 1.0);
	}
}

void fragment() {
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
	float a = textureLod(sprite_tex, uv, 0.0).a;
	if (a < alpha_scissor) {
		discard;
	}

	vec2 px = vec2(1.0) / cell_px;
	float min_nb1 = min(
		min(sample_cell_alpha(sprite_tex, cell_uv, vec2(-px.x, 0.0), hf, vf, col_i, row_i),
		    sample_cell_alpha(sprite_tex, cell_uv, vec2( px.x, 0.0), hf, vf, col_i, row_i)),
		min(sample_cell_alpha(sprite_tex, cell_uv, vec2(0.0, -px.y), hf, vf, col_i, row_i),
		    sample_cell_alpha(sprite_tex, cell_uv, vec2(0.0,  px.y), hf, vf, col_i, row_i))
	);
	float min_nb15 = min(
		min(sample_cell_alpha(sprite_tex, cell_uv, vec2(-1.5 * px.x, 0.0), hf, vf, col_i, row_i),
		    sample_cell_alpha(sprite_tex, cell_uv, vec2( 1.5 * px.x, 0.0), hf, vf, col_i, row_i)),
		min(sample_cell_alpha(sprite_tex, cell_uv, vec2(0.0, -1.5 * px.y), hf, vf, col_i, row_i),
		    sample_cell_alpha(sprite_tex, cell_uv, vec2(0.0,  1.5 * px.y), hf, vf, col_i, row_i))
	);
	float edge_1px = 1.0 - step(alpha_scissor, min_nb1);
	float edge_15px = 1.0 - step(alpha_scissor, min_nb15);
	float is_edge = max(edge_1px, edge_15px * 0.72);

	float eff_rim = min(rim_alpha, max(silhouette_color.a, 0.38));
	float eff_fill = min(fill_alpha, eff_rim * 0.24);
	ALBEDO = mix(silhouette_color.rgb * 0.80, silhouette_color.rgb * 1.14, is_edge);
	ALPHA = mix(eff_fill, eff_rim, is_edge);
}
