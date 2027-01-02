shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// 护盾还在时脚边的一圈饼边，很淡。剩几成就画几成长，笔头在断口上收住。
uniform vec3 pale : source_color = vec3(0.87, 0.68, 0.40);
uniform vec3 ink : source_color = vec3(0.45, 0.26, 0.11);
uniform float left = 1.0;
uniform float strength = 0.45;

float hash(float n) { return fract(sin(n * 91.7) * 4375.85); }
float hair(float x, float count) {
	float i = floor(x * count);
	return mix(hash(mod(i, count)), hash(mod(i + 1.0, count)), smoothstep(0.0, 1.0, fract(x * count)));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// 从正对镜头的那头往两边画，剩得越少弧越短。
	float turn = fract(atan(p.y, p.x) / TAU + 1.0);
	float side = abs(fract(turn - 0.25 + 0.5) - 0.5) * 2.0;
	float wide = 0.066 * mix(0.65, 1.25, hair(turn, 11.0)) * (1.0 - smoothstep(left - 0.10, left + 0.01, side));
	float off = abs(r - 0.88);
	float line = (1.0 - smoothstep(wide * 0.6, wide + 0.004, off)) * step(0.004, wide);
	float keep = smoothstep(0.10, 0.38, hair(turn, 67.0) * 0.6 + hair(turn + 0.3, 23.0) * 0.5);
	ALBEDO = mix(pale, ink, smoothstep(0.0, 0.05, r - 0.88) * 0.7);
	ALPHA = strength * line * keep;
}
