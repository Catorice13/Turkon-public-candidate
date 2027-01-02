shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled;
// 锅盔护罩：烙饼一样的钟形罩子扣在人身上。只有边上浓，正对镜头的中间几乎透明，不挡人。
uniform vec3 pale : source_color = vec3(0.84, 0.62, 0.35);
uniform vec3 baked : source_color = vec3(0.47, 0.25, 0.09);
uniform vec3 ink : source_color = vec3(0.27, 0.15, 0.07);
uniform float radius = 0.72;
uniform float tall = 2.0;
uniform float strength = 0.0;
// 从地上升到几成高。
uniform float rise = 1.0;
// 刚挨的那一下有多亮，从哪边来。
uniform float hit = 0.0;
uniform vec2 way = vec2(1.0, 0.0);
// 裂开几成。
uniform float crack = 0.0;
uniform float seed = 0.0;

varying vec2 cell;
varying vec3 here;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1)) + seed) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// 最近的碎片编号和离裂缝多远。
vec2 shard(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float best = 9.0, next = 9.0, who = 0.0;
	for (int a = -1; a <= 1; a++) {
		for (int b = -1; b <= 1; b++) {
			vec2 c = vec2(float(a), float(b));
			vec2 k = vec2(mod(i.x + c.x, 9.0), i.y + c.y);
			float d = length(c + vec2(hash(k), hash(k + 17.0)) * 0.8 + 0.1 - f);
			if (d < best) { next = best; best = d; who = hash(k + 5.0); } else if (d < next) { next = d; }
		}
	}
	return vec2(who, next - best);
}

vec3 bell(float turn, float v) {
	float r, y;
	if (v < 0.5) {
		float t = v / 0.5;
		r = mix(1.0, 0.84, 1.0 - (1.0 - t) * (1.0 - t));
		y = 0.62 * t;
	} else {
		float a = (v - 0.5) / 0.5 * 1.5708;
		r = 0.84 * cos(a);
		y = 0.62 + 0.38 * sin(a);
	}
	return vec3(cos(turn) * r * radius, y * tall, sin(turn) * r * radius);
}

void vertex() {
	float turn = UV.x * TAU;
	cell = UV;
	here = bell(turn, UV.y);
	vec3 along = bell(turn + 0.03, UV.y) - here;
	vec3 up = bell(turn, min(UV.y + 0.03, 1.0)) - bell(turn, UV.y - 0.03);
	NORMAL = normalize(cross(up, along) + vec3(0.0, 0.0002, 0.0));
	VERTEX = here;
}

void fragment() {
	float high = here.y / tall;
	vec2 bit = shard(vec2(cell.x * 9.0, cell.y * 4.0));
	if (high > rise || bit.x < crack * 1.15 - 0.1) {
		discard;
	}
	float edge = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	float rough = noise(vec2(cell.x * 27.0, cell.y * 7.0)) * 0.6 + noise(vec2(cell.x * 74.0, cell.y * 19.0)) * 0.4;
	float rim = smoothstep(0.22 + 0.34 * rough, 0.88, edge);
	// 饼面上压出来的几道圈，和零星的芝麻。
	float ring = smoothstep(0.80, 0.97, 0.5 + 0.5 * sin(high * 33.0 + rough * 1.2));
	vec2 spot = fract(vec2(cell.x * 40.0, cell.y * 14.0)) - 0.5;
	float seeds = step(0.80, hash(floor(vec2(cell.x * 40.0, cell.y * 14.0)))) * (1.0 - smoothstep(0.10, 0.20, length(spot * vec2(1.0, 0.6))));
	// 挨打的那一侧亮起一片。
	float near = smoothstep(0.15, 1.0, dot(normalize(here.xz + 0.0001), way)) * (1.0 - smoothstep(0.25, 0.75, abs(high - 0.5)));
	float front = (1.0 - smoothstep(0.0, 0.07, rise - high)) * step(rise, 0.995);
	vec3 crust = mix(baked, pale, clamp(rough * 1.1 + 0.25 * near * hit, 0.0, 1.0));
	crust = mix(crust, ink, clamp(smoothstep(0.90, 1.0, edge) * 0.55 + ring * 0.28, 0.0, 0.8));
	// 烙焦的斑。
	crust = mix(crust, ink, smoothstep(0.60, 0.74, noise(vec2(cell.x * 18.0 + 3.0, cell.y * 9.0))) * 0.55);
	crust = mix(crust, vec3(0.97, 0.91, 0.76), clamp(seeds + front * 0.8 + near * hit * 0.35, 0.0, 1.0));
	float line = (1.0 - smoothstep(0.02, 0.09, bit.y)) * step(0.01, crack);
	ALBEDO = mix(crust, ink, line * 0.8);
	ALPHA = clamp(strength * (rim * (0.84 + 0.12 * ring) + near * hit * (0.30 + 0.55 * rough) + seeds * 0.35 * (0.4 + rim) + ring * 0.14 + 0.13 * rough + 0.05) + front * 0.55 + line * 0.5 * strength, 0.0, 0.94);
}
