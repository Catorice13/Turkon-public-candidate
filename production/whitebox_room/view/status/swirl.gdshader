shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 反胃时头顶的漩涡。朝哪、多大由 layer.gd 每步摆好；每个自带编号和几成。
uniform float now = 0.0;
uniform vec3 swirl_ink : source_color = vec3(0.335, 0.195, 0.315);
uniform vec3 swirl_pale : source_color = vec3(0.900, 0.840, 0.820);

varying flat vec4 mine;

void vertex() { mine = INSTANCE_CUSTOM; }

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

vec4 swirl(vec2 uv, float seed, float strength) {
	vec2 p = (uv - 0.5) * 2.0;
	// 圈是歪的，转得也不匀。
	p += 0.10 * vec2(sin(p.y * 3.1 + now * 1.3 + seed * 9.0), cos(p.x * 2.7 - now * 1.1));
	float r = length(p);
	float turn = atan(p.y, p.x) / TAU;
	float arm = fract(turn + r * 1.75 + now * 0.42 + 0.05 * sin(now * 2.1) + 0.05 * noise(p * 3.0 + seed * 11.0));
	float off = abs(arm - 0.5);
	float press = mix(0.10, 0.235, smoothstep(0.05, 0.60, r)) * mix(0.75, 1.15, noise(vec2(turn * 6.0 + seed, r * 5.0)));
	float ends = smoothstep(0.06, 0.15, r) * (1.0 - smoothstep(0.80, 0.97, r + 0.10 * noise(p * 6.0)));
	float ink = smoothstep(press, press - 0.055, off) * ends;
	float pale = smoothstep(press + 0.12, press + 0.05, off) * ends;
	// 笔锋干的地方露一点飞白。
	float dry = smoothstep(0.30, 0.48, noise(vec2(r * 26.0, turn * 7.0 + seed * 3.0)) + 0.20 * (1.0 - r));
	vec3 color = mix(swirl_pale, swirl_ink, ink * mix(0.72, 1.0, dry));
	return vec4(color, max(pale * 0.62, ink * 0.94) * strength);
}

void fragment() {
	vec4 out_color = swirl(UV, mine.y, mine.z);
	ALBEDO = out_color.rgb;
	ALPHA = out_color.a;
}
