shader_type spatial;
render_mode cull_disabled;
// 卷帘门。整张帘子一次建好，drop 决定放下多长：上面的板条跟着往下走，没放下的部分不画。
#include "../see_through/see_through.gdshaderinc"
// 帘子的高度（米）、已经放下多长。
uniform float tall = 2.6;
uniform float drop = 0.0;
uniform vec3 light : source_color = vec3(1.0, 0.18, 0.10);
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float down = UV.y * tall;
	if (down > drop) discard;
	float veil = 0.0;
	if (!IN_SHADOW_PASS && (CAMERA_VISIBLE_LAYERS & SEE_MIRROR_LAYER) == 0u) veil = see_through(world, false);
	// 帘子比人宽得多，虚化时按细网点漏空，不另画一层半透明。
	float net = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (net < veil * 0.72) discard;
	float roll = (tall - drop + down) / 0.115;
	float slat = fract(roll);
	float bend = cos(slat * PI);
	float gap = 1.0 - smoothstep(0.0, 0.09, slat);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, bend * 0.75, 0.0, 0.0)).xyz);
	ALBEDO = mix(vec3(0.42, 0.44, 0.47), vec3(0.03), gap);
	METALLIC = 0.75;
	ROUGHNESS = 0.38;
	// 底边一条红色警示灯。
	float hem = smoothstep(0.07, 0.05, abs(drop - down - 0.07));
	ALBEDO = mix(ALBEDO, vec3(0.02), hem);
	EMISSION = light * hem * 3.4;
}
