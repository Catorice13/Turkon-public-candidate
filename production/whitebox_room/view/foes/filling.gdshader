shader_type spatial;
render_mode cull_back;
// 一汪浓稠发亮的黑芝麻酱。起伏和旋纹做在网格里，这里管颜色、油亮和冒泡。
uniform vec3 paste : source_color = vec3(0.070, 0.055, 0.055);
uniform vec3 oil : source_color = vec3(0.23, 0.165, 0.125);
// 映在面上的一大片天光有多亮，折子把它切成一道一道的。
uniform float sheen = 0.24;
uniform vec3 gleam : source_color = vec3(0.93, 0.96, 1.0);
// 冒着的那个泡：在哪（按网格自己的横、纵），多大，鼓多高。
uniform vec4 bubble = vec4(0.0, 0.0, 0.1, 0.0);

varying vec3 spot;

float dome(vec2 p) {
	float r = length(p - bubble.xy) / max(bubble.z, 0.001);
	return bubble.w * sqrt(max(1.0 - r * r, 0.0));
}

void vertex() {
	VERTEX.y += dome(VERTEX.xz);
	spot = VERTEX;
}

void fragment() {
	float r = length(spot.xz - bubble.xy) / max(bubble.z, 0.001);
	if (bubble.w > 0.001 && r < 1.0) {
		vec2 out_way = (spot.xz - bubble.xy) / max(bubble.z, 0.001);
		vec3 up = normalize(vec3(out_way.x, 0.35 + sqrt(1.0 - r * r), out_way.y));
		NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(up, 0.0)).xyz), smoothstep(0.0, 0.03, bubble.w)));
	}
	float brink = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	// 薄的地方、侧着看的地方透一点油褐。
	ALBEDO = mix(paste, oil, brink * 0.55 + 0.25 * smoothstep(0.02, 0.10, spot.y));
	ROUGHNESS = 0.80;
	SPECULAR = 0.20;
	vec3 mirror = reflect(-VIEW, NORMAL);
	float pane = 1.0 - smoothstep(0.24, 0.36, length((mirror - normalize(vec3(0.34, 0.86, -0.30))) * vec3(0.72, 1.5, 0.6)));
	EMISSION = gleam * sheen * pane * (0.55 + 0.45 * brink);
}

void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += facing * ATTENUATION * LIGHT_COLOR / PI;
	vec3 half_way = normalize(LIGHT + VIEW);
	float tip = max(dot(NORMAL, half_way), 0.0);
	// 和皮上的油光一路：一块边缘清楚的亮，外面一圈软的。
	float block = smoothstep(0.962, 0.976, tip);
	SPECULAR_LIGHT += SPECULAR_AMOUNT * gleam * (block * 0.95 + pow(tip, 26.0) * 0.14) * smoothstep(0.0, 0.15, facing) * ATTENUATION * LIGHT_COLOR / PI;
}
