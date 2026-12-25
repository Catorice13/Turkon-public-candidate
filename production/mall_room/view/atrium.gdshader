shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// 提案“无尽中庭”：栏杆外一层层没有尽头的楼层和扶梯。
// 正交镜头没有近大远小，所以这里另用一台透视的假镜头，逐像素算视线打在天井的哪一层、哪一间店上。
uniform vec2 eye = vec2(0.0);      // 玩家镜头在它自己的横、竖方向上走了多远，用来做视差
uniform float tilt = 0.227;          // 玩家镜头的俯角，战斗时低头能看到下面几层
uniform float ahead = 0.0;           // 往画面深处走了多远
uniform vec2 span = vec2(11.2, 6.3); // 画面宽高（米）
uniform vec3 haze : source_color = vec3(0.22, 0.30, 0.50);
uniform float power = 0.72;
varying vec2 at;

const float HALF = 15.0;    // 天井半宽
const float FAR = 34.0;     // 对面有多远
const float STOREY = 3.9;
const float DEEP = 3.0;     // 每层走廊往里退多深

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }

vec3 brand(float h) {
	vec3 c = vec3(1.0, 0.34, 0.16);
	c = mix(c, vec3(1.0, 0.42, 0.72), step(0.22, h));
	c = mix(c, vec3(0.22, 0.86, 0.80), step(0.42, h));
	c = mix(c, vec3(1.0, 0.74, 0.18), step(0.62, h));
	return mix(c, vec3(0.30, 0.60, 1.0), step(0.82, h));
}

// 一面墙：u 是沿墙方向，y 是高度，slant 是视线每往里一米在 u 和 y 上走多少。
vec3 gallery(float u, float y, vec2 slant, float wall) {
	float level = floor(y / STOREY);
	float f = y - level * STOREY;
	vec3 slab = vec3(0.30, 0.33, 0.40);
	if (f < 0.42) {
		float strip = smoothstep(0.05, 0.02, abs(f - 0.12));
		return slab * 0.5 + vec3(1.0, 0.72, 0.38) * strip * 1.5;
	}
	// 退进去的走廊：先看打不打到天花、地面，否则打到店面。
	float t = DEEP;
	float ceiling = slant.y > 0.0 ? (STOREY - f) / slant.y : 1e5;
	float ground = slant.y < 0.0 ? (0.42 - f) / slant.y : 1e5;
	vec3 c;
	if (min(ceiling, ground) < DEEP) {
		t = min(ceiling, ground);
		float uu = u + slant.x * t;
		if (ceiling < ground) {
			float lamp = step(0.62, fract(uu / 1.9)) * step(0.25, t / DEEP) * step(t / DEEP, 0.55);
			c = vec3(0.10, 0.11, 0.15) + vec3(1.0, 0.86, 0.66) * lamp * 1.3;
		} else {
			c = vec3(0.24, 0.26, 0.31) * (0.4 + 0.6 * t / DEEP);
		}
	} else {
		float uu = u + slant.x * DEEP;
		float ff = f + slant.y * DEEP;
		float cell = floor(uu / 4.4);
		float x = fract(uu / 4.4);
		float h = hash(vec2(cell + wall * 17.0, level));
		vec3 glow = brand(h);
		float window = step(0.06, x) * step(x, 0.94) * step(ff, 2.55);
		// 店里：下半截是柜台，后墙上几块亮的菜单，其余是暖光。
		float menu = step(1.35, ff) * step(ff, 2.15) * step(0.16, fract(x * 3.0 + h)) * step(0.35, hash(vec2(floor(x * 3.0 + h) + cell * 7.0, level)));
		float bar = step(ff, 1.02);
		float shelf = mix(0.55 + 0.9 * menu, 0.95 - 0.5 * step(0.90, ff), bar);
		c = mix(vec3(0.07, 0.08, 0.11), mix(vec3(1.0, 0.72, 0.42), glow, 0.55) * shelf * 0.42 * (0.55 + 0.45 * smoothstep(2.55, 0.6, ff)), window);
		float sign = step(0.14, x) * step(x, 0.86) * step(2.72, ff) * step(ff, 3.35);
		float letters = step(0.35, fract(x * 9.0 + h * 5.0)) * step(2.86, ff) * step(ff, 3.21);
		c = mix(c, glow * (0.12 + 1.75 * letters), sign);
	}
	// 玻璃栏杆和扶手。
	float rail = smoothstep(0.05, 0.02, abs(f - 1.52));
	c = mix(c, vec3(0.80, 0.90, 0.98), 0.10 * step(f, 1.52));
	return mix(c, vec3(0.10, 0.11, 0.13), rail * 0.8);
}

void vertex() { at = (UV - 0.5) * vec2(1.0, -1.0); }

void fragment() {
	vec2 q = at * span;
	// 假镜头的俯角跟着真镜头，但低头的幅度收一些，免得战斗时背景全是深渊。
	float down = 0.20 + (tilt - 0.227) * 0.55;
	vec3 ray = normalize(vec3(q.x, q.y * cos(down) - 8.6 * sin(down), -8.6 * cos(down) - q.y * sin(down)));
	vec3 from = vec3(eye.x * 0.16, eye.y * 0.62 + 1.9 + ahead * 0.03, 0.0);
	float side = ray.x > 0.0 ? 1.0 : -1.0;
	float to_side = (HALF * side - from.x) / (abs(ray.x) < 1e-4 ? 1e-4 * side : ray.x);
	float to_far = FAR / -ray.z;
	float t = min(to_side, to_far);
	vec3 hit = from + ray * t;
	vec3 c;
	if (to_side < to_far) c = gallery(-hit.z, hit.y, vec2(-ray.z, ray.y) / abs(ray.x), side + 1.0);
	else c = gallery(hit.x, hit.y, vec2(ray.x, ray.y) / -ray.z, 5.0);
	float far = t;
	// 天井中间一部部交错的扶梯，每上一层换一个方向，前后两排。
	for (int i = 0; i < 1; i++) {
		float z = 25.0;
		float reach = z / -ray.z;
		if (reach > t) continue;
		vec3 p = from + ray * reach;
		float shift = -1.5;
		float x = p.x - shift;
		for (int k = -1; k <= 1; k++) {
			float level = floor(p.y / STOREY) + float(k);
			float turn = mod(level + float(i), 2.0) * 2.0 - 1.0;
			float along = clamp(x * turn / 7.6 + 0.5, 0.0, 1.0);
			float body = p.y - (level + along) * STOREY;
			float within = step(abs(x), 4.3);
			float truss = step(-0.34, body) * step(body, 0.12) * within;
			float glass = step(0.12, body) * step(body, 1.05) * within;
			float hand = smoothstep(0.09, 0.05, abs(body - 1.08)) * within;
			float led = smoothstep(0.07, 0.03, abs(body + 0.22)) * within;
			vec3 steel = vec3(0.17, 0.19, 0.25) * (0.55 + 0.45 * smoothstep(-0.34, 0.12, body));
			float seen = max(truss, max(hand, glass * 0.16));
			if (seen > 0.0) {
				vec3 look = mix(steel, vec3(0.06, 0.07, 0.09), hand);
				look = mix(look, vec3(0.72, 0.86, 0.96), glass * (1.0 - hand) * (1.0 - truss));
				look += vec3(0.35, 0.70, 1.0) * led * 1.5;
				float mist = 1.0 - exp(-reach * 0.022);
				c = mix(c, look, seen);
				far = mix(far, reach, step(0.5, seen));
			}
		}
	}
	// 越远、越往上下看，越融进雾里，看不到尽头。
	float depth = 1.0 - exp(-pow(max(far - 12.0, 0.0) * 0.026, 1.3));
	float well = smoothstep(5.0, 34.0, abs(hit.y - from.y));
	vec3 fog = haze * mix(0.75, 1.25, smoothstep(-14.0, 14.0, hit.y - from.y));
	c = mix(c, fog, clamp(max(depth, well), 0.0, 1.0));
	ALBEDO = c * power;
}
