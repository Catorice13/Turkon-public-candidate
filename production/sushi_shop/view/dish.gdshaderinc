// 小菜盘共用的表面：一只碟子一个网格、整圈一种材质，是釉、是鱼还是米写在顶点上（由 production/sushi_shop/build/ 的 Blender 脚本写）。
//   COLOR 颜色（sRGB），A 是烘好的遮蔽；UV 是 [哪种材质, 粗糙度]；UV2 是花纹坐标（米）
//   INSTANCE_CUSTOM 是这一只碟子的釉色（sRGB）和一个随机数
// 整体压过亮度和饱和度：盘子是背景，不能比首领和弹丸抢眼。
uniform float calm_tone = 0.90;
uniform float calm_tint = 0.90;
varying flat int kind;
varying float base_rough;
varying vec2 grain;
varying vec3 world;
varying vec3 spot;
varying vec4 vert;
varying flat vec4 glaze;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise21(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}
float noise3(vec3 p) { return (noise21(p.xy + p.z * 0.71) + noise21(p.zy * 1.13 + 7.7) + noise21(p.xz * 0.93 + 3.1)) / 3.0; }
vec3 lin(vec3 c) {
	c = clamp(c, vec3(0.0), vec3(1.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
// 比一个像素还细的花纹淡掉，不闪。
float seen(float size, float px) { return 1.0 - smoothstep(size * 0.35, size * 0.9, px); }

void dish_look(float px, out vec3 tint, out float rough, out float bumps, out vec3 through, out float wet) {
	tint = lin(vert.rgb);
	rough = clamp(base_rough, 0.0, 1.0);
	bumps = 0.0;
	through = vec3(0.0);
	wet = 0.5;
	vec3 p = spot + glaze.a * 3.7;
	if (kind == 0) { // 釉：手拉坯的缓缓起伏，零星几粒铁点
		tint = lin(glaze.rgb) * vert.rgb * vert.rgb;
		tint *= 0.93 + 0.14 * noise3(p * 9.0);
		tint *= 1.0 - 0.45 * smoothstep(0.80, 0.86, noise3(p * 95.0)) * seen(0.012, px);
		bumps = 0.0009 * noise3(p * 13.0);
		wet = 0.65;
	} else if (kind == 1) { // 漆器、素胎、小件
		tint *= 0.95 + 0.10 * noise3(p * 40.0);
	} else if (kind == 2 || kind == 3) { // 生鱼：一道道斜着弯的白筋，薄的地方透光
		float bend = grain.x + abs(grain.y) * 0.75 + 0.012 * sin(grain.x * 17.0 + glaze.a * 6.0);
		float wave = fract(bend * (kind == 2 ? 21.0 : 33.0) + 0.35 * noise21(grain * 14.0));
		float width = kind == 2 ? 0.075 : 0.05;
		float soft = 0.10 + px * (kind == 2 ? 21.0 : 33.0);
		float line = smoothstep(width + soft, width, abs(wave - 0.5) * 2.0 * 0.5) * (kind == 2 ? 0.62 : 0.25);
		tint = mix(tint, kind == 2 ? vec3(0.62, 0.36, 0.24) : vec3(0.36, 0.12, 0.11), line);
		tint *= 0.92 + 0.16 * noise21(vec2(grain.x * 30.0, grain.y * 90.0));
		bumps = -0.0010 * line + 0.0006 * noise3(p * 50.0);
		through = tint * vec3(0.55, 0.28, 0.20);
		wet = 0.75;
	} else if (kind == 4) { // 虾、贝柱、姜：细细的纤维，半透
		tint *= 0.93 + 0.14 * noise21(grain * vec2(46.0, 120.0));
		bumps = 0.0006 * noise21(grain * vec2(60.0, 170.0));
		through = tint * vec3(0.42, 0.30, 0.24);
		wet = 0.7;
	} else if (kind == 5) { // 米饭：一粒粒是真的凸起，这里只给一点透
		tint *= 0.96 + 0.08 * noise3(p * 60.0);
		through = tint * 0.22;
	} else if (kind == 6) { // 海苔：哑光，墨绿里带细碎的纤维
		float f = noise21(grain * vec2(70.0, 210.0)) * 0.6 + noise21(grain * vec2(230.0, 60.0)) * 0.4;
		tint *= 0.6 + 0.9 * f;
		bumps = 0.0012 * f;
		wet = 0.25;
	} else if (kind == 7) { // 蛋皮：一块块焦黄
		float brown = smoothstep(0.42, 0.72, noise3(p * vec3(17.0, 34.0, 17.0)));
		tint = mix(tint, vec3(0.26, 0.105, 0.022), brown * 0.40);
		bumps = 0.0010 * noise3(p * 70.0);
		wet = 0.6;
	} else if (kind == 8) { // 蛋的切面：一圈圈卷起来的层，细孔
		float turn = atan(grain.y, grain.x) / TAU;
		float r = pow(pow(abs(grain.x), 4.0) + pow(abs(grain.y), 4.0), 0.25);
		float layer = fract(r * 4.2 + turn + 0.10 * noise21(grain * 5.0));
		float seam = smoothstep(0.20, 0.0, min(layer, 1.0 - layer));
		tint = mix(tint, vec3(0.40, 0.19, 0.045), seam * 0.62);
		tint *= 1.0 - 0.35 * smoothstep(0.66, 0.80, noise21(grain * 23.0)) * seen(0.008, px);
		bumps = -0.0012 * seam;
		through = tint * 0.25;
	} else if (kind == 9) { // 清的汤水、焦糖
		wet = 0.7;
	} else if (kind == 10) { // 味噌汤：一团团沉浮的云
		float c = noise21(grain * 11.0 + 0.7 * noise21(grain * 23.0)) * 0.65 + noise21(grain * 29.0) * 0.35;
		tint = mix(tint * 0.50, tint * 1.35, smoothstep(0.30, 0.68, c));
		wet = 0.6;
	} else if (kind == 11) { // 木：顺着长边走的木纹
		float ring = noise21(vec2(grain.x * 2.2, grain.y * 26.0 + 1.6 * noise21(grain * 5.0)));
		tint *= 0.72 + 0.50 * ring;
		tint *= 0.92 + 0.16 * noise21(vec2(grain.x * 12.0, grain.y * 240.0));
		wet = 0.4;
	} else if (kind == 12) { // 叶、豆荚
		tint *= 0.82 + 0.36 * noise3(p * 34.0);
		bumps = 0.0008 * noise3(p * 90.0);
		through = tint * vec3(0.35, 0.45, 0.12);
	} else if (kind == 13) { // 蛋羹、布丁、豆腐：细滑，微微透
		tint *= 0.97 + 0.06 * noise3(p * 30.0);
		through = tint * vec3(0.42, 0.34, 0.20);
		wet = 0.6;
	} else if (kind == 14) { // 炸衣：酥脆的碎壳
		float f = noise3(p * 60.0) * 0.6 + noise3(p * 130.0) * 0.4;
		tint *= 0.55 + 0.90 * f;
		rough = mix(0.36, 0.72, f);
		bumps = 0.0035 * f;
	} else if (kind == 15) { // 柠檬片
		float r = length(grain);
		float a = abs(fract(atan(grain.y, grain.x) / TAU * 9.0) - 0.5) * 2.0;
		float skin = max(smoothstep(0.80, 0.88, r), smoothstep(0.82, 0.95, a) * 0.8);
		tint = mix(vec3(0.50, 0.42, 0.10), vec3(0.60, 0.56, 0.40), skin);
		tint = mix(tint, vec3(0.45, 0.29, 0.03), smoothstep(0.92, 0.97, r));
		through = tint * 0.4;
		wet = 0.7;
	} else if (kind == 16) { // 蜜瓜皮：网纹
		vec2 q = grain * 26.0 + 0.8 * vec2(noise21(grain * 40.0), noise21(grain * 40.0 + 9.0));
		float net = min(abs(fract(q.x + q.y * 0.5) - 0.5), abs(fract(q.y - q.x * 0.4) - 0.5));
		float web = smoothstep(0.13, 0.05, net);
		tint = mix(tint, vec3(0.60, 0.56, 0.42), web * 0.8);
		bumps = 0.0020 * web;
		wet = 0.35;
	} else if (kind == 17) { // 瓜肉：带汁的细颗粒
		tint *= 0.92 + 0.16 * noise3(p * 48.0);
		bumps = 0.0007 * noise3(p * 110.0);
		through = tint * vec3(0.45, 0.50, 0.22);
		wet = 0.75;
	}
	float grey = dot(tint, vec3(0.30, 0.59, 0.11));
	tint = max(mix(vec3(grey), tint, calm_tint) * calm_tone, vec3(0.0));
	tint *= mix(0.40, 1.0, smoothstep(0.08, 0.90, vert.a));
	bumps *= seen(0.016, px);
}
// 顶灯映在釉面、漆面和汤面上的一条条亮光。灯的疏密同 shop.gd 的吊顶，只有光滑的面才有。
float gleam(vec3 eye, vec3 n, float rough, float curl) {
	vec3 r = reflect(eye, n);
	if (r.y < 0.12) return 0.0;
	vec2 hit = world.xz + r.xz / r.y * 3.8;
	vec2 d = (fract(hit / vec2(3.4, 2.6)) - 0.5) * vec2(3.4, 2.6);
	// 沿口弯得急，一个像素里能映进好几盏灯，那里只给平均的亮，不然是一串碎点。
	float many = max(smoothstep(0.15, 0.8, length(fwidth(hit))), curl);
	float soft = 0.10 + rough * 1.6;
	vec2 q = smoothstep(vec2(1.15, 0.16) + soft, vec2(1.15, 0.16) - soft * 0.5, abs(d));
	float edge = pow(1.0 - clamp(dot(-eye, n), 0.0, 1.0), 4.0);
	return mix(q.x * q.y, 0.12, many) * (0.35 + 1.5 * edge * (1.0 - curl)) * smoothstep(0.30, 0.08, rough);
}
// 没有法线贴图，直接由高低起伏求法线。
vec3 dent(vec3 n, vec3 at, float h) {
	vec3 px = dFdx(at), py = dFdy(at);
	vec3 a = cross(py, n), b = cross(n, px);
	float det = dot(px, a);
	vec3 g = sign(det) * (dFdx(h) * a + dFdy(h) * b);
	vec3 r = abs(det) * n - g;
	return dot(r, r) > 1e-20 ? normalize(r) : n;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	spot = VERTEX;
	kind = int(UV.x + 0.5);
	base_rough = UV.y;
	grain = UV2;
	vert = COLOR;
	glaze = INSTANCE_CUSTOM;
}
