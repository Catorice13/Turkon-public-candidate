shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// 餐罩的亚克力：里外两层。正对着几乎全透，越斜越亮，圈口上方映一点灯带。knock 是挨打那一下，从 1 落到 0。
// spot 是打在罩面哪里（模型坐标）：光纹从那里一圈圈荡开。没写（全 0）时整只罩子一起亮，扣上的那一下用。
uniform vec3 tint : source_color = vec3(0.86, 0.95, 1.0);
instance uniform float knock : hint_range(0.0, 1.0) = 0.0;
instance uniform vec3 spot = vec3(0.0);
varying float high;
varying vec3 skin;

void vertex() { high = VERTEX.y; skin = VERTEX; }

void fragment() {
	float graze = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = tint;
	ROUGHNESS = 0.03;
	SPECULAR = 0.9;
	float foot = 1.0 - smoothstep(0.10, 0.45, high);
	float whole = knock;
	float ring = 0.0;
	if (dot(spot, spot) > 0.001) {
		float gone = 1.0 - knock;
		float far = distance(skin, spot);
		// 前面一圈最亮，后面跟一圈淡的，走远了变宽变淡；受击处先亮一小团。
		float front = 3.3 * (1.0 - knock * knock);
		float a = (far - front) / (0.13 + 0.10 * gone);
		float b = (far - front + 0.55) / (0.14 + 0.10 * gone);
		ring = (exp(-a * a) + 0.45 * exp(-b * b) * step(0.55, front)) * smoothstep(0.0, 0.35, knock);
		ring += 0.9 * exp(-far * far * 9.0) * smoothstep(0.55, 1.0, knock);
		whole = 0.16 * knock;
	}
	ALPHA = clamp(0.035 + 0.55 * pow(graze, 3.2) + 0.12 * foot + 0.35 * whole + 0.75 * ring, 0.0, 1.0);
	EMISSION = vec3(0.55, 0.82, 1.0) * (0.10 * pow(graze, 2.0) + 0.22 * foot + 0.6 * whole + 1.5 * ring);
}
