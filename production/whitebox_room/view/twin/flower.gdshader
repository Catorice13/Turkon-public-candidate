shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, ambient_light_disabled, fog_disabled;
// 他脚下那朵双色大花：左半粉、右半蓝，一片片都是带切面的厚玻璃。本地 x 是画面的右边，-z 是画面深处。
// 开多少、两种颜色各散了几成由 rebirth.gd 每步给；朝镜头的几片放得更低，不挡住他。
#include "petal.gdshaderinc"
#include "glass.gdshaderinc"
uniform vec3 left_dye : source_color = vec3(1.0, 0.62, 0.75);
uniform vec3 right_dye : source_color = vec3(0.55, 0.76, 1.0);
uniform float size = 1.9;
uniform float open = 1.0;
uniform vec2 gone = vec2(0.0);
uniform float clock = 0.0;
// 一亮：花开到最满那一下。
uniform float flash = 0.0;
varying vec2 leaf;
varying flat vec3 dye;
varying flat float seed;
varying flat float away;

void vertex() {
	float yaw = UV2.x;
	float ring = UV2.y;
	seed = COLOR.g;
	vec3 dir = vec3(cos(yaw), 0.0, -sin(yaw));
	vec3 over = vec3(-dir.z, 0.0, dir.x);
	bool right = dir.x > 0.0;
	away = right ? gone.y : gone.x;
	dye = right ? right_dye : left_dye;
	// 外层先开，里层跟着；每片差一点点。开过头再收回来。
	float t = clamp(open * 1.35 - ring * 0.18 - seed * 0.17, 0.0, 1.0);
	float o = 1.0 - pow(1.0 - t, 3.0) * cos(t * 4.2);
	float front = max(dir.z, 0.0);
	float lean = mix(1.30, ring < 0.5 ? mix(0.30, 0.13, front) : mix(0.86, 0.34, front), o);
	float curl = mix(0.30, ring < 0.5 ? 0.42 : 0.50, o);
	lean += 0.018 * sin(clock * 2.1 + seed * 30.0);
	float far = size * (ring < 0.5 ? 1.0 : 0.70) * mix(0.25, 1.0, smoothstep(0.0, 0.5, t) * 0.6 + o * 0.4);
	// 散的时候往外滑开、抬起来、立着化掉。
	float fly = away * away;
	lean += away * 0.5 * (seed - 0.2);
	float wide = far * 0.265;
	float side = COLOR.r * 2.0 - 1.0;
	float thick = far * 0.050;
	vec3 p = petal(UV.x, UV.y, side, lean, curl, far, wide, 0.34, thick);
	vec3 n = petal_normal(UV.x, UV.y, side, lean, curl, far, wide, 0.34, thick);
	vec3 root = dir * (0.20 + fly * 1.9) + vec3(0.0, 0.03 + 0.02 * ring + fly * 0.5, 0.0);
	VERTEX = root + dir * p.x + vec3(0.0, p.y, 0.0) + over * p.z;
	if (t <= 0.0) {
		VERTEX = vec3(0.0);
	}
	NORMAL = normalize(dir * n.x + vec3(0.0, n.y, 0.0) + over * n.z);
	leaf = UV;
}

void fragment() {
	vec3 cut = facets(vec2(leaf.x * 5.5 + seed * 9.0, leaf.y * 1.7 + seed * 4.0));
	// 从根散到尖的几条筋。
	float vein = smoothstep(0.90, 1.0, abs(cos(leaf.y * 7.5 * (1.0 - 0.25 * leaf.x)))) * (1.0 - smoothstep(0.55, 0.9, leaf.x)) * 0.30;
	vec3 n = normalize(NORMAL + vec3(cut.xy * 0.42, 0.0));
	float border = max(smoothstep(0.80, 0.97, abs(leaf.y)), smoothstep(0.94, 1.0, leaf.x));
	float body = (1.0 - leaf.y * leaf.y) * (1.0 - 0.4 * leaf.x);
	vec3 tint = mix(mix(dye * dye * dye, dye * dye, 0.5), mix(dye, vec3(1.0), 0.08), smoothstep(0.0, 0.95, leaf.x));
	vec4 color = glass(SCREEN_UV, n, VIEW, tint, 0.35 + 0.65 * body, clamp(border + vein + cut.z * 0.30, 0.0, 1.0));
	// 花心透上来的暖光。
	color.rgb += vec3(1.0, 0.86, 0.60) * (0.42 + 0.9 * flash) * exp(-leaf.x * 6.0);
	color.rgb += mix(dye, vec3(1.0), 0.5) * flash * 0.45;
	// 一块切面一块切面地碎掉，从瓣尖碎到根。
	float melt = (cut.x + 0.5) * 0.55 + (cut.y + 0.5) * 0.10 + (1.0 - leaf.x) * 0.35;
	if (melt < away * 1.1 - 0.05) {
		discard;
	}
	color.rgb += mix(dye, vec3(1.0), 0.7) * smoothstep(away * 1.1 + 0.16, away * 1.1 - 0.05, melt) * step(0.01, away) * 0.8;
	ALBEDO = color.rgb;
	ALPHA = color.a * (1.0 - away * 0.5);
}
