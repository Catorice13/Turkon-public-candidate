shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// 墨影：某一刻的身形，只剩浓淡两层墨。age 从 0 到 1，后段像枯笔一样碎开、往上飘散。
instance uniform float age = 0.0;
instance uniform vec4 tint : source_color = vec4(0.17, 0.23, 0.26, 1.0);
varying vec3 at;

float hash(vec3 p) { return fract(sin(dot(p, vec3(41.3, 289.1, 117.7))) * 43758.5); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// 笔丝横着拉，越往脚下越淡，越旧空隙越大。
	float hair = noise(at * vec3(9.0, 30.0, 9.0)) * 0.55 + noise(at * vec3(34.0, 70.0, 34.0)) * 0.45;
	float low = 1.0 - smoothstep(0.05, 0.75, at.y);
	if (hair < mix(0.24 + 0.34 * low, 0.98, smoothstep(0.05, 1.0, age))) {
		discard;
	}
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// 里面是淡墨，边上积得浓。
	float wet = smoothstep(0.20, 0.70, rim) * 0.75 + smoothstep(0.55, 0.75, hair) * 0.35;
	ALBEDO = mix(tint.rgb * 1.5, tint.rgb * 0.22, clamp(wet, 0.0, 1.0));
}
