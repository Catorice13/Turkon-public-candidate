shader_type spatial;
render_mode cull_disabled;
// 花生顶破水面时带起来的水柱：下面粗、中间细，顶上翻开成一圈花边，越往后越碎，最后塌回水里。
// 和冲击波的浪身是同一种水：不透明、靠裁边，能映出周围。没有伤害，不用红。
uniform vec3 deep : source_color = vec3(0.17, 0.42, 0.47);
uniform vec3 clear : source_color = vec3(0.56, 0.80, 0.81);
uniform vec3 foam : source_color = vec3(0.96, 0.99, 0.98);
uniform float tall = 1.0;
uniform float wide = 0.5;
// 碎掉几成。
uniform float broken = 0.0;
uniform float clock = 0.0;

varying float up;
varying float turn;

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(0.0, 1.0, fract(p));
	// 绕一圈正好接上。
	float next = mod(cell.x + 1.0, 14.0);
	cell.x = mod(cell.x, 14.0);
	vec4 h = fract(sin(vec4(dot(cell, vec2(127.1, 311.7)), dot(vec2(next, cell.y), vec2(127.1, 311.7)), dot(cell + vec2(0, 1), vec2(127.1, 311.7)), dot(vec2(next, cell.y + 1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, part.x), mix(h.z, h.w, part.x), part.y);
}

void vertex() {
	up = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	turn = UV.x;
	vec2 way = normalize(VERTEX.xz);
	float girth = wide * (0.42 + 0.58 * pow(1.0 - up, 2.2) + 0.55 * pow(up, 5.0));
	girth *= 1.0 + 0.10 * sin(turn * TAU * 5.0 + up * 6.0 - clock * 9.0);
	VERTEX = vec3(way.x * girth, up * tall * (1.0 + 0.10 * sin(turn * TAU * 7.0) * up), way.y * girth);
	NORMAL = normalize(vec3(way.x, 0.25, way.y));
}

void fragment() {
	float rough = grain(vec2(turn * 14.0, up * 5.0 - clock * 6.0));
	if (rough < broken * 1.1 + smoothstep(0.70, 1.0, up) * 0.55 - 0.05) {
		discard;
	}
	float white = smoothstep(0.45, 0.9, up + 0.35 * (rough - 0.5)) + smoothstep(0.12, 0.0, up);
	vec2 bump = vec2(grain(vec2(turn * 14.0, up * 11.0 - clock * 8.0 + 5.0)) - 0.5, rough - 0.5);
	NORMAL = normalize(NORMAL + vec3(bump, 0.0) * 0.6);
	ALBEDO = mix(mix(deep, clear, 0.35 + 0.5 * rough), foam, clamp(white, 0.0, 1.0));
	EMISSION = foam * clamp(white, 0.0, 1.0) * 0.16;
	METALLIC = 0.3 * (1.0 - clamp(white, 0.0, 1.0));
	ROUGHNESS = 0.06;
	SPECULAR = 0.9;
}
