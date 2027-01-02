shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// 茶雾、面粉、热气：一小团水墨晕开的气，冒出来快、停得慢，从里往外化掉。永远朝着镜头。
// 变换：第一列（多大、转到哪、种子），第二列（什么时候冒的、能留几秒、往上飘多快）；自定义数据是往哪飘。
uniform float now = 0.0;
varying flat float age;
varying flat float seed;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 look = MODEL_MATRIX[0].xyz;
	vec3 when = MODEL_MATRIX[1].xyz;
	float t = now - when.x;
	age = clamp(t / max(when.y, 0.001), 0.0, 1.0);
	seed = look.z;
	float gone = 1.0 - exp(-3.2 * t / max(when.y, 0.001));
	vec3 at = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * gone * when.y * 0.45 + vec3(0.0, when.z * t, 0.0);
	float size = look.x * mix(0.40, 1.25, gone) * step(0.0, t) * step(age, 0.999);
	float turn = look.y + t * 0.5;
	vec2 p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * size;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(p, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float cloud = noise(p * 1.7 + seed * 13.0) * 0.6 + noise(p * 4.1 - seed * 7.0) * 0.4;
	float body = 1.0 - smoothstep(0.42 + 0.42 * cloud, 0.58 + 0.42 * cloud, r);
	// 边上一圈略深，像水渍。
	float rim = smoothstep(0.30 + 0.42 * cloud, 0.54 + 0.42 * cloud, r);
	float hole = smoothstep(-0.10, 0.35, cloud + 0.55 - age * 1.35);
	ALBEDO = mix(COLOR.rgb, COLOR.rgb * 0.78, rim * 0.6);
	ALPHA = COLOR.a * body * hole * (1.0 - smoothstep(0.45, 1.0, age)) * mix(0.75, 1.0, rim);
}
