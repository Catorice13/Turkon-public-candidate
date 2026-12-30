shader_type spatial;
render_mode cull_back;
// 镜水臼的水面：一整片贴着地面的镜子，底下隐约是一圈圈捣出来的石纹。
// 倒影沿用早市那张平面反射图；涟漪读 pond.gd 画的那张，一处起波，倒影、石纹和水边一起晃。
#include "../../morning_room/view/wet.gdshaderinc"
#include "pond.gdshaderinc"
uniform vec3 stone : source_color = vec3(0.47, 0.52, 0.52);
uniform vec3 depths : source_color = vec3(0.10, 0.20, 0.23);
uniform vec3 haze : source_color = vec3(0.87, 0.90, 0.89);
// 场地的半长、半宽、斜切掉的角，和 stage.gd 一致。
uniform vec3 half_size = vec3(12.0, 10.0, 4.0);
// 门外的水道：中线 x、半宽、从哪到哪。
uniform vec4 lane = vec4(-5.0, 2.1, 9.0, 13.0);
// 水底离水面多深。
uniform float deep = 0.42;
// 雾从镜头焦点前方多远开始、到多远全白，由 place.gd 每步给。
uniform vec2 focus = vec2(0.0);
uniform vec2 ahead = vec2(0.0, -1.0);
uniform vec2 bank_from = vec2(30.0, 40.0);
// 整池水慢慢绕着正中转，一圈要几分钟。
uniform float drift = 0.16;
// 哪几处的水面要静下来：x、z、半径、几成。水镜花生升上来时用，倒影才看得清。
uniform vec4 calm[8];
varying vec3 here;

float shore(vec2 p) {
	vec2 q = abs(p);
	float pool = max(max(q.x - half_size.x, q.y - half_size.y), (q.x + q.y - half_size.x - half_size.y + half_size.z) * 0.70711);
	float way = max(abs(p.x - lane.x) - lane.y, max(lane.z - p.y, p.y - lane.w));
	return -min(pool, way);
}

// 跟着水流走的细波。两份错开半拍轮流淡入淡出，转起来花纹也不会越拉越长。
vec2 carried(vec2 p, float scale, float t) {
	float r = length(p);
	vec2 flow = vec2(-p.y, p.x) / max(r, 0.6) * drift * smoothstep(0.0, 3.0, r) + vec2(0.02, 0.05);
	const float turn = 9.0;
	vec2 sum = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		float k = fract(t / turn + float(i) * 0.5);
		sum += slope((p - flow * (k - 0.5) * turn) * scale + float(i) * 3.7, t, 0.32) * (1.0 - abs(k * 2.0 - 1.0));
	}
	return sum;
}

// 水底：绕着正中一圈圈捣出来的浅槽，槽里颜色深，槽脊上磨得发亮。
vec3 bed(vec2 p, float blur) {
	float r = length(p);
	float broad = mist(p * 0.045 + 0.3);
	float mid = mist(p * 0.17 + 0.11);
	float fine = mist(p * 0.83);
	float wide = r + (mid - 0.5) * 0.55 + (broad - 0.5) * 0.8;
	float s = wide / 0.78;
	float groove = 0.5 + 0.5 * cos(s * TAU);
	groove = mix(groove, 0.42, clamp(fwidth(s) * 1.6 + blur, 0.0, 1.0));
	// 越靠中间捣得越深，外圈的槽断断续续。
	float worn = mix(1.0, smoothstep(0.30, 0.62, mist(p * 0.09 + 0.63)), smoothstep(3.0, 9.5, r));
	vec3 rock = stone * (0.70 + 0.44 * fine) * mix(0.80, 1.14, broad);
	rock *= mix(1.0, 0.46 + 0.86 * groove, worn);
	return rock;
}

void vertex() { here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = here.xz;
	vec3 wave = stir(p);
	float hush = 0.0;
	for (int i = 0; i < 8; i++) {
		hush = max(hush, calm[i].w * (1.0 - smoothstep(calm[i].z * 0.55, calm[i].z, distance(p, calm[i].xy))));
	}
	wave *= 1.0 - 0.72 * hush;
	vec2 soft = carried(p, 0.9, TIME * 1.3) * 0.30 + slope(p * 3.4, TIME * 1.7, 0.35) * 0.026;
	vec2 tilt = soft * 0.10 * (1.0 - 0.6 * still) * (1.0 - 0.8 * hush) + wave.rg;
	float dip = dot(NORMAL, VIEW);
	float steep = smoothstep(0.22, 0.53, dip);
	float edge = shore(p);
	float depth = deep * smoothstep(-0.05, 1.7, edge);

	// 看见的水底：隔着水往里折，水面一斜就跟着歪。
	vec3 look = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
	vec2 bent = p + look.xz / max(-look.y, 0.2) * depth * 0.42 - tilt * depth * 1.6;
	vec3 floor_color = bed(bent, 0.0);
	float murk = 1.0 - exp(-depth * mix(5.2, 1.9, steep));
	vec3 body = mix(floor_color * vec3(0.62, 0.74, 0.74), depths, murk * 0.82);
	// 水边一圈湿石头，水薄，颜色浅。
	body = mix(body, floor_color * 0.72, 1.0 - smoothstep(0.0, 0.55, edge));

	vec3 seen = (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz;
	// 越贴着水面看，照得越亮；战斗俯角下倒影压暗，招式和预警才看得清。
	float graze = mix(0.90, 0.36, steep);
	// 朝着镜头斜过来的一面看得见水底，背过去的一面照得见天。
	float lean = clamp(-seen.y * 1.5, -0.45, 0.60);
	vec2 push = seen.xy * 0.13;
	push = push / (1.0 + length(push) * 6.0);
	graze = mix(graze, max(graze, 0.62), hush);
	body *= 1.0 - 0.5 * hush;
	vec3 shine = reflected(SCREEN_UV, push) * graze * (1.0 + lean);
	shine += vec3(0.80, 0.90, 0.92) * max(lean, 0.0) * 0.16;

	// 雾：越往远处越白，和外面的云水连成一片。
	float away = dot(p - focus, ahead);
	float melt = smoothstep(bank_from.x, bank_from.y, away + (mist(p * 0.05 + TIME * 0.004) - 0.5) * 3.0);
	ALBEDO = body * (1.0 - melt);
	NORMAL = normalize(NORMAL + seen * 0.8);
	ROUGHNESS = 0.06;
	// 天光已经在镜面图里，引擎自带的那层环境反光要去掉，否则越贴着水面看，倒影越发白。
	SPECULAR = 0.08;
	// 水贴着石头的那一线亮。
	float lip = smoothstep(0.0, 0.02, edge) * (1.0 - smoothstep(0.02, 0.055, edge + (mist(p * 0.9 + TIME * 0.03) - 0.5) * 0.05));
	EMISSION = mix(shine * level + lip * 0.10, haze * 0.92, melt);
}
