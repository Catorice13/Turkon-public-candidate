shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, cull_back;
// 水镜花生在倒影里的样子。画给镜像镜头看，水面再按自己的规矩压暗，所以这里要亮一些。
// 倒影里总画在最上面，不会被站在旁边的人挡住。
uniform vec3 deep : source_color = vec3(0.20, 0.34, 0.36);
uniform vec3 rim : source_color = vec3(1.0, 0.80, 0.50);
uniform float glow = 2.7;
// 从水底升上来几成：越近越清楚。
uniform float near = 0.0;

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float lit = 0.40 + 0.70 * clamp(dot(NORMAL, normalize(vec3(-0.35, -0.55, 0.75))), 0.0, 1.0);
	// 壳纹在水里会糊，画深一点。抗锯齿在轮廓边上取到的颜色可能略小于 0，
	// 不夹住就会乘方出无效值，一个像素被泛光晕成一大团白。
	vec3 shell = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.9)) * 1.35 * lit;
	// 边上一圈亮线，腰身才显得出来；紧挨着里面暗一圈。
	float edge = 1.0 - smoothstep(0.16, 0.34, face);
	shell *= mix(0.55, 1.0, smoothstep(0.30, 0.62, face));
	shell = mix(shell, rim * 0.75, edge * near);
	ALBEDO = mix(deep, shell, 0.12 + 0.88 * near) * glow;
	ALPHA = mix(0.18, 1.0, near) * smoothstep(0.0, mix(0.95, 0.05, near), face);
}
