shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 分段招式留下的痕迹，一张面片画一个。颜色是亮处的颜色，墨色固定。
// INSTANCE_CUSTOM：x 种类，y 过了多久（0 刚出现，1 该消失），z 随机数，w 长宽比。
// 种类：0 斩痕，1 往外推的风圈，2 尘团，3 往里收的风圈，4 沿路留下的细痕。
const vec3 INK = vec3(0.030, 0.045, 0.055);
varying flat vec4 mark;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { mark = INSTANCE_CUSTOM; }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float age = mark.y;
	float seed = mark.z * 57.0;
	vec3 paint = INK;
	float cover = 0.0;
	if (mark.x < 0.5) {
		// 斩痕：一头快一头慢的细长墨刃，中间一道亮口。先亮口，后墨散。
		float shape = pow(max(1.0 - p.x * p.x, 0.0), 0.8) * mix(0.72, 1.0, p.x * 0.5 + 0.5);
		float open = smoothstep(0.0, 0.10, age);
		float shut = 1.0 - smoothstep(0.12, 0.72, age);
		float drawn = 1.0 - smoothstep(open * 2.4 - 1.25, open * 2.4 - 1.15, p.x);
		float hair = noise(vec2(p.x * 3.0 + seed, p.y * 11.0 + seed)) * 0.6 + noise(vec2(p.x * 9.0 - seed, p.y * 27.0)) * 0.4;
		float body = shape * mix(0.10, 1.0, shut) - abs(p.y) - (hair - 0.35) * 0.45 * (0.35 + age);
		// 平涂的墨，起笔实，收笔处顺着笔势裂出飞白，越旧裂得越开。
		float q = p.y / max(shape, 0.02);
		float streak = noise(vec2(p.x * 1.8 + seed, q * 7.0 + seed)) * 0.55 + noise(vec2(p.x * 3.5 - seed, q * 17.0)) * 0.45;
		float gap = mix(0.10, 0.58, clamp(smoothstep(-0.1, 1.0, p.x) + age * 0.7, 0.0, 1.0));
		float bristle = smoothstep(gap - 0.05, gap + 0.05, streak);
		cover = smoothstep(0.0, 0.05, body) * drawn * bristle * (1.0 - smoothstep(0.60, 1.0, age + (hair - 0.5) * 0.4));
		// 亮口细而硬，只在刚划开时露一下。
		float core = shape * 0.24 * (1.0 - smoothstep(0.10, 0.55, age)) - abs(p.y + 0.04) - (hair - 0.5) * 0.08;
		paint = mix(INK, COLOR.rgb, smoothstep(0.0, 0.03, core));
		cover = max(cover, smoothstep(0.0, 0.03, core) * drawn);
	} else if (mark.x < 1.5 || (mark.x > 2.5 && mark.x < 3.5)) {
		// 风圈：贴地一圈断续的笔触。3 是倒着收拢。
		bool gather = mark.x > 2.5;
		float t = gather ? 1.0 - age : 1.0 - pow(1.0 - age, 3.0);
		float r = length(p);
		float a = atan(p.y, p.x);
		float edge = mix(0.22, 0.90, t);
		float wide = gather ? 0.05 : mix(0.24, 0.07, t);
		float hair = noise(vec2(a * 5.0 + seed + r * 3.0, r * 16.0)) * 0.6 + noise(vec2(a * 13.0 - seed, r * 34.0)) * 0.4;
		float ring = 1.0 - smoothstep(0.0, wide, abs(r - edge + (hair - 0.5) * 0.06));
		float fade = gather ? smoothstep(0.0, 0.35, age) : 1.0 - smoothstep(0.30, 1.0, age);
		cover = smoothstep(0.28, 0.55, ring * (0.45 + hair)) * fade;
		paint = mix(COLOR.rgb, INK, smoothstep(0.45, 0.9, ring) * (gather ? 1.0 : 0.62));
		cover *= gather ? 1.0 : 0.85;
	} else if (mark.x < 2.5) {
		// 尘团：淡墨边、里面发白的一小朵。
		float r = length(p) + (noise(p * 2.6 + seed) - 0.5) * 0.55;
		float grow = mix(0.45, 0.85, 1.0 - pow(1.0 - age, 2.0));
		float puff = 1.0 - smoothstep(grow - 0.16, grow, r);
		float rim = smoothstep(grow - 0.34, grow - 0.06, r);
		paint = mix(COLOR.rgb, COLOR.rgb * 0.62, rim * 0.6);
		cover = puff * 0.72 * (1.0 - smoothstep(0.25, 1.0, age));
	} else {
		// 细痕：一条悬着的墨线，等着炸开。
		float drawn = 1.0 - smoothstep(age * 40.0 - 1.1, age * 40.0 - 1.0, p.x);
		float line = 0.30 * pow(max(1.0 - p.x * p.x, 0.0), 0.5) - abs(p.y) + (noise(vec2(p.x * 7.0 + seed, 1.0)) - 0.5) * 0.12;
		cover = smoothstep(0.0, 0.10, line) * drawn * 0.85;
		paint = mix(INK, COLOR.rgb, smoothstep(0.16, 0.24, line) * 0.8);
	}
	ALBEDO = paint;
	ALPHA = clamp(cover * COLOR.a, 0.0, 1.0);
}
