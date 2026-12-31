shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// 飞过的东西身后那一道光弧。一小段一小段首尾相接，每段记着头尾各是什么时候留下的，越老越细，所以整条自己收成一个尖。
// 变换：第一列是这一段的方向和长度，第三列是横着的方向和宽度，第二列借来放（头的时刻，这段隔了多久，能留多久）。
// 颜色在 COLOR 里，a 是多亮。时刻由外面推进。
uniform float now = 0.0;
varying float across;
varying float fresh;

void vertex() {
	vec3 times = MODEL_MATRIX[1].xyz;
	float u = VERTEX.x + 0.5;
	float t = (now - times.x + (1.0 - u) * times.y) / max(times.z, 0.001);
	fresh = clamp(1.0 - t, 0.0, 1.0) * step(0.0, now - times.x);
	across = VERTEX.z * 2.0;
	vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * VERTEX.x + MODEL_MATRIX[2].xyz * VERTEX.z * pow(fresh, 0.7);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float off = abs(across);
	float body = 1.0 - smoothstep(0.35, 1.0, off);
	float core = 1.0 - smoothstep(0.0, 0.40, off);
	float light = COLOR.a * fresh * fresh;
	ALBEDO = (COLOR.rgb * body + mix(COLOR.rgb, vec3(1.0, 0.92, 0.7), 0.35) * core * 0.9) * light;
	ALPHA = body * light * 0.35;
	PREMUL_ALPHA_FACTOR = 1.0;
}
