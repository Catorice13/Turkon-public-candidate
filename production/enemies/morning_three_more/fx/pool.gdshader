shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 潜水肉夹馍底下那一小片水。边是笔毛扫出来的破边，积着一圈深色；里头深，飘着几道天光。
// 游的时候头前顶出一道弧，身后拖两道越分越开的水纹；停住以后水纹一圈圈往里收，快冲出来时中间鼓亮。没有伤害，不用红。
uniform vec3 deep : source_color = vec3(0.085, 0.18, 0.205);
uniform vec3 clear : source_color = vec3(0.27, 0.43, 0.45);
uniform vec3 pale : source_color = vec3(0.90, 0.95, 0.93);
uniform vec3 ink : source_color = vec3(0.08, 0.15, 0.16);
uniform float half_size = 2.6;
uniform float radius = 1.5;
uniform float strength = 1.0;
uniform float beat = 0.0;
uniform vec2 way = vec2(0.0, 1.0);
uniform float wake = 0.0;
uniform float lurk = 0.0;

varying vec2 at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
}

void fragment() {
	float r = length(at);
	vec2 out_way = at / max(r, 0.001);
	float rag = noise(out_way * 2.3 + beat * 0.16) * 0.55 + noise(out_way * 7.0 - beat * 0.11) * 0.45;
	float edge = radius * mix(0.80, 1.06, rag);
	float body = 1.0 - smoothstep(edge * 0.62, edge, r);
	float rim = smoothstep(edge * 0.62, edge * 0.86, r) * (1.0 - smoothstep(edge * 0.90, edge, r));
	// 顺着屏幕横着的几道天光。
	vec2 up = normalize(INV_VIEW_MATRIX[1].xz + vec2(0.0001, 0.0));
	vec2 s = vec2(dot(at, vec2(-up.y, up.x)), dot(at, up));
	float band = noise(vec2(s.x * 1.1 + beat * 0.3, s.y * 5.5 + 0.35 * sin(s.x * 2.6 + beat * 1.7)));
	float sky = smoothstep(0.56, 0.76, band);
	vec3 color = mix(deep, clear, 0.25 + 0.45 * sky + 0.25 * smoothstep(0.2, 1.0, r / radius));
	color = mix(color, ink, rim * 0.45);
	float alpha = body * 0.90;
	// 停住以后水纹往里收，越收越急。
	float rings = sin(r * 13.0 + beat * mix(4.0, 15.0, lurk) + rag * 1.5);
	float line = smoothstep(0.80, 0.97, rings) * smoothstep(radius * 1.05, radius * 0.3, r) * (0.25 + 0.55 * lurk) * (1.0 - wake);
	// 头前一道弧，身后两道斜着分开的水纹。
	vec2 fore = normalize(way);
	float along = dot(at, fore);
	float aside = abs(dot(at, vec2(-fore.y, fore.x)));
	float ragged = 0.05 * (noise(at * 5.0 + beat) - 0.5);
	float bow = 1.0 - smoothstep(0.018, 0.055, abs(length(vec2(aside * 0.82, along)) - 0.74 + ragged));
	bow *= smoothstep(0.05, 0.55, along);
	float behind = clamp(0.35 - along, 0.0, 3.0);
	float arms = 1.0 - smoothstep(0.015, 0.050 + 0.02 * behind, abs(aside - 0.58 - 0.30 * behind + ragged));
	arms += 0.6 * (1.0 - smoothstep(0.012, 0.040, abs(aside - 0.36 - 0.34 * behind + ragged * 1.4)));
	arms *= step(0.02, behind) * smoothstep(2.6, 0.5, behind) * smoothstep(0.30, 0.62, noise(vec2(behind * 4.0 - beat * 2.0, aside * 6.0)) + 0.18);
	line = max(line, max(bow, arms) * wake * 0.85);
	float swell = smoothstep(0.80, 1.0, lurk) * (1.0 - smoothstep(0.0, radius * 0.60, r));
	color = mix(color, pale, clamp(max(line, swell * 0.35), 0.0, 1.0));
	ALBEDO = color;
	ALPHA = strength * clamp(max(alpha, line * 0.9), 0.0, 1.0) * (1.0 - smoothstep(half_size * 0.86, half_size * 0.99, r));
}
