shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 撒芝麻时顺着泼出去的方向扫过的一笔飞白。笔头跟芝麻跑得一样快，尾巴很快赶上来，所以只在芝麻经过的地方亮一下。
// 空着的那一格什么都不画，和预警的扇面用同一套算法，两边对得上。
uniform vec3 rice : source_color = vec3(0.945, 0.950, 0.890);
uniform vec3 jade : source_color = vec3(0.250, 0.430, 0.330);
uniform vec3 ink : source_color = vec3(0.080, 0.170, 0.160);
uniform float start = 0.8;
// 芝麻现在离中心多远，飞到头有多远。
uniform float front = 0.8;
uniform float radius = 12.0;
uniform float half_size = 7.0;
uniform float heading = 0.0;
uniform float cell = 0.45;
uniform float cells = 5.0;
uniform float gap = 1.0;
uniform float per_cell = 4.0;
uniform float age = 0.0;
uniform float strength = 1.0;
uniform float seed = 0.0;
uniform float open[96];

varying vec2 at;

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
}

float covered(float which) {
	return step(-0.5, which) * step(which, cells - 0.5) * step(0.5, abs(which - gap));
}

float hair(float x) {
	float i = floor(x);
	return mix(fract(sin(i * 91.7 + seed * 7.0) * 4375.85), fract(sin((i + 1.0) * 91.7 + seed * 7.0) * 4375.85), smoothstep(0.0, 1.0, x - i));
}

float grain(vec2 p) {
	vec2 c = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec4 h = fract(sin(vec4(dot(c, vec2(127.1, 311.7)), dot(c + vec2(1, 0), vec2(127.1, 311.7)), dot(c + vec2(0, 1), vec2(127.1, 311.7)), dot(c + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void fragment() {
	float r = length(at);
	float angle = atan(at.y, at.x);
	float slot = fract(angle / TAU + 1.0) * 96.0;
	int low = int(slot) % 96;
	float limit = min(radius, mix(open[low], open[(low + 1) % 96], fract(slot)));
	float place = (mod(heading - angle + PI, TAU) - PI) / cell + cells * 0.5;
	float which = floor(place);
	// 挨着空地的边干脆，扇形最外两边毛一点。
	float inside = covered(which) * step(start, r) * step(r, limit);
	float fine = hair(place * 17.0 + 60.0) * 0.5 + hair(place * 41.0 + 130.0) * 0.5;
	float broad = hair(place * 6.0 + 9.0);
	// 每根笔毛快慢不一样，笔头是毛的。
	float tip = front - 0.75 * fine * mix(0.5, 1.0, broad);
	float tail = mix(start - 0.6, tip - 0.25, smoothstep(0.28, 1.0, age)) + 1.1 * (broad - 0.5) * smoothstep(0.1, 0.6, age);
	float along = clamp((r - tail) / max(tip - tail, 0.05), 0.0, 1.0);
	float body = step(r, tip) * smoothstep(0.0, 0.30, along);
	// 每一颗芝麻走的那条线上最浓。
	float ray = 0.5 + 0.5 * cos((fract(place) * per_cell - 0.5) * TAU);
	float ends = smoothstep(0.0, 0.10, place) * (1.0 - smoothstep(cells - 0.10, cells, place));
	float dry = smoothstep(0.50 + 0.36 * age - 0.24 * ray - 0.14 * along, 0.60 + 0.36 * age - 0.24 * ray - 0.14 * along, fine);
	// 笔毛沿途断断续续，越到后面断得越多。
	float broken = grain(vec2(place * 34.0 + 70.0, r * 1.7 + seed));
	dry *= smoothstep(0.30 + 0.30 * age, 0.55 + 0.30 * age, broken + 0.18 * along);
	float white = body * dry * ends * mix(0.62, 1.0, along);
	// 白的底下垫一层淡墨，浅色地面上才看得见。
	float patch = smoothstep(0.25, 0.60, grain(vec2(place * 11.0, r * 0.9 + 3.0 * seed)));
	float wash = step(r, tip - 0.05) * (0.56 + 0.44 * patch) * smoothstep(0.0, 0.55, along) * ends * mix(0.55, 1.0, broad);
	float pool = smoothstep(0.80, 0.97, along) * step(r, tip) * ends * (1.0 - age);
	float fade = 1.0 - smoothstep(0.32, 0.92, age);
	vec3 color = mix(jade, ink, clamp(0.50 + 0.4 * broad + 0.3 * pool, 0.0, 1.0));
	ALBEDO = mix(color, rice, white);
	ALPHA = strength * inside * fade * max(white * 0.94, max(wash * 0.92, pool * 0.70));
}
