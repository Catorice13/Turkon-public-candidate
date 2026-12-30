shader_type spatial;
render_mode cull_back;
// 青团的眼睛：贴在皮上的黑芝麻，微微鼓出来，又黑又亮，只有一点高光。第二阶段里面多一团花生酱色的暖光，和花生之心同亮同暗。
// 眼皮是一笔墨线：芝麻高过墨线的部分收在线下，墨线压到底就只剩一道弯线。芝麻和墨线都用这一份，stroke 是 1 时画墨线。
uniform vec3 ink : source_color = vec3(0.045, 0.043, 0.050);
uniform vec3 depth : source_color = vec3(0.150, 0.105, 0.080);
uniform vec3 slit : source_color = vec3(1.0, 0.62, 0.20);
uniform vec3 catch_light : source_color = vec3(0.95, 0.98, 1.0);
uniform float stroke = 0.0;
// 墨线正中多高、线下露出多少、两头往下弯多少、外眼角往上挑多少。都按芝麻的半高算。默认不压着。
uniform vec4 lid = vec4(2.0, 4.0, 0.0, 0.0);
// 外眼角在哪一边。
uniform float side = 1.0;
// 芝麻三个方向的半径，正中埋在皮下多深，墨线多粗；底下的皮横、竖各往后弯多少。
uniform vec3 size = vec3(1.0);
uniform float deep = 0.0;
uniform float brush = 0.085;
uniform vec2 bend = vec2(0.0);
// 看向哪：表面上横、竖各偏多少。
uniform vec2 gaze = vec2(0.0);
// 瞳光有多亮；散开了几成。
uniform float lit = 0.0;
uniform float loose = 0.0;
// 眼里那一点亮有多大。
uniform float spark = 0.20;

varying vec3 spot;

float line_at(float x) {
	// 睁开一条缝时整道缝微微往上拱。平着或往下兜，圆身子上看着就像张着的嘴。闭上的弯线和平时的半睁不动。
	float open = min(lid.x + 1.0, lid.y);
	float arch = 0.24 * smoothstep(0.05, 0.40, open) * (1.0 - smoothstep(0.9, 1.5, open));
	return lid.x + arch * 0.4 - (lid.z + arch) * x * x + lid.w * x * side;
}

void vertex() {
	float shown = clamp(min(lid.x + 1.0, lid.y), 0.0, 2.0);
	// 闭上时芝麻也收平，不留一个鼓包。
	float puff = mix(0.25, 1.0, smoothstep(0.0, 0.9, shown));
	vec3 p = VERTEX;
	if (stroke > 0.5) {
		// 睁着的时候墨线收短，沿着芝麻的边走，两头不翘出去；眯起来、闭上时才是自己的一道弯。
		float awake = smoothstep(0.5, 1.2, shown);
		float x = p.x * mix(1.04, 0.90, awake);
		float y = line_at(x);
		y = mix(y, min(y, sqrt(max(1.0 - x * x, 0.0)) + 0.02), awake);
		float over = size.z * puff * sqrt(max(1.0 - x * x - y * y, 0.0)) - deep;
		vec2 flat_at = vec2(x, y) * size.xy;
		float skin = -dot(bend, flat_at * flat_at);
		// 起笔重，收笔尖。
		float out_way = p.x * side;
		float heavy = pow(max(1.0 - pow(abs(p.x), 2.6), 0.0), 0.55) * mix(1.15, 0.75, out_way * 0.5 + 0.5);
		VERTEX = vec3(flat_at, max(over, skin)) + vec3(0.0, p.y, p.z * 0.6) * brush * heavy;
		NORMAL = normalize(vec3(0.0, p.y, p.z + 0.3));
	} else {
		float line = line_at(p.x);
		// 底边从芝麻自己的上缘或墨线往下量，两侧才不会被拉出尖角。
		float tip = sqrt(max(1.0 - p.x * p.x, 0.0));
		// 睁着时下缘是芝麻自己的圆；眯成缝时下缘收平，和墨线差不多平行，只在两头收圆，不成上平下弯的半月。
		float narrow = 1.0 - smoothstep(0.6, 1.6, shown);
		p.y = max(min(p.y, line), min(line, tip) - lid.y * mix(tip, pow(max(1.0 - pow(abs(p.x), 6.0), 0.0), 0.8), narrow) * mix(1.0, 0.72, narrow));
		spot = p;
		VERTEX = p * size * vec3(1.0, 1.0, puff);
		VERTEX.z -= deep + dot(bend, VERTEX.xy * VERTEX.xy) * 0.6;
	}
}

void fragment() {
	ALBEDO = ink;
	ROUGHNESS = 0.80;
	SPECULAR = 0.15;
	if (stroke < 0.5) {
		vec2 p = spot.xy - gaze;
		// 里面一圈略浅的深褐，看得出它朝着哪边。
		float iris = 1.0 - smoothstep(0.28, 0.55, length(p));
		// 光沉在眼底，圆圆一团，边是软的，像琥珀里透出来的。
		float r = length((p + vec2(0.0, 0.18)));
		float glow = (1.0 - smoothstep(mix(0.05, 0.10, loose), mix(0.46, 0.80, loose), r)) * step(0.0, spot.z);
		ALBEDO = mix(ink, depth, iris * 0.35);
		// 一点高光在左上，墨线压下来时跟着往下让，同时越缩越小；睁开不到三分之一就没有，免得黑缝里露一点白，像牙。
		float awake = smoothstep(0.7, 1.5, clamp(min(lid.x + 1.0, lid.y), 0.0, 2.0));
		float dot_size = max(spark * awake, 0.001);
		vec2 at = vec2(-0.30, min(0.36, lid.x - 0.34)) + gaze * 0.25;
		float glint = (1.0 - smoothstep(dot_size * 0.75, dot_size, length(spot.xy - at))) * step(0.0, spot.z) * smoothstep(0.0, 0.25, awake);
		EMISSION = catch_light * glint * 0.95 + slit * (glow * lit * mix(0.75, 0.25, loose));
	}
}
