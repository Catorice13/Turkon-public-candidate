shader_type spatial;
render_mode shadows_disabled, alpha_to_coverage;
// 饭团表面的一层短绒：同一个网格往外撑几层，每层只留下一根根绒毛的横截面，越往外越细。只有白色和阴影。
// 绒毛的位置按物体空间算，不靠 UV，所以没有接缝；远到一根绒毛不足一个像素时，自动变成均匀的一层软边，不会闪。
#include "common.gdshaderinc"
// 第几层，0 到 1，1 是绒尖。
uniform float layer = 0.5;
// 绒毛多长、多粗（米）。
uniform float reach = 0.036;
uniform float cell = 0.031;
// 嘴和眼睛附近绒毛收短：正面这一块椭圆的中心和半径，z 只看朝前的一面。
uniform vec2 bare_at = vec2(0.0, 0.215);
uniform vec2 bare_size = vec2(0.20, 0.075);
uniform float bare_depth = 0.25;
uniform vec3 tip : source_color = vec3(1.0, 0.985, 0.96);
uniform vec3 root : source_color = vec3(0.77, 0.757, 0.745);
varying vec3 at;
varying float keep;

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

void vertex() {
	at = VERTEX;
	float near = length((VERTEX.xy - bare_at) / bare_size);
	keep = mix(0.34, 1.0, max(smoothstep(0.8, 1.5, near), step(VERTEX.z, bare_depth)));
	// 绒毛微微往下倒，手摸过一样。
	VERTEX += (NORMAL * layer + vec3(0.0, -0.45, 0.0) * layer * layer) * reach * keep;
}

void fragment() {
	vec3 p = at / cell;
	vec3 base = floor(p);
	float best = 1.0;
	float pick = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 corner = base + vec3(float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1)) - step(fract(p), vec3(0.5));
		vec3 h = hash33(corner + 71.0);
		float d = length(p - corner - 0.5 - (h - 0.5) * 0.55);
		if (d < best) {
			best = d;
			pick = h.x;
		}
	}
	float wide = fwidth(p.x) + fwidth(p.y) + fwidth(p.z);
	float thick = mix(0.80, 0.24, layer) * (0.80 + 0.40 * pick);
	float edge = max(wide * 0.35, 0.06);
	float strand = 1.0 - smoothstep(thick - edge, thick + edge, best);
	// 看不清一根根的时候，换成同样多少的平均覆盖。
	float cover = mix(0.80, 0.10, pow(layer, 0.7));
	ALPHA = clamp(mix(strand, cover, smoothstep(1.3, 3.0, wide)), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.05;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	// 一簇簇之间往里暗下去，近处看得出绒毛，仍然只有白和阴影。
	ALBEDO = mix(root, tip, pow(layer, 0.8)) * mix(0.94, 1.0, pick);
	ROUGHNESS = 0.92;
	SPECULAR = 0.12;
	BACKLIGHT = vec3(0.34, 0.335, 0.33);
	vec3 to = normalize((VIEW_MATRIX * vec4(sun, 0.0)).xyz);
	float dusk = smoothstep(0.35, -0.55, dot(NORMAL, to));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION = vec3(1.0, 0.95, 0.90) * (0.10 * rim * layer + 0.20 * dusk) + vec3(1.0, 0.9, 0.75) * flash * 0.6;
}
