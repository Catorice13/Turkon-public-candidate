shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// 小菜盘挡住人的那一块：留一层淡淡的影子。
#include "../../mall_room/see_through/see_through.gdshaderinc"
#include "dish.gdshaderinc"

void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & SEE_MIRROR_LAYER) != 0u) discard;
	float fade = see_through(world, false);
	if (fade <= 0.004) discard;
	float bumps;
	vec3 through;
	float wet;
	float rough;
	vec3 tint;
	dish_look(1.0, tint, rough, bumps, through, wet);
	ALBEDO = tint;
	ROUGHNESS = rough;
	ALPHA = mix(1.0, see_keep(world, 0.05), fade);
}
