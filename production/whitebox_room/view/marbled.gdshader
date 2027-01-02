shader_type spatial;
// 一颗小茶叶蛋：茶色的蛋白上一道道裂纹。
uniform vec3 pale : source_color = vec3(0.80, 0.58, 0.36);
uniform vec3 tea : source_color = vec3(0.33, 0.17, 0.08);
varying vec3 at;

float hash(vec3 p) { return fract(sin(dot(p, vec3(41.3, 289.1, 97.7))) * 43758.5); }

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 p = at * 3.1 + 7.3;
	vec3 i = floor(p), f = fract(p);
	float best = 9.0, next = 9.0;
	for (int a = -1; a <= 1; a++) {
		for (int b = -1; b <= 1; b++) {
			for (int c = -1; c <= 1; c++) {
				vec3 o = vec3(float(a), float(b), float(c));
				float d = length(o + vec3(hash(i + o), hash(i + o + 7.0), hash(i + o + 13.0)) - f);
				if (d < best) { next = best; best = d; } else if (d < next) { next = d; }
			}
		}
	}
	float line = 1.0 - smoothstep(0.03, 0.16, next - best);
	vec3 skin = mix(pale, tea, line * 0.85 + 0.15 * hash(i));
	ALBEDO = skin;
	EMISSION = skin * 0.28;
	ROUGHNESS = 0.28;
}
