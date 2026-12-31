shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// 石英台桌挡住人的那一块：淡成一层薄薄的奶白，台沿留得多一点。
#include "../../mall_room/see_through/see_through.gdshaderinc"
#include "quartz.gdshaderinc"
uniform float top = 0.775;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & SEE_MIRROR_LAYER) != 0u) discard;
	float fade = see_through(world, false);
	if (fade <= 0.004) discard;
	float rough;
	ALBEDO = quartz(world, rough);
	ROUGHNESS = rough;
	ALPHA = mix(1.0, see_keep(world, mix(0.10, 0.34, smoothstep(top - 0.10, top, world.y))), fade);
}
