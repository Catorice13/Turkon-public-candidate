shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, ambient_light_disabled, fog_disabled;
// 双生轮转的一道浪：一圈往外卷的厚玻璃水。圆心、半径和环宽就是规则里的那一圈，两条脚线正好落在判定的内外沿。
// 里面缓、外面陡，浪尖往外翻成一道唇，唇底下是空的，看得出厚度。
#include "glass.gdshaderinc"
uniform vec3 dye : source_color = vec3(1.0, 0.64, 0.77);
uniform float radius = 1.0;
uniform float band = 1.5;
uniform float tall = 0.45;
uniform float clock = 0.0;
// 走完了，矮下去几成。
uniform float gone = 0.0;
// 这间房的镜面反射；没有镜面时用一点天色顶上。
uniform sampler2D mirror : repeat_disable, filter_linear, hint_default_black;
uniform float mirror_zoom = 1.2;
uniform float mirrored = 0.0;
varying vec2 at;
varying float s;
varying float high;

const vec2 SHAPE[10] = vec2[10](vec2(-1.0, 0.0), vec2(-0.64, 0.13), vec2(-0.24, 0.48), vec2(0.08, 0.86), vec2(0.36, 1.0), vec2(0.64, 0.88), vec2(0.60, 0.62), vec2(0.50, 0.36), vec2(0.64, 0.12), vec2(1.0, 0.0));

vec2 profile(float t) {
	float k = clamp(t, 0.0, 1.0) * 9.0;
	int i = min(int(k), 8);
	float f = k - float(i);
	vec2 a = SHAPE[max(i - 1, 0)];
	vec2 b = SHAPE[i];
	vec2 c = SHAPE[i + 1];
	vec2 d = SHAPE[min(i + 2, 9)];
	return 0.5 * (2.0 * b + (c - a) * f + (2.0 * a - 5.0 * b + 4.0 * c - d) * f * f + (3.0 * b - a - 3.0 * c + d) * f * f * f);
}

// 浪尖一段高一段低，缓缓地滚。圈大了以后再加几道更密的，近看仍然有起伏。
float lump(float turn) {
	float more = smoothstep(4.0, 12.0, radius);
	return 1.0 + 0.13 * sin(turn * 7.0 + clock * 2.6) + 0.09 * sin(turn * 17.0 - clock * 3.7) + more * (0.10 * sin(turn * 53.0 + clock * 4.1) + 0.07 * sin(turn * 97.0 - clock * 3.0));
}

vec3 place(float turn, float t) {
	vec2 q = profile(t);
	float l = lump(turn);
	// 高的地方唇翻得更出去。
	float across = q.x + (l - 1.0) * 0.5 * q.y * (1.0 - q.y * 0.3);
	float r = radius + clamp(across, -1.0, 1.0) * band * 0.5;
	return vec3(cos(turn) * r, 0.02 + tall * l * max(q.y, 0.0) * (1.0 - gone), sin(turn) * r);
}

void vertex() {
	float turn = UV.x * TAU;
	s = UV.y;
	vec3 here = place(turn, s);
	vec3 up = place(turn, min(s + 0.02, 1.0)) - place(turn, max(s - 0.02, 0.0));
	vec3 along = place(turn + 0.004, s) - place(turn - 0.004, s);
	VERTEX = here;
	NORMAL = normalize(cross(along, up));
	at = here.xz;
	high = max(profile(s).y, 0.0);
}

void fragment() {
	float turn = atan(at.y, at.x);
	float way = turn * radius;
	// 玻璃里一绺绺顺着浪卷上来的厚薄。
	float flute = sin(way * 5.2 + sin(s * 5.0 + clock * 2.0) * 1.1) * 0.5 + sin(way * 11.7 - clock * 2.3 + s * 6.0) * 0.3;
	vec3 cut = facets(vec2(way * 1.15, s * 3.1 - clock * 0.9));
	vec3 tangent = normalize((VIEW_MATRIX * vec4(-sin(turn), 0.0, cos(turn), 0.0)).xyz);
	vec3 n = normalize(NORMAL + tangent * (flute * 0.26 + cut.x * 0.30) + vec3(0.0, cut.y * 0.22, 0.0));
	float body = smoothstep(0.02, 0.75, high);
	// 脚边深，往上透，唇边近白。
	vec3 tint = mix(dye * dye * 0.9, mix(dye, vec3(1.0), 0.18), smoothstep(0.05, 0.9, high));
	float lip = smoothstep(0.055, 0.0, abs(s - 0.535)) * 0.95;
	float foot = smoothstep(0.035, 0.008, 1.0 - s) * 0.75 + smoothstep(0.03, 0.006, s) * 0.35;
	vec4 color = glass(SCREEN_UV, n, VIEW, tint, 1.0 - 0.45 * high, clamp(lip + foot + cut.z * 0.16 * body, 0.0, 1.0));
	// 镜面：朝天的那一面照出这间房的天和人。
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	float shine = mix(0.16, 0.72, pow(1.0 - facing, 2.2));
	vec2 uv = (vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) - 0.5) / mirror_zoom + 0.5 + vec2(n.x, n.y) * 0.07;
	vec3 sky = mix(mix(vec3(0.74, 0.82, 0.86), vec3(1.0), 0.5 + 0.5 * n.y) * 0.72, textureLod(mirror, clamp(uv, vec2(0.002), vec2(0.998)), 0.0).rgb, mirrored);
	color.rgb = mix(color.rgb, sky * mix(vec3(1.0), dye, 0.35) + dye * 0.06, shine * 0.55);
	// 翻出来的唇底下暗一道，厚度就出来了。
	color.rgb *= 1.0 - 0.38 * smoothstep(0.56, 0.68, s) * (1.0 - smoothstep(0.80, 0.97, s));
	float melt = speck(floor(at * 9.0)) * 0.6 + speck(floor(at * 21.0)) * 0.4;
	if (melt < gone * 1.05) {
		discard;
	}
	ALBEDO = color.rgb;
	ALPHA = clamp(color.a + 0.10, 0.0, 1.0);
}
