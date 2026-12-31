shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// 缸里的水光：在沙面上、背板上和门口地上慢慢晃的一张光网。
uniform vec3 tint : source_color = vec3(0.45, 0.90, 1.0);
uniform float strength = 0.5;
uniform vec2 size = vec2(4.0, 1.0);

float net(vec2 p) {
	float c = 0.0;
	for (int i = 0; i < 3; i++) {
		float t = TIME * (0.35 + 0.11 * float(i));
		p += vec2(sin(p.y * 1.7 + t), cos(p.x * 1.9 - t * 1.2)) * 0.55;
		c += 1.0 / (0.35 + 9.0 * abs(sin(p.x * 1.6 + t) + cos(p.y * 1.5 - t)));
	}
	return c / 3.0;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float edge = smoothstep(1.0, 0.45, length(q));
	ALBEDO = tint * strength * edge * net(UV * size * 2.2) * 0.55;
}
