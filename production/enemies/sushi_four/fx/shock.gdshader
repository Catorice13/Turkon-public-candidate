shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
// 重重一下在地上震开的一圈光纹：冲得快、停得慢，越往外越细，圈里留几道短短的裂光。只是样子，不伤人。
uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.3);
uniform float age = 0.0;
uniform float seed = 0.0;
uniform float strength = 1.0;

float hash(float n) { return fract(sin(n * 91.7 + seed * 13.1) * 4375.85); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float gone = 1.0 - pow(1.0 - age, 3.2);
	float at = mix(0.18, 0.94, gone);
	float wide = mix(0.13, 0.020, gone);
	float ring = 1.0 - smoothstep(0.0, wide, abs(r - at) * (r > at ? 1.6 : 0.7));
	float turn = fract(atan(p.y, p.x) / TAU + 1.0) * 26.0;
	float ray = step(0.62, hash(floor(turn))) * (1.0 - smoothstep(0.04, 0.28, abs(fract(turn) - 0.5) * r * 1.6)) * smoothstep(at - 0.42, at - 0.05, r) * step(r, at);
	float light = strength * (1.0 - age) * (1.0 - age);
	ALBEDO = tint * (ring * 1.5 + ray * 0.8 * (1.0 - age)) * light;
	ALPHA = ring * light * 0.3;
	PREMUL_ALPHA_FACTOR = 1.0;
}
