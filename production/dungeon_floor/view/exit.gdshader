shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 下一层入口：地上一口旋着热气的蒸笼口。gather 是全员站进来的进度。
uniform vec3 tint : source_color = vec3(1.0, 0.80, 0.42);
uniform vec3 deep : source_color = vec3(0.42, 0.20, 0.10);
uniform float gather = 0.0;

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float a = atan(c.y, c.x);
	float swirl = 0.5 + 0.5 * sin(a * 5.0 + r * 9.0 - TIME * (2.0 + gather * 5.0));
	float rim = smoothstep(0.86, 0.90, r) * (1.0 - smoothstep(0.97, 1.0, r));
	ALBEDO = mix(mix(deep, tint, swirl * (0.35 + 0.65 * r)), vec3(1.0, 0.95, 0.80), max(rim, gather * 0.6));
	ALPHA = (1.0 - smoothstep(0.97, 1.0, r)) * 0.92;
}
