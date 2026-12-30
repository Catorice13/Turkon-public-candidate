shader_type spatial;
render_mode cull_back, depth_draw_never;
// 铺在地上的一摊糯米皮：和青团身上撕下来的是同一张皮，摊薄了，略透，油亮。外沿就是粘脚的边，和判定是同一段、同一个半宽。
// 中间薄，看得见底下；边上收成厚厚一圈，圆滚滚的，看着是黏的。油光画成一两块边缘清楚的亮斑，和团子身上的一样。
// 面片本身贴着地，只当画布；厚度是沿着视线一步步找出来的，所以踩在上面的脚、画在上面的红圈都不会被它挡住。
// 颜色以 foes/jade.gdshader 开头那几个为准，goo_view.gd 开场时照抄过来；这里写的只是拿不到时的备用。
uniform vec3 shade : source_color = vec3(0.082, 0.165, 0.008);
uniform vec3 body : source_color = vec3(0.176, 0.365, 0.014);
uniform vec3 bright : source_color = vec3(0.265, 0.465, 0.020);
uniform vec3 gleam : source_color = vec3(0.88, 0.96, 1.0);
// 中间最薄的地方有多实，1 是完全不透。
uniform float solid = 0.80;
// 两端，单位米，相对面片中心；half_size 是面片半边长。
uniform vec2 from = vec2(0.0);
uniform vec2 to = vec2(0.0, 1.0);
uniform vec2 half_size = vec2(1.0);
uniform float half_width = 1.0;
// 边上那一圈现在多厚，单位米。中间不到它的一半。
uniform float tall = 0.075;
// 边上往里缩、拉出丝来，0 到 1。丝的尖一直在判定的边上，不超出去。
uniform float pull = 0.0;

varying vec2 at;
varying vec3 world;
varying vec2 spot;
varying vec2 lean;
varying float brim;
varying float film;
varying float dim;

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(0.0, 1.0, fract(p));
	vec4 h = fract(sin(vec4(dot(cell, vec2(127.1, 311.7)), dot(cell + vec2(1, 0), vec2(127.1, 311.7)), dot(cell + vec2(0, 1), vec2(127.1, 311.7)), dot(cell + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, part.x), mix(h.z, h.w, part.x), part.y);
}

// 平滑的起伏，没有颗粒，和 jade.gdshader 里的是同一种。
vec2 swell(vec2 p) {
	p += 0.55 * sin(p.yx * 1.7 + vec2(0.4, 2.1));
	return sin(p * 1.3 + vec2(1.0, 3.7)) * cos(p.yx * 1.1 + vec2(2.6, 0.3));
}

// 离边还有多远，已经把往里缩的那截算进去。
float inside(vec2 p) {
	vec2 way = to - from;
	vec2 out_way = p - from - way * clamp(dot(p - from, way) / max(dot(way, way), 0.0001), 0.0, 1.0);
	float off = length(out_way);
	float depth = half_width - off;
	if (pull > 0.001 && depth > 0.0) {
		// 像揭起来的面皮：稀稀几处还粘在边上，被扯成细尖，两处之间往里凹成一道弧。
		// 同一条往外的线上，往里缩多少只看它落在边上的哪一点。
		vec2 rim = p + out_way / max(off, 0.001) * depth;
		float stuck = 1.0 - abs(2.0 * grain(rim * 2.3 + 3.0) - 1.0);
		depth -= pull * 0.24 * (1.0 - pow(stuck, 4.0));
	}
	return depth;
}

// 边上那一圈有多鼓。
float bead(float depth) {
	return exp(-pow((depth - 0.13) / 0.085, 2.0));
}

float height(vec2 p) {
	float depth = inside(p);
	if (depth <= 0.0) {
		return 0.0;
	}
	float round_off = 1.0 - pow(1.0 - clamp(depth / 0.20, 0.0, 1.0), 2.6);
	return tall * round_off * (0.40 + 0.09 * swell(p * 2.6 + 4.0).x + 0.62 * bead(depth));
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
	spot = at - slide * (1.0 - found);
	float depth = inside(spot);
	if (found < 0.0 || depth <= 0.0) {
		discard;
	}
	const float NUDGE = 0.012;
	float here = height(spot);
	lean = clamp(vec2(height(spot + vec2(NUDGE, 0.0)) - here, height(spot + vec2(0.0, NUDGE)) - here) / NUDGE, vec2(-2.2), vec2(2.2));
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(-lean.x, 1.0, -lean.y));
	brim = bead(depth);
	film = swell(spot * 3.4 + 20.0).x * 0.7 + swell(spot * 8.0 + 30.0).y * 0.3;
	// 厚的一圈颜色深，贴着地的那条线最深；中间薄，透着浅色。
	dim = mix(1.0, 0.80, brim) * mix(0.45, 1.0, smoothstep(0.0, 0.07, depth));
	ALBEDO = mix(shade, body, 0.6) * dim;
	ALPHA = mix(solid, 1.0, smoothstep(0.30, 0.10, depth));
	// 光泽都在 light() 里做，这里不另要环境反射。
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}

// 一块亮斑。c 是正中，wide 是长短两个方向的半径，长的那边顺着地毯。
float patch(vec2 c, vec2 wide) {
	vec2 way = to - from;
	way = dot(way, way) > 0.0001 ? normalize(way) : vec2(0.0, 1.0);
	vec2 d = spot - c;
	// 表面一起伏，亮斑的边跟着弯。
	vec2 q = vec2(dot(d, way), dot(d, vec2(-way.y, way.x))) / wide + lean * 0.35;
	float off = length(q) + 0.42 * film;
	return (1.0 - smoothstep(0.90, 1.0, off)) * mix(1.0, 0.55, smoothstep(0.15, 1.0, off));
}

// 和团子的皮同一套算法：照到光的地方由 body 走到 bright，薄的地方更亮。
void light() {
	float facing = dot(NORMAL, LIGHT);
	float soak = clamp((facing + 0.18) / 1.18, 0.0, 1.0) * ATTENUATION;
	vec3 rice = mix(body, bright, smoothstep(0.25, 1.0, soak + 0.30 * (1.0 - brim)));
	DIFFUSE_LIGHT += rice * dim / max(ALBEDO, vec3(0.001)) * soak * soak * LIGHT_COLOR / PI;
	vec2 way = to - from;
	vec2 side = dot(way, way) > 0.0001 ? normalize(vec2(-way.y, way.x)) : vec2(1.0, 0.0);
	float oil = patch(mix(from, to, 0.22) + side * half_width * 0.22, vec2(0.50, 0.24) * half_width);
	oil = max(oil, 0.60 * patch(mix(from, to, 0.90) - side * half_width * 0.30, vec2(0.34, 0.13) * half_width));
	// 鼓起来的那一圈，朝着光的一侧有一道细亮线，油没抹到的地方断开。
	float tip = dot(NORMAL, normalize(LIGHT + VIEW));
	oil = max(oil, 0.75 * brim * smoothstep(0.965, 0.985, tip + 0.012 * film));
	vec3 cool = mix(LIGHT_COLOR, vec3(dot(LIGHT_COLOR, vec3(0.2126, 0.7152, 0.0722))), 0.75);
	SPECULAR_LIGHT += gleam * oil * 0.75 * ATTENUATION * cool / PI;
}
