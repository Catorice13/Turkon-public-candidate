shader_type spatial;
// 海苔：揉皱的薄片，高处油亮、低处发乌，细孔和断口透出橄榄绿。UV2.x 是离断口多近，UV2.y 为 1 的是手里剑，断口更亮，在黑地上看得清。
#include "common.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec4 s = texture(sheet, UV);
	vec2 xy = s.rg * 2.0 - 1.0;
	NORMAL_MAP = vec3(s.rg, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	float edge = UV2.x;
	vec3 leaf = mix(vec3(0.0045, 0.0065, 0.005), vec3(0.018, 0.024, 0.014), s.b * s.b);
	leaf = mix(leaf, vec3(0.060, 0.064, 0.018), 0.22 * s.a);
	ALBEDO = mix(leaf, vec3(0.085, 0.070, 0.020), 0.50 * edge);
	ROUGHNESS = mix(0.46, 0.20, s.b) + 0.15 * s.a;
	SPECULAR = 0.62;
	BACKLIGHT = vec3(0.06, 0.10, 0.02);
	EMISSION = vec3(0.10, 0.12, 0.02) * (0.04 * s.a + 0.07 * edge) + vec3(0.62, 0.66, 0.16) * UV2.y * edge * 0.55 + vec3(1.0, 0.24, 0.02) * rage * edge * 0.8 + vec3(1.0, 0.9, 0.75) * flash * 0.6;
}
