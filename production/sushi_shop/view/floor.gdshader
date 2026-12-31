shader_type spatial;
// 首领房的黑镜面石地：一整块块抛光黑石，几乎只有倒影，没有自己的颜色。
// 砖缝、石纹和每块极小的倾斜沿用商场瓷砖那一套算法，所以倒影在缝上会轻轻错开，看得出是石头。
#include "../../mall_room/view/tile.gdshaderinc"
// 倒影有多亮。红色预警和各色弹都要比它亮，所以不能当成全反射的镜子。
uniform vec3 mirror = vec3(0.24, 0.26, 0.30);

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = vec4(1.0);
	inlay = 1.0;
}

void fragment() {
	vec3 albedo;
	vec3 normal;
	float rough;
	float shine;
	tile_look(world.xz, mat3(VIEW_MATRIX), albedo, rough, normal, shine);
	// 石纹在镜面里只是稍微更亮、更糊一点的细线。
	float vein = smoothstep(0.06, 0.14, albedo.g);
	ALBEDO = mix(mirror, mirror * 1.18, vein) * mix(0.35, 1.0, shine);
	ROUGHNESS = rough + 0.03 * vein;
	NORMAL = normal;
	METALLIC = 0.94;
	SPECULAR = 0.5;
}
