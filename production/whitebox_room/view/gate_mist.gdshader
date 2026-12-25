shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 锁门时升起的水雾帘。
uniform vec3 tint : source_color = vec3(0.93, 0.62, 0.50);
uniform float amount = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float rise = 1.0 - UV.y;
	float n = noise(vec2(UV.x * 7.0, UV.y * 3.0 + TIME * 0.9));
	ALBEDO = mix(tint, vec3(1.0), 0.35 * n);
	ALPHA = amount * (0.35 + 0.5 * n) * (1.0 - smoothstep(amount * 0.75, amount + 0.1, rise));
}
