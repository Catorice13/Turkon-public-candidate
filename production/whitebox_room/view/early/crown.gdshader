shader_type spatial;
render_mode unshaded, depth_draw_always, cull_disabled, shadows_disabled;
// 血怒三角冠：头顶凝出来的一圈红糖，五个尖。血更少时更大，糖浆顺着往下滴；回血就化掉。
uniform vec3 deep : source_color = vec3(0.34, 0.125, 0.04);
uniform vec3 amber : source_color = vec3(0.80, 0.42, 0.13);
uniform vec3 shine : source_color = vec3(1.0, 0.88, 0.66);
uniform float grown = 1.0;
// 0 是小冠，1 是大冠。
uniform float fury = 0.0;
uniform float clock = 0.0;
varying vec2 cell;
varying float tall_at;

float tip(float u) { return pow(1.0 - abs(fract(u * 5.0) * 2.0 - 1.0), 1.15); }

vec3 ring(float u, float v) {
	float turn = u * TAU;
	float peak = tip(u);
	float high = 0.055 + peak * mix(0.105, 0.155, fury);
	// 往下挂的糖浆，几处长、几处短，慢慢鼓起来又缩回去。
	float drip = pow(max(sin(u * TAU * 4.0 + 1.3) * 0.5 + sin(u * TAU * 7.0) * 0.5, 0.0), 3.0) * (0.10 + 0.05 * sin(clock * 2.3 + u * 30.0)) * fury;
	float k = v * 6.0;
	float up = k < 2.0 ? k / 2.0 : (k > 4.0 ? (6.0 - k) / 2.0 : 1.0);
	float deepness = clamp((k - 2.0) / 2.0, 0.0, 1.0);
	float y = mix(-drip * (1.0 - deepness * 0.7), high, up) * mix(0.25, 1.0, grown) - (1.0 - grown) * 0.10;
	float r = mix(0.150, 0.185, fury) - deepness * 0.036 + 0.020 * up + (1.0 - grown) * 0.03;
	return vec3(cos(turn) * r, y, sin(turn) * r);
}

void vertex() {
	cell = UV;
	VERTEX = ring(UV.x, UV.y);
	vec3 along = ring(UV.x + 0.004, UV.y) - ring(UV.x - 0.004, UV.y);
	vec3 up = ring(UV.x, min(UV.y + 0.05, 1.0)) - ring(UV.x, max(UV.y - 0.05, 0.0));
	NORMAL = normalize(cross(up, along) + vec3(0.0, 0.0002, 0.0));
	tall_at = VERTEX.y;
}

void fragment() {
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	float edge = 1.0 - abs(n.z);
	float thin = smoothstep(0.0, 0.20, tall_at);
	vec3 color = mix(deep, amber, clamp(0.25 + 0.65 * thin + 0.25 * n.y, 0.0, 1.0));
	// 糖是透的：薄的地方亮，里面有几道拉丝。
	color += amber * 0.22 * smoothstep(0.4, 1.0, sin(cell.x * 90.0 + tall_at * 60.0)) * thin;
	vec3 away = reflect(-VIEW, n);
	color += shine * pow(max(dot(away, normalize(vec3(-0.4, 0.8, 0.45))), 0.0), 26.0) * 0.95;
	color = mix(color, deep * 0.55, smoothstep(0.72, 0.97, edge) * 0.7);
	ALBEDO = color;
	ALPHA = 0.93 * smoothstep(0.0, 0.25, grown);
}
