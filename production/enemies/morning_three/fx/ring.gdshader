shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// 一笔绕出来的圈：冲得快、停得慢，越往外越细，笔毛处断开。way 有长度时只画那半边。只是样子，不伤人。
uniform vec3 ink : source_color = vec3(0.3);
uniform vec3 pale : source_color = vec3(0.9);
uniform float age = 0.0;
uniform float seed = 0.0;
uniform float strength = 1.0;
uniform float wide = 0.16;
uniform float twice = 0.0;
uniform vec2 way = vec2(0.0);

float hash(float n) { return fract(sin(n * 91.7 + seed * 13.1) * 4375.85); }
float hair(float turn, float count) {
	float x = turn * count;
	float i = floor(x);
	return mix(hash(mod(i, count)), hash(mod(i + 1.0, count)), smoothstep(0.0, 1.0, x - i));
}

float stroke(float r, float turn, float at, float w, float shift) {
	float lump = 0.55 + 0.75 * hair(fract(turn + shift), 9.0);
	float off = (r - at) / max(w * lump, 0.001);
	float bristle = hair(fract(turn + shift + 0.37), 31.0) * 0.6 + hair(fract(turn + shift), 83.0) * 0.4;
	float keep = smoothstep(age * 1.1 - 0.25, age * 1.1 + 0.05, bristle);
	return (1.0 - smoothstep(0.55, 1.0, abs(off))) * keep;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = fract(atan(p.y, p.x) / TAU + 1.0);
	float gone = 1.0 - pow(1.0 - age, 3.2);
	float w = wide * mix(1.0, 0.22, gone);
	float line = stroke(r, turn, mix(0.22, 0.90, gone), w, 0.0);
	float inner = stroke(r, turn, mix(0.10, 0.62, gone), w * 0.55, 0.41) * twice;
	float side = mix(1.0, smoothstep(-0.25, 0.55, dot(p / max(r, 0.001), way)), step(0.01, length(way)));
	// 外沿一线浅，里头深，像笔锋带出来的。
	float lit = smoothstep(-0.10, 0.75, (r - mix(0.22, 0.90, gone)) / max(w, 0.001)) * (0.55 + 0.45 * hair(turn, 61.0));
	ALBEDO = mix(ink, pale, clamp(lit, 0.0, 1.0) * 0.85);
	ALPHA = strength * side * max(line, inner * 0.8) * (1.0 - smoothstep(0.5, 1.0, age));
}
