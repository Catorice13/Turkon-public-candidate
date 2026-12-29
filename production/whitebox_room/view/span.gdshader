shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 一段有粗细的线，两头是圆的，和判定用的是同一段、同一个粗细。填满时出手。
uniform vec3 tint : source_color = vec3(0.86, 0.20, 0.12);
// 两端，单位米，相对面片中心；half_size 是面片半边长。
uniform vec2 from = vec2(0.0);
uniform vec2 to = vec2(0.0, 1.0);
uniform vec2 half_size = vec2(1.0);
// 两端各有多粗（半宽），中间渐变。
uniform vec2 half_widths = vec2(0.6);
uniform float progress = 0.0;
// 真：从中间往两头填。假：从 from 填到 to。
uniform bool from_middle = false;
uniform float presence = 1.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
}

void fragment() {
	vec2 way = to - from;
	float along = clamp(dot(at - from, way) / max(dot(way, way), 0.0001), 0.0, 1.0);
	float off = distance(at, from + way * along);
	float half_width = mix(half_widths.x, half_widths.y, along);
	float soft = max(fwidth(off), 0.01);
	float inside = 1.0 - smoothstep(half_width - soft, half_width + soft, off);
	float rim = inside * smoothstep(half_width - 0.085 - soft, half_width - 0.05, off);
	float filled = step(from_middle ? abs(along * 2.0 - 1.0) : along, progress);
	ALBEDO = tint;
	ALPHA = presence * (rim * 0.9 + inside * (0.07 + 0.28 * filled));
}
