shader_type spatial;
render_mode cull_disabled;
// 大鱼破水时拔起来的水柱：根上粗、腰上细，顶上散成一绺一绺的水，竖着挂几道墨。蹿得快，随后从上往下断开、塌回去。
// 和 splash.gdshader 的水冠是同一种水。没有伤害，不用红。
uniform vec3 deep : source_color = vec3(0.20, 0.40, 0.44);
uniform vec3 clear : source_color = vec3(0.60, 0.79, 0.79);
uniform vec3 foam : source_color = vec3(0.96, 0.985, 0.975);
uniform vec3 ink : source_color = vec3(0.070, 0.165, 0.175);
uniform float age = 0.0;
uniform float radius = 0.6;
uniform float tall = 2.5;
uniform float seed = 0.0;

varying vec2 cell;
varying float finger;

float grain(vec2 p, float wrap) {
	vec2 c = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	float next = mod(c.x + 1.0, wrap);
	c.x = mod(c.x, wrap);
	vec4 h = fract(sin(vec4(dot(c, vec2(127.1, 311.7)), dot(vec2(next, c.y), vec2(127.1, 311.7)), dot(c + vec2(0, 1), vec2(127.1, 311.7)), dot(vec2(next, c.y + 1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

float lobe(float turn) {
	return 0.5 + 0.5 * sin(turn * 11.0 + seed * 5.0 + 1.5 * sin(turn * 3.0 + seed));
}

vec3 sheet(float turn, float v) {
	float part = mix(0.50, 1.0, lobe(turn)) * mix(0.78, 1.0, 0.5 + 0.5 * sin(turn * 4.0 - seed * 1.7));
	float t = age < 0.30 ? age / 0.30 : 1.0 + (age - 0.30) / 0.70;
	float rise = t < 1.0 ? 1.0 - (1.0 - t) * (1.0 - t) : 1.0 - pow(t - 1.0, 2.0);
	float waist = mix(1.0, 0.50, smoothstep(0.0, 0.42, v));
	float flare = pow(v, 2.6) * mix(0.18, 1.05, smoothstep(0.05, 0.95, age));
	float r = radius * (waist + flare) * mix(0.72, 1.0, smoothstep(0.0, 0.2, age)) * (1.0 + 0.10 * sin(turn * 7.0 + v * 5.0 + seed));
	// 梢头往外翻着落。
	float high = v * part - 0.55 * pow(v, 3.0) * smoothstep(0.35, 1.0, age);
	return vec3(cos(turn) * r, max(high, 0.0) * tall * rise, sin(turn) * r);
}

void vertex() {
	float turn = atan(VERTEX.z, VERTEX.x);
	float v = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	cell = vec2(turn / TAU + 0.5, v);
	finger = lobe(turn);
	vec3 here = sheet(turn, v);
	vec3 along = sheet(turn + 0.03, v) - here;
	vec3 up = sheet(turn, v + 0.03) - sheet(turn, v - 0.03);
	VERTEX = here;
	NORMAL = normalize(cross(up, along) + vec3(0.0, 0.0001, 0.0));
}

void fragment() {
	// 竖着拉长的水丝。
	float rough = grain(vec2(cell.x * 34.0, cell.y * 3.2 - age * 3.4), 34.0) * 0.62 + grain(vec2(cell.x * 86.0, cell.y * 8.0 - age * 6.0), 86.0) * 0.38;
	float thin = mix(0.58, 0.06, finger) * smoothstep(0.18, 0.95, cell.y) + smoothstep(0.34, 1.0, age) * mix(0.40, 1.15, cell.y) + 0.20;
	if (rough < thin) {
		discard;
	}
	float torn = 1.0 - smoothstep(thin, thin + 0.14, rough);
	float lip = clamp(torn * 0.85 + smoothstep(0.72, 1.0, cell.y + 0.3 * (rough - 0.5)) + smoothstep(0.10, 0.0, cell.y) * 0.7, 0.0, 1.0);
	float vein = smoothstep(0.60, 0.80, grain(vec2(cell.x * 22.0 + 5.0, cell.y * 1.4 + seed), 22.0)) * (1.0 - cell.y * 0.5);
	vec3 water = mix(deep, clear, clamp(cell.y * 0.65 + 0.55 * rough - 0.05, 0.0, 1.0));
	water = mix(water, ink, vein * 0.50);
	ALBEDO = mix(water, foam, lip * 0.92);
	EMISSION = foam * lip * 0.15;
	NORMAL = normalize((FRONT_FACING ? NORMAL : -NORMAL) + vec3(rough - 0.5, 0.0, 0.0) * 0.6);
	ROUGHNESS = mix(0.10, 0.5, lip);
	SPECULAR = 0.65;
}
