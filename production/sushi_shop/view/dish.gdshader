shader_type spatial;
// 小菜盘的实体。挡住人的一块在这里挖掉，由 next_pass 的 dish_faded.gdshader 补成半透明。
#include "../../mall_room/see_through/see_through.gdshaderinc"
#include "dish.gdshaderinc"

void fragment() {
	if (!IN_SHADOW_PASS && (CAMERA_VISIBLE_LAYERS & SEE_MIRROR_LAYER) == 0u && see_through(world, false) > 0.004) discard;
	float bumps;
	float px = length(fwidth(spot)) * 0.7;
	vec3 through;
	float wet;
	float rough;
	vec3 tint;
	dish_look(px, tint, rough, bumps, through, wet);
	ALBEDO = tint;
	// 一个像素里法线就转了很多的地方（沿口、圈足）：不做细凹凸，也放糊一点，走动时才不闪。
	float turn = length(fwidth(NORMAL));
	float curl = smoothstep(0.05, 0.22, turn);
	ROUGHNESS = clamp(sqrt(rough * rough + min(0.5 * turn * turn, 0.16)), 0.0, 1.0);
	SPECULAR = wet * mix(0.25, 1.0, vert.a);
	NORMAL = normalize(mix(dent(NORMAL, VERTEX, bumps), NORMAL, curl));
	mat3 back = mat3(INV_VIEW_MATRIX);
	EMISSION = vec3(1.0, 0.95, 0.86) * gleam(-normalize(back * VIEW), normalize(back * NORMAL), rough, curl) * wet * 0.42 * vert.a * vert.a;
	BACKLIGHT = max(through, vec3(0.0));
	AO = clamp(vert.a * 1.15, 0.0, 1.0);
}
