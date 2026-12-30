shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 一小片水面。水镜花生：水里有一颗倒着的花生，越来越清楚；红圈从外面合拢，合拢就停住，再从里往外填满，填满就爆。
// 召唤小青团：nut 和 ring 都是 0，只剩水和涟漪。
uniform vec3 water : source_color = vec3(0.40, 0.62, 0.68);
uniform vec3 shine : source_color = vec3(0.86, 0.95, 0.95);
uniform vec3 shell : source_color = vec3(0.62, 0.36, 0.16);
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
// 涟漪走到哪了，由外面推进，画面停住时它也停住。
uniform float beat = 0.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
}

void fragment() {
	float r = length(at);
	float soft = max(fwidth(r), 0.01);
	// 屏幕的上方在地面上朝哪边，花生的倒影总是顺着它倒挂。
	vec2 up = normalize(INV_VIEW_MATRIX[1].xz + vec2(0.0001, 0.0));
	vec2 p = vec2(dot(at, vec2(-up.y, up.x)), dot(at, up)) / radius;
	float blur = 1.0 - ripe;
	p.x += 0.16 * blur * sin(p.y * 9.0 + beat * 7.0);
	float pool = 1.0 - smoothstep(radius * 0.93, radius, r + 0.05 * sin(atan(at.y, at.x) * 5.0 + beat * 2.0));
	float wave = pool * smoothstep(0.80, 1.0, sin(r * 13.0 - beat * 6.0)) * (0.35 + 0.65 * blur);
	// 两头鼓、中间细，大头在下。
	float big = length(p - vec2(0.0, -0.25)) - 0.31;
	float small = length(p - vec2(0.0, 0.29)) - 0.25;
	float h = clamp(0.5 + 0.5 * (small - big) / 0.18, 0.0, 1.0);
	float body = mix(small, big, h) - 0.18 * h * (1.0 - h);
	float edge = mix(0.30, 0.03, ripe);
	float seen = nut * (1.0 - smoothstep(-edge, edge, body)) * mix(0.15, 0.92, ripe);
	vec3 color = mix(water, shine, wave * 0.7);
	color = mix(color, shell * (0.85 + 0.25 * smoothstep(0.0, -0.25, body)), seen);
	float alpha = pool * mix(0.42, 0.62, ripe) + seen * 0.3 * pool;
	// 红圈合拢到伤人的边上。
	float closing = radius * mix(1.75, 1.0, ripe);
	float line = ring * (1.0 - smoothstep(0.05, 0.05 + soft + 0.03, abs(r - closing + 0.05))) * mix(0.55, 1.0, ripe);
	float filled = ring * step(0.999, ripe) * (1.0 - smoothstep(radius - soft, radius, r)) * (0.10 + 0.32 * step(r, radius * progress));
	color = mix(color, tint, clamp(max(line, filled), 0.0, 1.0));
	ALBEDO = color;
	ALPHA = strength * clamp(max(alpha, max(line, filled)), 0.0, 1.0);
}
