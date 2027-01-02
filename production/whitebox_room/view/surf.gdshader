shader_type spatial;
render_mode cull_disabled;
// 冲击波的浪身：一圈鼓起来的水，内外两条浓墨线就是判定的内外沿，浪尖发白、有镜面反射。不用红色，红只留给出手前。
// 不透明，靠裁边：透明的东西拿不到屏幕空间反射，水里就看不见倒影。
uniform vec3 deep : source_color = vec3(0.17, 0.42, 0.47);
uniform vec3 clear : source_color = vec3(0.56, 0.80, 0.81);
uniform vec3 foam : source_color = vec3(0.96, 0.99, 0.98);
uniform vec3 ink : source_color = vec3(0.045, 0.15, 0.17);
// 环中线离圆心多远、环有多厚，和判定是同一份数。
uniform float radius = 1.0;
uniform float band = 0.35;
// 浪尖多高。
uniform float tall = 0.2;
// 1 是会伤人；规则一不算，立刻归 0，墨线没了，只剩水。
uniform float harm = 1.0;
// 散掉几成。
uniform float broken = 0.0;
uniform float clock = 0.0;
// 浪尖自己发多少光。
uniform float gleam = 0.18;
// 1 是稠的汤汁：不反光，自己透一点亮，浪尖上浮着一块块豆花。
uniform float milky = 0.0;
// 从正 X 方向起每隔一份角度量一次到墙有多远，墙后面的一段不画。
uniform float open[96];

varying vec2 at;
varying float across;
varying float high;

// 浪尖偏外，外面陡、里面缓，看得出往外走。两边落到地上的地方正好是判定的内外沿。
float lift(float s) {
	float t = s > 0.28 ? (s - 0.28) / 0.72 : (s - 0.28) / 1.28;
	return pow(max(cos(clamp(t, -1.0, 1.0) * PI * 0.5), 0.0), 1.35);
}

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(0.0, 1.0, fract(p));
	vec4 h = fract(sin(vec4(dot(cell, vec2(127.1, 311.7)), dot(cell + vec2(1, 0), vec2(127.1, 311.7)), dot(cell + vec2(0, 1), vec2(127.1, 311.7)), dot(cell + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, part.x), mix(h.z, h.w, part.x), part.y);
}

void vertex() {
	float turn = UV.x * TAU;
	across = UV.y * 2.0 - 1.0;
	vec2 way = vec2(cos(turn), sin(turn));
	float lump = 1.0 + 0.16 * sin(turn * 9.0 + clock * 3.1) + 0.12 * sin(turn * 17.0 - clock * 4.3);
	high = lift(across);
	float slope = tall * lump * (lift(across + 0.04) - lift(across - 0.04)) / (0.04 * band);
	at = way * (radius + across * band * 0.5);
	VERTEX = vec3(at.x, 0.012 + tall * lump * high, at.y);
	NORMAL = normalize(vec3(-way.x * slope, 1.0, -way.y * slope));
}

void fragment() {
	float r = length(at);
	float turn = fract(atan(at.y, at.x) / TAU + 1.0) * 96.0;
	int low = int(turn) % 96;
	float limit = mix(open[low], open[(low + 1) % 96], fract(turn));
	float rough = grain(at * 7.0 + vec2(clock * 1.3, 0.0)) * 0.65 + grain(at * 17.0 - vec2(0.0, clock * 2.1)) * 0.35;
	if (r > limit || rough < broken * 1.05) {
		discard;
	}
	// 水面的细纹，顺着浪往外推。
	vec2 bump = vec2(grain(at * 11.0 + clock * 2.0) - 0.5, grain(at * 11.0 + 40.0 - clock * 2.0) - 0.5);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump.x, 0.0, bump.y, 0.0)).xyz * 0.55);
	// 浪尖的白沫，断断续续一条。
	float crest = smoothstep(0.80, 0.97, high + 0.28 * (rough - 0.5)) * smoothstep(0.0, 0.05, across + 0.35);
	crest = max(crest, smoothstep(0.25, 0.7, broken) * step(rough, broken + 0.25));
	float from_edge = (1.0 - abs(across)) * band * 0.5;
	float line = harm * (1.0 - smoothstep(0.045, 0.062, from_edge));
	vec3 water = mix(deep, clear, smoothstep(0.1, 1.0, high));
	water = mix(water, ink, harm * 0.45 * (1.0 - smoothstep(0.15, 0.75, high)));
	if (milky > 0.0) {
		// 一绺绺顺着浪卷上来的笔毛，和浮在上面的豆花块。
		float along = turn / 96.0 * TAU * radius;
		float hair = grain(vec2(along * 5.0, across * 1.3 - clock * 3.0)) * 0.6 + grain(vec2(along * 13.0, across * 3.0 - clock * 5.0)) * 0.4;
		water = mix(water, ink, smoothstep(0.58, 0.80, hair) * 0.45 * milky);
		float lump = smoothstep(0.60, 0.68, grain(vec2(along * 2.6 + 3.0, across * 3.0 - clock * 1.1))) * smoothstep(0.25, 0.6, high);
		crest = max(crest, lump * milky);
	}
	ALBEDO = mix(mix(water, foam, crest), ink, line);
	EMISSION = foam * crest * gleam + water * 0.32 * milky * (1.0 - line) * (1.0 - crest);
	METALLIC = 0.35 * (1.0 - crest) * (1.0 - line) * (1.0 - milky);
	ROUGHNESS = mix(mix(0.05, 0.38, milky), 0.55, max(crest, line));
	SPECULAR = mix(0.9, 0.3, milky);
}
