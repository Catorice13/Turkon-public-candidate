shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
// 墨雾披风。网格里存的是布披风静止时的形状，三层叠在一起，里层实、外层是飘着的墨丝；另有一批墨点小片。
//   UV     横 0–1，竖 0 领口 1 下沿
//   UV2    x 第几层（0、1、2；墨点是 3），y 每片自己的随机数
//   CUSTOM0 同一列领口那一点的静止位置；墨点再用 CUSTOM1.xy 存四个角

uniform mat4 chest;
uniform mat4 clavicle_l;
uniform mat4 clavicle_r;
uniform vec3 lag[16];
uniform vec3 gust[16];
uniform vec2 turn[16];
uniform vec4 limb_from[3];
uniform vec4 limb_to[3];
uniform float ground;
uniform float clock;
uniform float flow;
/// 0 绿墨散着，1 聚成叶子。
uniform float gathered : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D leaf_map : filter_linear_mipmap, repeat_disable;

group_uniforms look;
uniform vec3 ink_deep : source_color = vec3(0.100, 0.108, 0.125);
uniform vec3 ink_thin : source_color = vec3(0.300, 0.325, 0.325);
/// 领口附近布还没化成墨，和披肩一个颜色。
uniform vec3 cloth : source_color = vec3(0.170, 0.185, 0.225);
uniform vec3 leaf_deep : source_color = vec3(0.075, 0.330, 0.200);
uniform vec3 leaf_light : source_color = vec3(0.400, 0.760, 0.450);
uniform float density : hint_range(0.0, 1.5) = 1.0;
uniform float brightness : hint_range(0.0, 3.0) = 1.15;

/// 布披风占到整幅的哪里，再往下是多出来的墨雾。
const float CLOTH = 0.86;

varying float layer;
varying float mote;
varying vec2 corner;
varying float speed;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

float cloud(vec2 p) {
	return wash(p) * 0.55 + wash(p * 2.07 + 13.1) * 0.30 + wash(p * 4.3 + 7.7) * 0.15;
}

vec3 worn(vec3 p) {
	float share = smoothstep(0.05, 0.15, abs(p.x)) * 0.75;
	vec3 body = (chest * vec4(p, 1.0)).xyz;
	vec3 side = p.x > 0.0 ? (clavicle_l * vec4(p, 1.0)).xyz : (clavicle_r * vec4(p, 1.0)).xyz;
	return mix(body, side, share);
}

void vertex() {
	float v = UV.y;
	float x = UV.x * 2.0 - 1.0;
	float row = v * 15.0;
	int a = int(floor(row));
	int b = min(a + 1, 15);
	float part = fract(row);
	vec3 late = mix(lag[a], lag[b], part);
	vec3 wind = mix(gust[a], gust[b], part);
	vec2 yaw = mix(turn[a], turn[b], part);
	layer = UV2.x;
	mote = -1.0;
	speed = length(wind.xz);
	// 上半截跟着肩背，下半截从领口垂直垂下来。
	vec3 drop = VERTEX - CUSTOM0.xyz;
	vec3 fall = worn(CUSTOM0.xyz) + vec3(yaw.x * drop.x + yaw.y * drop.z, drop.y, -yaw.y * drop.x + yaw.x * drop.z);
	vec3 at = mix(worn(VERTEX), fall, smoothstep(0.12, 0.55, v));
	vec3 back = -vec3(yaw.y, 0.0, yaw.x);
	vec3 side = vec3(yaw.x, 0.0, -yaw.y);
	float loose = smoothstep(0.18, 1.0, v);
	at += late * v + wind * v * v * 0.67;
	// 往上飘多少，各股不一样，侧面看才有厚度，不会压成一条扁带子。
	float strand = wash(vec2(UV.x * 6.0 + layer * 5.0, clock * 0.7 + layer * 3.0));
	at.y += loose * loose * min(0.42, 0.46 * speed) * (0.12 + 0.95 * strand);
	// 飞起来时两边比中间垂得低，像搭在风上，从侧面也看得到一整面墨。
	at.y -= x * x * loose * min(speed, 1.0) * 0.20;
	// 站着也鼓着一口气，两侧比身子宽。
	at += side * x * loose * (0.075 + 0.03 * layer) + back * loose * (0.045 + 0.05 * (1.0 - x * x));
	// 褶子顺着布往下走。静止时只有很轻的呼吸，跑起来才翻。
	float stir = 0.35 + min(speed, 1.0) * 1.3;
	float fold = sin(7.5 * x + 3.2 * v - clock * (1.3 + 2.6 * speed) + layer * 1.3);
	float fold2 = sin(3.1 * x - 5.0 * v + clock * (1.9 + 3.4 * speed) + layer * 2.1);
	at += back * loose * (0.020 * fold + 0.016 * fold2) * stir + side * loose * 0.014 * fold2 * stir;
	at.y += loose * loose * 0.018 * sin(2.0 * clock + 4.0 * x + layer) * stir;
	at += back * layer * (0.004 + 0.020 * v + 0.030 * v * speed) * (layer < 2.5 ? 1.0 : 0.0);
	if (layer > 2.5) {
		float seed = UV2.y;
		float age = fract(clock * (0.32 + 0.26 * seed + 0.25 * min(speed, 1.0)) + seed * 17.0);
		at += age * (side * x * (0.05 + 0.13 * seed) + back * (0.05 + 0.12 * seed) + vec3(0.0, 0.05 + 0.10 * seed, 0.0) + wind * 0.24);
		at += side * 0.035 * sin(4.0 * age + seed * 20.0) * age;
		mote = sin(age * PI) * (0.35 + 0.35 * seed) * mix(0.5, 1.0, min(speed * 1.6, 1.0));
	}
	for (int i = 0; i < 3; i++) {
		vec3 bone = limb_to[i].xyz - limb_from[i].xyz;
		vec3 near = limb_from[i].xyz + bone * clamp(dot(at - limb_from[i].xyz, bone) / dot(bone, bone), 0.0, 1.0);
		vec3 off = at - near;
		// 布总在身后：陷进身体或跑到身前的，都往背后让，两侧裹着身子的边不动。
		float behind = dot(off, back);
		float aside = length(off - back * behind);
		float room = limb_from[i].w + 0.012 * layer;
		float skin = sqrt(max(room * room - aside * aside, 0.0));
		if (aside < room && behind < skin && behind > -0.45) {
			at += back * (skin - behind) * smoothstep(0.12, 0.35, v) * (1.0 - smoothstep(0.55, 0.95, abs(x)));
		}
	}
	at.y = max(at.y, ground + 0.025);
	if (layer > 2.5) {
		corner = CUSTOM1.xy;
		float size = (0.007 + 0.017 * UV2.y) * (0.7 + 0.6 * mote);
		at += size * (corner.x * INV_VIEW_MATRIX[0].xyz * (1.3 + UV2.y) + corner.y * INV_VIEW_MATRIX[1].xyz);
	}
	VERTEX = at;
	NORMAL = back;
}

void fragment() {
	float x = UV.x;
	float v = UV.y;
	float shift = layer * 7.3;
	float stream = flow * (1.0 + 0.35 * layer);
	float marble = cloud(vec2(5.0 * x + 0.5 * sin(4.0 * v + clock * 0.3) + shift, 3.4 * v - stream));
	float streak = cloud(vec2(19.0 * x + 2.4 * marble + shift, 3.6 * v - stream * 1.7));
	float fibre = wash(vec2(74.0 * x + 5.0 * marble + shift, 13.0 * v - stream * 4.0));
	float rough = 0.62 * streak + 0.38 * marble;
	// 下沿撕成长短不一的墨丝。
	float torn = 0.93 + 0.46 * (streak - 0.5) + 0.30 * (marble - 0.5) - 0.07 * smoothstep(0.55, 1.0, abs(x * 2.0 - 1.0));
	float reach = v - torn + 0.07 * (0.5 - fibre);
	float feather = 1.0 - smoothstep(-0.15, 0.06, reach);
	float fringe = smoothstep(0.30, 0.92, v);
	float rim = min(x, 1.0 - x) + (streak - 0.5) * 0.10 * smoothstep(0.15, 0.5, v);
	float sides = smoothstep(-0.01, mix(0.012, 0.13, smoothstep(0.12, 0.7, v)), rim);
	float body = mix(0.985, 0.88 + 0.12 * smoothstep(0.34, 0.55, rough), fringe);
	float alpha = feather * body * sides;
	if (layer > 0.5) {
		// 外面两层只是墨丝，露得出里层。
		float silk = smoothstep(0.50, 0.74, 0.6 * streak + 0.4 * fibre);
		alpha = feather * sides * silk * smoothstep(0.22, 0.60, v) * (0.78 - 0.16 * layer);
	}
	float thin = clamp(smoothstep(0.46, 0.80, rough) * (0.20 + 0.60 * fringe) + smoothstep(-0.12, 0.05, reach) * 0.50, 0.0, 1.0);
	// 水迹边上积一圈浓墨。
	float pool = exp(-pow((marble - 0.52) / 0.022, 2.0)) * 0.5 + exp(-pow((reach + 0.10) / 0.030, 2.0)) * 0.35;
	vec3 tone = mix(ink_deep, ink_thin, thin * 0.75);
	tone = mix(tone, ink_deep * 0.7, pool * (1.0 - thin * 0.5));
	// 从布化成墨：分界顺着水迹走，两侧贴着披肩的地方化得晚。
	float melt = v + (marble - 0.5) * 0.45 - 0.16 * smoothstep(0.25, 0.5, abs(x - 0.5));
	vec3 weave = cloth * (0.78 + 0.45 * marble + 0.25 * (fibre - 0.5));
	tone = mix(weave, tone, smoothstep(0.10, 0.42, melt));

	// 绿叶
	float loose = 1.0 - gathered;
	vec2 spot = vec2(x, v / CLOTH);
	vec2 drift = vec2(cloud(vec2(4.0 * x + 3.0, 3.0 * v - stream * 0.8)) - 0.5, cloud(vec2(4.5 * x + 31.0, 3.4 * v - stream)) - 0.5);
	spot += loose * (drift * vec2(0.62, 0.70) - vec2(0.0, 0.10 * min(speed, 1.0)));
	vec2 leaf = texture(leaf_map, spot).rg;
	float gap = (leaf.r - 0.5) * 0.24 + (fibre - 0.5) * 0.006 + (streak - 0.5) * 0.05 * loose;
	float green = 1.0 - smoothstep(mix(-0.004, -0.030, loose), mix(0.004, 0.034, loose), gap);
	green *= mix(1.0, smoothstep(0.38, 0.62, streak) * 0.66, loose);
	float brink = exp(-pow((gap + 0.004) / 0.0045, 2.0)) * gathered;
	vec3 sap = mix(leaf_deep, leaf_light, mix(0.35 + 0.4 * (marble - 0.3), 0.18 + 0.82 * leaf.g, gathered));
	sap *= 1.0 - 0.45 * brink;
	if (layer > 0.5) {
		green *= loose * 0.8;
		// 聚成叶子时，外层墨丝让开。
		alpha *= 1.0 - gathered * (1.0 - smoothstep(-0.005, 0.030, (leaf.r - 0.5) * 0.24)) * 0.9;
	}
	tone = mix(tone, sap, green * 0.94);
	alpha = max(alpha, green * 0.93 * feather * sides * step(layer, 0.5));

	if (mote >= 0.0) {
		float broken = wash(corner * 2.6 + UV2.y * 91.0);
		alpha = mote * (1.0 - smoothstep(0.25, 1.0, length(corner) + 0.55 * (broken - 0.45)));
		float tinted = step(0.62, fract(UV2.y * 7.13)) * loose;
		tone = mix(mix(ink_deep, ink_thin, 0.25), mix(leaf_deep, leaf_light, 0.45), tinted);
	}
	ALPHA = clamp(alpha * density, 0.0, 1.0);
	ALBEDO = tone * brightness;
	ROUGHNESS = 1.0;
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	face *= sign(face.z);
	NORMAL = normalize(mix(face, vec3(0.0, 0.0, 1.0), 0.45) + vec3((streak - 0.5) * 0.7, (marble - 0.5) * 0.4, 0.0));
	BACKLIGHT = vec3(0.0);
}

void light() {
	float t = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	DIFFUSE_LIGHT += mix(0.30, 1.0, smoothstep(0.15, 0.95, t)) * ATTENUATION * LIGHT_COLOR / PI;
}
