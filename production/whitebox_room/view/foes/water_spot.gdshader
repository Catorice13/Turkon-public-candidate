shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// 一小片水面，映着天光。水镜花生：水里有一颗倒着的花生，水面越来越静，它也越来越清楚；
// 红圈从外面合拢，合拢就停住，再从里往外填满，填满就爆。
// 召唤小青团：nut 和 ring 都是 0，只剩水和涟漪。
uniform vec3 water : source_color = vec3(0.24, 0.46, 0.51);
uniform vec3 shine : source_color = vec3(0.88, 0.96, 0.96);
uniform vec3 husk : source_color = vec3(0.86, 0.62, 0.34);
uniform vec3 crease : source_color = vec3(0.42, 0.23, 0.09);
uniform vec3 tint : source_color = vec3(0.86, 0.20, 0.12);
// 伤人的范围，单位米；half_size 是面片半边长。
uniform float radius = 0.95;
uniform float half_size = 2.0;
// 倒影有多清楚，0 到 1。
uniform float ripe = 0.0;
// 停住以后，离爆开还有多近，0 到 1。
uniform float progress = 0.0;
uniform float nut = 1.0;
uniform float ring = 1.0;
uniform float strength = 1.0;
// 1 是在旱地上画出这片水和水里的花生；脚下本来就是镜面水的房间写 0，只留红圈，花生由真倒影来画。
uniform float patch = 1.0;
// 涟漪走到哪了，由外面推进，画面停住时它也停住。
uniform float beat = 0.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
}

// 两头鼓、中间细，大头在下。里面是负数。
float outline(vec2 p) {
	float big = length(p - vec2(0.0, -0.25)) - 0.31;
	float small = length(p - vec2(0.0, 0.29)) - 0.25;
	float h = clamp(0.5 + 0.5 * (small - big) / 0.18, 0.0, 1.0);
	return mix(small, big, h) - 0.18 * h * (1.0 - h);
}

void fragment() {
	float r = length(at);
	float soft = max(fwidth(r), 0.01);
	// 屏幕的上方在地面上朝哪边，花生的倒影总是顺着它倒挂。
	vec2 up = normalize(INV_VIEW_MATRIX[1].xz + vec2(0.0001, 0.0));
	vec2 aside = vec2(-up.y, up.x);
	vec2 p = vec2(dot(at, aside), dot(at, up)) / radius;
	float blur = 1.0 - ripe;
	// 水面的起伏：没停稳时一圈圈荡，静下来只剩一点点。
	float phase = r * 13.0 - beat * 6.0;
	float slope = cos(phase) * mix(0.05, 0.42, blur) + 0.05 * sin(at.x * 9.0 + beat * 3.0);
	float pool = patch * (1.0 - smoothstep(radius * 0.93, radius, r + 0.05 * sin(atan(at.y, at.x) * 5.0 + beat * 2.0)));
	// 倒影跟着水面歪，越静越正。
	p += vec2(sin(p.y * 9.0 + beat * 7.0) * 0.13 + sin(p.y * 21.0 - beat * 9.0) * 0.05, 0.10 * sin(phase)) * blur;
	float body = outline(p);
	float edge = mix(0.34, 0.025, ripe * ripe);
	float seen = patch * nut * (1.0 - smoothstep(-edge, edge, body)) * mix(0.12, 0.95, ripe);
	// 按轮廓往里有多深，算出它鼓起来的样子，再从水里往上打光。
	vec2 lean = vec2(outline(p + vec2(0.02, 0.0)) - body, outline(p + vec2(0.0, 0.02)) - body) / 0.02;
	float round_up = sqrt(clamp(-body / 0.29, 0.0, 1.0));
	vec3 way = normalize(vec3(lean * (1.0 - round_up), round_up + 0.05));
	float lit = 0.35 + 0.75 * clamp(dot(way, normalize(vec3(-0.45, -0.40, 0.80))), 0.0, 1.0);
	float ribs = smoothstep(0.35, 1.0, sin(asin(clamp(p.x / 0.33, -1.0, 1.0)) * 8.0 + 0.4 * sin(p.y * 6.0))) * 0.55
		+ smoothstep(0.75, 1.0, sin(p.y * 24.0)) * 0.25;
	vec3 shell = mix(husk, crease, ribs * ripe) * lit;
	vec3 color = mix(water, shell, seen);
	float alpha = pool * mix(0.55, 0.80, ripe) + seen * 0.15 * pool;
	// 红圈合拢到伤人的边上。
	float closing = radius * mix(1.75, 1.0, ripe);
	float line = ring * (1.0 - smoothstep(0.05, 0.05 + soft + 0.03, abs(r - closing + 0.05))) * mix(0.55, 1.0, ripe);
	float filled = ring * step(0.999, ripe) * (1.0 - smoothstep(radius - soft, radius, r)) * (0.10 + 0.32 * step(r, radius * progress));
	float red = clamp(max(line, filled), 0.0, 1.0);
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(-at.x / max(r, 0.01) * slope, 1.0, -at.y / max(r, 0.01) * slope));
	// 浪尖上的一道道亮线。
	float crest = pool * smoothstep(0.80, 1.0, sin(phase)) * (0.25 + 0.75 * blur) * (1.0 - seen);
	ALBEDO = color * (1.0 - red);
	EMISSION = tint * red + shine * crest * 0.35 * (1.0 - red) + shell * seen * 0.25 * (1.0 - red);
	METALLIC = 0.30 * (1.0 - seen) * (1.0 - red);
	ROUGHNESS = mix(0.05, 1.0, red);
	SPECULAR = 0.9 * (1.0 - red);
	ALPHA = strength * clamp(max(alpha, red), 0.0, 1.0);
}
