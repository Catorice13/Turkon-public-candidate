shader_type spatial;
render_mode cull_back, shadows_disabled;
// 铺在地上的一摊糯米：外沿就是粘脚的边，和判定是同一段、同一个半宽。湿润发亮，有厚度，能映出旁边的东西。
// 不透明，靠裁边：透明的东西拿不到屏幕空间反射。面片本身贴着地，只当画布；厚度是沿着视线一步步找出来的，
// 所以踩在上面的脚、画在上面的红圈都不会被它挡住。
uniform vec3 night : source_color = vec3(0.07, 0.27, 0.18);
uniform vec3 mid : source_color = vec3(0.30, 0.58, 0.30);
uniform vec3 pale : source_color = vec3(0.76, 0.93, 0.54);
// 两端，单位米，相对面片中心；half_size 是面片半边长。
uniform vec2 from = vec2(0.0);
uniform vec2 to = vec2(0.0, 1.0);
uniform vec2 half_size = vec2(1.0);
uniform float half_width = 1.0;
// 现在多厚，单位米。
uniform float tall = 0.075;
// 边上往里缩、拉出丝来，0 到 1。丝的尖一直在判定的边上，不超出去。
uniform float pull = 0.0;

varying vec2 at;
varying vec3 world;
varying float soft_light;

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(0.0, 1.0, fract(p));
	vec4 h = fract(sin(vec4(dot(cell, vec2(127.1, 311.7)), dot(cell + vec2(1, 0), vec2(127.1, 311.7)), dot(cell + vec2(0, 1), vec2(127.1, 311.7)), dot(cell + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, part.x), mix(h.z, h.w, part.x), part.y);
}

// 离边还有多远，已经把往里缩的那截算进去。
float inside(vec2 p) {
	vec2 way = to - from;
	vec2 out_way = p - from - way * clamp(dot(p - from, way) / max(dot(way, way), 0.0001), 0.0, 1.0);
	float off = length(out_way);
	float depth = half_width - off;
	if (pull > 0.001 && depth > 0.0) {
		// 同一条往外的线上，丝的粗细只看它落在边上的哪一点。
		vec2 rim = p + out_way / max(off, 0.001) * depth;
		float thread = smoothstep(0.52, 0.80, grain(rim * 6.5 + 3.0));
		depth -= pull * 0.26 * (1.0 - thread * smoothstep(-0.05, 0.10, depth));
	}
	return depth;
}

float height(vec2 p) {
	float depth = inside(p);
	if (depth <= 0.0) {
		return 0.0;
	}
	float body = 1.0 - pow(1.0 - clamp(depth / 0.24, 0.0, 1.0), 2.6);
	float lip = exp(-pow((depth - 0.14) / 0.09, 2.0));
	float lumps = grain(p * 2.3) * 0.65 + grain(p * 6.0 + 9.0) * 0.35;
	return tall * body * (0.62 + 0.30 * lumps + 0.24 * lip);
}

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 look = PROJECTION_MATRIX[3][3] > 0.5 ? -normalize(INV_VIEW_MATRIX[2].xyz) : normalize(world - INV_VIEW_MATRIX[3].xyz);
	// 从最高处走到地面，水平方向一共挪这么多。
	float top = tall * 1.2;
	vec2 slide = look.xz / max(-look.y, 0.15) * top;
	float was = top - height(at - slide);
	float found = -1.0;
	for (int i = 1; i <= 14; i++) {
		float t = float(i) / 14.0;
		float now = top * (1.0 - t) - height(at - slide * (1.0 - t));
		if (now <= 0.0) {
			found = t - (1.0 / 14.0) * (-now) / max(was - now, 0.0001);
			break;
		}
		was = now;
	}
	vec2 spot = at - slide * (1.0 - found);
	float depth = inside(spot);
	if (found < 0.0 || depth <= 0.0) {
		discard;
	}
	const float NUDGE = 0.012;
	float here = height(spot);
	vec2 lean = vec2(height(spot + vec2(NUDGE, 0.0)) - here, height(spot + vec2(0.0, NUDGE)) - here) / NUDGE;
	// 米粒的细小起伏，只动明暗。
	vec2 rice = vec2(grain(spot * 24.0), grain(spot * 24.0 + 50.0)) - 0.5;
	lean = clamp(lean, vec2(-2.2), vec2(2.2)) + rice * 0.22;
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(-lean.x, 1.0, -lean.y));
	float veil = grain(spot * 3.1 + 20.0);
	soft_light = clamp(1.0 - here / max(tall, 0.001), 0.0, 1.0);
	float foot = smoothstep(0.0, 0.10, depth);
	ALBEDO = mix(night, mid, 0.35 + 0.45 * veil) * mix(0.55, 1.0, foot);
	ROUGHNESS = 0.07 + 0.10 * veil;
	SPECULAR = 0.9;
	METALLIC = 0.12;
}

// 和团子的皮一样：照到光的地方透出淡黄绿，边上薄的地方更透。
void light() {
	float facing = clamp((dot(NORMAL, LIGHT) + 0.25) / 1.25, 0.0, 1.0);
	float glow = facing * ATTENUATION;
	vec3 jade = mix(mid, pale, smoothstep(0.35, 0.95, glow + 0.30 * soft_light));
	DIFFUSE_LIGHT += jade / max(ALBEDO, vec3(0.001)) * glow * LIGHT_COLOR / PI * 0.72;
	vec3 half_way = normalize(LIGHT + VIEW);
	float spread = max(ROUGHNESS * ROUGHNESS, 0.004);
	float tip = max(dot(NORMAL, half_way), 0.0);
	float round_off = tip * tip * (spread * spread - 1.0) + 1.0;
	float shine = min(spread * spread / (PI * round_off * round_off), 60.0);
	float edge = 0.06 + 0.94 * pow(1.0 - max(dot(LIGHT, half_way), 0.0), 5.0);
	SPECULAR_LIGHT += shine * 0.25 * edge * max(dot(NORMAL, LIGHT), 0.0) * LIGHT_COLOR * ATTENUATION;
}
