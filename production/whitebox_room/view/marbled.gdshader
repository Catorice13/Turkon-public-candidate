shader_type spatial;
// 一颗小茶叶蛋：茶色的蛋白上一道道裂纹。每穿过一个敌人、每磕一次墙就多裂几道，数在 INSTANCE_CUSTOM.x，0 到 1。
uniform vec3 pale : source_color = vec3(0.80, 0.58, 0.36);
uniform vec3 tea : source_color = vec3(0.33, 0.17, 0.08);
uniform float worn = 0.0;
varying vec3 at;
varying flat float knocked;

float hash(vec3 p) { return fract(sin(dot(p, vec3(41.3, 289.1, 97.7))) * 43758.5); }

float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = VERTEX;
	knocked = max(worn, INSTANCE_CUSTOM.x);
}

void fragment() {
	vec3 p = at * 2.3 + 7.3;
	vec3 i = floor(p), f = fract(p);
	float best = 9.0, next = 9.0;
	vec3 mine = vec3(0.0);
	for (int a = -1; a <= 1; a++) {
		for (int b = -1; b <= 1; b++) {
			for (int c = -1; c <= 1; c++) {
				vec3 o = vec3(float(a), float(b), float(c));
				float d = length(o + vec3(hash(i + o), hash(i + o + 7.0), hash(i + o + 13.0)) - f);
				if (d < best) { next = best; best = d; mine = i + o; } else if (d < next) { next = d; }
			}
		}
	}
	// 裂得越多，裂纹越密越深，有的蛋壳已经掉了，露出浅一点的蛋白。
	// 裂纹从一两处连着往外爬，不是东一截西一截。
	float cracked = smoothstep(knocked * 0.9 + 0.30, knocked * 0.9 + 0.12, noise(at * 1.5 + 3.0));
	float line = (1.0 - smoothstep(0.02, mix(0.07, 0.17, knocked), next - best)) * cracked;
	float bare = step(hash(mine + 21.0), knocked * 0.45);
	vec3 skin = mix(mix(pale, pale * vec3(1.14, 1.20, 1.28), bare), tea, clamp(line * 0.90 + 0.16 * hash(mine), 0.0, 1.0));
	ALBEDO = skin;
	EMISSION = skin * 0.28;
	ROUGHNESS = 0.28;
}
