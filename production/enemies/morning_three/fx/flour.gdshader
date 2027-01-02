shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// 盾前推着的那道面粉弧：贴地翻起来的一道白，像船头的浪，往两边卷、往后散。正前方是 -Z。
uniform vec3 flour : source_color = vec3(0.97, 0.94, 0.86);
uniform vec3 shade : source_color = vec3(0.58, 0.52, 0.43);
uniform float radius = 1.15;
uniform float tall = 0.56;
uniform float spread = 1.35;
uniform float time = 0.0;
uniform float strength = 0.0;
varying vec2 cell;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float side = UV.x * 2.0 - 1.0;
	float turn = side * spread;
	float lump = noise(vec2(abs(side) * 5.0 - time * 5.0, sign(side) * 3.0));
	float up = tall * (1.0 - 0.72 * side * side) * mix(0.65, 1.15, lump);
	// 顶上往外翻。
	float r = radius * (1.0 + 0.16 * UV.y * UV.y + 0.10 * abs(side));
	cell = vec2(side, UV.y);
	VERTEX = vec3(sin(turn) * r, UV.y * up, -cos(turn) * r);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float a = abs(cell.x);
	float flow = noise(vec2(a * 9.0 - time * 7.0, cell.y * 3.0 + sign(cell.x) * 5.0)) * 0.55 + noise(vec2(a * 24.0 - time * 12.0, cell.y * 7.0)) * 0.45;
	float body = smoothstep(cell.y * 0.72 + a * 0.35 - 0.12, cell.y * 0.72 + a * 0.35 + 0.20, flow + 0.30);
	ALBEDO = mix(shade, flour, smoothstep(0.20, 0.85, flow * 0.8 + cell.y * 0.55));
	ALPHA = strength * body * (1.0 - smoothstep(0.78, 1.0, a)) * 0.88;
}
