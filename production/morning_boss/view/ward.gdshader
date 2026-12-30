shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_back, depth_draw_never;
// 透明护盾。平时是一层很薄的光面，越靠边越亮，身后的景物在边上微微弯折，正中间几乎看不见。
// 挨打时能量从盾面各处弯着往那一点吸过去，聚成厚厚一片顶住，再荡开一圈。
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform vec3 film : source_color = vec3(0.86, 0.97, 0.93);
// 四周雾是白的，光得带一点青才看得见。
uniform vec3 jade : source_color = vec3(0.30, 0.78, 0.66);
// 聚起来的能量。
uniform vec3 energy : source_color = vec3(0.50, 0.98, 0.88);
uniform vec3 deep : source_color = vec3(0.05, 0.40, 0.40);
uniform vec3 hot : source_color = vec3(1.0, 0.97, 0.82);
// 罩子半径，米。
uniform float reach = 1.9;
// 罩子成形了几成。
uniform float presence = 1.0;
const int MOST = 8;
// 每一处：打在哪个方向，荡开的那一圈走了几秒；多重；离最近一次挨打几秒。没有的那几格时间写 9。
uniform vec4 blows[8];
uniform float powers[8];
uniform float fresh[8];
// 光流走到哪了，秒。由画面脚本累计，暂停和截图时对得上。
uniform float now = 0.0;

varying vec3 ball;
varying float above;

float far_from(vec3 n, vec3 at) {
	return acos(clamp(dot(n, at), -1.0, 1.0)) * reach;
}

void vertex() {
	ball = normalize(VERTEX);
	// 挨打的地方往里陷一点，再弹回来。
	float dent = 0.0;
	for (int i = 0; i < MOST; i++) {
		if (fresh[i] < 1.0) {
			float a = far_from(ball, blows[i].xyz);
			dent += powers[i] * exp(-a * a * 5.0) * exp(-fresh[i] * 7.0) * cos(fresh[i] * 26.0);
		}
	}
	VERTEX *= 1.0 - 0.07 * clamp(dent, -1.0, 1.5);
	above = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

float mottle(vec2 p) {
	return texture(cloud, p).r;
}

void fragment() {
	// 水面以下不画，倒影里也一样。
	if (above < 0.0) discard;
	vec3 n = normalize(ball);
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float rim = 1.0 - facing;
	float swirl = mottle(vec2(atan(n.x, n.z) * 0.32, n.y * 0.42) + vec2(TIME * 0.012, TIME * 0.02));

	// 成形、消散都从下往上，边上撕得毛毛的。
	float climb = n.y * 0.5 + 0.5 + (swirl - 0.5) * 0.5;
	float gate = mix(-0.35, 1.45, presence);
	float there = 1.0 - smoothstep(gate - 0.10, gate, climb);
	float seam = smoothstep(gate - 0.17, gate - 0.06, climb) * there * (1.0 - smoothstep(0.92, 1.0, presence));

	float body = 0.0;
	float bright = 0.0;
	float ink = 0.0;
	float core = 0.0;
	float roused = 0.0;
	vec3 push = vec3(0.0);
	for (int i = 0; i < MOST; i++) {
		float t = blows[i].w;
		float since = fresh[i];
		if (min(t, since) > 0.9) continue;
		vec3 at = blows[i].xyz;
		float p = powers[i];
		roused += p * exp(-since * 5.0);
		float a = far_from(n, at);
		if (a > 3.0) continue;
		vec3 side = normalize(cross(at, abs(at.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
		vec3 rise = cross(side, at);
		vec3 out_way = n - at * dot(n, at);
		float turn = atan(dot(out_way, rise), dot(out_way, side));
		float size = 0.40 + 0.28 * p;
		float hold = smoothstep(0.0, 0.04, since) * exp(-max(since - 0.14, 0.0) * 7.0);

		// 顶住攻击的那一片：外沿像一笔厚涂的边，毛毛的，里面有往中间拧的光。
		vec2 whirl = vec2(turn / TAU * 2.0 + a * 0.9 - now * 0.4, a * 0.22 - now * 0.22);
		float torn = mottle(vec2(cos(turn), sin(turn)) * 0.11 + vec2(float(i) * 0.37, now * 0.16));
		float edge = size * mix(0.75, 1.0, smoothstep(0.0, 0.10, since)) + (torn - 0.5) * 0.24;
		float inside = 1.0 - smoothstep(edge - 0.05, edge + 0.01, a);
		body += hold * inside * (0.16 + 0.34 * smoothstep(0.30, 0.75, mottle(whirl)) + 0.40 * smoothstep(edge * 0.35, edge, a) + 0.5 * exp(-pow(a / (size * 0.55), 2.0)));
		bright += hold * smoothstep(edge - 0.075, edge - 0.03, a) * inside * (0.55 + 0.9 * torn);
		ink += hold * smoothstep(edge - 0.02, edge + 0.02, a) * (1.0 - smoothstep(edge + 0.02, edge + 0.11, a));
		core += p * hold * exp(-pow(a / (0.10 + 0.10 * p), 2.0));

		// 从盾面各处吸过来的光流：头亮尾细，弯着往里走，长短快慢都不一样。
		for (int k = 0; k < 2; k++) {
			float many = k == 0 ? 9.0 : 7.0;
			float bend = k == 0 ? 0.55 : 0.85;
			float u = (turn / TAU + 0.5) * many + bend * a + float(k) * 0.43;
			float slot = mod(floor(u), many);
			vec3 dice = fract(sin(vec3(slot * 12.9 + float(i) * 7.1 + float(k) * 3.3) + vec3(0.0, 1.7, 4.1)) * 43758.5);
			float off = abs(fract(u) - 0.5 + (dice.x - 0.5) * 0.5) * TAU / many * a;
			float run = fract(now * (2.6 + 1.6 * dice.y) + dice.z);
			float head = mix(size + 0.75 + 0.75 * dice.x, size * 0.7, run * run);
			float tail = 0.55 + 0.65 * dice.y;
			float along = (a - head) / tail;
			float wide = 0.040 * (1.0 - along) * smoothstep(0.0, 0.22, along) * step(along, 1.0);
			float stroke = (1.0 - smoothstep(wide * 0.3, wide + 0.006, off)) * smoothstep(0.0, 0.006, wide) * smoothstep(0.0, 0.25, run) * smoothstep(1.0, 0.85, run) * smoothstep(0.12, 0.40, facing);
			bright += stroke * hold;
			ink += (1.0 - smoothstep(wide, wide + 0.035, off)) * smoothstep(0.0, 0.006, wide) * (1.0 - stroke) * smoothstep(0.0, 0.25, run) * smoothstep(1.0, 0.85, run) * hold * 0.6;
		}

		// 顶住以后荡开的一圈，越远越细越淡。
		float far = size * 0.8 + (1.0 - exp(-t * 4.0)) * (1.1 + 0.6 * p);
		float fade = smoothstep(0.02, 0.08, t) * exp(-t * 4.2);
		float ring = 1.0 - smoothstep(0.0, 0.05, abs(a - far));
		bright += ring * fade * (0.6 + 0.8 * torn);
		ink += (1.0 - smoothstep(0.0, 0.07, abs(a - far - 0.08))) * fade * 0.8;
		push += out_way / max(length(out_way), 0.05) * p * (0.16 * ring * fade - 0.16 * hold * inside * smoothstep(0.0, edge, a));
	}
	body = min(body, 1.0);
	bright = min(bright, 1.0);
	ink = min(ink, 1.0);
	core = min(core, 1.3);
	roused = min(roused, 1.0);

	// 折射：边上弯得多，中间不弯。按米算，镜头拉远拉近都一样。
	vec3 lean = (VIEW_MATRIX * vec4(push, 0.0)).xyz;
	vec2 metres = -normalize(NORMAL).xy * 0.34 * pow(rim, 1.6) * (0.75 + 0.5 * swirl) + lean.xy;
	vec2 bent = SCREEN_UV + metres * vec2(PROJECTION_MATRIX[0][0], -PROJECTION_MATRIX[1][1]) * 0.5;
	float z = texture(depth, bent).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(bent * 2.0 - 1.0, z, 1.0);
	// 站在罩子前面的人不该被折进来。
	if (behind.z / behind.w > VERTEX.z) bent = SCREEN_UV;
	vec3 seen = texture(screen, bent).rgb;

	float warp = clamp(smoothstep(0.10, 0.45, rim) + length(lean) * 14.0, 0.0, 1.0) * max(there, step(0.02, body + bright + ink));
	// 薄薄的光面：边上一线亮，靠里慢慢没有；左上一道、右下一小道反光；贴着水面一圈细线。
	float skin = pow(rim, 3.2) * 0.62 + smoothstep(0.80, 0.97, rim) * 0.34;
	vec3 view_n = normalize(NORMAL);
	float gloss = smoothstep(0.955, 0.995, dot(view_n, normalize(vec3(-0.52, 0.60, 0.61)))) * 0.26 * (0.5 + swirl);
	float foot = (1.0 - smoothstep(0.0, 0.07, above)) * 0.40;
	float calm = (skin * (0.65 + 0.7 * swirl) * (1.0 + 1.1 * roused) + gloss + foot + 0.035 + 0.05 * roused) * there + seam * 0.30;

	vec3 color = seen;
	float cover = warp;
	vec3 tint = mix(jade, film, smoothstep(0.2, 0.9, swirl + gloss));
	color = mix(color, tint * 1.15, clamp(calm, 0.0, 0.85));
	cover = max(cover, clamp(calm, 0.0, 0.85));
	// 先压一层深的托底，再叠亮的，落在白雾、蓝水和绿团子上都看得清。
	color = mix(color, deep, clamp(ink * 0.70, 0.0, 0.80));
	color = mix(color, energy * 1.5, clamp(body * 0.50, 0.0, 0.70));
	color = mix(color, mix(energy, vec3(1.0), 0.65) * 2.4, clamp(bright, 0.0, 0.95));
	color = mix(color, hot * 3.0, clamp(core, 0.0, 1.0));
	cover = max(cover, clamp(max(max(body * 0.50, bright), max(ink * 0.85, core)), 0.0, 1.0));
	ALBEDO = color;
	ALPHA = cover;
}
