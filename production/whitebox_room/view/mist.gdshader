shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 贴地薄雾。strength 控制浓度，round_edge 为 1 时裁成圆形，供脚边的小片水雾使用。
uniform vec3 tint : source_color = vec3(0.90, 0.95, 0.98);
uniform float strength = 0.16;
uniform float scale = 0.32;
uniform float round_edge = 0.0;
// 立着的东西穿过这层雾时，从相交处慢慢浓起来，不切出一条硬边。
uniform sampler2D behind : hint_depth_texture, filter_nearest, repeat_disable;
varying vec3 world;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = world.xz * scale;
	float n = noise(p + TIME * vec2(0.05, 0.03)) * 0.6 + noise(p * 2.7 - TIME * vec2(0.04, 0.07)) * 0.4;
	vec2 c = UV * 2.0 - 1.0;
	float edge = mix(1.0 - smoothstep(0.75, 1.0, max(abs(c.x), abs(c.y))), 1.0 - smoothstep(0.25, 1.0, length(c)), round_edge);
	vec4 far = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(behind, SCREEN_UV).r, 1.0);
	// 照到地面时该隔这么远，地上的雾不变。
	float whole = max(world.y, 0.02) / max((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).y, 0.1);
	float near = smoothstep(0.0, 1.0, (VERTEX.z - far.z / far.w) / whole * 1.02);
	ALBEDO = tint;
	ALPHA = smoothstep(0.38, 0.85, n) * strength * edge * near;
}
