shader_type spatial;
// 奶油。spin 从 0 到 1：条纹化成水平光带。真按每帧旋转，条纹看起来会倒转，所以转快以后换成抹匀的颜色。
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

uniform sampler2D smear : source_color, filter_linear_mipmap, repeat_disable; // 同一高度上抹匀一整圈的颜色
uniform float spin : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint = vec3(1.0); // 按房间灯光补的颜色
uniform float soft = 0.06; // 奶油透光的程度
uniform bool striped = true; // 裙摆没有这张贴图，用自己的颜色

void fragment() {
	vec3 colour = COLOR.rgb;
	// The two ribbons differ in blue minus green, even in their grooves.
	float berry = smoothstep(-0.015, 0.046, colour.b - colour.g);
	colour *= mix(vec3(1.0), vec3(1.02, 0.64, 0.77), berry);
	if (striped) {
		vec3 even = texture(smear, vec2(0.5, UV.y)).rgb;
		even = mix(even, colour, 0.06);
		colour = mix(colour, even, spin);
	}
	ALBEDO = colour * tint;
	ROUGHNESS = mix(0.28, 0.4, spin);
	CLEARCOAT = 0.35;
	CLEARCOAT_ROUGHNESS = 0.14;
	BACKLIGHT = colour * soft;
}
