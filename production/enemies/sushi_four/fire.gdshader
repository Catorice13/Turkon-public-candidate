shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// 狂暴的黄色火焰：外圈是透的橙色，往里是实的金黄，贴着身子的地方淡黄发白。自己发光，压在黑地上不会发褐。
// 同一份材质画两片：身后一整片，和脚前矮矮一排。脸和头上的料一直看得见。
#include "flame.gdshaderinc"
instance uniform float front = 0.0;
varying vec2 raw;

void vertex() {
	vec2 p;
	vec2 corner = vec2(UV.x - 0.5, 1.0 - UV.y);
	bool near = front > 0.5;
	VERTEX = flame_card(corner, near ? vec2(2.05, 1.1) : vec2(3.8, flame_top() + 1.5), near ? 0.0 : -0.30, near ? 0.0 : -0.10, near ? 0.80 : 0.0, MODEL_MATRIX, INV_VIEW_MATRIX, p);
	raw = vec2(corner.x * (near ? 2.05 : 3.8), p.y);
}

void fragment() {
	vec2 p = raw;
	p.x -= dot(drift, INV_VIEW_MATRIX[0].xyz) * p.y * p.y * 0.28;
	bool near = front > 0.5;
	vec2 stir;
	float f = flame(p, near, stir);
	float soft = fwidth(f) * 0.6;
	float outer = smoothstep(0.0, 0.09 + soft, f);
	float mid = smoothstep(0.24, 0.40 + soft, f);
	float core = smoothstep(0.66, 0.98, f);
	vec3 tint = mix(mix(vec3(1.0, 0.22, 0.008), vec3(1.0, 0.38, 0.014), mid), vec3(1.0, 0.68, 0.17), core);
	float shine = outer * 0.46 + mid * 0.50 + core * 0.34;
	float solid = outer * 0.14 + mid * 0.62 + core * 0.18;
	float fade = smoothstep(0.02, 0.30, blaze) * (near ? smoothstep(0.0, 0.14, p.y) * smoothstep(1.02, 0.86, abs(raw.x)) * 0.75 : smoothstep(-0.05, 0.30, p.y + 0.10 * (stir.x + stir.y)));
	ALBEDO = tint * shine * fade;
	ALPHA = solid * fade;
	PREMUL_ALPHA_FACTOR = 1.0;
}
