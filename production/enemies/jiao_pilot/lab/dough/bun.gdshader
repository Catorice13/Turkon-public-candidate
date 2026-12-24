shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform float opacity = 0.75;
varying vec3 bun_vertex;

void vertex() {
	bun_vertex = VERTEX;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	float bands = sin(25.0 * bun_vertex.y + 6.0 * bun_vertex.x + 2.0 * sin(10.0 * bun_vertex.z));
	float ink = smoothstep(0.66, 1.0, bands) * (0.36 + 0.64 * rim);
	float top_light = clamp(normalize(NORMAL).y * 0.65 + 0.45, 0.0, 1.0);
	vec3 paper = mix(vec3(0.56, 0.72, 0.68), vec3(1.0, 0.98, 0.88), top_light);
	ALBEDO = mix(mix(paper, vec3(0.31, 0.48, 0.43), ink * 0.30), vec3(0.98, 1.0, 0.93), rim * 0.77);
	ALPHA = opacity * (0.62 + rim * 0.37 + ink * 0.08);
}
