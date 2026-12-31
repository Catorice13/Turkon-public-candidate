shader_type spatial;
// 芒果和牛油果的果肉。UV.x 沿片长，UV.y 横过片（0 是朝下的薄边，1 是翘起来的上沿），UV2.x 从底面到上面。
#include "common.gdshaderinc"
uniform bool avocado = false;

void fragment() {
	float v = UV.y;
	float edge = abs(v * 2.0 - 1.0);
	float ends = smoothstep(0.80, 1.0, abs(UV.x * 2.0 - 1.0));
	float fibre = noise21(vec2(UV.x * 7.0 + UV2.y * 40.0, v * 34.0)) * 0.6 + noise21(vec2(UV.x * 15.0, v * 80.0 + UV2.y * 9.0)) * 0.4;
	float cloud = noise21(vec2(UV.x * 4.0, v * 3.0) + UV2.y * 23.0);
	float graze = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 tint;
	vec3 through;
	float thin;
	if (avocado) {
		// 上沿是深绿的皮，往里过渡到嫩绿、奶黄；底边又带回一点绿。
		float in_rind = 1.0 - v + 0.03 * (cloud - 0.5);
		vec3 cream = vec3(0.88, 0.71, 0.085);
		tint = mix(vec3(0.040, 0.150, 0.006), vec3(0.13, 0.36, 0.012), smoothstep(0.015, 0.10, in_rind));
		tint = mix(tint, vec3(0.42, 0.62, 0.030), smoothstep(0.09, 0.22, in_rind));
		tint = mix(tint, cream, smoothstep(0.20, 0.52, in_rind));
		tint = mix(tint, vec3(0.42, 0.62, 0.05), 0.55 * smoothstep(0.14, 0.0, v));
		tint *= 0.96 + 0.07 * fibre;
		thin = smoothstep(0.55, 1.0, edge);
		through = vec3(0.55, 0.80, 0.08);
		ROUGHNESS = 0.30 - 0.08 * smoothstep(0.1, 0.0, in_rind);
		CLEARCOAT = 0.30;
		CLEARCOAT_ROUGHNESS = 0.22;
		EMISSION = through * (0.015 + 0.03 * thin + 0.07 * graze * graze);
	} else {
		thin = max(smoothstep(0.45, 1.0, edge), ends);
		tint = mix(vec3(0.98, 0.235, 0.001), vec3(1.0, 0.315, 0.002), cloud);
		tint = mix(tint, vec3(1.0, 0.46, 0.012), 0.60 * thin);
		tint *= 0.93 + 0.12 * fibre;
		// 两片相叠的地方往下沉成深橙，片与片分得开。
		tint = mix(tint, vec3(0.86, 0.15, 0.001), 0.55 * smoothstep(0.55, 0.05, UV2.x));
		through = vec3(1.0, 0.42, 0.01);
		ROUGHNESS = 0.24 + 0.06 * fibre;
		CLEARCOAT = 0.55;
		CLEARCOAT_ROUGHNESS = 0.17;
		EMISSION = through * (0.03 + 0.10 * thin + 0.16 * graze * graze);
	}
	SPECULAR = 0.5;
	BACKLIGHT = through * 0.45;
	vec2 burn = toast(max(edge, ends), fibre * 0.6 + cloud * 0.4, TIME);
	ALBEDO = mix(tint, vec3(0.035, 0.010, 0.003), burn.x);
	ROUGHNESS = mix(ROUGHNESS, 0.55, burn.x);
	EMISSION = EMISSION * (1.0 - burn.x) + vec3(1.0, 0.20, 0.015) * burn.y * 2.2 + vec3(1.0, 0.9, 0.75) * flash * 0.6;
}
