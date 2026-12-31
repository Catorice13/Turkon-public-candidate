shader_type spatial;
// 会虚化的实体。挡住人的那一块在这里挖掉，由 next_pass 上的 faded.gdshader 用半透明补上，
// 其余部分始终走不透明流程，反射、环境遮蔽和影子都不受影响。
#include "see_through.gdshaderinc"
#include "surface.gdshaderinc"

void fragment() {
	if (!IN_SHADOW_PASS && (CAMERA_VISIBLE_LAYERS & SEE_MIRROR_LAYER) == 0u && see_through(world, false) > 0.004) discard;
	vec3 paint = to_linear(tint.rgb);
	vec4 picture = plain ? texture(base_picture, UV) * base : vec4(1.0);
	ALBEDO = paint * picture.rgb * (traits.z > 0.0 ? 0.35 : 1.0);
	ROUGHNESS = safe_tint ? clamp(traits.x, 0.0, 1.0) : traits.x;
	METALLIC = safe_tint ? clamp(traits.y, 0.0, 1.0) : traits.y;
	EMISSION = paint * traits.z * glow_power + (plain ? plain_glow * plain_glow_power : vec3(0.0));
}
