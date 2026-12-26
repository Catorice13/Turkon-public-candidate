shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 一笔挥出去的痕迹。UV.x 是沿笔画走过的米数，UV.y 从根部 0 到锋口 1。
// UV2.x 是酱的浓度：0 为原来的薄水幕，1 为整笔酱。UV2.y 是这一处画下多久了，0 新鲜，1 干透。

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	// 笔毛顺着运动方向拉出的条纹，越靠锋口越厚实，越旧越先从细处断开。
	float hair = noise(vec2(UV.x * 1.5, UV.y * 13.0)) * 0.6 + noise(vec2(UV.x * 5.0, UV.y * 29.0)) * 0.4;
	float thick = hair * 0.7 + smoothstep(0.0, 0.9, UV.y) * 0.62 - UV2.y * 1.1;
	// 起笔处收尖，不留一刀切的直边。
	thick -= 0.7 * (1.0 - smoothstep(0.0, 0.45, UV.x));
	float ink = smoothstep(0.10, 0.22, thick);
	float pool = smoothstep(0.10, 0.75, thick);
	vec3 paint = mix(COLOR.rgb * 0.40, COLOR.rgb, smoothstep(0.0, 0.7, pool));
	// 锋口内侧一道湿亮的反光。
	float shine = smoothstep(0.70, 0.80, UV.y) * (1.0 - smoothstep(0.84, 0.92, UV.y)) * smoothstep(0.45, 0.7, hair) * (1.0 - UV2.y);
	paint = mix(paint, vec3(1.0, 0.95, 0.88), shine * 0.35);
	ALBEDO = mix(COLOR.rgb, paint, UV2.x);
	ALPHA = clamp(mix(COLOR.a, ink, UV2.x), 0.0, 1.0);
}
