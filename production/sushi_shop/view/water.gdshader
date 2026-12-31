shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// 鱼缸的水和玻璃：正面几乎透明，只带一点青蓝；斜着看更浓；靠水面和靠边亮一线。顶面是会晃的水面。
#include "../../mall_room/see_through/see_through.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.05, 0.36, 0.46);
uniform vec3 pale : source_color = vec3(0.62, 0.95, 1.0);
uniform float power = 1.0;
uniform float tall = 1.5;
varying vec3 world;
varying vec3 here;
varying vec3 way;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	here = VERTEX;
	way = NORMAL;
}

float ripple(vec2 p) {
	return sin(p.x * 9.0 + TIME * 1.7) * sin(p.y * 13.0 - TIME * 1.3) + 0.6 * sin(p.x * 17.0 - p.y * 11.0 + TIME * 2.3);
}

void fragment() {
	float fade = see_through(world, false);
	float graze = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float up = clamp(here.y / tall + 0.5, 0.0, 1.0);
	vec3 c = mix(deep, pale, 0.12 + 0.35 * up * up);
	float a = 0.10 + 0.10 * up + 0.35 * pow(graze, 3.0);
	float line = smoothstep(0.985, 1.0, up);
	if (way.y > 0.5) {
		float r = ripple(world.xz);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(cos(world.x * 9.0 + TIME * 1.7) * 0.14, 0.0, cos(world.z * 13.0 - TIME * 1.3) * 0.14, 0.0)).xyz);
		a = 0.42;
		c = mix(deep, pale, 0.45 + 0.18 * r);
	} else {
		// 水里斜着落下来的光柱。
		float shaft = 0.5 + 0.5 * sin(here.x * 3.1 + here.y * 1.1 + 0.5 * sin(TIME * 0.5 + here.x));
		a += 0.05 * shaft * up;
	}
	ALBEDO = c;
	EMISSION = c * (0.20 + 0.45 * up * up + 0.9 * line) * power;
	ROUGHNESS = 0.04;
	SPECULAR = 0.7;
	ALPHA = clamp(a + 0.5 * line, 0.0, 1.0) * mix(1.0, see_keep(world, 0.25), fade);
}
