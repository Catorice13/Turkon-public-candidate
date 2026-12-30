shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 撒芝麻的预警：一把分成几格的扇形，空着的那一格什么都不画，那里就是能站的地方。填满时撒出来。
uniform vec3 tint : source_color = vec3(0.86, 0.20, 0.12);
uniform float radius = 10.0;
uniform float start = 0.8;
// 面片半边长，单位米。
uniform float half_size = 10.0;
// 正前方的角度、一格多宽，都是弧度。gap 是空着第几格，从右往左数。
uniform float heading = 0.0;
uniform float cell = 0.45;
uniform float cells = 5.0;
uniform float gap = 1.0;
uniform float progress = 0.0;
uniform float strength = 1.0;
// 从正 X 方向起每隔一份角度量一次到墙有多远，墙后面的一段不画。
uniform float open[96];

varying vec2 at;

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
}

float covered(float which) {
	return step(-0.5, which) * step(which, cells - 0.5) * step(0.5, abs(which - gap));
}

void fragment() {
	float r = length(at);
	float angle = atan(at.y, at.x);
	float slot = fract(angle / TAU + 1.0) * 96.0;
	int low = int(slot) % 96;
	float limit = min(radius, mix(open[low], open[(low + 1) % 96], fract(slot)));
	float place = (mod(heading - angle + PI, TAU) - PI) / cell + cells * 0.5;
	float which = floor(place);
	float inside = covered(which) * step(start, r) * step(r, limit);
	// 只在挨着空地的那一侧描边，离边多远按米算，远处近处一样粗。
	float right = mix(9.0, (place - which) * cell * r, 1.0 - covered(which - 1.0));
	float left = mix(9.0, (which + 1.0 - place) * cell * r, 1.0 - covered(which + 1.0));
	float rim = 1.0 - smoothstep(0.045, 0.08, min(left, right));
	float filled = step(r, start + (limit - start) * progress);
	ALBEDO = tint;
	ALPHA = strength * inside * (rim * 0.85 + 0.08 + 0.24 * filled);
}
