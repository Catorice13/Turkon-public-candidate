shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// 摊在地上的一滩稠汁：中间平、外面一圈厚厚的圆边，表面反光，里头夹着果肉和小气泡。快没的时候从边缘往里收。
// 绿色的果昔外沿就是会拖慢出手的边；橙色、酱色的只是溅出来的样子，马上收掉。
uniform vec3 body : source_color = vec3(0.60, 0.80, 0.16);
uniform vec3 edge : source_color = vec3(0.20, 0.40, 0.05);
uniform vec3 fleck : source_color = vec3(0.88, 0.95, 0.52);
uniform float radius = 1.6;
uniform float half_size = 1.8;
// 溅开到几成，还剩几成没干。
uniform float grown = 1.0;
uniform float left = 1.0;
uniform float clock = 0.0;
uniform float seed = 0.0;
// 边有多厚，单位米。
uniform float rim = 0.20;

varying vec2 at;

// 负数不能用 pow(x, 2.0)，会整片消失。
float sq(float x) { return x * x; }
float hash21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise21(vec2 p) {
	vec2 i = floor(p), f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

// 离外沿多远，往里是正的。
float inside(vec2 p) {
	float turn = atan(p.y, p.x);
	float wobble = 0.965 + 0.040 * sin(turn * 5.0 + seed) + 0.026 * sin(turn * 9.0 - seed * 2.0);
	float dry = mix(0.30, 1.0, smoothstep(0.0, 1.0, left));
	return radius * grown * wobble * dry - length(p) - (1.0 - left) * 0.22 * noise21(p * 5.0 + seed);
}

float height(vec2 p) {
	float d = inside(p);
	float wall = sqrt(clamp(d / rim, 0.0, 1.0));
	// 圆边比中间高一截；刚溅开时还在一圈圈晃。
	float slosh = 0.020 * sin(length(p) * 13.0 - clock * 9.0) * (1.0 - smoothstep(0.7, 1.0, grown));
	return 0.085 * wall * (1.0 + 0.55 * exp(-sq((d - rim * 0.75) / (rim * 0.6)))) + 0.018 * noise21(p * 3.2 + seed) + 0.010 * noise21(p * 8.0 - seed) + slosh;
}

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
}

void fragment() {
	float d = inside(at);
	float soft = max(fwidth(d), 0.006);
	float cover = smoothstep(-soft, soft, d);
	const float e = 0.018;
	vec2 slope = vec2(height(at + vec2(e, 0)) - height(at - vec2(e, 0)), height(at + vec2(0, e)) - height(at - vec2(0, e))) / (2.0 * e);
	vec3 up = normalize(vec3(-slope.x * 1.5, 1.0, -slope.y * 1.5));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	float brim = 1.0 - smoothstep(rim * 0.35, rim * 1.5, d);
	float line = 1.0 - smoothstep(0.015, 0.055, d);
	// 果肉碎粒，和慢慢冒的泡。
	float pulp = smoothstep(0.76, 0.86, noise21(at * 11.0 + seed * 3.0)) * (1.0 - line);
	vec2 cell = floor(at * 2.6 + seed);
	vec2 part = fract(at * 2.6 + seed) - 0.5;
	float pick = hash21(cell);
	float pop = fract(clock * 0.45 + pick * 7.0);
	float bubble = step(0.62, pick) * smoothstep(0.045, 0.015, abs(length(part) - 0.24 * pop)) * (1.0 - pop);
	vec3 color = mix(body, body * 1.18, brim) * (0.86 + 0.24 * noise21(at * 2.1 - seed));
	color = mix(color, fleck, pulp * 0.65 + bubble * 0.6);
	color = mix(color, edge, line * 0.85);
	ALBEDO = color;
	// 透光：厚边上被灯照得发亮的一圈。
	EMISSION = body * (0.05 + 0.16 * brim * (1.0 - line));
	ROUGHNESS = 0.13;
	SPECULAR = 0.8;
	ALPHA = cover * 0.96 * smoothstep(0.0, 0.12, left);
}
