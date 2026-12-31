shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// 只画虚化的那一块。最虚的地方仍留着一层淡淡的墙面，棱边、灯带和招牌留得更多，看得出东西还在。
// 照常接收影子：实体那边有影子，这边没有的话，边界上会断成一道硬边。
#include "see_through.gdshaderinc"
#include "surface.gdshaderinc"

void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & SEE_MIRROR_LAYER) != 0u) discard;
	float fade = see_through(world, false);
	if (fade <= 0.004) discard;
	vec3 paint = to_linear(tint.rgb);
	vec4 picture = plain ? texture(base_picture, UV) * base : vec4(1.0);
	ALBEDO = paint * picture.rgb * (traits.z > 0.0 ? 0.35 : 1.0);
	ROUGHNESS = safe_tint ? clamp(traits.x, 0.0, 1.0) : traits.x;
	METALLIC = safe_tint ? clamp(traits.y, 0.0, 1.0) : traits.y;
	EMISSION = paint * traits.z * glow_power + (plain ? plain_glow * plain_glow_power : vec3(0.0));
	ALPHA = mix(1.0, see_keep(world, traits.w), fade);
}
