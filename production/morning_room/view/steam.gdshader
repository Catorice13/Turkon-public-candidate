shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 蒸笼冒出的热气：一张始终朝着镜头的片。
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform vec3 tint : source_color = vec3(1.0, 0.965, 0.90);
uniform float amount = 0.55;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float up = 1.0 - UV.y;
	float phase = NODE_POSITION_WORLD.x * 0.37 + NODE_POSITION_WORLD.z * 0.21;
	float sway = (texture(cloud, vec2(phase, up * 0.35 - TIME * 0.05)).r - 0.5) * 0.7 * up;
	vec2 p = vec2(UV.x + sway, up);
	float n = texture(cloud, vec2(p.x * 0.42 + phase, p.y * 0.50 - TIME * 0.13)).r * 0.65 + texture(cloud, vec2(p.x * 1.1 - phase, p.y * 1.2 - TIME * 0.24)).r * 0.35;
	float wide = mix(0.13, 0.42, up);
	float body = 1.0 - smoothstep(wide * 0.3, wide, abs(p.x - 0.5));
	ALBEDO = tint;
	ALPHA = clamp(smoothstep(0.38, 0.72, n) * body * smoothstep(0.0, 0.10, up) * (1.0 - smoothstep(0.35, 1.0, up)) * amount, 0.0, 1.0);
}
