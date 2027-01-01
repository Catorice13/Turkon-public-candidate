shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 敌人攻击预警：朱红外缘，由内向外填满时出手。
uniform vec3 tint : source_color = vec3(0.86, 0.20, 0.12);
uniform float progress = 0.0;
uniform float half_angle = 3.2;
uniform bool lane = false;
// 很远的扇形填半径几米，边线就按固定粗细画；0 是照比例放大的老画法。
uniform float far = 0.0;
// 出现和消失时用来淡入淡出。
uniform float presence = 1.0;

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float a = abs(atan(c.x, -c.y));
	float inside = step(r, 1.0) * step(a, half_angle);
	float rim = max(smoothstep(0.93, 0.955, r), smoothstep(half_angle - 0.05, half_angle - 0.02, a) * step(half_angle, 3.1));
	if (far > 0.0) {
		float gap = min(1.0 - r, (half_angle - a) * r) * far;
		rim = 1.0 - smoothstep(0.06, 0.10, gap);
	}
	ALBEDO = tint;
	ALPHA = inside * (rim * 0.9 + step(r, progress) * 0.28 + 0.07);
	if (lane) {
		float edge = smoothstep(.88, .96, max(abs(c.x), abs(c.y)));
		ALPHA = edge * .7 + .12 + .2 * step(1.0 - UV.y, progress);
	}
	ALPHA *= presence;
}
