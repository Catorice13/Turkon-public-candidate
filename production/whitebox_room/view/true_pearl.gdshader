shader_type spatial;

// 深糖色珠心与奶茶同源；青白反光沿着友方弹的外缘。
void fragment() {
	vec3 n = normalize(NORMAL);
	float rim = pow(1.0 - max(0.0, dot(n, VIEW)), 1.8);
	float light = smoothstep(0.94, 0.99, dot(n, normalize(vec3(-0.36, 0.46, 0.85))));
	float bounce = smoothstep(0.46, 0.97, dot(n, normalize(vec3(0.35, -0.81, 0.41))));
	ALBEDO = vec3(0.028, 0.012, 0.01) + vec3(0.10, 0.035, 0.018) * bounce;
	EMISSION = vec3(1.25, 1.1, 0.95) * light + vec3(0.44, 1.08, 0.92) * rim;
	ROUGHNESS = 0.14;
	SPECULAR = 0.65;
}
