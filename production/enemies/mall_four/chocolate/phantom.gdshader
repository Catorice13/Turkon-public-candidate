shader_type spatial;
// 幻影巧克力的颜色层。先由 phantom_depth.gdshader 写一遍深度，这一层才画，所以看不到自己内部的格子和背面。
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

uniform int kind = 0; // 0 巧克力，1 锡纸，2 眉毛和嘴，3 眼睛
uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform sampler2D creases : hint_normal, filter_linear_mipmap;
uniform vec3 body : source_color = vec3(0.83, 0.40, 0.0);
uniform vec3 wrap : source_color = vec3(1.0, 0.65, 0.04);
uniform vec3 glow : source_color = vec3(1.0, 0.78, 0.39);
uniform float body_light = 0.6; // 三处各自发光的强弱
uniform float line_light = 0.9;
uniform float wrap_light = 0.7;
uniform float shine = 1.0; // 整体发光的强弱
instance uniform float strength : instance_index(0) = 1.0; // 整体浓淡：残影、出现和消失都用它
varying float high;

void vertex() {
	high = VERTEX.y;
}

void fragment() {
	// 建模说明定的：不透明度 0.6，底部 0.15 米内淡到 0
	float fade = smoothstep(0.0, 0.15, high);
	SPECULAR = 0.5;
	if (kind == 0) {
		// 顶点色越暗越靠近格缝，格缝发暖光
		float line = 1.0 - smoothstep(0.030, 0.072, dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722)));
		ALBEDO = mix(body, glow, line);
		EMISSION = mix(body * body_light, glow * line_light, line) * shine;
		ROUGHNESS = 0.24;
		SPECULAR = 0.12; // 反射商场的灰蓝光会把琥珀色冲淡
		ALPHA = 0.6 * fade * strength;
	} else if (kind == 1) {
		ALBEDO = wrap;
		EMISSION = wrap * wrap_light * shine;
		METALLIC = 0.35;
		ROUGHNESS = 0.28;
		NORMAL_MAP = texture(creases, UV).rgb;
		NORMAL_MAP_DEPTH = 1.6;
		ALPHA = 0.6 * fade * strength;
	} else if (kind == 2) {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = 0.3;
		ALPHA = 0.95 * strength;
	} else {
		ALBEDO = texture(picture, UV).rgb;
		ROUGHNESS = 0.08;
		ALPHA = 0.97 * strength;
	}
}
