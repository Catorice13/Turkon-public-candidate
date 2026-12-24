shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float lifetime = 0.0;
uniform float opacity = 1.0;
varying float brush_type;

void vertex() {
	brush_type = UV2.x;
	if (brush_type > 1.5 && brush_type < 3.5) {
		float a = lifetime * (brush_type < 2.5 ? 17.0 : 23.0) + 0.22 * sin(lifetime * 11.0 + VERTEX.y);
		vec2 turn = vec2(cos(a), sin(a));
		VERTEX.xz = mat2(vec2(turn.x, turn.y), vec2(-turn.y, turn.x)) * VERTEX.xz;
	}
}

void fragment() {
	if (brush_type > 0.5 && brush_type < 1.5 && !FRONT_FACING) { discard; }
	vec3 paint = COLOR.rgb;
	float pigment = 1.0;
	if (brush_type < 0.5 || brush_type > 1.5) {
		float bank = abs(UV.y * 2.0 - 1.0);
		float bristle = sin(UV.y * 83.0 + sin(UV.x * 15.0) + UV.x * 4.0);
		float broken = sin(UV.x * 61.0 + 1.7 * sin(UV.x * 17.0));
		pigment = 1.0 - smoothstep(0.83 + broken * 0.08, 1.0, bank) * 0.79;
		pigment *= 1.0 - smoothstep(.62,.94,bank)*smoothstep(.32,.92,bristle)*.48;
		paint *= 1.0 - .18 * smoothstep(.55,.91,bank);
	}
	if (!OUTPUT_IS_SRGB) { paint = pow(paint, vec3(2.2)); }
	if (brush_type > 3.5) {
		float fibre = sin(89.0*UV.y + 3.1*sin(9.0*UV.x) + 1.6*sin(19.0*UV.x));
		float inner_edge = 1.0 - smoothstep(0.18, 0.76, UV.y);
		float dry = smoothstep(-0.05, 0.52, fibre) * inner_edge;
		pigment *= (1.0-0.82*dry)*mix(0.46,1.0,smoothstep(0.04,0.40,UV.y));
	}
	ALBEDO = paint;
	ALPHA = COLOR.a * opacity * pigment;
}
