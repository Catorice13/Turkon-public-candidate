shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// 地上和空中拖出来的一笔：一小段一小段首尾相接，笔毛顺着走，起笔收尖，从细处先断开，边上积一道深色。
// 变换：第一列是这一段的方向和长度，第三列是横着的方向和宽度，第二列借来放（什么时候画下的、能留几秒、从起笔量起走了多远）。
// 颜色在 COLOR 里；自定义数据：几成干（0 湿的一滩水色，1 面粉那样的飞白）、边上积多深、种子、空中的丝是 1。
uniform float now = 0.0;
varying flat vec4 kind;
varying flat float born_age;
varying vec2 lane;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 borrowed = MODEL_MATRIX[1].xyz;
	kind = INSTANCE_CUSTOM;
	born_age = clamp((now - borrowed.x) / max(borrowed.y, 0.001), 0.0, 1.0);
	float wide = length(MODEL_MATRIX[2].xyz);
	lane = vec2(borrowed.z + (VERTEX.x + 0.5) * length(MODEL_MATRIX[0].xyz), VERTEX.z * 2.0);
	// 空中的丝越老越细。
	float thin = mix(1.0, pow(1.0 - born_age, 0.8), kind.w);
	vec3 at = MODEL_MATRIX[3].xyz + MODEL_MATRIX[0].xyz * VERTEX.x + MODEL_MATRIX[2].xyz * VERTEX.z * thin;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float s = lane.x;
	float a = abs(lane.y);
	float hair = noise(vec2(s * 0.9 + kind.z * 17.0, lane.y * 9.0)) * 0.55 + noise(vec2(s * 3.1, lane.y * 23.0 + kind.z * 9.0)) * 0.45;
	float wob = noise(vec2(s * 2.3, kind.z * 31.0 + sign(lane.y) * 4.0));
	float edge = mix(0.80, 1.0, wob);
	float body = 1.0 - smoothstep(edge - mix(0.10, 0.30, kind.x), edge, a);
	// 起笔收尖。
	body *= smoothstep(0.0, 0.55, s - a * 0.30);
	float dry = smoothstep(mix(-0.10, 0.30, kind.x), mix(0.16, 0.62, kind.x), hair + 0.25 - born_age * 1.25);
	dry = mix(dry, 1.0, kind.w);
	float pool = smoothstep(edge - 0.26, edge - 0.10, a) * (1.0 - smoothstep(edge - 0.05, edge, a)) * (1.0 - born_age);
	float shine = kind.w * (1.0 - smoothstep(0.0, 0.25, abs(lane.y + 0.28)));
	vec3 color = mix(COLOR.rgb, COLOR.rgb * 0.45, pool * kind.y);
	color = mix(color, color * 0.72, (1.0 - kind.w) * noise(vec2(s * 0.8, lane.y * 2.0)) * 0.7);
	ALBEDO = mix(color, vec3(1.0, 0.95, 0.86), shine * 0.45);
	float wash = mix(0.74 + 0.26 * hair, 1.0, max(kind.w, kind.x * 0.6));
	ALPHA = clamp(COLOR.a * body * dry * (wash + pool * kind.y * 0.5), 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.0, born_age));
}
