shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// 天赋“休”：回血时身边几缕很淡的热气，弯弯地往上升，越高越散。一整张永远朝着镜头，几缕都画在这一张上。
uniform vec3 tint : source_color = vec3(1.0, 0.985, 0.95);
uniform float time = 0.0;
// 冒出来几成。
uniform float strength = 0.0;
// 被打断后散开了几成。
uniform float scattered = 0.0;
uniform vec2 size = vec2(1.9, 2.5);
uniform float seed = 0.0;
varying vec2 q;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	q = vec2(VERTEX.x * 2.0, VERTEX.y + 0.5);
	vec3 at = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	// 往镜头挪一点，淡淡地罩在身子前面。
	VERTEX = at + vec3(VERTEX.x * size.x, VERTEX.y * size.y + size.y * 0.5, 0.9);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float y = q.y;
	float cover = 0.0;
	for (int k = 0; k < 5; k++) {
		float id = float(k) + seed * 3.7;
		float root = (float(k) - 2.0) * 0.27 + 0.10 * sin(id * 5.1);
		// 往上走的时候左右摆，越高摆得越开；被打断就一起往外飘。
		float bend = sin(y * 6.5 - time * 1.7 + id * 2.3) * (0.05 + 0.15 * y) + (noise(vec2(y * 2.5 - time * 0.9, id)) - 0.5) * 0.20 * y;
		float x = q.x - (root + bend) * (1.0 + 1.5 * scattered);
		float wide = mix(0.030, 0.135, y) * (1.0 + 1.8 * scattered);
		float line = exp(-pow(x / wide, 2.0));
		// 断断续续的几段，一段一段往上升。
		float puff = smoothstep(0.34, 0.72, noise(vec2(id * 9.0, y * 3.2 - time * 1.25)) * 0.75 + noise(vec2(q.x * 5.0 + id, y * 8.0 - time * 2.2)) * 0.25);
		float foot = smoothstep(0.04 + 0.10 * hash(vec2(id, 2.0)), 0.30, y);
		float head = 1.0 - smoothstep(0.55 + 0.3 * hash(vec2(id, 7.0)), 0.98, y);
		cover = max(cover, line * puff * foot * head);
	}
	ALBEDO = tint;
	ALPHA = cover * 0.62 * strength * (1.0 - scattered);
}
