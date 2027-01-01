shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, ambient_light_disabled;
// 碟子压在钢片上的接触阴影：圈足底下最黑，往外很快淡掉。INSTANCE_CUSTOM 是 [多方, 多浓]，方碟的影子也是方的。
#include "../../mall_room/see_through/see_through.gdshaderinc"
varying vec3 world;
varying flat vec4 shape;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shape = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0) + 1e-4;
	float power = mix(2.0, 6.0, shape.x);
	float r = pow(pow(p.x, power) + pow(p.y, power), 1.0 / power);
	float dark = 0.80 * smoothstep(1.0, 0.50, r) * shape.y;
	ALBEDO = vec3(0.010, 0.012, 0.016);
	ALPHA = clamp(dark, 0.0, 1.0) * (1.0 - see_through(world, false));
}
