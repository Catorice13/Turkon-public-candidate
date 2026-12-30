shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 重重落地压出来的一团淡墨：从身子底下往外挤，冲得快、停得慢，然后从中间往外干，边上剩几道飞白。
// 刚落地那几步最外面有一道米白的边，正好是伤人的范围；墨再怎么散也不越过它。
uniform vec3 rice : source_color = vec3(0.935, 0.945, 0.880);
uniform vec3 jade : source_color = vec3(0.250, 0.430, 0.330);
uniform vec3 ink : source_color = vec3(0.080, 0.170, 0.160);
uniform float radius = 1.35;
// 面片半边长，单位米。
uniform float half_size = 1.45;
// 散到几成，0 到 1；已经过了几步。
uniform float age = 0.0;
uniform float ticks = 0.0;
uniform float seed = 0.0;
uniform float strength = 1.0;
// 从正 X 方向起每隔一份角度量一次到墙有多远，墙后面的一段不画。
uniform float open[96];

varying vec2 at;

float hash(float n) { return fract(sin(n * 91.7 + seed * 13.1) * 4375.85); }

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(0.0, 1.0, fract(p));
	vec4 h = fract(sin(vec4(dot(cell, vec2(127.1, 311.7)), dot(cell + vec2(1, 0), vec2(127.1, 311.7)), dot(cell + vec2(0, 1), vec2(127.1, 311.7)), dot(cell + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, part.x), mix(h.z, h.w, part.x), part.y);
}

// 绕一圈 count 根笔毛，接得上头。
float hair(float turn, float count) {
	float x = turn * count;
	float i = floor(x);
	return mix(hash(mod(i, count)), hash(mod(i + 1.0, count)), smoothstep(0.0, 1.0, x - i));
}

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
}

void fragment() {
	float far = length(at);
	float turn = fract(atan(at.y, at.x) / TAU + 1.0);
	float slot = turn * 96.0;
	int low = int(slot) % 96;
	float limit = min(radius, mix(open[low], open[(low + 1) % 96], fract(slot)));
	float r = far / radius;
	vec2 way = at / max(far, 0.001);
	// 冲得快、停得慢。
	float gone = 1.0 - pow(1.0 - age, 3.5);
	float lump = grain(way * 2.6 + seed * 7.0) * 0.6 + grain(way * 6.0 - seed * 3.0) * 0.4;
	float edge = mix(0.60, 0.95, gone) * mix(0.84, 1.0, lump);
	// 中间先干。
	float hole = mix(-0.2, 0.88, smoothstep(0.12, 1.0, age)) + 0.22 * (grain(at * 3.4 + seed * 11.0) - 0.5);
	float wet = (1.0 - smoothstep(edge - 0.05, edge, r)) * smoothstep(hole, hole + 0.30, r);
	// 顺着往外冲的方向一根根的飞白，越干越多。
	float bristle = hair(turn, 46.0) * 0.55 + hair(turn, 113.0) * 0.45;
	float dry = smoothstep(0.10, 0.75, age) * smoothstep(0.30, 0.95, r);
	float brush = 1.0 - smoothstep(0.62 - 0.45 * dry, 0.78 - 0.40 * dry, bristle);
	// 笔触边上积一道深的，里头夹着青绿。
	float off = (r - edge + 0.045) / 0.030;
	float pool = exp(-off * off) * step(r, edge);
	float tone = grain(at * 1.9 + seed * 5.0);
	vec3 color = mix(ink, jade, smoothstep(0.35, 0.75, tone) * 0.75);
	float wash = wet * mix(1.0, brush, 0.85) * mix(0.84, 0.60, tone) + pool * brush * 0.45 * (1.0 - age);
	// 甩出来的几笔米白，跟着墨一起往外跑。
	float dash = smoothstep(0.70, 0.80, hair(turn + 0.013, 37.0)) * smoothstep(edge - 0.34, edge - 0.16, r) * (1.0 - smoothstep(edge - 0.02, edge + 0.015, r)) * (1.0 - smoothstep(0.35, 0.80, age));
	// 伤人的边：出手那几步最亮，之后从一根根笔毛处断开。
	float rim = (1.0 - smoothstep(0.045, 0.075, radius - 0.01 - far)) * (1.0 - smoothstep(radius - 0.02, radius, far));
	rim *= (1.0 - smoothstep(4.0, 13.0, ticks)) * step(smoothstep(3.0, 12.0, ticks) * 0.9, hair(turn, 61.0) + 0.05);
	float white = max(dash * 0.85, rim);
	ALBEDO = mix(color, rice, white);
	float fade = 1.0 - smoothstep(0.55, 1.0, age);
	ALPHA = strength * step(far, limit) * max(wash * fade, max(dash * 0.80, rim * 0.95));
}
