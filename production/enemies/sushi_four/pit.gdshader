shader_type spatial;
// 牛油果核：打过蜡的深棕木，几道浅色细脉绕着走，滚起来看得出在转。heat 越弹越烫，back 打回去以后变成亮绿。
#include "common.gdshaderinc"
instance uniform float heat : hint_range(0.0, 1.0) = 0.0;
instance uniform float back : hint_range(0.0, 1.0) = 0.0;
varying vec3 own;

void vertex() { own = VERTEX; }

void fragment() {
	vec3 d = normalize(own);
	float turn = atan(d.z, d.x);
	float wob = noise21(vec2(turn * 2.0, d.y * 3.0) + 3.0) + 0.5 * noise21(vec2(turn * 5.0, d.y * 9.0));
	float vein = 1.0 - smoothstep(0.02, 0.09, abs(fract(turn / TAU * 7.0 + wob * 0.42) - 0.5) * (0.35 + abs(d.y)));
	vein += 0.20 * (1.0 - smoothstep(0.0, 0.10, abs(fract(d.y * 2.3 + wob * 0.9) - 0.5)));
	float cloud = noise21(vec2(turn * 1.5, d.y * 4.0));
	vec3 wood = mix(vec3(0.115, 0.036, 0.010), vec3(0.270, 0.098, 0.028), cloud);
	wood = mix(wood, vec3(0.62, 0.32, 0.12), clamp(vein, 0.0, 1.0) * 0.48);
	wood = mix(wood, vec3(0.80, 0.14, 0.02), heat * 0.8);
	wood = mix(wood, vec3(0.24, 0.52, 0.03), back);
	ALBEDO = wood;
	ROUGHNESS = 0.30;
	SPECULAR = 0.5;
	CLEARCOAT = 0.9;
	CLEARCOAT_ROUGHNESS = 0.08;
	EMISSION = vec3(1.0, 0.16, 0.01) * heat * heat * 1.5 + vec3(0.55, 1.0, 0.06) * back * 0.9 + vec3(1.0, 0.9, 0.75) * flash * 0.6;
}
