shader_type spatial;
// 米饭：一粒粒的米写在物体空间的法线图里，A 是每粒的明暗，整团只有白色和阴影，粒缝不带任何颜色（设计者定）。脸上的米粒在贴图里已经磨平。
// 粗糙、不反光，掠过去的边缘泛一层柔光，外面再套 fuzz.gdshader 的短绒，合起来是毛绒绒的一团。
// 远了以后法线图自动取粗一级，米粒平滑地变淡，不会闪。
#include "common.gdshaderinc"
uniform sampler2D grains : filter_linear_mipmap_anisotropic, repeat_disable;
// 店里的天光偏蓝，底色微微偏暖一点，落到画面上才是干净的白。
uniform vec3 pale : source_color = vec3(1.0, 0.965, 0.92);
uniform vec3 seam : source_color = vec3(0.87, 0.845, 0.815);
uniform float relief = 0.85;

void fragment() {
	vec4 g = texture(grains, UV);
	vec3 smooth_n = NORMAL;
	vec3 n = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * (g.rgb * 2.0 - 1.0), 0.0)).xyz);
	n = normalize(mix(smooth_n, n, relief));
	NORMAL = n;
	float tone = smoothstep(0.05, 0.85, g.a);
	vec3 rice = mix(seam, pale, tone);
	ALBEDO = rice * mix(0.93, 1.0, g.a);
	ROUGHNESS = mix(0.88, 0.74, tone);
	SPECULAR = 0.22;
	BACKLIGHT = vec3(0.24, 0.235, 0.23);
	// 光从米粒边缘漏过来的一点亮。
	float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.2);
	vec3 to = normalize((VIEW_MATRIX * vec4(sun, 0.0)).xyz);
	float dusk = smoothstep(0.35, -0.55, dot(smooth_n, to));
	EMISSION = vec3(1.0, 0.95, 0.90) * (0.10 * rim + 0.22 * dusk) + vec3(1.0, 0.9, 0.75) * flash * 0.6;
	AO = mix(0.86, 1.0, tone);
	AO_LIGHT_AFFECT = 0.25;
}
