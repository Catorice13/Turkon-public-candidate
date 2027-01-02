shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 春卷甩着面皮转时，皮梢后面拖着的一笔：面粉的飞白里夹几丝焦黄，越往后越干，从笔毛处断开。只跟在皮后面，伤人的是皮。
uniform vec3 pale : source_color = vec3(0.955, 0.925, 0.855);
uniform vec3 tan_ : source_color = vec3(0.43, 0.31, 0.19);
uniform float half_size = 2.8;
// 皮现在朝哪（绕竖轴，从 X 往 Z 量），往哪边转，一共转过多少，伸出去多长，第一圈到多长。
uniform float now = 0.0;
uniform float spin = 1.0;
uniform float swept = 0.0;
uniform float reach = 1.6;
uniform float first = 1.6;
uniform float seed = 0.0;
uniform float strength = 1.0;
uniform float open[96];

varying vec2 at;

float hash(float n) { return fract(sin(n * 91.7 + seed * 13.1) * 4375.85); }
float hair(float x) {
	float i = floor(x);
	return mix(hash(i), hash(i + 1.0), smoothstep(0.0, 1.0, x - i));
}

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
}

void fragment() {
	float r = length(at);
	float turn = atan(at.y, at.x);
	float behind = mod(spin * (turn - now), TAU);
	float tail = min(2.5, swept);
	float gone = behind / max(tail, 0.01);
	float slot = fract(turn / TAU + 1.0) * 96.0;
	int low = int(slot) % 96;
	float limit = min(mix(open[low], open[(low + 1) % 96], fract(slot)), reach);
	float u = (r - 0.55) / max(limit - 0.55, 0.01);
	// 一根根顺着圈走的笔毛，靠外的密。
	float bristle = hair(r * 26.0) * 0.55 + hair(r * 61.0 + 40.0) * 0.45;
	float dry = smoothstep(gone * 1.05 - 0.25, gone * 1.05 + 0.10, bristle * mix(0.72, 1.12, u));
	float body = smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.955, 1.0, u)) * step(behind, tail);
	float rim = smoothstep(0.84, 0.95, u) * (1.0 - smoothstep(0.96, 1.0, u));
	float streak = smoothstep(0.62, 0.90, hair(r * 17.0 + 11.0));
	ALBEDO = mix(pale, tan_, clamp(0.12 + streak * 0.75 + rim * 0.65, 0.0, 1.0));
	ALPHA = strength * body * dry * mix(0.80, 0.0, gone) * mix(0.55, 1.0, u) + strength * rim * step(behind, tail) * dry * 0.45 * (1.0 - gone);
}
