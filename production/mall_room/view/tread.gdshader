shader_type spatial;
// 梯级：踏面一道道防滑槽，边沿一条黄线。UV 是踏面上的位置（x 横向，y 前后），UV2.x 为 1 的是竖面。
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float ribs = 96.0;
	float w = fwidth(UV.x * ribs);
	float groove = smoothstep(0.30, 0.42, abs(fract(UV.x * ribs) - 0.5));
	groove = mix(groove, 0.35, clamp(w * 1.4 - 0.4, 0.0, 1.0));
	vec3 metal = mix(vec3(0.50, 0.52, 0.55), vec3(0.13, 0.14, 0.155), groove);
	float edge = max(step(UV.x, 0.035), step(0.965, UV.x));
	edge = max(edge, max(step(UV.y, 0.10), step(0.90, UV.y)));
	vec3 yellow = vec3(0.93, 0.62, 0.06);
	float lip = edge * (1.0 - UV2.x);
	ALBEDO = mix(metal, yellow, lip);
	// 浅铝灰色，深色和浅色衣服的人站上去都分得开。
	METALLIC = mix(0.35, 0.0, lip);
	ROUGHNESS = mix(0.34, 0.5, max(groove, lip));
}
