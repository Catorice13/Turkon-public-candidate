shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
// 一团飘过去的晨雾。中间最浓时盖得住一个人，四周散成丝，边上完全没有。
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform vec3 haze : source_color = vec3(0.955, 0.975, 0.97);
uniform float seed = 0.0;
instance uniform float amount = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 slide = vec2(TIME * 0.05 + seed, seed * 1.7);
	float torn = texture(cloud, UV * 0.55 + slide).r * 0.6 + texture(cloud, UV * 1.3 - slide * 0.6).r * 0.4;
	float far = length(p * vec2(1.0, 0.92)) + (torn - 0.5) * 0.55;
	float body = 1.0 - smoothstep(mix(-0.1, 0.36, amount), mix(0.62, 1.05, amount), far);
	// 比 1 亮一点，抵消色调映射的压暗，和远处的雾一个颜色。
	ALBEDO = haze * mix(1.12, 1.24, torn);
	ALPHA = clamp(body * amount * 1.02, 0.0, 1.0) * (1.0 - smoothstep(0.7, 1.0, max(abs(p.x), abs(p.y))));
}
