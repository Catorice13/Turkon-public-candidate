shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// 花心的暖光：一团软的，加几道很淡的光芒。朝着镜头。
uniform float strength = 1.0;
uniform float clock = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = atan(p.y, p.x);
	float rays = pow(0.5 + 0.5 * sin(turn * 7.0 + clock * 0.9), 5.0) * 0.5 + pow(0.5 + 0.5 * sin(turn * 12.0 - clock * 0.6), 7.0) * 0.4;
	float soft = exp(-r * r * 11.0) * 0.9 + exp(-r * r * 3.2) * 0.22 + rays * exp(-r * 3.6) * 0.30;
	ALBEDO = mix(vec3(1.0, 0.80, 0.52), vec3(1.0, 0.95, 0.88), exp(-r * r * 20.0));
	// 亮多少写在透明度里：倒影和褪色都按透明度认它，写在颜色里就成了一整块方片。
	ALPHA = clamp(soft * strength * (1.0 - smoothstep(0.75, 1.0, r)), 0.0, 1.0);
}
