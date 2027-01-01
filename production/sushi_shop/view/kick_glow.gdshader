shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// 踢脚灯漫在地面上的一条冷光，贴着台脚最亮，往外很快没了。比红色预警暗得多，画在它们底下。
#include "../../mall_room/see_through/see_through.gdshaderinc"
uniform vec3 lamp : source_color = vec3(0.68, 0.86, 1.0);
uniform float power = 0.075;
varying vec3 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float far = clamp(UV.x, 0.0, 1.0);
	float soft = (1.0 - far) * (1.0 - far);
	ALBEDO = lamp * power * soft * soft * (1.0 - see_through(world, false));
}
