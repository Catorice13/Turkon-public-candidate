shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// 倒挂在天上的港城。顶点色的透明度是远近，越远越淡；靠根部的地方化进云里。
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform vec3 haze : source_color = vec3(0.87, 0.90, 0.89);
uniform vec3 air : source_color = vec3(0.60, 0.73, 0.79);
uniform vec3 sun = vec3(0.75, 0.2, -0.4);
uniform float veil = 0.0;
varying vec3 here;
varying vec3 face;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }

void vertex() {
	here = VERTEX;
	face = NORMAL;
}

void fragment() {
	float near = COLOR.a;
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float lit = clamp(dot(normalize(face), normalize(sun)), 0.0, 1.0);
	// 背光面冷而暗，朝太阳的一面镀一层金。
	vec3 color = base * vec3(0.30, 0.40, 0.48) + base * vec3(1.55, 1.18, 0.78) * lit;
	// 窗格：天亮了，还有些灯没关。
	vec2 q = vec2(abs(face.x) > abs(face.z) ? here.z : here.x, here.y);
	vec2 grid = q / vec2(0.0125, 0.0165);
	vec2 cell = floor(grid);
	vec2 f = fract(grid);
	float blur = max(fwidth(grid.x), fwidth(grid.y));
	float pane = step(0.18, f.x) * step(f.x, 0.82) * step(0.22, f.y) * step(f.y, 0.80);
	pane = mix(pane, 0.4, smoothstep(0.45, 1.1, blur)) * step(abs(face.y), 0.5);
	float on = step(0.88, hash(cell + floor(here.z * 9.0)));
	color = mix(color, color * 0.72 + vec3(0.10, 0.15, 0.18) * lit, pane * 0.8);
	color += vec3(1.0, 0.70, 0.36) * pane * on * 0.45 * near;
	// 根部在云里，越往根部越淡。
	float root = smoothstep(0.02, -0.22, here.y + (texture(cloud, here.xy * vec2(0.35, 0.2) + vec2(TIME * 0.002, 0.0)).r - 0.5) * 0.22);
	vec3 far = mix(air, haze, 0.35);
	color = mix(far, color, mix(0.22, 0.96, near));
	ALBEDO = mix(color, haze, veil) * 1.35;
	ALPHA = root * (1.0 - veil) * mix(0.75, 1.0, near);
}
