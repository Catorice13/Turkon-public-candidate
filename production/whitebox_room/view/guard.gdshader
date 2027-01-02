shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// 护罩。默认是锅盔护罩：天赋“杜”用同一套，把 glaze 开到 1，换成一片片青瓷。
// 锅盔：一片片弧形的锅盔拼成的圆球，贴着身子，下沿没进地里。平时完全看不见。
// 挨打只亮被打那一侧的几片，往里凹一下；碎的时候裂纹从挨打的那一点爬开，再朝另一边崩出去；攒满时从脚到头一圈圈拼上。
uniform vec3 pale : source_color = vec3(0.86, 0.71, 0.49);
uniform vec3 baked : source_color = vec3(0.56, 0.35, 0.18);
uniform vec3 ink : source_color = vec3(0.25, 0.145, 0.07);
uniform vec3 shine : source_color = vec3(1.0, 0.94, 0.78);
// 0 是烤饼，1 是上了釉的瓷片：没有芝麻和压纹，边上积釉，面上有细细的冰裂纹。
uniform float glaze = 0.0;
uniform vec3 half_size = vec3(0.95, 1.02, 0.95);
uniform float middle = 0.82;
// 攒满：整段走了几成；0 是没在演。
uniform float rise = 0.0;
// 刚挨的那一下还剩几成，从哪边来（本地 x、z）。
uniform float hit = 0.0;
uniform vec2 way = vec2(1.0, 0.0);
// 碎掉：整段走了几成。
uniform float crack = 0.0;
varying vec2 q;
varying vec3 tint_of; // 这一片的编号、亮几成、离挨打的地方多远
varying float back;
varying float high;
varying float seen;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

vec3 turned(vec3 p, vec3 axis, float angle) {
	return p * cos(angle) + cross(axis, p) * sin(angle) + axis * dot(axis, p) * (1.0 - cos(angle));
}

void vertex() {
	q = UV;
	float turn = UV2.x;
	float polar = UV2.y;
	float seed = COLOR.b;
	float row = COLOR.a;
	vec3 c = vec3(sin(polar) * cos(turn), cos(polar), sin(polar) * sin(turn));
	vec3 e1 = vec3(-sin(turn), 0.0, cos(turn));
	vec3 e2 = vec3(-cos(polar) * cos(turn), sin(polar), -cos(polar) * sin(turn));
	// 越靠近头顶圈越小，饼片跟着收成梯形，缝才齐。
	float narrow = polar > 0.1 ? clamp(sin(polar - UV.y * COLOR.g) / sin(polar), 0.5, 1.2) : 1.0;
	vec3 d = normalize(c + e1 * tan(UV.x * COLOR.r) * narrow + e2 * tan(UV.y * COLOR.g));
	float r = pow(pow(abs(UV.x), 4.0) + pow(abs(UV.y), 4.0), 0.25);
	vec3 n = normalize(d / half_size);
	vec3 core = c * half_size;
	vec3 at = d * half_size + n * 0.055 * (1.0 - pow(r, 5.0));

	vec3 from = normalize(vec3(way.x, 0.05, way.y));
	float far = acos(clamp(dot(c, from), -1.0, 1.0));
	// 挨打：离得近的几片亮，往里凹一下又弹回来。
	float near = smoothstep(1.10, 0.45, far) * smoothstep(0.0, 0.55, hit);
	at -= n * 0.17 * smoothstep(0.9, 0.15, far) * sin(min(hit, 1.0) * 3.14159) * (1.0 - 0.3 * r);
	// 攒满：从脚到头，一圈接一圈从外面合拢过来。
	float t = clamp((rise - row * 0.34 - seed * 0.07) / 0.20, 0.0, 1.0);
	float land = 1.0 - pow(1.0 - t, 3.0);
	float over = sin(t * 3.14159) * 0.10;
	if (rise > 0.0) {
		vec3 spun = turned(at - core, e1, (1.0 - land) * 1.3);
		at = core + spun * mix(0.72, 1.0, land) + c * (0.42 * (1.0 - land) - over * 0.3) - vec3(0.0, 0.22 * (1.0 - land), 0.0);
	}
	// 碎掉：先裂开，再从挨打的那边起一片片往另一边飞。
	float fly = max(crack - 0.16 - far * 0.05, 0.0) / 0.84;
	if (fly > 0.0) {
		vec3 speed = c * (0.9 + 0.5 * seed) * vec3(1.0, 0.6, 1.0) - vec3(from.x, 0.0, from.z) * (1.5 + 0.9 * seed) + vec3(0.0, 1.3 + seed, 0.0);
		vec3 axis = normalize(e1 + e2 * (seed - 0.5) * 2.0);
		at = core + turned(at - core, axis, fly * (4.0 + 5.0 * seed)) * (1.0 - 0.25 * fly) + speed * fly * 0.95 - vec3(0.0, 2.6 * fly * fly, 0.0);
		n = turned(n, axis, fly * (4.0 + 5.0 * seed));
	}
	VERTEX = at + vec3(0.0, middle, 0.0);
	NORMAL = n;
	high = VERTEX.y / (middle + half_size.y);
	tint_of = vec3(seed, near, far);
	back = smoothstep(0.15, -0.35, c.z);
	seen = max(max(near, rise > 0.0 ? t : 0.0), crack > 0.0 ? 1.0 - smoothstep(0.55, 1.0, crack) : 0.0);
}

void fragment() {
	if (seen < 0.004) {
		discard;
	}
	float r = pow(pow(abs(q.x), 4.0) + pow(abs(q.y), 4.0), 0.25);
	float round_r = length(q);
	float seed = tint_of.x;
	vec2 spot = q * 2.1 + seed * 31.0;
	float rough = noise(spot * 1.3) * 0.55 + noise(spot * 4.7) * 0.45;
	// 一圈圈压出来的纹：迎光的一侧亮，背光的一侧暗。
	float groove = cos(round_r * 23.0);
	float emboss = groove * dot(normalize(q + 0.0001), vec2(-0.55, 0.83)) * smoothstep(0.08, 0.2, round_r) * (1.0 - smoothstep(0.80, 0.90, r));
	vec3 n = normalize(NORMAL);
	float light = 0.72 + 0.30 * dot(n, normalize(vec3(-0.45, 0.75, 0.50)));
	vec3 crust = mix(pale, baked, smoothstep(0.52, 0.80, rough) * mix(0.75, 0.22, glaze));
	crust = mix(crust, baked, smoothstep(0.66, 0.95, r + (rough - 0.5) * 0.16) * 0.85);
	if (glaze > 0.0) {
		// 冰裂纹，再加迎光那一角的一点釉光。
		vec2 w = q * 2.3 + seed * 23.0 + (rough - 0.5) * 0.5;
		float line_a = abs(noise(w) - 0.5), line_b = abs(noise(w * 1.7 + 9.0) - 0.5);
		crust = mix(crust, baked * 0.72, glaze * 0.55 * max(1.0 - smoothstep(0.0, 0.022, line_a), 0.7 * (1.0 - smoothstep(0.0, 0.03, line_b))));
		crust = mix(crust, shine, glaze * 0.8 * (1.0 - smoothstep(0.10, 0.24, length((q - vec2(-0.42, 0.46)) * vec2(0.8, 1.7)))));
	}
	crust *= light + emboss * 0.15 * (1.0 - glaze);
	// 芝麻。
	vec2 grid = q * 3.6 + seed * 11.0;
	vec2 id = floor(grid);
	vec2 off = fract(grid) - 0.5 - (vec2(hash(id), hash(id + 3.0)) - 0.5) * 0.5;
	float lie = hash(id + 9.0) * 3.14;
	off = vec2(off.x * cos(lie) + off.y * sin(lie), -off.x * sin(lie) + off.y * cos(lie));
	float grain = length(off * vec2(1.0, 2.0));
	float has = step(0.45, hash(id + 5.0)) * (1.0 - smoothstep(0.80, 0.88, r)) * (1.0 - glaze);
	crust = mix(crust, ink, has * (1.0 - smoothstep(0.17, 0.24, grain)) * 0.45);
	crust = mix(crust, vec3(0.96, 0.89, 0.72), has * (1.0 - smoothstep(0.13, 0.18, grain)));
	// 边上一道墨线，粗细不匀。
	float line = smoothstep(0.90 + 0.05 * rough, 0.97, r);
	crust = mix(crust, ink, line * 0.8);
	// 裂纹：从挨打的那一点往外爬。
	float creep = smoothstep(0.0, 0.25, crack * 13.0 - tint_of.z);
	if (crack > 0.0) {
		vec2 v = q * 1.05 + seed * 17.0;
		vec2 cell = floor(v), part = fract(v);
		float best = 9.0, next = 9.0;
		for (int a = -1; a <= 1; a++) {
			for (int b = -1; b <= 1; b++) {
				vec2 k = vec2(float(a), float(b));
				float gap = length(k + vec2(hash(cell + k), hash(cell + k + 17.0)) * 0.8 + 0.1 - part);
				if (gap < best) { next = best; best = gap; } else if (gap < next) { next = gap; }
			}
		}
		crust = mix(crust, ink, (1.0 - smoothstep(0.015, 0.05, next - best)) * creep * mix(0.85, 0.35, smoothstep(0.25, 0.5, crack)));
	}
	// 拼好以后一道亮光从脚扫到头。
	float band = mix(-0.15, 1.25, smoothstep(0.50, 0.92, rise));
	float sweep = rise > 0.0 ? exp(-pow((high - band) / 0.11, 2.0)) : 0.0;
	crust = mix(crust, shine, clamp(sweep * 0.75 + tint_of.y * 0.22, 0.0, 1.0));
	float fresnel = 1.0 - abs(n.z);
	float solid = clamp(max(smoothstep(0.62, 0.95, r), smoothstep(0.35, 0.95, fresnel)) + has * (1.0 - smoothstep(0.13, 0.2, grain)) * 0.6 + sweep * 0.45, 0.0, 1.0);
	// 中间透着一层焦糖色的光，不是灰玻璃。
	crust = mix(crust, crust * vec3(1.16, 1.00, 0.72), (1.0 - glaze) * (1.0 - solid) * step(crack, 0.01));
	float cover = mix(0.46, 0.96, solid);
	cover = mix(cover, 0.90, tint_of.y);
	// 飞起来的碎饼是实的。
	cover = mix(cover, 0.97, smoothstep(0.12, 0.3, crack));
	float fade = rise > 0.0 ? 1.0 - smoothstep(0.80, 1.0, rise + (1.0 - high) * 0.06) : 1.0;
	ALBEDO = crust;
	ALPHA = cover * clamp(seen, 0.0, 1.0) * mix(1.0, 0.34, back * step(crack, 0.01)) * max(fade, tint_of.y);
}
