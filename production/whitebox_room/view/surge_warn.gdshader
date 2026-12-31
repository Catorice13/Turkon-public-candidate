shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 怒涛出手前的提示：浪会扫过的地方铺淡红、一排排箭头往前走，缺口那条路整条空着。浪一起来就收掉。
uniform vec3 tint : source_color = vec3(0.86, 0.20, 0.12);
// 面片的长宽，单位米。x 横着，z 顺着浪走的方向。
uniform vec2 size = vec2(24.0, 20.0);
// 两层各自的缺口正中和一半宽，相对面片中心。
uniform vec2 gaps = vec2(0.0);
uniform float half_gap = 1.7;
uniform float progress = 0.0;
uniform float presence = 1.0;
uniform float clock = 0.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xz * size;
}

void fragment() {
	float off = max(abs(at.x - gaps.x), abs(at.x - gaps.y)) - half_gap;
	float gone = at.y + size.y * 0.5;
	float lane = step(0.0, off);
	float rim = lane * (1.0 - smoothstep(0.07, 0.11, off));
	// 箭头：每两米一排，尖朝前。
	float saw = fract((gone - clock * 6.0 + abs(fract(at.x / 1.6) - 0.5) * 1.3) / 2.2);
	float mark = smoothstep(0.80, 0.84, saw) * smoothstep(1.0, 0.96, saw);
	float near = 1.0 - smoothstep(0.0, 1.0, gone / size.y);
	float front = step(gone, progress * size.y);
	ALBEDO = tint;
	ALPHA = presence * lane * (0.05 + 0.10 * front + mark * (0.10 + 0.34 * near) + rim * 0.85);
}
