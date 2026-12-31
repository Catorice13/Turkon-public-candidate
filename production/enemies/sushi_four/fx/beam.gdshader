shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front, shadows_disabled, fog_disabled;
// 打在芒果身上的那束聚光，从上面罩下来，中间亮、两边化开，越往下越淡。UV.y 从上到下。
uniform float strength = 1.0;
uniform vec3 tint : source_color = vec3(1.0, 0.80, 0.46);

void fragment() {
	float face = abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = tint * strength * 0.13 * pow(face, 2.6) * smoothstep(0.05, 0.60, UV.y) * smoothstep(1.0, 0.70, UV.y);
}
