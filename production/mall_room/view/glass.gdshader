shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// 栏板玻璃：几乎全透明，只有上沿和反光看得出来。挡着人的地方更淡。
#include "../see_through/see_through.gdshaderinc"
varying vec3 world;
varying vec4 tint;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = COLOR;
}
void fragment() {
	float fade = see_through(world, false);
	ALBEDO = vec3(0.50, 0.68, 0.74) * tint.rgb;
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	ALPHA = 0.13 * mix(1.0, see_keep(world, 0.35), fade);
}
