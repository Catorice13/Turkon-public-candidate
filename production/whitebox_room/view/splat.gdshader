shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 溅在地上的一小滩酱，每一滩形状不同。只作点缀：颜色压暗，很快退掉，不和朱红的攻击预警混淆。
varying flat vec4 seed;

float hash(float n) { return fract(sin(n * 91.7) * 43758.5); }

void vertex() { seed = INSTANCE_CUSTOM; }

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float a = atan(c.y, c.x);
	float edge = 0.46 + 0.10 * sin(a * 3.0 + seed.x * 40.0) + 0.07 * sin(a * 7.0 + seed.x * 90.0);
	float pool = 1.0 - smoothstep(edge - 0.04, edge, r);
	for (int i = 0; i < 6; i++) {
		float n = float(i) + seed.x * 57.0;
		float turn = hash(n) * TAU;
		vec2 at = vec2(cos(turn), sin(turn)) * mix(0.58, 0.88, hash(n + 3.1));
		pool = max(pool, 1.0 - smoothstep(0.05, 0.075, length(c - at) / mix(0.7, 1.5, hash(n + 7.7))));
	}
	ALBEDO = COLOR.rgb * mix(0.55, 0.78, smoothstep(0.0, edge, r));
	ALPHA = pool * COLOR.a;
}
