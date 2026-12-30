shader_type spatial;
render_mode cull_disabled;
// 掀起来的一圈水帘：根部厚、往外张，顶上分成一根根水指，先蹿上去再塌下来，塌的时候从薄的地方破开。
// 不透明，靠裁边，和冲击波的浪身同一路画法，但没有红边。
uniform vec3 deep : source_color = vec3(0.22, 0.40, 0.45);
uniform vec3 clear : source_color = vec3(0.66, 0.78, 0.80);
uniform vec3 foam : source_color = vec3(0.93, 0.97, 0.97);
uniform float age = 0.0;
uniform float wide = 1.0;
uniform float tall = 1.0;
uniform float spread = 0.6;
uniform float seed = 0.0;
varying vec2 cell;
varying float finger;

float grain(vec2 p) {
	vec2 c = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec4 h = fract(sin(vec4(dot(c, vec2(127.1, 311.7)), dot(c + vec2(1, 0), vec2(127.1, 311.7)), dot(c + vec2(0, 1), vec2(127.1, 311.7)), dot(c + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

vec3 sheet(float turn, float v) {
	// 水指粗细不一，整圈接得上。
	float lobe = 0.5 + 0.5 * sin(turn * 11.0 + seed + 1.3 * sin(turn * 3.0 + seed));
	float some = 0.5 + 0.5 * sin(turn * 4.0 - seed * 1.7);
	float reach = mix(0.42, 1.0, lobe * lobe) * mix(0.72, 1.0, some);
	float rise = 4.0 * age * (1.0 - age);
	rise = pow(rise, 0.75);
	float h = v * tall * reach * rise;
	float r = wide + spread * (age * 0.75 + v * v * 0.55 * smoothstep(0.0, 0.35, age)) * mix(0.85, 1.15, some);
	return vec3(cos(turn) * r, h, sin(turn) * r);
}

void vertex() {
	float turn = UV.x * TAU;
	cell = UV;
	finger = 0.5 + 0.5 * sin(turn * 11.0 + seed + 1.3 * sin(turn * 3.0 + seed));
	vec3 here = sheet(turn, UV.y);
	vec3 along = sheet(turn + 0.02, UV.y) - here;
	vec3 up = sheet(turn, UV.y + 0.03) - sheet(turn, UV.y - 0.03);
	VERTEX = here;
	NORMAL = normalize(cross(up, along) + vec3(0.0, 0.0001, 0.0));
}

void fragment() {
	float rough = grain(vec2(cell.x * 88.0, cell.y * 5.0 - age * 3.0)) * 0.6 + grain(vec2(cell.x * 190.0, cell.y * 11.0 - age * 5.0)) * 0.4;
	// 两根水指之间薄，先破；塌下去时从上往下散。
	float thin = mix(0.55, 0.0, finger) * smoothstep(0.35, 1.0, cell.y) + smoothstep(0.45, 1.0, age) * mix(0.55, 1.05, cell.y);
	if (rough < thin) {
		discard;
	}
	float lip = smoothstep(0.72, 1.0, cell.y + 0.3 * (rough - 0.5)) + smoothstep(thin + 0.14, thin, rough) * step(0.02, thin);
	lip = clamp(lip, 0.0, 1.0);
	vec3 water = mix(deep, clear, smoothstep(0.0, 0.8, cell.y) * 0.85 + 0.2 * rough);
	ALBEDO = mix(water, foam, lip * 0.8);
	EMISSION = foam * lip * 0.10;
	NORMAL = normalize((FRONT_FACING ? NORMAL : -NORMAL) + vec3(rough - 0.5, 0.0, 0.0) * 0.5);
	ROUGHNESS = mix(0.08, 0.5, lip);
	SPECULAR = 0.7;
}
