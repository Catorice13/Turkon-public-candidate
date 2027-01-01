// 拉丝不锈钢：转台的月牙片、钢片槽两侧的导轨、台身上的压条。
//   COLOR 是这一处的明暗（折痕深处黑、前沿一道亮），远处看得清折痕全靠它
//   UV 是 [横着拉丝方向走了多远, 顺着拉丝方向走了多远]（米）
//   UV2 是 [从里到外 -1..1, 离最近的接缝多远]
// 亮斑是顶灯映在拉丝面上的样子：横着拉丝方向拖长，位置跟着店里的灯，不跟着钢片走，所以带子一转就从一片片上滑过去。
uniform float long_side = 1.0;
uniform vec3 cool : source_color = vec3(0.80, 0.89, 1.0);
uniform vec3 warm : source_color = vec3(1.0, 0.90, 0.79);
varying vec3 world;
varying vec3 shade;
varying vec2 brush;
varying vec2 place;
varying vec3 along;
varying flat float seed;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise21(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shade = COLOR.rgb;
	brush = UV;
	place = UV2;
	along = mat3(MODEL_MATRIX) * TANGENT;
	seed = fract(float(INSTANCE_ID) * 0.61803 + 0.13);
}

// eye 是从眼睛看过去的方向，n 是世界里的法线。
float lamps(vec3 eye, vec3 n, vec3 dir) {
	vec3 r = reflect(eye, n);
	if (r.y < 0.08) return 0.0;
	vec2 hit = world.xz + r.xz / r.y * (4.6 - world.y);
	vec2 b = normalize(dir.xz + vec2(1e-5, 0.0));
	vec2 c = vec2(-b.y, b.x);
	const vec2 GAP = vec2(3.4, 2.6);
	vec2 cell = floor(hit / GAP);
	float sum = 0.0;
	for (int i = -1; i <= 1; i++) {
		for (int k = -1; k <= 1; k++) {
			vec2 d = hit - (cell + vec2(float(i), float(k)) + 0.5) * GAP;
			d.x -= clamp(d.x, -1.0, 1.0);
			float u = dot(d, b), v = dot(d, c);
			sum += exp(-u * u * 7.0 - v * v * 0.55);
		}
	}
	return mix(min(sum, 1.6), 0.55, smoothstep(0.4, 1.6, length(fwidth(hit))));
}

void steel_look(vec3 eye, vec3 n, float px, out vec3 tint, out float rough) {
	float fine = noise21(vec2(brush.x * 620.0, brush.y * 3.2 + seed * 40.0));
	float mid = noise21(vec2(brush.x * 95.0 + seed * 9.0, brush.y * 2.2 + seed * 17.0));
	float broad = noise21(vec2(brush.x * 23.0 + seed * 31.0, brush.y * 0.9));
	fine = mix(0.5, fine, 1.0 - smoothstep(0.0012, 0.004, px));
	mid = mix(0.5, mid, 1.0 - smoothstep(0.006, 0.016, px));
	float silk = ((fine - 0.5) * 0.26 + (mid - 0.5) * 0.11 + (broad - 0.5) * 0.07) * (1.0 - smoothstep(0.60, 0.80, shade.r));
	float lit = lamps(eye, normalize(n + along * silk * 0.05), along);
	// 朝吧台的一侧映着暖灯，朝场地的一侧映着冷光，中间慢慢过渡，各处深浅不同。
	float side = smoothstep(-0.9, 1.0, place.x * long_side + 1.3 * (noise21(world.xz * 0.23) - 0.5));
	vec3 hue = mix(cool, warm, side);
	tint = shade * (1.0 + silk) * mix(vec3(0.93, 0.96, 1.0), hue, 0.40);
	tint *= 0.72 + 0.66 * lit;
	// 用过的痕迹：每片深浅差一点，几处擦过的水印，几根短划痕。
	tint *= 0.95 + 0.10 * seed;
	float smear = smoothstep(0.58, 0.80, noise21(brush * vec2(7.0, 3.1) + seed * 53.0));
	tint *= 1.0 - 0.10 * smear;
	vec2 cell = floor(brush * vec2(26.0, 5.0) + seed * 71.0);
	vec2 q = fract(brush * vec2(26.0, 5.0) + seed * 71.0) - 0.5;
	float h = hash21(cell + 3.0);
	float cut = step(0.90, h) * smoothstep(0.05, 0.0, abs(q.x + q.y * (h - 0.95) * 9.0)) * smoothstep(0.42, 0.2, abs(q.y));
	tint *= 1.0 + 0.28 * cut * (1.0 - smoothstep(0.004, 0.012, px));
	// 导轨和压条一节一节的接缝。
	float gap = max(0.0022, px * 0.55);
	tint *= mix(1.0, 0.16, smoothstep(gap * 1.6, gap * 0.6, place.y) * min(1.0, 0.0030 / gap));
	tint = clamp(tint, vec3(0.0), vec3(1.0));
	rough = clamp(0.25 + 0.16 * silk + 0.12 * smear, 0.12, 0.6);
}
