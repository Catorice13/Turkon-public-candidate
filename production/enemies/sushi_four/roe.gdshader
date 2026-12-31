shader_type spatial;
// 鱼籽：不透明的球面，里面全是算出来的。视线进皮折一下，看它有没有碰到深色的芯；
// 光穿过去，在背着光的那一侧聚成一片亮。这样几十颗堆在一起也不会有前后画错的问题。
// UV2.x 每颗不同的随机数，UV2.y 半径。
#include "common.gdshaderinc"
uniform vec3 body : source_color = vec3(1.0, 0.31, 0.045);
uniform vec3 deep : source_color = vec3(0.88, 0.14, 0.012);
uniform vec3 core : source_color = vec3(0.52, 0.04, 0.01);
uniform vec3 glow : source_color = vec3(1.0, 0.44, 0.09);
uniform float core_size = 0.27;
// 芯偏离正中多少、颜色有多重。
uniform float drift = 0.85;
uniform float core_ink = 0.55;
uniform float gloss = 0.05;
uniform float shine = 0.6;
uniform float inner = 1.0;
// 芯自己发光，小鱼籽和大鱼籽用。
uniform float ember = 0.0;
// 整堆轻轻晃：方向和幅度，单位米；越靠上晃得越多。
instance uniform vec3 sway = vec3(0.0);
// 大鱼籽：芯往哪边凑（世界方向，几成半径），烧得多亮。
instance uniform vec3 peer = vec3(0.0);
instance uniform float urge : hint_range(0.0, 1.0) = 0.0;
varying float seed;

void vertex() {
	seed = UV2.x;
	VERTEX += sway * (0.6 + 0.8 * fract(seed * 7.3));
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 way = refract(-VIEW, n, 0.76);
	float through = -2.0 * dot(way, n);
	vec3 leave = n + way * through;
	vec3 to = normalize((VIEW_MATRIX * vec4(sun, 0.0)).xyz);
	float focus = pow(clamp(dot(leave, -to) * 0.5 + 0.5, 0.0, 1.0), 5.0);
	vec3 heart = (VIEW_MATRIX * MODEL_MATRIX * vec4((vec3(fract(seed * 5.1), fract(seed * 9.7), fract(seed * 3.3)) - vec3(0.5, 0.85, 0.5)) * drift, 0.0)).xyz;
	heart = heart / max(length(MODEL_MATRIX[0].xyz), 0.001);
	heart += (VIEW_MATRIX * vec4(peer, 0.0)).xyz;
	vec3 gap = n - heart;
	gap += way * max(-dot(gap, way), 0.0);
	float hit = 1.0 - smoothstep(core_size * 0.45, core_size * 1.25, length(gap));
	float rim = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 juice = mix(body, deep, smoothstep(0.35, 0.95, rim));
	juice = mix(juice, core, hit * core_ink * (1.0 - 0.6 * urge));
	juice = mix(juice, glow, focus * (1.0 - 0.6 * hit) * 0.85);
	float burnt = rage * smoothstep(0.2, 0.9, fract(seed * 11.7)) * 0.45;
	ALBEDO = mix(juice, vec3(0.05, 0.01, 0.0), burnt * 1.6) * 0.62;
	EMISSION = juice * inner * (0.22 + 0.75 * focus) * (1.0 - burnt) + glow * ember * hit + vec3(1.0, 0.62, 0.16) * urge * hit * hit * 2.4;
	// 朝主光那一侧的一点亮斑，每颗都有，看着才湿。
	float wet = pow(clamp(dot(reflect(-VIEW, n), to), 0.0, 1.0), 70.0);
	EMISSION += vec3(1.0, 0.93, 0.84) * wet * shine * 1.5;
	EMISSION += vec3(1.0, 0.16, 0.01) * rage * 0.42 * (0.75 + 0.25 * sin(TIME * 7.0 + seed * 20.0)) + vec3(1.0, 0.9, 0.75) * flash * 0.6;
	ROUGHNESS = gloss;
	SPECULAR = shine;
}
