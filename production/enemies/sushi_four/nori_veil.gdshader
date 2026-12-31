shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// 海苔的叠层做法：在底片外面再套几层，每层往外一点点、噪点错开、半透明。用在 nori.gdshader 的 next_pass 上。
#include "common.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float layer = 1.0;
uniform float layers = 4.0;
uniform float gap = 0.0035;

void vertex() {
	VERTEX += NORMAL * gap * layer;
}

void fragment() {
	vec2 at = UV * (1.0 + 0.23 * layer) + vec2(0.37, 0.61) * layer;
	vec4 s = texture(sheet, at);
	NORMAL_MAP = vec3(s.rg, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	float grit = noise21(UV * 210.0 + layer * 17.0) * 0.6 + noise21(UV * 95.0 - layer * 5.0) * 0.4;
	float high = layer / layers;
	float cover = smoothstep(0.30 + 0.28 * high, 0.62 + 0.28 * high, s.b * 0.62 + grit * 0.55);
	ALBEDO = mix(vec3(0.010, 0.017, 0.010), vec3(0.060, 0.074, 0.026), high * grit);
	ROUGHNESS = mix(0.46, 0.24, s.b);
	SPECULAR = 0.62;
	ALPHA = cover * 0.62 * smoothstep(0.02, 0.35, dot(NORMAL, VIEW));
}
