shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 身边的小画片，一次画完：0 火苗，1 黏泡，2 头顶的漩涡。画片朝哪、多大由 layer.gd 每步摆好。
// 每张自带：哪一种、自己的编号（每张长得不一样）、几成、画到自己那一段的哪里。
uniform float now = 0.0;
uniform vec3 flame_rim : source_color = vec3(0.440, 0.165, 0.085);
uniform vec3 flame_body : source_color = vec3(0.885, 0.500, 0.190);
uniform vec3 flame_core : source_color = vec3(0.985, 0.855, 0.560);
uniform vec3 goo_rim : source_color = vec3(0.130, 0.290, 0.255);
uniform vec3 goo_body : source_color = vec3(0.420, 0.640, 0.540);
uniform vec3 goo_light : source_color = vec3(0.900, 0.930, 0.840);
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

// 一条火舌：底下圆、上头尖，越往上歪得越多。返回离边多远，里面是正的。
float tongue(vec2 p, float at, float tall, float wide, float t, float seed) {
	float y = p.y / tall;
	float x = p.x - at - (noise(vec2(y * 1.5 - t * 1.5, seed * 31.0)) - 0.5) * 0.95 * y * y - 0.10 * sin(t * 2.1 + y * 3.0 + seed * 7.0) * y;
	float half_wide = wide * 1.55 * sqrt(clamp(y, 0.0, 1.0)) * pow(clamp(1.0 - y, 0.0, 1.0), 0.72);
	return y > 1.0 ? -1.0 : half_wide - abs(x);
}

vec4 flame(vec2 uv, float seed, float strength) {
	// 一簇三条火舌，中间高两边矮，此起彼伏地往上舔。
	vec2 p = vec2((uv.x - 0.5) * 2.0, 1.0 - uv.y);
	float t = now * 1.5 + seed * 17.0;
	float beat = noise(vec2(t * 0.8, seed * 5.0));
	float inside = tongue(p, 0.0, mix(0.78, 1.0, beat), 0.70, t, seed);
	inside = max(inside, tongue(p, -0.40, mix(0.68, 0.46, beat), 0.46, t * 1.15 + 3.0, seed + 0.37));
	inside = max(inside, tongue(p, 0.44, mix(0.42, 0.62, noise(vec2(t * 1.1 + 9.0, seed * 3.0))), 0.42, t * 1.2 + 7.0, seed + 0.71));
	inside += (noise(p * vec2(4.0, 3.0) + vec2(0.0, -t * 1.8)) - 0.5) * 0.10;
	float rim = smoothstep(0.0, 0.035, inside);
	float body = smoothstep(0.055, 0.095, inside);
	float core = smoothstep(0.235, 0.275, inside + 0.16 * (0.38 - p.y));
	vec3 color = mix(flame_rim, flame_body, body);
	color = mix(color, flame_core, core);
	// 笔触留一点深浅。
	color *= mix(0.90, 1.06, noise(p * vec2(7.0, 3.0) + seed * 50.0));
	return vec4(color, rim * mix(0.82, 0.97, body) * strength);
}

vec4 bubble(vec2 uv, float seed, float strength, float along) {
	vec2 p = (uv - 0.5) * 2.0;
	float turn = atan(p.y, p.x);
	float r = length(p) * (1.0 + 0.05 * sin(turn * 2.0 + now * 3.0 + seed * 40.0));
	// 最后一小段破掉：剩一圈断开的边往外散。
	float pop = smoothstep(0.86, 0.90, along);
	float skin = smoothstep(0.90, 0.84, r);
	float rim = skin * smoothstep(0.60, 0.72, r);
	float shine = smoothstep(0.26, 0.18, length(p - vec2(-0.30, -0.34))) + 0.7 * smoothstep(0.13, 0.08, length(p - vec2(0.24, 0.34)));
	vec3 color = mix(goo_body, goo_rim, rim * 0.85);
	color = mix(color, goo_light, clamp(shine, 0.0, 1.0) * 0.9);
	float whole = skin * mix(0.86, 0.97, max(rim, shine));
	float torn = smoothstep(0.10, 0.03, abs(r - 0.84)) * step(0.1, sin(turn * 5.0 + seed * 20.0));
	return vec4(mix(color, goo_rim, pop), mix(whole, torn * (1.0 - smoothstep(0.90, 1.0, along)), pop) * strength);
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
	vec4 out_color;
	if (mine.x < 0.5) {
		out_color = flame(UV, mine.y, mine.z);
	} else if (mine.x < 1.5) {
		out_color = bubble(UV, mine.y, mine.z, mine.w);
	} else {
		out_color = swirl(UV, mine.y, mine.z);
	}
	ALBEDO = out_color.rgb;
	ALPHA = out_color.a;
}
