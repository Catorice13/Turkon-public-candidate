shader_type spatial;
render_mode cull_disabled;
// 水草：根不动，越往上越跟着水流慢慢晃。UV2.y 不用，UV.x 是粗糙度。
varying vec4 tint;
varying float rough;

vec3 to_linear(vec3 c) { c = max(c, vec3(0.0)); return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }

void vertex() {
	tint = COLOR;
	rough = UV.x;
	float high = max(VERTEX.y, 0.0);
	float sway = sin(TIME * 1.1 + VERTEX.x * 2.3 + high * 2.0) + 0.5 * sin(TIME * 1.9 + VERTEX.x * 5.1);
	VERTEX.x += sway * high * high * 0.055;
	VERTEX.z += cos(TIME * 0.9 + VERTEX.x * 3.0 + high * 1.6) * high * high * 0.025;
}

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 paint = to_linear(tint.rgb);
	ALBEDO = paint;
	ROUGHNESS = rough;
	BACKLIGHT = paint * 0.6;
	EMISSION = paint * 0.12;
}
