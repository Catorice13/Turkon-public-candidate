shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// 甜咸双生花：倒下时在身下慢慢开，一半甜一半咸，站起来的那一刻全开，随后散成笔毛。
uniform vec3 curd : source_color = vec3(0.965, 0.945, 0.890);
uniform vec3 sweet : source_color = vec3(0.79, 0.57, 0.30);
uniform vec3 salty : source_color = vec3(0.37, 0.25, 0.19);
uniform vec3 ink : source_color = vec3(0.20, 0.13, 0.10);
// 开了几成、散了几成。
uniform float open = 0.0;
uniform float gone = 0.0;
uniform float seed = 0.0;

float hash(float n) { return fract(sin(n * 91.7 + seed) * 4375.85); }
float hair(float x) {
	float i = floor(x);
	return mix(hash(i), hash(i + 1.0), smoothstep(0.0, 1.0, fract(x)));
}

// 一层花瓣：返回 [在不在里面, 离瓣边多近, 瓣里的脉]。
vec3 layer(float r, float turn, float many, float shift, float far) {
	float x = turn / TAU * many + shift;
	float part = abs(fract(x) - 0.5) * 2.0;
	float some = 0.88 + 0.16 * hash(floor(x) + many);
	float rim = far * some * (0.55 + 0.45 * pow(1.0 - pow(part, 2.6), 0.55));
	float in_it = 1.0 - smoothstep(rim - 0.008, rim + 0.004, r);
	return vec3(in_it, smoothstep(rim - 0.075, rim - 0.006, r) * in_it, hair(x * 11.0 + r * 2.0) * in_it);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = atan(p.y, p.x) + 0.35 * (1.0 - open);
	float grown = 1.0 - pow(1.0 - open, 2.0);
	vec3 outer = layer(r, turn, 8.0, 0.0, 0.94 * grown);
	vec3 inner = layer(r, turn, 6.0, 0.37, 0.58 * grown);
	// 两半的分界是弯的，像太极。
	float cut = p.x + 0.20 * sin(p.y * 4.2);
	float half_ = smoothstep(-0.015, 0.015, cut);
	vec3 juice = mix(sweet, salty, half_);
	vec3 petal = mix(juice, curd, clamp(0.02 + outer.z * 0.42 - outer.y * 0.6, 0.0, 1.0));
	petal = mix(petal, ink, smoothstep(0.55, 1.0, outer.y) * 0.75);
	vec3 heart = mix(curd, juice, clamp(0.18 + inner.z * 0.40 + inner.y * 0.5, 0.0, 1.0));
	heart = mix(heart, ink, smoothstep(0.6, 1.0, inner.y) * 0.6);
	vec3 color = mix(petal, heart, inner.x);
	// 中间一撮浇头。
	float bits = step(0.62, hair(r * 60.0 + floor(turn * 6.0) * 3.7)) * (1.0 - smoothstep(0.13, 0.17, r));
	color = mix(color, mix(vec3(0.62, 0.20, 0.13), vec3(0.37, 0.48, 0.24), half_), bits * 0.9);
	float bristle = hair(turn * 13.0) * 0.6 + hair(turn * 41.0 + 9.0) * 0.4;
	float keep = 1.0 - smoothstep(bristle - 0.12, bristle + 0.06, gone * 1.15 - 0.10 + gone * r * 0.3);
	ALBEDO = color;
	ALPHA = max(outer.x, inner.x) * keep * 0.95;
}
