shader_type spatial;
render_mode cull_disabled;
// 鱼缸里的鱼：身子从头到尾一节节摆，越靠尾巴摆得越开。顶点格式和商场的件一样（颜色、粗糙度、金属度）。
// INSTANCE_CUSTOM：x 摆动的先后，y 摆得多快，z 摆得多大。
varying vec4 tint;
varying vec2 traits;

vec3 to_linear(vec3 c) { c = max(c, vec3(0.0)); return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }

void vertex() {
	tint = COLOR;
	traits = UV;
	float back = clamp(0.5 - VERTEX.z, 0.0, 1.2);
	float phase = TIME * INSTANCE_CUSTOM.y - back * 4.2 + INSTANCE_CUSTOM.x;
	VERTEX.x += sin(phase) * back * back * 0.30 * INSTANCE_CUSTOM.z;
	NORMAL = normalize(NORMAL + vec3(0.0, 0.0, cos(phase) * back * 0.5 * INSTANCE_CUSTOM.z));
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 paint = to_linear(tint.rgb);
	ALBEDO = paint;
	ROUGHNESS = traits.x;
	METALLIC = traits.y;
	SPECULAR = 0.6;
	// 水里的光从上面来，背上亮一点，肚子不至于死黑。
	EMISSION = paint * (0.16 + 0.22 * clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0));
}
