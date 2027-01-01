shader_type spatial;
// 台桌石英的实体，虚化的做法同 quartz.gdshader。
#include "../../mall_room/see_through/see_through.gdshaderinc"
#include "counter.gdshaderinc"

void fragment() {
	if (!IN_SHADOW_PASS && (CAMERA_VISIBLE_LAYERS & SEE_MIRROR_LAYER) == 0u && see_through(world, false) > 0.004) discard;
	float rough;
	float lean;
	vec3 glow;
	ALBEDO = counter_look(rough, lean, glow);
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	EMISSION = glow;
	vec3 side = mat3(VIEW_MATRIX) * onward;
	NORMAL = normalize(NORMAL + side * lean * 0.45);
}
