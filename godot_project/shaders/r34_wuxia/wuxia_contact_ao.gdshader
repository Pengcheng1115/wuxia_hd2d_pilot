shader_type spatial;
// 第六轮后（冲 8 分）：脚下接触阴影。黑色按透明度叠上去等于把地面按比例压暗（同乘法，但兼容模式也稳），
// 外圈是柔和的环境遮蔽，中心靠近脚底的一小块更深，让人物“踩在地上”。
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float core_dark : hint_range(0.0, 1.0) = 0.76;
uniform float soft_dark : hint_range(0.0, 1.0) = 0.44;

void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	float r = length(d);
	float soft = pow(1.0 - smoothstep(0.0, 1.0, r), 1.5);
	float core = 1.0 - smoothstep(0.10, 0.55, r);
	float dark = clamp(soft * soft_dark + core * (core_dark - soft_dark), 0.0, 0.85);
	ALBEDO = vec3(0.0);
	ALPHA = dark;
}
