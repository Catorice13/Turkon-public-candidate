shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
// 糖三角的括号预警：顺着规则给的弧线铺一条窄带，和别的朱红预警同一种画法，从角上往合拢处填满。
uniform vec3 tint : source_color = vec3(0.86, 0.20, 0.12);
uniform vec4 way[17];
uniform float wide = 0.48;
uniform float progress = 0.0;
// 合拢处定死以后，线画得更实。
uniform float locked = 0.0;
varying vec2 lane;

vec3 along(float t) {
	float x = clamp(t, 0.0, 1.0) * 16.0;
	int k = min(int(x), 15);
	return mix(way[k].xyz, way[k + 1].xyz, x - float(k));
}

void vertex() {
	float t = VERTEX.x;
	lane = vec2(t, VERTEX.z * 2.0);
	vec3 run = along(t + 0.03) - along(t - 0.03);
	vec3 side = normalize(vec3(-run.z, 0.0, run.x) + vec3(0.0001, 0.0, 0.0));
	VERTEX = along(t) + side * VERTEX.z * wide;
}

void fragment() {
	float rim = smoothstep(0.72, 0.84, abs(lane.y));
	float ends = smoothstep(0.02, 0.10, lane.x) * (1.0 - smoothstep(0.93, 0.985, lane.x));
	ALBEDO = tint;
	ALPHA = ends * (rim * mix(0.55, 0.85, locked) + 0.10 + 0.24 * step(lane.x, progress));
}
