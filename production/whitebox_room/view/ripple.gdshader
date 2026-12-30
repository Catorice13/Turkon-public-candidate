shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 水面上荡开的余波：几条很淡的白细线，越往里越淡。没有伤害，所以不用红，也不铺底色。
uniform vec3 pale : source_color = vec3(0.92, 0.98, 0.98);
// 最外面一条离圆心多远，一共几条，每条隔多远。
uniform float radius = 1.0;
uniform float lines = 3.0;
uniform float apart = 0.42;
// 面片半边长，单位米。
uniform float half_size = 2.0;
uniform float strength = 1.0;
uniform float open[96];

varying vec2 at;

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
}

void fragment() {
	float r = length(at);
	float angle = atan(at.y, at.x);
	float turn = fract(angle / TAU + 1.0) * 96.0;
	int low = int(turn) % 96;
	float limit = mix(open[low], open[(low + 1) % 96], fract(turn));
	float wobble = 0.03 * sin(angle * 7.0 + radius * 2.0) + 0.02 * sin(angle * 13.0 - radius * 3.0);
	float k = (radius - r + wobble) / apart;
	float nearest = clamp(round(k), 0.0, lines - 1.0);
	float off = abs(k - nearest) * apart;
	float soft = max(fwidth(r), 0.008);
	float line = 1.0 - smoothstep(0.012, 0.012 + soft * 1.5, off);
	float gaps = 0.55 + 0.45 * sin(angle * (5.0 + nearest * 3.0) + nearest * 2.1);
	ALBEDO = pale;
	ALPHA = strength * line * gaps * 0.42 * (1.0 - nearest / lines) * step(r, limit) * smoothstep(0.0, 0.3, r);
}
