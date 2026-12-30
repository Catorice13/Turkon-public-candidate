shader_type spatial;
render_mode cull_back, skip_vertex_transform, shadows_disabled;
// 抛出去的小东西：水珠、芝麻、结晶碎渣。每一粒怎么飞、落地弹一下、什么时候没，都从抛出那一步算起。
// 每粒自带：速度（INSTANCE_CUSTOM）、深浅、地面多高、活几秒（COLOR 的 r、g、a）；起点写在实例变换的位置上，
// 多大、转到哪、什么时候抛的写在变换的前两列里——颜色和自定义数据只有半精度，存时刻的话打久了会一顿一顿。
uniform vec3 pale : source_color = vec3(0.80, 0.92, 0.94);
uniform vec3 dark : source_color = vec3(0.40, 0.62, 0.68);
uniform float now = 0.0;
// 在这个时刻以前抛的全不要了。
uniform float cut = 0.0;
uniform float gravity = 9.8;
// 落地后还剩几成往上的速度；0 是落地就摊掉。
uniform float bounce = 0.0;
// 每秒转多少弧度，顺着飞的方向拉长多少。
uniform float spin = 0.0;
uniform float stretch = 0.0;
uniform float roughness = 0.08;
uniform float glow = 0.0;

varying flat float tone;

vec3 turned(vec3 p, vec3 axis, float angle) {
	return p * cos(angle) + cross(axis, p) * sin(angle) + axis * dot(axis, p) * (1.0 - cos(angle));
}

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 speed = INSTANCE_CUSTOM.xyz;
	float big = MODEL_MATRIX[0].x;
	float turned_by = MODEL_MATRIX[0].y;
	float born = MODEL_MATRIX[1].x;
	float age = now - born;
	float life = COLOR.a;
	float ground = COLOR.g;
	tone = COLOR.r;
	// 第几秒碰到地面，弹起来又飞多久。
	float hit = (speed.y + sqrt(max(speed.y * speed.y + 2.0 * gravity * max(from.y - ground, 0.0), 0.0))) / gravity;
	float up = (gravity * hit - speed.y) * bounce;
	float hop = 2.0 * up / gravity;
	float flying = min(age, hit);
	float after = clamp(age - hit, 0.0, hop);
	vec3 at = from + vec3(speed.x, 0.0, speed.z) * (flying + after * 0.35);
	at.y = age < hit ? from.y + speed.y * age - 0.5 * gravity * age * age : ground + up * after - 0.5 * gravity * after * after;
	vec3 pace = vec3(speed.x, age < hit ? speed.y - gravity * age : up - gravity * after, speed.z);
	bool alive = age >= 0.0 && age < life && born >= cut;
	// 摊掉的落地就收，会弹的弹完再收。
	float gone = min(life, hit + (bounce > 0.0 ? hop + 0.08 : 0.05));
	float size = alive ? 1.0 - smoothstep(gone * 0.8, gone, age) : 0.0;
	vec3 axis = normalize(vec3(0.7 * cos(turned_by), 0.45, 0.7 * sin(turned_by)));
	float angle = turned_by * 1.7 + spin * (flying + after * 0.6);
	vec3 p = turned(VERTEX * big, axis, angle);
	vec3 n = turned(NORMAL, axis, angle);
	float fast = length(pace);
	vec3 way = pace / max(fast, 0.001);
	p += way * dot(p, way) * stretch * min(fast * 0.15, 1.5);
	VERTEX = (VIEW_MATRIX * vec4(at + p * size, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
}

void fragment() {
	vec3 color = mix(pale, dark, tone);
	ALBEDO = color;
	EMISSION = color * glow;
	ROUGHNESS = roughness;
	SPECULAR = 0.7;
}
