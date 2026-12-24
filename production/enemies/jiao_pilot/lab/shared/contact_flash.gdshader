shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform vec3 impact_center;
uniform vec3 incoming;
uniform float height = .68;
uniform float strength;
varying vec3 world_point;
void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}
void fragment() {
	vec3 delta = world_point - impact_center;
	float facing = dot(delta.xz, -incoming.xz);
	float front = smoothstep(.02, .47, facing);
	float brush_y = delta.y - height + .047*sin(dot(delta.xz,vec2(13.,10.)));
	float band = 1. - smoothstep(.055, .35, abs(brush_y));
	ALBEDO = vec3(1., .94, .77);
	ALPHA = .52 * front * band * strength;
}
