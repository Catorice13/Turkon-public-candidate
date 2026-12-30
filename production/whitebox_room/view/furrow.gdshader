shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 贴着地面弹过去时犁开的一道水痕：两边各翻起一道水，外沿正好是伤人的宽度；中间是顺着去路的墨和青绿的枯笔。
// 每一处从身子经过那一步开始算：先翻起来、最亮，再落下去、从头往后干。
uniform vec3 rice : source_color = vec3(0.935, 0.945, 0.880);
uniform vec3 jade : source_color = vec3(0.250, 0.430, 0.330);
uniform vec3 ink : source_color = vec3(0.080, 0.170, 0.160);
// 起点和终点，单位米，按节点的位置算；身子现在离起点多远；起点和终点各自的半宽。
uniform vec2 from = vec2(0.0);
uniform vec2 to = vec2(4.0, 0.0);
uniform float head = 0.0;
uniform vec2 half_widths = vec2(0.7, 0.95);
// 弹出去以后过了几步，一路要几步，干透要几步。
uniform float ticks = 0.0;
uniform float flight = 9.0;
uniform float dry_ticks = 24.0;
// 弹射有多猛，和规则里的 SNAP 相同。
uniform float snap = 1.35;
uniform float tall = 0.36;
uniform float strength = 1.0;

varying vec2 lane;
varying float since;
varying float wide;

float hair(float x) {
	float i = floor(x);
	return mix(fract(sin(i * 91.7 + 3.1) * 4375.85), fract(sin((i + 1.0) * 91.7 + 3.1) * 4375.85), smoothstep(0.0, 1.0, x - i));
}

float grain(vec2 p) {
	vec2 c = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec4 h = fract(sin(vec4(dot(c, vec2(127.1, 311.7)), dot(c + vec2(1, 0), vec2(127.1, 311.7)), dot(c + vec2(0, 1), vec2(127.1, 311.7)), dot(c + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

// UV.x 从起点到身子现在的位置，UV.y 从一边到另一边。
void vertex() {
	float long = max(distance(from, to), 0.001);
	vec2 way = (to - from) / long;
	float s = UV.x * head;
	float v = UV.y * 2.0 - 1.0;
	wide = mix(half_widths.x, half_widths.y, s / long);
	since = max(ticks - flight * (1.0 - pow(max(1.0 - s / long, 0.0), 1.0 / snap)), 0.0);
	float up = smoothstep(0.0, 2.5, since) * (1.0 - smoothstep(3.0, 15.0, since));
	float off = (abs(v) - 0.84) / 0.13;
	float ridge = exp(-off * off);
	float lump = 0.72 + 0.28 * sin(s * 5.3 + sign(v) * 1.7) + 0.15 * sin(s * 12.0);
	vec2 at = from + way * s + vec2(-way.y, way.x) * v * wide;
	lane = vec2(s, v);
	VERTEX = vec3(at.x, tall * up * ridge * lump, at.y);
}

void fragment() {
	float s = lane.x;
	float v = lane.y;
	float a = abs(v);
	float old = clamp(since / dry_ticks, 0.0, 1.0);
	float bristle = hair(v * wide * 9.0 + 40.0) * 0.55 + hair(v * wide * 23.0 + 90.0) * 0.45;
	// 沿着去路断断续续，越干断得越多。
	float gaps = grain(vec2(s * 1.6, v * wide * 13.0 + 20.0));
	float left = 1.0 - smoothstep(-0.12, 0.10, old * 1.25 - mix(bristle, gaps, 0.5));
	// 中间的墨。
	float trough = (1.0 - smoothstep(0.58, 0.82, a)) * left;
	float tone = grain(vec2(s * 0.7, v * wide * 3.0));
	vec3 color = mix(ink, jade, smoothstep(0.30, 0.75, tone) * 0.8);
	float streak = smoothstep(0.72, 0.84, hair(v * wide * 15.0 + 11.0)) * (1.0 - smoothstep(0.60, 0.75, a)) * left * (1.0 - smoothstep(0.3, 0.8, old));
	// 翻起来的水，外沿干脆、里沿毛。
	float foam = smoothstep(0.66 + 0.10 * gaps, 0.84, a) * (1.0 - smoothstep(0.975, 1.0, a)) * (1.0 - smoothstep(0.15, 0.85, old + 0.35 * (0.5 - gaps)));
	float under = smoothstep(0.60, 0.72, a) * (1.0 - smoothstep(0.76, 0.86, a)) * (1.0 - old);
	float white = max(foam, streak * 0.8);
	ALBEDO = mix(mix(color, ink, under * 0.6), rice, white);
	// 起笔的一头收圆，不是一刀切齐。
	float start = smoothstep(0.0, 0.35, s + 0.35 * wide * (sqrt(max(1.0 - v * v, 0.0)) - 0.6));
	ALPHA = strength * start * (1.0 - smoothstep(0.75, 1.0, old)) * max(foam * 0.94, max(trough * mix(0.80, 0.56, tone), max(streak * 0.75, under * 0.5)));
}
