shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 单向走廊地上流动的箭头。UV.y 从 0 到 1 是前进方向，长度由 reach 给出（米）。
uniform vec3 tint : source_color = vec3(0.10, 0.52, 0.56);
uniform float reach = 8.0;
uniform float width = 2.4;

void fragment() {
	float across = abs(UV.x - 0.5) * width;
	float along = UV.y * reach + across * 0.9 - TIME * 1.1;
	float f = abs(fract(along / 1.5) - 0.5) * 1.5;
	float stripe = 1.0 - smoothstep(0.16, 0.22, f);
	float edge = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.92, UV.y) * (1.0 - smoothstep(width * 0.36, width * 0.46, across));
	ALBEDO = tint;
	ALPHA = stripe * edge * 0.75;
}
