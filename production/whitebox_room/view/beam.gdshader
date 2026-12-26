shader_type spatial;
render_mode cull_back;
// 一股喷出去的可乐：深色的水柱，表面翻着往前冲的泡沫。UV.y 沿光束方向。
uniform vec3 tint : source_color = vec3(0.19, 0.075, 0.035);
uniform vec3 foam : source_color = vec3(1.0, 0.86, 0.66);
/** 这一束有多长（米）、多粗，泡沫的大小才不会跟着拉伸。 */
uniform float reach = 6.0;
uniform float girth = 0.3;
varying float along;
varying vec2 skin;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	// 圆柱的 +Y 朝前。
	along = (VERTEX.y + 0.5) * reach;
	float turn = atan(VERTEX.z, VERTEX.x);
	skin = vec2(cos(turn), sin(turn));
	float swell = 0.86 + 0.16 * sin(along * 5.0 - TIME * 34.0) + 0.10 * sin(along * 11.0 - TIME * 47.0 + turn * 2.0);
	// 枪口细，末端散开。
	swell *= smoothstep(-0.1, 0.55, along) * (1.0 + 0.35 * smoothstep(reach - 1.1, reach - 0.4, along));
	// 最前头收成圆的，不露出圆柱的平面。
	float nose = clamp(1.0 + (along - reach) / (girth * 1.8), 0.0, 1.0);
	swell *= sqrt(1.0 - nose * nose);
	VERTEX.xz *= swell;
}

void fragment() {
	float run = along - TIME * 13.0;
	// 泡沫顺着水流拉成细丝，中间夹着小气泡，只有末端才翻成一片白。
	float turn = atan(skin.y, skin.x);
	float streak = noise(vec2(run * 0.9, turn * 6.0 + sin(run * 0.8) * 0.8 + 40.0));
	float bubble = noise(vec2(run * 14.0, turn * 8.0 + 40.0));
	float burst = smoothstep(reach - 1.0, reach, along);
	float lace = max(smoothstep(0.70, 0.86, streak) * smoothstep(0.40, 0.60, bubble), smoothstep(0.86, 0.92, bubble));
	float white = max(lace * 0.42, smoothstep(0.66, 0.78, bubble * 0.5 + streak * 0.3 + burst * 0.45));
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(tint * mix(1.9, 0.6, rim), foam, white);
	ROUGHNESS = mix(0.12, 0.7, white);
	EMISSION = mix(tint * 0.5, foam * 0.35, white);
}
