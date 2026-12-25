shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// 清晨的天。正交镜头没有自然的地平线，所以天是一整块跟着镜头的布景，高度从水天相接处量起，单位是画面高度。
// 镜像镜头里的那一块上下颠倒，倒影就正好从同一条线往下照。
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform float base = 0.0;
uniform vec2 size = vec2(2.0, 2.0);
uniform vec2 drift = vec2(0.0);
uniform float veil = 0.0;
uniform vec3 low : source_color = vec3(1.0, 0.885, 0.76);
uniform vec3 mid : source_color = vec3(0.78, 0.87, 0.89);
uniform vec3 high : source_color = vec3(0.44, 0.67, 0.79);
uniform vec3 top : source_color = vec3(0.25, 0.46, 0.61);
uniform vec3 haze : source_color = vec3(0.87, 0.90, 0.89);

float mist(vec2 p) { return texture(cloud, p).r; }

void fragment() {
	float e = (0.5 - UV.y) * size.y + base;
	float x = (UV.x - 0.5) * size.x;
	vec3 color = mix(low, mid, smoothstep(0.0, 0.15, e));
	color = mix(color, high, smoothstep(0.10, 0.46, e));
	color = mix(color, top, smoothstep(0.42, 1.10, e));
	float streak = mist(vec2(x * 0.10 + drift.x + TIME * 0.0009, e * 0.62)) * 0.6 + mist(vec2(x * 0.29 - TIME * 0.0014 + drift.x, e * 1.7 + 0.3)) * 0.4;
	float band = smoothstep(0.50, 0.70, streak);
	color = mix(color, mix(vec3(1.0, 0.90, 0.80), vec3(0.90, 0.93, 0.95), smoothstep(0.0, 0.5, e)), band * 0.55);
	// 太阳在右前方的雾后面。
	float glow = exp(-length(vec2((x - 0.62) * 0.75, (e - 0.10) * 1.3)) * 1.9);
	color += vec3(1.0, 0.70, 0.40) * glow * 0.95;
	color = mix(color, haze, smoothstep(0.03, -0.06, e) * 0.75);
	// 比白纸亮，色调映射以后才像发光的天。
	ALBEDO = mix(color, haze, veil) * 1.45;
}
