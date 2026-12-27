shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
#include "../mall_room/see_through/see_through.gdshaderinc"

instance uniform vec3 center;
instance uniform vec3 half_size;
instance uniform vec3 toward;
instance uniform vec3 tabletop;
instance uniform float struck;
instance uniform vec3 contact;
varying vec3 offset;
varying vec3 surface;
varying vec3 world;

void vertex() {
	offset = mat3(MODEL_MATRIX) * ((VERTEX - center) / max(half_size, vec3(0.001)));
	surface = MODEL_NORMAL_MATRIX * NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(surface);
	float near_side = smoothstep(0.03, 0.72, dot(offset.xz, toward.xz));
	float facing = max(dot(n.xz, toward.xz), 0.0);
	// 在罐肩、卷唇和桌板倒角上聚光，水平桌面和下沿不铺色。
	float crest = 1.0 - smoothstep(0.085, 0.32, abs(n.y - 0.64));
	float edge = 1.0 - smoothstep(0.06, 0.40, dot(NORMAL, VIEW));
	float shine = near_side * (0.54 + 0.46 * facing) * max(crest, 0.80 * edge);
	if (tabletop.y > 0.0 && abs(world.y - tabletop.y) < 0.068) {
		vec2 radial = world.xz - tabletop.xz;
		float arc = smoothstep(0.13, 0.37, dot(radial, toward.xz));
		float band = smoothstep(0.348, 0.385, length(radial));
		shine = max(shine, arc * band * 0.94);
	}
	float core = smoothstep(0.22, 0.62, shine);
	ALBEDO = mix(vec3(1.12, 0.64, 0.012), vec3(2.45, 1.94, 0.012), core);
	ALPHA = (0.62 * core + 0.34 * shine) * smoothstep(-0.72, 0.07, offset.y)
			* (1.0 - see_through(world, false));
	if (struck > 0.0) {
		ALBEDO = vec3(2.0,1.61,0.82);
		ALPHA = struck * (1.0 - smoothstep(0.08,0.85,distance(contact,world))) * 0.72;
	}
}
