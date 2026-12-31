shader_type spatial;
// 烤鳗鱼：颜色图的 A 是酱汁，积在纹路里，比肉面更暗、更亮滑。UV.y 0 到 0.5 是上面，0.5 到 1 是底面。
#include "common.gdshaderinc"
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec4 s = texture(skin, UV);
	float graze = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	float lip = min(abs(UV.y - 0.5), min(UV.y, 1.0 - UV.y));
	float edge = max(1.0 - lip / 0.16, smoothstep(0.78, 1.0, abs(UV.x * 2.0 - 1.0)));
	vec2 burn = toast(edge, noise21(UV * vec2(46.0, 40.0)), TIME);
	vec3 tint = s.rgb * vec3(1.0, 1.10, 1.05);
	ALBEDO = mix(tint, vec3(0.03, 0.008, 0.002), burn.x);
	ROUGHNESS = mix(mix(0.27, 0.10, s.a), 0.5, burn.x);
	SPECULAR = 0.55;
	CLEARCOAT = mix(0.65, 1.0, s.a);
	CLEARCOAT_ROUGHNESS = 0.09;
	BACKLIGHT = vec3(0.45, 0.16, 0.04) * (1.0 - s.a);
	EMISSION = (s.rgb * (0.05 + 0.18 * graze * graze) + vec3(0.30, 0.035, 0.004) * s.a * 0.12) * (1.0 - burn.x)
		+ vec3(1.0, 0.20, 0.015) * burn.y * 2.2 + vec3(1.0, 0.9, 0.75) * flash * 0.6;
}
