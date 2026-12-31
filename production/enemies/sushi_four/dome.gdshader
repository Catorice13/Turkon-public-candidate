shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// 餐罩的亚克力：里外两层。正对着几乎全透，越斜越亮，圈口上方映一点灯带。knock 是挨打那一下。
uniform vec3 tint : source_color = vec3(0.86, 0.95, 1.0);
instance uniform float knock : hint_range(0.0, 1.0) = 0.0;
varying float high;

void vertex() { high = VERTEX.y; }

void fragment() {
	float graze = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = tint;
	ROUGHNESS = 0.03;
	SPECULAR = 0.9;
	float foot = 1.0 - smoothstep(0.10, 0.45, high);
	ALPHA = clamp(0.035 + 0.55 * pow(graze, 3.2) + 0.12 * foot + 0.35 * knock, 0.0, 1.0);
	EMISSION = vec3(0.55, 0.82, 1.0) * (0.10 * pow(graze, 2.0) + 0.22 * foot + 0.6 * knock);
}
