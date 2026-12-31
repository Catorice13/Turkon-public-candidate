shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// 透亮的芒果色：护盾薄片和裹在同伴身上的糖壳。中间很淡，边缘最亮，底下是谁一眼认得出。
// UV2.x：薄片是离边多近；糖壳是从顶到下沿。
#include "common.gdshaderinc"
uniform bool coat = false;
uniform vec3 amber : source_color = vec3(1.0, 0.66, 0.10);
instance uniform float strength : hint_range(0.0, 1.0) = 1.0;
// 糖壳从脚往上裹到几成，正在往上走的那一圈是亮的。
instance uniform float wrap : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float graze = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fibre = noise21(vec2(UV.x * 5.0, UV.y * 38.0)) * 0.6 + noise21(vec2(UV.x * 11.0, UV.y * 90.0)) * 0.4;
	float edge = coat ? smoothstep(0.90, 1.0, UV2.x) : smoothstep(0.62, 0.95, UV2.x);
	ALBEDO = amber;
	ROUGHNESS = 0.05;
	SPECULAR = 0.7;
	if (coat) {
		// 糖壳只留一道细亮边：大片半透明的琥珀色压在黑地上会变成褐色。
		float rim = smoothstep(0.60, 0.90, graze);
		float at = UV2.x - (1.0 - wrap) - 0.03 * sin(UV.x * TAU * 7.0);
		float front = (1.0 - smoothstep(0.0, 0.16, at)) * step(0.001, 1.0 - wrap);
		ALPHA = (0.03 + 0.85 * rim + 0.35 * edge + 0.75 * front) * smoothstep(-0.02, 0.02, at);
		EMISSION = mix(amber, vec3(1.0, 0.80, 0.34), rim) * (0.25 + 1.5 * rim + 0.9 * edge + 1.6 * front);
	} else {
		ALPHA = 0.50 + 0.12 * fibre + 0.45 * max(edge, pow(graze, 3.0));
		EMISSION = amber * (0.34 + 0.16 * fibre + 0.95 * edge);
	}
	EMISSION += vec3(1.0, 0.9, 0.75) * flash;
	ALPHA *= strength;
}
