// 抛光白瓷砖。每块砖的倾斜和光洁度有极小的差别，倒影在砖缝处会轻轻错开，看得出是一块块铺的。
// 顶点色给不同房间染色；UV.x 为 1 的地方是深色石材镶边。
uniform float tile = 0.9;
// 釉面有多像镜子：白底越弱、倒影越清楚。
uniform float glaze = 0.5;
uniform float white_level = 0.60;
// 抛光面的粗糙度。镜头很斜，倒影里的光要走十几米，稍粗一点灯牌就糊成一团色。
uniform float polish = 0.012;
varying vec3 world;
varying vec4 tint;
varying float inlay;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float cloud(vec2 p) { return noise(p) * 0.5 + noise(p * 2.1 + 7.3) * 0.3 + noise(p * 4.3 + 1.9) * 0.2; }

void tile_look(vec2 at, mat3 view, out vec3 albedo, out float rough, out vec3 normal, out float shine) {
	vec2 p = at / tile;
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float line = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float w = fwidth(line);
	float seam = 1.0 - smoothstep(0.004 - w * 0.5, 0.010 + w, line);
	float h = hash(cell);
	// 每块砖的石纹各转一个方向。
	vec2 q = mat2(vec2(cos(h * 6.3), sin(h * 6.3)), vec2(-sin(h * 6.3), cos(h * 6.3))) * at + h * 31.0;
	float vein = 1.0 - smoothstep(0.0, 0.055, abs(cloud(q * vec2(0.9, 1.7)) - 0.5));
	vec3 white = vec3(0.97, 1.0, 1.05) * white_level * (0.965 + 0.05 * h) * (1.0 - 0.085 * vein);
	vec3 dark = vec3(0.020, 0.023, 0.030) + vec3(0.10, 0.105, 0.12) * vein;
	albedo = mix(white, dark, inlay) * tint.rgb;
	albedo = mix(albedo, albedo * 0.24, seam);
	float smudge = cloud(at * 0.8);
	rough = mix(polish * (1.0 + 2.5 * smudge * smudge + hash(cell + 3.1)), 0.55, seam);
	vec2 lean = (vec2(hash(cell + 11.7), hash(cell + 5.3)) - 0.5) * 0.006;
	normal = normalize(view * normalize(vec3(lean.x, 1.0, lean.y)));
	shine = mix(1.0, 0.3, seam);
}
