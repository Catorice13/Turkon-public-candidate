shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled;
// 花生之心外面那层屏障：中间几乎透明，边上亮，越少层越薄。挨打时整个亮一下。
uniform vec3 tint : source_color = vec3(0.96, 0.78, 0.36);
uniform float strength = 1.0;
uniform float left = 1.0;
uniform float flash = 0.0;

void fragment() {
	float side = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = tint;
	EMISSION = tint * (0.25 * side + 0.9 * flash);
	ROUGHNESS = 0.15;
	ALPHA = strength * clamp(mix(0.10, 0.20, left) + side * mix(0.40, 0.75, left) + 0.35 * flash, 0.0, 1.0);
}
