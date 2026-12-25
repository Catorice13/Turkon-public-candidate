shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// 比人的脚高的那些楼板虚化的部分。自己脚下的地面不会走到这里。
#include "../see_through/see_through.gdshaderinc"
#include "tile.gdshaderinc"

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = COLOR;
	inlay = UV.x;
}

void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & SEE_MIRROR_LAYER) != 0u) discard;
	float fade = see_through(world, true);
	if (fade <= 0.004) discard;
	vec3 albedo;
	vec3 normal;
	float rough;
	float shine;
	tile_look(world.xz, mat3(VIEW_MATRIX), albedo, rough, normal, shine);
	ALBEDO = albedo;
	ROUGHNESS = rough;
	NORMAL = normal;
	SPECULAR = shine;
	// 抛光面上还有一层釉，倒影比普通瓷砖清楚。
	METALLIC = glaze * shine * (1.0 - inlay);
	ALPHA = mix(1.0, see_keep(world, 0.04), fade);
}
