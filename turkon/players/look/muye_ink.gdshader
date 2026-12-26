shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, fog_disabled;
// 外轮廓的一道墨线：把背面往外撑一点点。线宽按屏幕像素算，镜头远近都一样细。

uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
/// 1080p 画面里的线宽，按画面高度等比缩放。
uniform float width : hint_range(0.0, 40.0) = 0.9;
/// 墨色里透出多少布料本身的颜色。
uniform float bleed : hint_range(0.0, 1.0) = 0.22;
uniform vec3 ink : source_color = vec3(0.13, 0.11, 0.12);
uniform float exposure = 1.0;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float pixel = 2.0 * clip.w / (abs(PROJECTION_MATRIX[1][1]) * 1080.0);
	// 投影时不撑，不然影子会按阴影图的像素胖一大圈。
	VERTEX += IN_SHADOW_PASS ? vec3(0.0) : NORMAL * width * UV2.y * pixel;
}

void fragment() {
	ALBEDO = mix(ink, texture(albedo_map, UV).rgb, bleed) * exposure;
}
