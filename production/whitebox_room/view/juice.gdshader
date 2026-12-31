shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// 溅在地上的一滩牛油果汁，占位用。外沿就是会拖慢出手的边。
uniform vec3 body : source_color = vec3(0.62, 0.78, 0.20);
uniform vec3 edge : source_color = vec3(0.26, 0.42, 0.08);
uniform float radius = 1.6;
uniform float half_size = 1.8;
// 溅开到几成，还剩几成没干。
uniform float grown = 1.0;
uniform float left = 1.0;
uniform float clock = 0.0;
uniform float seed = 0.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
}

void fragment() {
	float r = length(at);
	float turn = atan(at.y, at.x);
	float limit = radius * grown * (0.985 + 0.045 * sin(turn * 5.0 + seed) + 0.03 * sin(turn * 9.0 - seed * 2.0));
	float soft = max(fwidth(r), 0.01);
	float inside = 1.0 - smoothstep(limit - soft, limit + soft, r);
	float rim = inside * smoothstep(limit - 0.16, limit - 0.05, r);
	// 慢慢冒的泡。
	vec2 cell = floor(at * 2.6 + seed);
	vec2 part = fract(at * 2.6 + seed) - 0.5;
	float pick = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float pop = fract(clock * 0.5 + pick * 7.0);
	float bubble = step(0.6, pick) * smoothstep(0.05, 0.02, abs(length(part) - 0.26 * pop)) * (1.0 - pop);
	ALBEDO = mix(body, edge, rim * 0.8) + bubble * 0.35;
	ROUGHNESS = 0.12;
	SPECULAR = 0.8;
	ALPHA = inside * mix(0.0, 0.80, left) * mix(0.85, 1.0, rim);
}
