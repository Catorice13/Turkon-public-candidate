shader_type spatial;
render_mode cull_disabled;
// 三连怒涛的一层浪，占位用。一段墙一样的酱汁，前脸陡、浪尖往前卷，后面拖一截矮下去的尾巴。
// 前后两条墨线之间就是会打中人的厚度。不用红色，红只留给出手前。
uniform vec3 deep : source_color = vec3(0.17, 0.055, 0.02);
uniform vec3 clear : source_color = vec3(0.62, 0.27, 0.08);
uniform vec3 foam : source_color = vec3(1.0, 0.93, 0.80);
uniform vec3 ink : source_color = vec3(0.07, 0.025, 0.015);
// 这一段从哪到哪，靠缺口的是哪一头：-1 是 from，1 是 to，0 是两头都不靠。
uniform float from = 0.0;
uniform float to = 6.0;
uniform float open_end = 0.0;
uniform float band = 0.6;
uniform float tall = 1.05;
uniform float tail = 1.3;
uniform float grown = 1.0;
uniform float broken = 0.0;
uniform float clock = 0.0;

varying vec2 at;
varying float high;
varying float body;

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(0.0, 1.0, fract(p));
	vec4 h = fract(sin(vec4(dot(cell, vec2(127.1, 311.7)), dot(cell + vec2(1, 0), vec2(127.1, 311.7)), dot(cell + vec2(0, 1), vec2(127.1, 311.7)), dot(cell + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, part.x), mix(h.z, h.w, part.x), part.y);
}

void vertex() {
	float along = mix(from, to, UV.x);
	// 横过来分两截：后面四成是尾巴，前面六成是浪身。
	float s = UV.y < 0.4 ? UV.y / 0.4 - 1.0 : (UV.y - 0.4) / 0.6;
	float lump = 1.0 + 0.10 * sin(along * 2.3 + clock * 3.0) + 0.07 * sin(along * 5.1 - clock * 4.7);
	// 靠缺口的一头收圆，看得出从哪到哪能过。
	float end = open_end < 0.0 ? along - from : (open_end > 0.0 ? to - along : 9.0);
	lump *= sqrt(clamp(end / 0.35, 0.0, 1.0));
	float z;
	if (s < 0.0) {
		z = -band * 0.5 + s * tail;
		high = 0.30 * pow(1.0 + s, 1.6);
	} else {
		float up = sin(pow(s, 0.8) * PI);
		high = max(0.30 * (1.0 - s), up);
		z = -band * 0.5 + band * s + 0.34 * up * up * s;
	}
	body = s;
	at = vec2(along, z);
	VERTEX = vec3(along, 0.012 + tall * lump * high * grown, z);
}

void fragment() {
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL *= NORMAL.z < 0.0 ? -1.0 : 1.0;
	float rough = grain(at * vec2(3.0, 6.0) + vec2(0.0, clock * 3.0)) * 0.6 + grain(at * 11.0 - vec2(clock * 1.7, 0.0)) * 0.4;
	if (rough < broken * 1.05 || (body < 0.0 && rough < -body * 0.95)) {
		discard;
	}
	float crest = smoothstep(0.70, 0.92, high + 0.30 * (rough - 0.5)) * step(0.0, body);
	crest = max(crest, 0.55 * smoothstep(0.62, 0.75, rough) * step(body, 0.0));
	float line = step(0.0, body) * max(smoothstep(0.90, 0.95, body), smoothstep(0.10, 0.05, body)) * (1.0 - broken);
	vec3 sauce = mix(deep, clear, smoothstep(0.05, 0.95, high));
	ALBEDO = mix(mix(sauce, foam, crest), ink, line);
	EMISSION = foam * crest * 0.15 + clear * 0.10;
	ROUGHNESS = mix(0.12, 0.6, crest);
	SPECULAR = 0.8;
}
