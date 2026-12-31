shader_type spatial;
// 石英台桌的实体。挡在人前面的那一块在这里挖掉，由 next_pass 的 quartz_faded.gdshader 补成半透明，做法同百货的墙。
#include "../../mall_room/see_through/see_through.gdshaderinc"
#include "quartz.gdshaderinc"

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	if (!IN_SHADOW_PASS && (CAMERA_VISIBLE_LAYERS & SEE_MIRROR_LAYER) == 0u && see_through(world, false) > 0.004) discard;
	float rough;
	ALBEDO = quartz(world, rough);
	ROUGHNESS = rough;
	SPECULAR = 0.5;
}
