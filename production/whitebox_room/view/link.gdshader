shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform bool threads;
uniform vec3 wrist_a;
uniform vec3 wrist_b;
uniform vec3 hub;
uniform vec3 tip;
uniform vec3 eye;
uniform vec3 motion; // strength, performer clock, both hands busy

void vertex() {
	float t = VERTEX.x;
	float arch = sin(t * PI);
	float per_hand = threads ? 3.0 : 2.0;
	float hand = floor(VERTEX.z / per_hand);
	float n = VERTEX.z - hand * per_hand;
	float along = threads ? 0.04 + 0.42 * n + 0.08 * hand : 0.12 + 0.5 * n;
	vec3 a = mix(wrist_a, wrist_b, hand);
	vec3 b = mix(hub, tip, along);
	vec3 side = cross(b - a, eye);
	side /= max(length(side), 0.00001);
	vec3 point = mix(a, b, t);
	float width;
	if (threads) {
		point.y -= (0.10 * (1.0 - motion.x) + 0.02 * n) * arch;
		width = 0.007;
		COLOR = vec4(1.0, 0.97, 1.0, 0.95 * motion.x);
	} else {
		point.y += 0.05 * arch;
		point += side * sin(t * 7.0 - motion.y * 11.0) * 0.05 * (1.0 + n) * arch;
		width = 0.045 * (0.25 + 0.75 * arch) * max(hand, motion.z);
		COLOR = vec4(0.80, 0.96, 0.92, 0.42 * motion.x * arch);
	}
	VERTEX = point + side * (width * 0.5 * VERTEX.y);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
