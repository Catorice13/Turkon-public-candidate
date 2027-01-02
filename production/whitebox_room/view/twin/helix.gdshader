shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled, ambient_light_disabled, fog_disabled;
// 两条玻璃光带绕着他往上盘。网格是 strokes.gd 的那块布：UV.x 沿着走，UV.y 横过去。
#include "glass.gdshaderinc"
uniform vec3 dye : source_color = vec3(1.0, 0.62, 0.75);
uniform float phase = 0.0;
// 头和尾各爬到几成高。
uniform float head = 1.0;
uniform float tail = 0.0;
uniform float clock = 0.0;
uniform float tall = 2.7;
varying vec2 along;

vec3 path(float k) {
	float turn = phase + k * 11.5 + clock * 2.4;
	float r = mix(1.05, 0.42, smoothstep(0.0, 0.85, k)) * (1.0 + 0.06 * sin(k * 19.0 + clock * 3.0));
	return vec3(cos(turn) * r, 0.05 + tall * k, sin(turn) * r);
}

void vertex() {
	float s = UV.x;
	float k = mix(tail, head, s);
	vec3 here = path(k);
	vec3 way = normalize(path(k + 0.01) - path(k - 0.01));
	vec3 out_way = normalize(vec3(here.x, 0.0, here.z));
	vec3 across = normalize(cross(way, out_way));
	// 两头收尖，中间宽，像一片拉得很长的花瓣。
	float wide = 0.15 * pow(max(sin(PI * pow(s, 1.5)), 0.0), 0.65) * smoothstep(0.0, 0.12, head - tail);
	float v = UV.y * 2.0 - 1.0;
	VERTEX = here + across * v * wide + out_way * (1.0 - v * v) * wide * 0.35;
	NORMAL = normalize(out_way + across * v * 0.9);
	along = vec2(s, v);
}

void fragment() {
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 cut = facets(vec2(along.x * 22.0, along.y * 1.1));
	n = normalize(n + vec3(cut.xy * 0.35, 0.0));
	float border = smoothstep(0.66, 0.96, abs(along.y));
	vec4 color = glass(SCREEN_UV, n, VIEW, mix(dye * dye, mix(dye, vec3(1.0), 0.25), along.x), 1.0 - abs(along.y), clamp(border + cut.z * 0.25, 0.0, 1.0));
	color.rgb += mix(dye, vec3(1.0), 0.6) * smoothstep(0.75, 1.0, along.x) * 0.5;
	ALBEDO = color.rgb;
	ALPHA = color.a * smoothstep(0.0, 0.10, along.x) * smoothstep(0.0, 0.05, head - tail);
}
