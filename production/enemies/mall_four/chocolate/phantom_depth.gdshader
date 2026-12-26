shader_type spatial;
// 幻影的第一层，做两件事：写深度，让后面的颜色层看不到自己内部的格子和背面；
// 再像琥珀玻璃一样把身后的地面染黄，不然半透明的橙色压在浅灰地砖上会发粉。
render_mode unshaded, blend_mul, depth_draw_always, cull_back, shadows_disabled;

uniform vec3 stain : source_color = vec3(1.0, 0.68, 0.30);
instance uniform float strength : instance_index(0) = 1.0;
varying float high;

void vertex() {
	high = VERTEX.y;
}

void fragment() {
	ALBEDO = mix(vec3(1.0), stain, smoothstep(0.0, 0.15, high) * strength);
}
