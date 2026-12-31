shader_type spatial;
render_mode cull_disabled, depth_draw_always, shadows_disabled;
// 鳗鱼踩板冲过去，板子犁开的一道酱汁：板尾蹿起一股，往两边翻开成 V 字的两道浪，中间留一层油亮的薄酱，然后摊平、干掉。
// 只是样子，伤人的是板子自己。UV.x 顺着去路，UV.y 横着。
#include "sauce.gdshaderinc"
// 起点和去路写在变换里：Z 是往前。冲到哪了（米）、停下来以后过了几秒、快慢（米每秒）、板子一半宽。
uniform float head = 4.0;
uniform float since = 0.0;
uniform float speed = 14.0;
uniform float half_wide = 0.55;
uniform float clock = 0.0;
uniform float seed = 0.0;
const float LAST = 0.85;

varying float age;
varying float across;
varying float s_at;
varying float ridge;

vec3 shape(float s, float v, out float old, out float peak) {
	old = (head - s) / speed + since;
	float spread = (half_wide * 0.55 + 1.15 * (1.0 - exp(-old * 3.2))) * sqrt(smoothstep(0.0, 1.1, s));
	float lump = 0.75 + 0.5 * sauce_grain(vec2(s * 2.6 + seed, sign(v) * 3.0));
	peak = exp(-sq((abs(v) - 0.72) / 0.17));
	float tail = exp(-old * 26.0) * (1.0 - v * v);
	float high = (0.88 * peak * lump * exp(-old * 4.2) * smoothstep(0.0, 0.05, old) + 0.55 * tail) * smoothstep(0.0, 0.5, s);
	return vec3(v * spread, 0.016 + high, s - 0.35 * peak * exp(-old * 6.0));
}

void vertex() {
	s_at = head * UV.x;
	across = UV.y * 2.0 - 1.0;
	float a, b;
	float old, peak;
	VERTEX = shape(s_at, across, old, peak);
	age = old;
	ridge = peak;
	vec3 along = shape(s_at + 0.05, across, a, b) - shape(s_at - 0.05, across, a, b);
	vec3 side = shape(s_at, across + 0.03, a, b) - shape(s_at, across - 0.03, a, b);
	NORMAL = normalize(cross(along, side) + vec3(0.0, 0.0001, 0.0));
}

void fragment() {
	float t = age / LAST;
	float flow = sauce_grain(vec2(across * 7.0 + seed, s_at * 1.1)) * 0.6 + sauce_grain(vec2(across * 17.0, s_at * 2.3 + seed)) * 0.4;
	// 中间先破，再从尾巴往前干掉。
	float hole = mix(0.34 + 0.75 * smoothstep(0.0, 0.7, t), 0.95 * smoothstep(0.35, 1.0, t), ridge) + smoothstep(0.80, 1.0, abs(across)) * 0.75;
	if (age < 0.0 || flow < hole) {
		discard;
	}
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	NORMAL = normalize(n + (VIEW_MATRIX * vec4(flow - 0.5, 0.0, 0.0, 0.0)).xyz * 0.5);
	float crest = ridge * exp(-age * 5.0);
	// 浪脊最尖上一道亮；中间是一缕缕拉开的薄酱，看得见底下的黑地。
	float tip = smoothstep(0.86, 0.98, ridge + 0.12 * (flow - 0.5)) * exp(-age * 4.0);
	float thread = smoothstep(0.58, 0.72, flow) * (1.0 - t);
	vec3 behind = texture(screen, SCREEN_UV + NORMAL.xy * vec2(-0.012, 0.016), 0.0).rgb;
	float lipped = 1.0 - smoothstep(hole, hole + 0.10, flow);
	ALBEDO = mix(dark * 0.8, amber * 0.40, 0.04 + 0.26 * crest + 0.22 * thread);
	EMISSION = behind * sauce_through(mix(0.10, 0.55, ridge)) * 0.8 + amber * (0.015 + 0.16 * crest + 0.85 * tip + 0.12 * thread + 0.22 * lipped * (1.0 - t));
	ROUGHNESS = 0.10;
	SPECULAR = 0.75;
}
