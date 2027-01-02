shader_type spatial;
render_mode cull_disabled;
// 飓风春卷：甩出去绕身一圈的那条酥皮，薄得透光。两道边起着酥、一层层翘开，往后越拖越干，最后碎成酥片。
uniform vec3 pale : source_color = vec3(0.93, 0.80, 0.55);
uniform vec3 fried : source_color = vec3(0.62, 0.36, 0.14);
uniform vec3 ink : source_color = vec3(0.24, 0.13, 0.06);
// 皮梢现在朝哪（从 X 往 Z 量，越转越小），后面拖着多长一段弧。
uniform float head = 0.0;
uniform float trail = 3.0;
uniform float reach = 2.2;
uniform float low = 0.72;
uniform float tall = 0.62;
uniform float gone = 0.0;
uniform float seed = 0.0;

varying vec2 cell;

// 一片一片的碎酥：这一片的编号，和离片边多远。
vec2 flake(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float best = 9.0, next = 9.0, who = 0.0;
	for (int a = -1; a <= 1; a++) {
		for (int b = -1; b <= 1; b++) {
			vec2 o = vec2(float(a), float(b));
			vec2 k = i + o;
			vec2 h = fract(sin(vec2(dot(k, vec2(127.1, 311.7)), dot(k, vec2(269.5, 183.3)))) * 43758.5453);
			float d = length(o + h - f);
			if (d < best) { next = best; best = d; who = h.x; } else if (d < next) { next = d; }
		}
	}
	return vec2(who, next - best);
}

float grain(vec2 p) {
	vec2 c = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec4 h = fract(sin(vec4(dot(c, vec2(127.1, 311.7)), dot(c + vec2(1, 0), vec2(127.1, 311.7)), dot(c + vec2(0, 1), vec2(127.1, 311.7)), dot(c + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

vec3 sheet(float u, float v) {
	float turn = head + u * trail;
	float wide = mix(0.04, 1.0, smoothstep(0.0, 0.14, u)) * mix(1.0, 0.50, smoothstep(0.35, 1.0, u));
	float up = low + (v - 0.5) * tall * wide + 0.07 * sin(u * 11.0 + seed) * smoothstep(0.05, 0.4, u);
	// 皮梢伸得最远，尾巴慢慢收回身边；上沿往外翻。
	float r = reach * mix(1.0, 0.70, u) - 0.20 * (1.0 - v) * wide;
	// 两道边酥得翘起来，一波一波的。
	float lip = smoothstep(0.30, 0.50, abs(v - 0.5));
	r += lip * (0.05 * sin(u * 61.0 + seed) + 0.03 * sin(u * 113.0));
	up += lip * sign(v - 0.5) * 0.035 * sin(u * 83.0 + seed * 2.0);
	return vec3(cos(turn) * r, up, sin(turn) * r);
}

void vertex() {
	cell = UV;
	VERTEX = sheet(UV.x, UV.y);
	vec3 along = sheet(UV.x + 0.01, UV.y) - VERTEX;
	vec3 up = sheet(UV.x, UV.y + 0.05) - sheet(UV.x, UV.y - 0.05);
	NORMAL = normalize(cross(along, up) + vec3(0.0, 0.0001, 0.0));
}

void fragment() {
	float hair = grain(vec2(cell.x * 5.0 + seed, cell.y * 17.0)) * 0.6 + grain(vec2(cell.x * 13.0, cell.y * 41.0 + seed)) * 0.4;
	float dry = smoothstep(0.22, 1.0, cell.x) * 0.80;
	// 收尾整张碎成酥片，一片一片掉，不是化开。
	vec2 bit = flake(vec2(cell.x * 26.0 + seed, cell.y * 6.0));
	float ragged = smoothstep(0.40, 0.50, abs(cell.y - 0.5)) * 0.62;
	if (hair < max(dry, ragged) || bit.x < gone * 1.1 - 0.05 || bit.y < gone * 0.35) {
		discard;
	}
	// 炸过的酥皮：边上焦，面上鼓着一块一块的泡。
	float blister = smoothstep(0.52, 0.78, grain(vec2(cell.x * 34.0 + seed * 3.0, cell.y * 5.0)));
	float rim = smoothstep(0.34, 0.50, abs(cell.y - 0.5));
	float tip = 1.0 - smoothstep(0.0, 0.05, cell.x);
	vec3 skin = mix(pale, fried, clamp(blister * 0.55 + rim * 0.55 + 0.30 * cell.x, 0.0, 1.0));
	// 一层层的酥：顺着皮走的几道细线。
	float layer = smoothstep(0.80, 0.98, sin(cell.y * 58.0 + 2.2 * sin(cell.x * 17.0))) * smoothstep(0.16, 0.42, abs(cell.y - 0.5));
	skin = mix(skin, fried * 0.8, layer * 0.5);
	skin = mix(skin, ink, clamp(smoothstep(0.455, 0.50, abs(cell.y - 0.5)) * 0.55 + tip * 0.35, 0.0, 0.7));
	ALBEDO = skin;
	// 皮薄，背光的地方也透着亮；鼓泡处更薄。
	EMISSION = skin * (0.30 + 0.16 * (1.0 - blister) * (1.0 - rim));
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = mix(0.38, 0.8, cell.x);
	SPECULAR = 0.35;
}
