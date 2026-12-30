shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, cull_disabled;
// 垫在水镜花生身后的一片深水，只在倒影里：把人和楼的倒影压下去，花生的轮廓才看得清。
uniform vec3 deep : source_color = vec3(0.07, 0.17, 0.20);
uniform float amount = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = deep;
	ALPHA = amount * (1.0 - smoothstep(0.45, 1.0, r));
}
