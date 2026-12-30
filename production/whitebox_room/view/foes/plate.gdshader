shader_type spatial;
render_mode cull_back, depth_draw_always, shadows_disabled;
// 屏障的水晶片：花生酱色，半透明，看得见后面的身子和眼睛；外沿厚、亮，一眼数得清有几块。
uniform vec3 deep : source_color = vec3(0.60, 0.27, 0.05);
uniform vec3 pale : source_color = vec3(0.98, 0.66, 0.26);
// 裂纹和断面亮起来的颜色。
uniform vec3 hot : source_color = vec3(1.0, 0.90, 0.62);
uniform float body_alpha = 0.26;
uniform float crack_width = 0.022;

varying vec3 spot;
varying flat vec3 side;
varying flat vec4 state;
varying flat float flare;
varying float rim;
varying vec2 off;

void vertex() {
	// 自带数据：x 是只画第几块，0 是整片；y 裂纹多亮；z 划了几道；w 有多实。
	state = INSTANCE_CUSTOM;
	flare = COLOR.a - 1.0;
	off = UV;
	spot = VERTEX;
	side = NORMAL;
	rim = UV2.y;
	float piece = floor(UV2.x + 0.5);
	bool whole = state.x < 0.5;
	bool cut = UV2.y < -0.5;
	if ((whole && cut) || (!whole && abs(piece + 1.0 - state.x) > 0.5)) {
		VERTEX = vec3(0.0);
	}
	rim = cut ? 1.0 : UV2.y;
}

// 第 i 道划痕：斜着的一条，两头细。
float scratch(vec2 p, float i) {
	float turn = 0.75 + i * 1.9;
	vec2 along = vec2(cos(turn), sin(turn));
	vec2 from = p - vec2(0.08 * sin(i * 4.1), 0.10 * cos(i * 2.7));
	float far = abs(dot(from, vec2(-along.y, along.x)) + 0.012 * sin(dot(from, along) * 23.0));
	float ends = 1.0 - smoothstep(0.12, 0.30, abs(dot(from, along)));
	return (1.0 - smoothstep(0.010, 0.024, far)) * ends;
}

void fragment() {
	// 切面之间的明暗拉开一些，远看也是一块块的面。
	float glint = 0.5 + 0.5 * dot(normalize(side * vec3(3.2, 3.2, 1.0)), normalize(vec3(-0.45, 0.70, 0.55)));
	float edge = smoothstep(0.62, 0.96, rim);
	float brink = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float line = min(off.x, off.y);
	float heat = state.y;
	float crack = heat * (1.0 - smoothstep(crack_width * 0.4, crack_width * (1.0 + heat), line));
	float marks = 0.0;
	for (float i = 0.0; i < 3.0; i += 1.0) {
		marks = max(marks, scratch(spot.xy, i) * clamp(state.z - i, 0.0, 1.0));
	}
	vec3 inside = mix(deep, pale, glint * glint);
	ALBEDO = mix(inside, pale, max(edge * 0.7, marks));
	EMISSION = inside * 0.05 + pale * (0.10 * edge + 0.10 * brink + 0.8 * marks) + hot * (1.9 * crack + max(flare, 0.0) * (0.35 + 0.6 * edge));
	// 碎开的块小，画实一点才看得清。
	float solid = state.x > 0.5 ? 0.35 : 0.0;
	ALPHA = clamp(mix(body_alpha + solid + 0.20 * glint * glint, 0.88, max(edge, brink * 0.5)) + 0.6 * max(crack, marks) + 0.3 * flare, 0.0, 1.0) * state.w;
	ROUGHNESS = 0.16;
	SPECULAR = 0.6;
}
