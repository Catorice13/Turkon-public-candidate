shader_type spatial;
// 拉丝不锈钢的实体。挡住人的一块在这里挖掉，由 next_pass 的 steel_faded.gdshader 补成半透明。
#include "../../mall_room/see_through/see_through.gdshaderinc"
#include "steel.gdshaderinc"

void fragment() {
	if (!IN_SHADOW_PASS && (CAMERA_VISIBLE_LAYERS & SEE_MIRROR_LAYER) == 0u && see_through(world, false) > 0.004) discard;
	vec3 tint;
	float rough;
	mat3 back = mat3(INV_VIEW_MATRIX);
	steel_look(-normalize(back * VIEW), normalize(back * NORMAL), length(fwidth(world)) * 0.7, tint, rough);
	ALBEDO = tint;
	ROUGHNESS = rough;
	METALLIC = 0.62;
	SPECULAR = 0.5;
	ANISOTROPY = 0.55;
}
