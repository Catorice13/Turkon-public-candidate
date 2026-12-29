shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 长条横扫的范围和转速：外沿一圈是够得到的地方，跟着长条走。搓的时候前面两片渐淡的扇形指出往哪边转；
// 转起来以后，后面拖出两片残影，越快拖得越长，整个圈也越来越红。判定是长条本身，残影和底色只是提示。
uniform vec3 tint : source_color = vec3(0.86, 0.20, 0.12);
uniform float radius = 3.4;
uniform float half_size = 4.0;
// 长条一头现在的角度，另一头差半圈。turn 是 1 或 -1，lead 是扇形张开多大。
uniform float heading = 0.0;
uniform float turn = 1.0;
uniform float lead = 0.0;
uniform float trail = 0.0;
// 转得有多快，0 到 1。
uniform float heat = 0.0;
uniform float strength = 1.0;
uniform float open[96];

varying vec2 at;

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
}

void fragment() {
	float r = length(at);
	float angle = atan(at.y, at.x);
	float slot = fract(angle / TAU + 1.0) * 96.0;
	int low = int(slot) % 96;
	float limit = min(radius, mix(open[low], open[(low + 1) % 96], fract(slot)));
	float soft = max(fwidth(r), 0.01);
	float inside = 1.0 - smoothstep(limit - soft, limit + soft, r);
	float rim = inside * smoothstep(limit - 0.05 - soft, limit - 0.03, r);
	float ahead = mod((angle - heading) * turn, PI);
	float fan = lead > 0.01 ? max(1.0 - ahead / lead, 0.0) : 0.0;
	float behind = mod((heading - angle) * turn, PI);
	float smear = trail > 0.01 ? max(1.0 - behind / trail, 0.0) : 0.0;
	ALBEDO = tint * (1.0 + 0.2 * heat * rim);
	ALPHA = strength * (rim * mix(0.5, 0.95, heat) + inside * (fan * 0.34 + smear * mix(0.18, 0.36, heat) + 0.14 * heat));
}
