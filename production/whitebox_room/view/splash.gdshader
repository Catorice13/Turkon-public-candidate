shader_type spatial;
render_mode cull_disabled;
// 砸到地上溅起来的一圈水冠：几步蹿到顶，水指往外翻，再从薄的地方破开落下去。
// 根部从身子边上冲到伤人的范围为止，水指翻出来也不越过那条线。不透明，靠裁边，镜面水里照得见。
uniform vec3 deep : source_color = vec3(0.17, 0.42, 0.47);
uniform vec3 clear : source_color = vec3(0.56, 0.80, 0.81);
uniform vec3 foam : source_color = vec3(0.96, 0.99, 0.98);
uniform vec3 ink : source_color = vec3(0.070, 0.165, 0.165);
uniform float age = 0.0;
uniform float radius = 1.35;
uniform float tall = 0.5;
uniform float seed = 0.0;
// 往哪边撞的：正对着的那一侧高，背后矮；长度是差多少，0 是四面一样。
uniform vec2 lean = vec2(0.0);
// 果汁、酱汁自己透多少光，背光那面才不发褐；清水是 0。
uniform float juicy = 0.0;
uniform float open[96];

varying vec2 cell;
varying float finger;
varying float clear_way;

float grain(vec2 p) {
	vec2 c = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec4 h = fract(sin(vec4(dot(c, vec2(127.1, 311.7)), dot(c + vec2(1, 0), vec2(127.1, 311.7)), dot(c + vec2(0, 1), vec2(127.1, 311.7)), dot(c + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

// 水指粗细不一，整圈接得上。
float lobe(float turn) {
	return 0.5 + 0.5 * sin(turn * 13.0 + seed * 5.0 + 1.4 * sin(turn * 4.0 + seed));
}

vec3 sheet(float turn, float v) {
	float some = 0.5 + 0.5 * sin(turn * 5.0 - seed * 1.7);
	float part = mix(0.46, 1.0, smoothstep(0.0, 1.0, lobe(turn))) * mix(0.70, 1.0, some);
	vec2 way = vec2(cos(turn), sin(turn));
	part *= 1.0 - length(lean) * (0.5 - 0.5 * dot(way, lean) / max(length(lean), 0.001));
	// 蹿得快，落得慢。
	float t = age < 0.26 ? age / 0.26 : 1.0 + (age - 0.26) / 0.74;
	float rise = t < 1.0 ? 1.0 - (1.0 - t) * (1.0 - t) : 1.0 - pow(t - 1.0, 1.7);
	float foot = mix(0.80, 0.93, 1.0 - pow(1.0 - age, 4.0));
	float r = radius * mix(foot, mix(foot, 0.995, smoothstep(0.0, 0.4, age)), v * v);
	return vec3(way.x * r, v * tall * part * rise, way.y * r);
}

void vertex() {
	float turn = UV.x * TAU;
	cell = UV;
	finger = lobe(turn);
	vec3 here = sheet(turn, UV.y);
	vec3 along = sheet(turn + 0.02, UV.y) - here;
	vec3 up = sheet(turn, UV.y + 0.03) - sheet(turn, UV.y - 0.03);
	VERTEX = here;
	NORMAL = normalize(cross(up, along) + vec3(0.0, 0.0001, 0.0));
	float slot = fract(UV.x) * 96.0;
	int low = int(slot) % 96;
	clear_way = mix(open[low], open[(low + 1) % 96], fract(slot)) - length(here.xz);
}

void fragment() {
	float rough = grain(vec2(cell.x * 92.0, cell.y * 4.0 - age * 3.0)) * 0.6 + grain(vec2(cell.x * 201.0, cell.y * 9.0 - age * 5.0)) * 0.4;
	// 两根水指之间薄，先破；落下去时从上往下散。
	float thin = mix(0.50, 0.0, finger) * smoothstep(0.35, 1.0, cell.y) + smoothstep(0.30, 1.0, age) * mix(0.60, 1.08, cell.y);
	if (rough < thin || clear_way < 0.0) {
		discard;
	}
	float lip = clamp(smoothstep(0.66, 0.98, cell.y + 0.35 * (rough - 0.5)) + (1.0 - smoothstep(thin, thin + 0.12, rough)) * step(0.02, thin), 0.0, 1.0);
	// 水里挑着几道竖的墨。
	float vein = smoothstep(0.62, 0.80, grain(vec2(cell.x * 60.0 + 7.0, cell.y * 1.3))) * (1.0 - cell.y * 0.6);
	vec3 water = mix(deep, clear, clamp(cell.y * 0.80 + 0.25 * rough, 0.0, 1.0));
	water = mix(water, ink, vein * 0.55);
	ALBEDO = mix(water, foam, lip * 0.9);
	EMISSION = foam * lip * (0.14 + 0.34 * juicy) + mix(deep, clear, cell.y) * juicy * (0.35 + 0.45 * cell.y);
	NORMAL = normalize((FRONT_FACING ? NORMAL : -NORMAL) + vec3(rough - 0.5, 0.0, 0.0) * 0.5);
	ROUGHNESS = mix(0.08 + 0.22 * min(juicy * 2.0, 1.0), 0.5, lip);
	SPECULAR = mix(0.7, 0.22, min(juicy * 2.0, 1.0));
}
