shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled;
// 贴着原来的模型再画一层：冻伤的霜从脚往上爬，燃烧把上沿烤焦，中毒长几块霉斑。三样各占一处，可以一起出现。
// 只盖颜色，不动顶点；全部退到 0 时由 marks.gd 把这一层整个拿掉，原来的样子一点不改。
uniform vec3 foot = vec3(0.0);
uniform float tall = 1.0;
// 三样各到几成，0 到 1。
uniform float frost = 0.0;
uniform float burnt = 0.0;
uniform float mould = 0.0;
// 画得多重，玩家身上轻一些。
uniform float weight = 1.0;
uniform float now = 0.0;
// 每块霉斑的中心和半径。中心钉在模型表面上，跟着动作走。
uniform vec4 spots[6];

uniform vec3 rime : source_color = vec3(0.905, 0.935, 0.940);
uniform vec3 rime_shade : source_color = vec3(0.660, 0.765, 0.815);
uniform vec3 rime_edge : source_color = vec3(0.405, 0.540, 0.620);
uniform vec3 char_deep : source_color = vec3(0.105, 0.070, 0.055);
uniform vec3 char_pale : source_color = vec3(0.330, 0.195, 0.120);
uniform vec3 ember : source_color = vec3(0.800, 0.380, 0.150);
uniform vec3 mould_deep : source_color = vec3(0.110, 0.250, 0.225);
uniform vec3 mould_body : source_color = vec3(0.310, 0.520, 0.440);
uniform vec3 mould_fuzz : source_color = vec3(0.790, 0.840, 0.740);

varying vec3 at;
varying vec3 own;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// 花纹长在零件自己身上，换算成米，零件再怎么缩放疏密都一样。
	own = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	float h = (at.y - foot.y) / max(tall, 0.01);
	float unit = 1.0 / clamp(tall, 0.5, 2.6);
	float broad = noise(own * 6.5 * unit + 3.7);
	float fine = noise(own * 21.0 * unit);
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 color = vec3(0.0);
	float alpha = 0.0;
	float glow = 0.0;
	float rough = 0.95;

	if (burnt > 0.001) {
		// 上沿和轮廓先焦，往里是一道还在暗暗烧着的边。
		float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.7);
		float line = h + rim * 0.34 + (broad - 0.5) * 0.42 + (fine - 0.5) * 0.13;
		float start = mix(1.45, 0.83, burnt);
		float charred = smoothstep(start, start + 0.035, line);
		float edge = smoothstep(start - 0.040, start - 0.012, line) * (1.0 - smoothstep(start + 0.006, start + 0.045, line));
		float pulse = 0.72 + 0.28 * sin(now * 5.0 + broad * 19.0);
		color = mix(char_pale, char_deep, smoothstep(start + 0.01, start + 0.13, line));
		// 焦壳上裂着细缝，缝里还红着。
		float crack = smoothstep(0.035, 0.012, abs(noise(own * 15.0 * unit + 21.0) - 0.5)) * charred;
		edge = max(edge, crack * 0.55);
		color = mix(color, ember, edge * pulse);
		alpha = max(charred * 0.88, edge * 0.90) * weight;
		glow = edge * pulse * 0.42;
	}

	if (frost > 0.001) {
		float reach = mix(-0.22, 0.50, frost);
		float line = h + (broad - 0.5) * 0.30 + (fine - 0.5) * 0.15;
		float cover = 1.0 - smoothstep(reach - 0.045, reach, line);
		float edge = cover * smoothstep(reach - 0.10, reach - 0.02, line);
		// 霜线往上还有零星几点先结的霜，朝天的面上多一些。
		float flecks = smoothstep(0.66, 0.74, fine + 0.10 * smoothstep(0.3, 0.9, up.y)) * (1.0 - smoothstep(reach, reach + 0.34, h)) * smoothstep(0.1, 0.6, frost);
		float veins = smoothstep(0.10, 0.02, abs(noise(own * 12.0 * unit + 8.0) - 0.5));
		vec3 ice = mix(rime_shade, rime, smoothstep(0.25, 0.70, broad * 0.5 + fine * 0.3 + up.y * 0.35));
		ice = mix(ice, rime_shade, veins * 0.45);
		ice = mix(ice, rime_edge, edge * 0.55);
		float here = max(cover * mix(0.94, 0.80, smoothstep(0.0, reach, h)), flecks * 0.85) * mix(0.78, 1.0, weight);
		color = mix(color, ice, here);
		alpha = alpha + here * (1.0 - alpha);
		glow *= 1.0 - here;
		rough = mix(rough, 0.55, here);
	}

	if (mould > 0.001) {
		float deep = 0.0;
		float body = 0.0;
		float fuzz = 0.0;
		for (int i = 0; i < 6; i++) {
			if (spots[i].w <= 0.0) {
				continue;
			}
			float far = distance(at, spots[i].xyz) / (spots[i].w * mix(0.55, 1.0, mould)) + (broad - 0.5) * 0.55 + (fine - 0.5) * 0.30;
			deep = max(deep, 1.0 - smoothstep(0.34, 0.50, far));
			body = max(body, 1.0 - smoothstep(0.78, 0.84, far));
			fuzz = max(fuzz, 1.0 - smoothstep(0.96, 1.04, far));
		}
		float dots = smoothstep(0.62, 0.70, noise(own * 30.0 * unit + 5.0));
		vec3 rot = mix(mould_fuzz, mould_body, body);
		rot = mix(rot, mould_deep, deep * 0.80);
		rot = mix(rot, mould_fuzz, dots * body * 0.55);
		// 伤害越轻越淡。
		float here = max(fuzz * 0.80, body * 0.95) * mix(0.30, 1.0, mould) * mix(0.75, 1.0, weight);
		color = mix(color, rot, here);
		alpha = alpha + here * (1.0 - alpha);
		glow *= 1.0 - here;
		rough = mix(rough, 1.0, here);
	}

	if (alpha < 0.004) {
		discard;
	}
	ALBEDO = color;
	EMISSION = color * glow;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
	ALPHA = alpha;
}
