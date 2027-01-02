shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
// 铁锅低下去那一瞬间的一点反光：四角星，朝着镜头。
uniform float age = 0.0;
uniform vec3 tint : source_color = vec3(0.93, 0.95, 0.90);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float turn = age * 0.7;
	p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	float big = sin(PI * clamp(age, 0.0, 1.0));
	float star = pow(max(1.0 - pow(abs(p.x), 0.5) - pow(abs(p.y), 0.5), 0.0), 0.8) * 2.4 + pow(max(1.0 - length(p) * 3.0, 0.0), 2.0);
	ALBEDO = tint;
	ALPHA = clamp(star, 0.0, 1.0) * big;
}
