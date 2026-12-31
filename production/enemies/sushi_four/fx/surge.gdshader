shader_type spatial;
render_mode cull_disabled, depth_draw_always, shadows_disabled;
// 三连怒涛的一层浪：半透明的深琥珀色酱汁，前脸陡、浪头往前卷并且透亮，浪背有一道道往下淌的流纹，后面拖一截矮下去的尾巴。
// 前脚那道亮线到后面的亮线之间就是会打中人的厚度。缺口两边高高卷起来、边上一道亮光，一眼看得出从哪过。不用红色。
#include "sauce.gdshaderinc"
// 这一段从哪到哪，靠缺口的是哪一头：-1 是 from，1 是 to，0 是两头都不靠。
uniform float from = 0.0;
uniform float to = 6.0;
uniform float open_end = 0.0;
uniform float band = 0.6;
uniform float tall = 1.15;
uniform float tail = 1.7;
uniform float grown = 1.0;
uniform float broken = 0.0;
uniform float clock = 0.0;

varying vec2 at;
varying float high;
varying float body;
varying float lip;

float from_gap(float along) { return open_end < 0.0 ? along - from : (open_end > 0.0 ? to - along : 9.0); }

vec3 shape(float along, float s, out float up_to) {
	float lump = 1.0 + 0.11 * sin(along * 2.3 + clock * 3.0) + 0.07 * sin(along * 5.1 - clock * 4.7) + 0.05 * sin(along * 9.7 + clock * 7.0);
	float end = from_gap(along);
	// 靠缺口的一头往上卷，再收圆。
	float curl = exp(-sq((end - 0.42) / 0.42));
	lump *= sqrt(clamp(end / 0.30, 0.0, 1.0)) * (1.0 + 0.55 * curl);
	float z;
	if (s < 0.0) {
		z = -band * 0.5 + s * tail;
		up_to = 0.36 * pow(max(1.0 + s, 0.0), 1.5);
	} else {
		float up = sin(pow(max(s, 0.0), 0.80) * PI);
		up_to = max(0.36 * (1.0 - s), up);
		// 浪头往前探出去，下面是空的。
		z = -band * 0.5 + band * s + 0.42 * up * up * up * smoothstep(0.1, 0.8, s);
	}
	float sideways = curl * up_to * up_to * 0.34 * -open_end;
	return vec3(along - sideways, 0.014 + tall * lump * up_to * grown, z);
}

void vertex() {
	float along = mix(from, to, UV.x);
	float s = UV.y < 0.4 ? UV.y / 0.4 - 1.0 : (UV.y - 0.4) / 0.6;
	float unused;
	float up_here;
	VERTEX = shape(along, s, up_here);
	high = up_here;
	vec3 a = shape(along + 0.05, s, unused) - shape(along - 0.05, s, unused);
	vec3 b = shape(along, min(s + 0.03, 1.0), unused) - shape(along, max(s - 0.03, -1.0), unused);
	NORMAL = normalize(cross(b, a) + vec3(0.0, 0.0001, 0.0));
	body = s;
	at = vec2(along, VERTEX.z);
	lip = exp(-sq((from_gap(along) - 0.05) / 0.09));
}

void fragment() {
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	// 流纹：顺着浪背往下淌，越靠尾巴拉得越长。
	float flow = sauce_grain(vec2(at.x * 5.5, body * 3.2 + clock * 2.6)) * 0.6 + sauce_grain(vec2(at.x * 13.0 + 4.0, body * 5.0 + clock * 4.2)) * 0.4;
	float rough = sauce_grain(at * vec2(3.0, 6.0) + vec2(0.0, clock * 3.0)) * 0.6 + sauce_grain(at * 11.0 - vec2(clock * 1.7, 0.0)) * 0.4;
	if (rough < broken * 1.05 || (body < -0.35 && rough < (-body - 0.35) * 1.5)) {
		discard;
	}
	vec3 ripple = (VIEW_MATRIX * vec4(sauce_grain(at * 6.0 + clock * 2.0) - 0.5, 0.0, flow - 0.5, 0.0)).xyz;
	NORMAL = normalize(n + ripple * 0.55);
	// 浪头薄，透光；根部厚，发黑。
	float thick = mix(0.95, 0.10, smoothstep(0.10, 0.98, high)) * (body < 0.0 ? 0.55 + 0.45 * (1.0 + body) : 1.0) + 0.10;
	vec3 through = sauce_through(thick);
	vec3 behind = texture(screen, SCREEN_UV + NORMAL.xy * vec2(-0.018, 0.024), 0.0).rgb;
	float thin = smoothstep(0.60, 1.0, high) * step(0.0, body);
	// 只有最尖上细细一道是亮的，下面一截透得见后面。
	float tip = smoothstep(0.90, 0.99, high + 0.10 * (flow - 0.5)) * step(0.0, body);
	float streak = smoothstep(0.60, 0.78, flow) * smoothstep(-1.0, -0.2, body) * (1.0 - thin);
	float foot = smoothstep(0.90, 0.97, body) + smoothstep(0.07, 0.02, abs(body));
	ALBEDO = mix(dark, amber * 0.42, 0.12 + 0.06 * thin + 0.34 * streak);
	EMISSION = behind * through * 1.35 + amber * (0.03 + 0.15 * thin + 0.85 * tip + 0.16 * streak + 0.55 * foot * (1.0 - broken)) + vec3(1.0, 0.46, 0.07) * lip * step(0.0, body) * 1.0 * grown;
	ROUGHNESS = 0.10;
	SPECULAR = 0.75;
}
