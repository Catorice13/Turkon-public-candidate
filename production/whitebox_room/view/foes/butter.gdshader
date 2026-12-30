shader_type spatial;
render_mode cull_back;
// 花生之心里面装着的花生酱：稠稠地往下流，聚在低的那头。画在壳里面小一圈的同一个菱形上，
// 每个像素沿视线往里走，碰到酱才画，碰不到就空着，隔着水晶壳能看到后面。
uniform vec3 light_side : source_color = vec3(0.89, 0.66, 0.35);
uniform vec3 fold : source_color = vec3(0.55, 0.32, 0.12);
// 壳腰上多宽、半高多高，和 crystal.gdshader 用同一份形状。
uniform vec2 shape = vec2(0.36, 0.72);
// 哪边是上，按模型自己的朝向算。壳歪了，酱慢慢往低处淌。
uniform vec3 up = vec3(0.0, 1.0, 0.0);
// 已经流了多远。
uniform float flow = 0.0;
uniform float lit = 1.0;

varying vec3 spot;
varying vec3 ray;

void vertex() {
	spot = VERTEX;
	mat4 back = inverse(MODELVIEW_MATRIX);
	ray = PROJECTION_MATRIX[3][3] > 0.5 ? (back * vec4(0.0, 0.0, -1.0, 0.0)).xyz : VERTEX - (back * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

// 跟着酱一起往下走的坐标，带一点扭。
vec3 drift(vec3 p) {
	vec3 q = p + up * flow;
	q.x += 0.05 * sin(q.y * 8.0 + q.z * 3.0);
	q.z += 0.05 * cos(q.y * 7.0 - q.x * 4.0);
	return q;
}

// 大于 0 的地方有酱：下半截几乎满着，越往上越是一股一股挂下来的。
float butter(vec3 p) {
	vec3 q = drift(p) * 8.5;
	float ropes = dot(sin(q), cos(q.zxy));
	float level = dot(p, up) + 0.03 * sin(flow * 9.0 + p.x * 8.0);
	return ropes * 0.6 + mix(1.35, -0.80, smoothstep(-0.48, 0.30, level));
}

void fragment() {
	vec3 look = normalize(ray);
	float far = 2.0;
	for (int i = 0; i < 8; i++) {
		float across = i % 2 == 0 ? 1.0 : -1.0;
		float high = i < 4 ? 1.0 : -1.0;
		vec3 face = (i / 2) % 2 == 0 ? vec3(across / shape.x, high / shape.y, 0.0) : vec3(0.0, high / shape.y, across / shape.x);
		float toward = dot(face, look);
		if (toward > 0.001) {
			far = min(far, max((1.0 - dot(face, spot)) / toward, 0.0));
		}
	}
	float pace = far / 20.0;
	float was = butter(spot);
	float found = was > 0.0 ? 0.0 : -1.0;
	for (int i = 1; i <= 20 && found < 0.0; i++) {
		float now = butter(spot + look * pace * float(i));
		if (now > 0.0) {
			found = pace * (float(i) - now / (now - was));
		}
		was = now;
	}
	if (found < 0.0) {
		discard;
	}
	vec3 at = spot + look * found;
	const float NUDGE = 0.012;
	float here = butter(at);
	vec3 lean = vec3(butter(at + vec3(NUDGE, 0, 0)), butter(at + vec3(0, NUDGE, 0)), butter(at + vec3(0, 0, NUDGE))) - here;
	vec3 out_way = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(-lean, 0.0)).xyz + vec3(0.0, 0.0, 0.0001));
	// 贴着壳的那一片是平的，只留一点流过的凹凸；里面的照自己的起伏。
	NORMAL = normalize(mix(NORMAL * 1.4 + out_way * 0.8, out_way, smoothstep(0.0, 0.03, found)));
	vec3 q = drift(at);
	// 稠东西流过留下的一道道褶。
	float swirl = 0.5 + 0.5 * sin(dot(q, vec3(5.0, 15.0, 6.0)) + 2.2 * sin(q.x * 9.0 + q.z * 7.0));
	vec3 paste = mix(fold, light_side, 0.30 + 0.70 * swirl) * mix(1.0, 0.55, smoothstep(0.0, 0.5, found));
	ALBEDO = paste * mix(0.38, 1.0, lit);
	EMISSION = paste * lit * 0.14;
	ROUGHNESS = mix(0.5, 0.20, lit);
	SPECULAR = 0.55;
}
