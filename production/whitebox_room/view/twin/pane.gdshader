shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// 翻转时掀起来的那半面镜子：铰在两个人脚下那条横线上，从他身后立起来，朝镜头这边合下去。左粉右蓝。
// 网格是一张方片，本地 x 是画面的右边，-z 是铰线往外；只画远的那一半，另一半在水下。
#include "glass.gdshaderinc"
uniform vec3 left_dye : source_color = vec3(1.0, 0.62, 0.75);
uniform vec3 right_dye : source_color = vec3(0.55, 0.76, 1.0);
// 翻过去几成；露出几成；裂纹从中间爬到多远。
uniform float turned = 0.0;
uniform float show = 0.0;
uniform float crack = 0.0;
varying vec2 p;

void vertex() { p = vec2(VERTEX.x, -VERTEX.z) * 2.0; }

void fragment() {
	float r = length(p);
	if (p.y < 0.0 || r > 1.0) {
		discard;
	}
	vec3 dye = mix(left_dye, right_dye, smoothstep(-0.30, 0.30, p.x));
	float upright = sin(turned * PI);
	float rim = smoothstep(0.950, 0.978, r) * (1.0 - smoothstep(0.984, 1.0, r));
	// 一道光从镜子外沿扫到铰线，镜子立直的时候正好走到中间。
	float s = p.x * 0.40 + p.y - mix(1.35, -0.45, smoothstep(0.15, 0.85, turned));
	float glare = exp(-pow(s / 0.15, 2.0)) * 0.80 + exp(-pow((s - 0.27) / 0.045, 2.0)) * 0.55;
	vec3 cut = facets(p * 3.6 + 5.0);
	float broken = 1.0 - smoothstep(crack - 0.18, crack, r);
	float line = cut.z * broken;
	float hinge = exp(-p.y * 26.0) * (1.0 - smoothstep(0.55, 1.0, abs(p.x)));
	float bright = clamp(rim + glare + line * 0.8 + hinge, 0.0, 1.0);
	ALBEDO = mix(dye * 1.05, vec3(1.10), bright * 0.72);
	ALPHA = clamp(0.05 + 0.05 * upright + rim * 0.80 + glare * (0.12 + 0.24 * upright) + line * 0.50 + hinge * 0.7 * upright + (cut.x + 0.5) * 0.08 * broken, 0.0, 0.95) * show;
}
