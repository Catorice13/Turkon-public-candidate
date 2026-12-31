// 狂暴的火长什么样，火焰和尖上的折射共用这一份，两边才对得上。
// p 是朝着镜头的竖片上的位置，单位米：x 往画面右边，y 离地多高。返回值大于 0 是火里，越大越靠里。
// 火贴着身子从地面裹上来，越往上越往中间收，收成几条尖的火舌。改样子前先在 C:/Turkon/production/enemies/sushi_four/build/flame_look.py 里看，几秒一张。
instance uniform float blaze = 0.0;
instance uniform float clock = 0.0;
// 身子往反方向拖多少，世界方向，米。
instance uniform vec3 drift = vec3(0.0);

float hash21(vec2 p) { return fract(sin(dot(mod(p, 64.0), vec2(41.3, 289.1))) * 43758.5); }
float noise21(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

float flame_top() { return 1.62 + 1.12 * blaze; }

// stir 带出这里的热气往哪边推。front 是脚前那一片，只有矮矮一排。
float flame(vec2 p, bool front, out vec2 stir) {
	float t = clock;
	float x = p.x;
	float y = p.y;
	float w1 = noise21(vec2(x, y * 0.8 - t * 1.7)) - 0.5;
	float w2 = noise21(vec2(x * 2.6, y * 1.5 - t * 3.0)) - 0.5;
	stir = vec2(w1 * 0.7 + w2 * 0.6, w2 * 0.9 - w1 * 0.3);
	x += w1 * 0.50 * smoothstep(0.2, 1.8, y) + w2 * 0.26 * smoothstep(0.0, 1.2, y);
	float n = noise21(vec2(x * 3.6, y * 0.62 - t * 2.5)) * 0.58 + noise21(vec2(x * 7.7 + 3.1, y * 1.25 - t * 4.1)) * 0.28 + noise21(vec2(x * 15.0 + 9.0, y * 2.8 - t * 6.2)) * 0.14;
	float full = min(blaze, 1.0);
	if (front) {
		float d = 1.0 - y / ((0.24 + 0.36 * abs(x)) * mix(0.5, 1.0, full));
		d -= max(abs(x) - 0.62, 0.0) * 2.6;
		return d * 0.80 + (n - 0.56) * 1.9;
	}
	float up = max(y - 0.62, 0.0);
	float away = (length(vec2(x / 0.86, up / 1.10)) - 1.0) * 0.90;
	float thick = 0.32 * mix(0.45, 1.0, full) + max(flame_top() - 1.72, 0.0) * smoothstep(0.45, 1.8, y) * (1.0 - 0.70 * pow(min(abs(x) / 1.15, 1.0), 1.5));
	// 根部收到脚边，不从身子外面的地上冒。
	away += max(abs(p.x) - (0.72 + max(p.y, 0.0) * 0.9), 0.0) * 2.2;
	float high = smoothstep(0.15, 1.6, y);
	float lick = 1.0 - abs(2.0 * noise21(vec2(x * 2.7 + 5.5, y * 0.40 - t * 1.9)) - 1.0);
	return 0.80 - away / thick + (n - 0.5) * (0.70 + 0.95 * high) + (lick - 0.55) * 0.55 * high;
}

// 竖着的一片，只绕竖轴转向镜头。corner 是片上的角，从 (-0.5, 0) 到 (0.5, 1)。
// round 大于 0 时沿着脚边的半个圆往镜头这边弯，单位米。
vec3 flame_card(vec2 corner, vec2 size, float low, float ahead, float round_by, mat4 model, mat4 inv_view, out vec2 p) {
	vec3 right = inv_view[0].xyz;
	vec3 back = normalize(vec3(inv_view[2].x, 0.0, inv_view[2].z));
	p = vec2(corner.x * size.x, low + corner.y * size.y);
	ahead += round_by * sqrt(max(1.0 - p.x * p.x, 0.0));
	vec3 at = model[3].xyz + right * p.x + vec3(0.0, p.y, 0.0) + back * ahead;
	// 往反方向拖，越高拖得越多。
	p.x -= dot(drift, right) * p.y * p.y * 0.28;
	return at;
}
