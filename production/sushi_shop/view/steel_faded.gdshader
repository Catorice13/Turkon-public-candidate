shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// 钢片挡住人的那一块，导轨比钢片留得多一点。
#include "../../mall_room/see_through/see_through.gdshaderinc"
#include "steel.gdshaderinc"

void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & SEE_MIRROR_LAYER) != 0u) discard;
	float fade = see_through(world, false);
	if (fade <= 0.004) discard;
	ALBEDO = clamp(shade, vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.3;
	METALLIC = 0.6;
	ALPHA = mix(1.0, see_keep(world, 0.12), fade);
}
