shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// 火里飘上去的火星：从脚边一圈升起，打着旋往上，越飘越小。INSTANCE_CUSTOM.xyz 是它自己的种子。
#include "flame.gdshaderinc"
varying float left;

void vertex() {
	float life = mix(0.55, 1.05, INSTANCE_CUSTOM.y);
	float n = clock / life + INSTANCE_CUSTOM.x * 7.0;
	float t = fract(n);
	float odd = fract(sin(floor(n) * 12.9 + INSTANCE_CUSTOM.z * 91.0) * 4375.8);
	float turn = TAU * (odd + INSTANCE_CUSTOM.z) + t * 1.6;
	float wide = mix(1.0, 0.55, t) + 0.12 * sin(clock * 9.0 + odd * 30.0);
	float high = 0.1 + t * (1.9 + 1.5 * odd) * (0.5 + 0.5 * blaze);
	vec3 at = MODEL_MATRIX[3].xyz + vec3(cos(turn) * wide, high, sin(turn) * wide * 0.8) + drift * high * high * 0.28;
	left = (1.0 - t) * smoothstep(0.0, 0.1, t) * smoothstep(0.1, 0.5, blaze);
	float size = mix(0.030, 0.062, INSTANCE_CUSTOM.y) * (0.4 + 0.6 * left);
	VERTEX = at + (INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) + INV_VIEW_MATRIX[1].xyz * (0.5 - UV.y) * 1.8) * size * 2.0;
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float body = (1.0 - smoothstep(0.55, 1.0, p.x + p.y)) * smoothstep(0.0, 0.25, left);
	ALBEDO = mix(vec3(1.0, 0.36, 0.02), vec3(1.0, 0.82, 0.32), left) * body * 1.7;
	ALPHA = body * 0.6;
	PREMUL_ALPHA_FACTOR = 1.0;
}
