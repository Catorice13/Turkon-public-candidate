shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// 天赋“春”：护盾被打空的那一下，整个罩子变成一层花瓣，从挨打的那边掀开，被风带着往另一边散，慢慢飘落。
// 每片自带：UV 是瓣里的位置（横 -1 到 1，竖 0 到 1），UV2 是起初贴在罩子的哪里（绕一圈、离头顶），
// COLOR 是两个每片不同的数、是不是嫩叶、画的先后。
uniform vec3 root : source_color = vec3(0.98, 0.94, 0.90);
uniform vec3 tip : source_color = vec3(0.83, 0.52, 0.58);
uniform vec3 ink : source_color = vec3(0.46, 0.23, 0.28);
uniform vec3 leaf : source_color = vec3(0.62, 0.70, 0.42);
uniform vec3 half_size = vec3(0.95, 1.02, 0.95);
uniform float middle = 0.82;
// 过了几秒，一共几秒。
uniform float age = 0.0;
uniform float life = 1.3;
// 从哪边打过来的，本地 x、z。
uniform vec2 way = vec2(1.0, 0.0);
varying vec2 q;
varying vec3 who;
varying float lit;

vec3 turned(vec3 p, vec3 axis, float angle) {
	return p * cos(angle) + cross(axis, p) * sin(angle) + axis * dot(axis, p) * (1.0 - cos(angle));
}

void vertex() {
	q = UV;
	who = COLOR.rgb;
	float a = COLOR.r;
	float b = COLOR.g;
	float polar = UV2.y;
	vec3 c = vec3(sin(polar) * cos(UV2.x), cos(polar), sin(polar) * sin(UV2.x));
	vec3 e1 = vec3(-sin(UV2.x), 0.0, cos(UV2.x));
	vec3 e2 = cross(e1, c);
	vec3 from = normalize(vec3(way.x, 0.05, way.y));
	float far = acos(clamp(dot(c, from), -1.0, 1.0));
	// 离挨打的地方近的先掀开。
	float t = max(age - 0.05 - far * 0.045 - b * 0.03, 0.0);
	float off = 1.0 - exp(-7.0 * t);
	float long = mix(0.44, 0.27 + 0.10 * b, off) * mix(1.0, 0.72, step(0.5, COLOR.b));
	float wide = long * mix(0.40, 0.24, step(0.5, COLOR.b));
	// 瓣身：根部窄，中间鼓，尖上有个小缺口；两边往里拢。
	float body = pow(sin(3.14159 * pow(clamp(UV.y, 0.0, 1.0), 0.72)), 0.62);
	vec3 p = e1 * UV.x * wide * body + e2 * (UV.y - 0.5) * long + c * (0.10 * long * (UV.x * UV.x * body * 1.6 + pow(UV.y - 0.35, 2.0) * 2.2));
	vec3 n = normalize(c - e1 * UV.x * 0.45);
	vec3 axis = normalize(e1 * (a - 0.5) * 2.0 + e2 * (b - 0.5) + c * 0.35 + vec3(0.0, 0.2, 0.0));
	float angle = (a * 4.2 + 2.0) * off + (1.6 + 2.2 * b) * t;
	p = turned(p, axis, angle);
	n = turned(n, axis, angle);
	// 先被冲出去，很快慢下来，剩下的路是飘的。
	vec3 speed = c * vec3(1.0, 0.75, 1.0) * (3.4 + 2.4 * a) - vec3(from.x, 0.0, from.z) * (2.6 + 2.0 * b) + vec3(0.0, 1.5 + 1.1 * b, 0.0);
	vec3 at = c * half_size + vec3(0.0, middle, 0.0) + speed * (1.0 - exp(-3.6 * t)) / 3.6;
	at += (e1 * sin(t * 4.0 + a * 6.28) + vec3(-from.x, 0.0, -from.z) * 0.8) * 0.20 * t;
	at.y -= 0.85 * t * t + 0.10 * sin(t * 5.0 + b * 6.28) * off;
	at.y = max(at.y, 0.05 + 0.04 * a);
	float grow = smoothstep(0.0, 0.05, age) * (1.0 - smoothstep(life * (0.62 + 0.18 * a), life, age));
	VERTEX = at + p * grow;
	NORMAL = n;
	lit = 0.86 + 0.16 * dot(n, normalize(vec3(-0.45, 0.75, 0.5)));
}

void fragment() {
	// 尖上的小缺口。
	if (who.z < 0.5 && q.y > 0.97 - 0.10 * (1.0 - smoothstep(0.0, 0.42, abs(q.x)))) {
		discard;
	}
	float deep = smoothstep(0.05, 0.95, q.y + 0.22 * (who.x - 0.5));
	vec3 paint = mix(root, mix(tip, root, 0.45 * who.y), deep);
	paint = mix(paint, mix(leaf, leaf * 0.72, deep), step(0.5, who.z));
	// 几道从根上散开的筋，和一圈粗细不匀的边。
	float vein = smoothstep(0.80, 1.0, cos(q.x * (who.z > 0.5 ? 3.0 : 9.5))) * smoothstep(0.02, 0.2, q.y) * (1.0 - smoothstep(0.45, 0.9, q.y));
	paint = mix(paint, mix(ink, leaf * 0.5, step(0.5, who.z)), vein * 0.16);
	float rim = smoothstep(0.80 - 0.08 * who.x, 0.99, abs(q.x));
	paint = mix(paint, mix(ink, leaf * 0.45, step(0.5, who.z)), rim * 0.50);
	ALBEDO = paint * lit;
	ALPHA = 0.95;
}
