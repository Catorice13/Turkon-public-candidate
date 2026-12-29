shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 冲击波：两条亮边就是判定的内外沿，中间铺一层淡色。环里和环外什么都不画，因为那里都安全。
uniform vec3 tint : source_color = vec3(0.86, 0.20, 0.12);
uniform float radius = 1.0;
uniform float band = 0.35;
// 面片半边长，单位米。
uniform float half_size = 2.0;
uniform float strength = 1.0;
// 从正 X 方向起每隔一份角度量一次到墙有多远，墙后面的一段不画。
uniform float open[96];

varying vec2 at;

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
}

void fragment() {
	float r = length(at);
	float turn = fract(atan(at.y, at.x) / TAU + 1.0) * 96.0;
	int low = int(turn) % 96;
	float limit = mix(open[low], open[(low + 1) % 96], fract(turn));
	float soft = max(fwidth(r), 0.01);
	float off = abs(r - radius);
	float half_band = band * 0.5;
	float body = 1.0 - smoothstep(half_band - soft, half_band + soft, off);
	float rim = body * smoothstep(half_band - 0.075 - soft, half_band - 0.045, off);
	ALBEDO = tint * (1.0 + 0.25 * rim);
	ALPHA = strength * (rim * 0.92 + body * 0.30) * (1.0 - smoothstep(limit - 0.05, limit, r));
}
