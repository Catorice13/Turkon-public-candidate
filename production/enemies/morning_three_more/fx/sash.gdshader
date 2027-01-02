shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// 春卷甩出去的那条面皮：顺着十四个点的骨架铺开，立着、斜着、打着卷，边上薄、干、带点焦黄。
uniform vec4 spine[14];
uniform float long = 0.5;
uniform float wide = 0.46;
uniform vec3 pale : source_color = vec3(0.965, 0.920, 0.820);
uniform vec3 tan_ : source_color = vec3(0.840, 0.745, 0.570);
uniform vec3 toast : source_color = vec3(0.690, 0.500, 0.290);
uniform float flash = 0.0;
uniform float ice = 0.0;

varying vec2 lane;
varying float fold;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

vec3 along(float t) {
	float x = clamp(t, 0.0, 1.0) * 13.0;
	int k = min(int(x), 12);
	float f = x - float(k);
	vec3 a = spine[max(k - 1, 0)].xyz, b = spine[k].xyz, c = spine[k + 1].xyz, d = spine[min(k + 2, 13)].xyz;
	return 0.5 * (2.0 * b + (c - a) * f + (2.0 * a - 5.0 * b + 4.0 * c - d) * f * f + (3.0 * b - a - 3.0 * c + d) * f * f * f);
}

vec3 sheet(float t, float v) {
	vec3 at = along(t);
	vec3 way = along(t + 0.02) - along(t - 0.02);
	way = normalize(way + vec3(0.0001, 0.0, 0.0));
	// 立着的时候宽边竖起来，落在地上就自己躺平。
	vec3 flat_side = normalize(cross(vec3(0.0, 1.0, 0.0), way) + vec3(0.0001, 0.0, 0.0001));
	vec3 tall_side = normalize(cross(way, flat_side));
	float stand = smoothstep(0.06, 0.30, at.y - spine[0].y + 0.50);
	float twist = mix(0.0, 0.95 + 0.55 * sin(t * 5.0 + 0.8), stand);
	vec3 side = flat_side * cos(twist) + tall_side * sin(twist);
	vec3 up = cross(way, side);
	float w = wide * mix(0.52, 1.0, smoothstep(0.0, 0.22, t)) * mix(1.0, 0.72, smoothstep(0.80, 1.0, t)) * mix(0.80, 1.0, smoothstep(0.3, 1.2, long));
	float pleat = 0.020 * sin(v * 9.0 + 2.0 * sin(t * 6.0)) + 0.030 * v * v * 4.0;
	return at + side * v * w + up * pleat;
}

void vertex() {
	float t = VERTEX.x;
	float v = VERTEX.z;
	lane = vec2(t, v);
	vec3 here = sheet(t, v);
	vec3 a = sheet(t + 0.01, v) - sheet(t - 0.01, v);
	vec3 b = sheet(t, v + 0.06) - sheet(t, v - 0.06);
	fold = sin(v * 9.0 + 2.0 * sin(t * 6.0));
	VERTEX = here;
	NORMAL = normalize(cross(b, a) + vec3(0.0, 0.0001, 0.0));
}

void fragment() {
	float s = lane.x * long;
	float a = abs(lane.y) * 2.0;
	float torn = noise(vec2(s * 9.0, sign(lane.y) * 3.0)) * 0.10;
	if (a > 1.0 - torn || lane.x > 1.0 - 0.05 * noise(vec2(lane.y * 9.0, 2.0))) {
		discard;
	}
	if (FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float cloud = noise(vec2(s * 4.0, lane.y * 5.0)) * 0.6 + noise(vec2(s * 11.0, lane.y * 13.0)) * 0.4;
	vec3 color = mix(tan_, pale, smoothstep(0.15, 0.70, cloud));
	color = mix(color, toast, 0.55 * smoothstep(0.66, 0.84, noise(vec2(s * 6.0 + 9.0, lane.y * 7.0))));
	color = mix(color, toast, 0.45 * smoothstep(0.72, 1.0, a + torn));
	color = mix(color, tan_ * 0.82, 0.35 * smoothstep(-0.55, -0.95, fold));
	color = mix(color, vec3(0.36, 0.66, 0.82), 0.62 * ice);
	ALBEDO = mix(color, vec3(1.0, 0.96, 0.86), 0.45 * flash);
	// 薄皮透光，背着光的那面也不发黑。
	BACKLIGHT = color * 0.55;
	EMISSION = color * 0.10 + vec3(1.0, 0.92, 0.78) * 0.45 * flash;
	ROUGHNESS = mix(0.72, 0.2, ice);
	SPECULAR = 0.35;
}
