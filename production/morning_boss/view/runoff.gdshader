shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 从石沿缺口漫出去、从竹笕口落下来的一片水。UV.y 从上到下，UV.x 横着。
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform vec3 tint : source_color = vec3(0.80, 0.89, 0.90);
uniform vec3 body : source_color = vec3(0.42, 0.55, 0.57);
uniform float speed = 0.55;
uniform float wide = 1.0;
uniform float amount = 1.0;

void fragment() {
	// 越往下落得越快，花纹拉得越长。
	float fall = sqrt(UV.y + 0.04);
	float a = texture(cloud, vec2(UV.x * wide * 0.55, fall * 0.42 - TIME * speed)).r;
	float b = texture(cloud, vec2(UV.x * wide * 1.6 + 0.4, fall * 0.60 - TIME * speed * 1.5)).r;
	float streak = smoothstep(0.42, 0.72, a * 0.6 + b * 0.4);
	float side = smoothstep(0.0, 0.10 / wide, UV.x) * smoothstep(0.0, 0.10 / wide, 1.0 - UV.x);
	float torn = smoothstep(0.0, 0.25, side + (b - 0.55) * 0.9 * UV.y);
	float foot = smoothstep(0.72, 1.0, UV.y);
	ALBEDO = mix(body, tint, clamp(streak + foot * 0.7 * a * 1.6 + (1.0 - smoothstep(0.0, 0.10, UV.y)) * 0.55, 0.0, 1.0));
	ALPHA = clamp((0.30 + 0.62 * streak + 0.35 * foot) * side * torn * amount, 0.0, 0.92);
}
