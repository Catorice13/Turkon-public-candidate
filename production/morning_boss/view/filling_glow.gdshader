shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, cull_disabled;
// 倒影里青团肚子里的那点花生酱光。一张朝着镜像镜头的片，血越少越大越亮。
uniform vec3 butter : source_color = vec3(0.90, 0.60, 0.26);
uniform vec3 core : source_color = vec3(1.0, 0.83, 0.52);
uniform float amount = 0.0;
uniform float beat = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	// 花生的样子：两头鼓、中间细，边缘化开。
	float big = length(p - vec2(0.0, -0.17)) - 0.20;
	float small = length(p - vec2(0.0, 0.20)) - 0.16;
	float h = clamp(0.5 + 0.5 * (small - big) / 0.16, 0.0, 1.0);
	float body = mix(small, big, h) - 0.16 * h * (1.0 - h);
	float throb = 0.90 + 0.10 * sin(beat);
	float inside = 1.0 - smoothstep(-0.16, 0.05, body);
	float halo = exp(-max(body, 0.0) * mix(9.0, 4.6, amount));
	ALBEDO = mix(butter, core, inside * (0.35 + 0.65 * amount)) * mix(1.1, 3.4, amount) * throb;
	ALPHA = clamp(halo * mix(0.16, 0.78, amount) + inside * mix(0.10, 0.45, amount), 0.0, 0.95) * smoothstep(0.0, 0.04, amount) * (1.0 - smoothstep(0.80, 1.0, length(p)));
}
