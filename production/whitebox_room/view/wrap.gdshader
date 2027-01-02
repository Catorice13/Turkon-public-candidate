shader_type spatial;
render_mode cull_disabled;
// 飓风春卷：甩出去绕身一圈的那条酥皮。头上齐整、油亮，往后越拖越干，从笔毛处断开。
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
	float dry = smoothstep(0.22, 1.0, cell.x) * 0.86 + gone * 0.95;
	if (hair < dry) {
		discard;
	}
	// 炸过的酥皮：边上焦，面上鼓着一块一块的泡。
	float blister = smoothstep(0.52, 0.78, grain(vec2(cell.x * 34.0 + seed * 3.0, cell.y * 5.0)));
	float rim = smoothstep(0.34, 0.50, abs(cell.y - 0.5));
	float tip = 1.0 - smoothstep(0.0, 0.05, cell.x);
	vec3 skin = mix(pale, fried, clamp(blister * 0.55 + rim * 0.55 + 0.30 * cell.x, 0.0, 1.0));
	skin = mix(skin, ink, clamp(smoothstep(0.44, 0.50, abs(cell.y - 0.5)) * 0.75 + tip * 0.5, 0.0, 0.8));
	ALBEDO = skin;
	EMISSION = skin * 0.30;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = mix(0.38, 0.8, cell.x);
	SPECULAR = 0.35;
}
