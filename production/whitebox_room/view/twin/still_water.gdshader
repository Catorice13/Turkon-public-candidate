shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// 倒下那一刻在脚下漫开的平静水镜。照着这间房，也照着只有水里才看得见的那个人。
// 没有镜面的房间里，水色自己给，倒影照样清楚。
uniform sampler2D room : repeat_disable, filter_linear, hint_default_black;
uniform float roomy = 0.0;
// 只拍到倒影里那个人和玻璃花的镜像，四周是空的。
uniform sampler2D echo : repeat_disable, filter_linear, hint_default_transparent;
uniform float echo_show = 1.0;
uniform float mirror_zoom = 1.2;
// 倒影周身那圈光还剩几成。
uniform float lit = 1.0;
// 画面里往右是地上的哪个方向，粉在左、蓝在右。
uniform vec2 across = vec2(1.0, 0.0);
uniform vec3 deep : source_color = vec3(0.10, 0.17, 0.20);
uniform vec3 left_dye : source_color = vec3(1.0, 0.62, 0.75);
uniform vec3 right_dye : source_color = vec3(0.55, 0.76, 1.0);
// 面片半边长；水漫到多远；整片淡掉几成。
uniform float half_size = 3.6;
uniform float spread = 0.0;
uniform float fade = 1.0;
uniform float clock = 0.0;
// 指尖碰到水面的地方（本地 x、z）和过了几秒，没碰时是负的。
uniform vec2 touch = vec2(0.0);
uniform float touched = -1.0;
// 水面绷得多满，和花开那一下的光。
uniform float taut = 0.0;
uniform float glow = 0.0;
// 两个人绕横轴翻过去几成。横轴就是 across 那个方向。
uniform float flip = 0.0;
varying vec2 p;

vec2 wave(vec2 from, float age, float fast, float thick, float strong) {
	vec2 way = p - from;
	float d = length(way);
	float front = age * fast;
	float k = (d - front) / thick;
	return normalize(way + 0.0001) * sin(k * 5.0) * exp(-k * k * 0.8) * strong * exp(-age * 1.1);
}

void vertex() { p = VERTEX.xz * 2.0 * half_size; }

void fragment() {
	float r = length(p);
	float turn = atan(p.y, p.x);
	float shore = spread * (1.0 + 0.035 * sin(turn * 3.0 + 1.0) + 0.025 * sin(turn * 7.0 - 0.6) + 0.012 * sin(turn * 13.0 + clock));
	float inside = 1.0 - smoothstep(shore - 0.30, shore, r);
	vec2 tilt = vec2(sin(p.x * 1.3 + clock * 0.8), sin(p.y * 1.1 - clock * 0.7)) * 0.010;
	float lines = 0.0;
	if (touched >= 0.0) {
		for (int i = 0; i < 3; i++) {
			float age = touched - float(i) * 0.16;
			if (age > 0.0) {
				tilt += wave(touch, age, 2.3, 0.26, 0.16);
				lines += exp(-pow((length(p - touch) - age * 2.3) / 0.030, 2.0)) * exp(-age * 1.5);
			}
		}
	}
	// 绷紧：拉长的细圈顺着横轴，从远处卷进轴里，再从轴里朝镜头这边推出去。
	vec2 ahead = vec2(across.y, -across.x);
	float over = dot(p, across);
	float deepness = dot(p, ahead);
	float oval = length(vec2(over * 0.62, deepness * 1.30));
	float pull = fract(oval * 1.5 + clock * (1.1 + taut * 1.4) * sign(deepness));
	lines += smoothstep(0.90, 1.0, pull) * taut * 0.75 * (1.0 - smoothstep(0.5, 1.0, r / max(shore, 0.1))) * smoothstep(0.10, 0.45, abs(deepness));
	// 翻到一半时轴上最亮，水从轴里分成两道，一道朝外、一道朝里推开。
	float hinge = 4.0 * flip * (1.0 - flip);
	lines += exp(-pow(deepness / mix(0.025, 0.075, hinge), 2.0)) * hinge * 1.2 * (1.0 - smoothstep(0.25, 0.62, abs(over) / max(shore, 0.1)));
	float front = (abs(deepness) - max(flip - 0.45, 0.0) * 2.6) / 0.20;
	tilt += ahead * sign(deepness) * sin(front * 4.0) * exp(-front * front) * 0.14 * smoothstep(0.45, 0.60, flip) * (1.0 - flip) * 2.0 * (1.0 - smoothstep(0.3, 0.7, abs(over) / max(shore, 0.1)));
	vec2 push = (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xy * 0.16;
	vec2 uv = (vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) - 0.5) / mirror_zoom + 0.5 + push;
	uv = clamp(uv, vec2(0.002), vec2(0.998));
	vec3 around = mix(mix(vec3(0.30, 0.38, 0.41), vec3(0.52, 0.60, 0.62), clamp(0.5 - (UV.y - 0.5), 0.0, 1.0)), textureLod(room, uv, 0.0).rgb, roomy);
	vec3 water = mix(deep, around, mix(0.44, 0.56, roomy));
	// 中间沉下去，倒影里的人才跳得出来。
	water *= mix(0.62, 1.0, smoothstep(0.3, spread * 0.9 + 0.1, r));
	vec4 twin = textureLod(echo, uv, 0.0) * echo_show;
	// 倒影里的人周身一圈光，左粉右蓝。
	float aura = 0.0;
	float wide = float(textureSize(echo, 0).y);
	float aspect = wide / float(textureSize(echo, 0).x);
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 0.5236;
		vec2 off = vec2(cos(a) * aspect, sin(a));
		aura += textureLod(echo, uv + off * 0.010, 0.0).a * 0.50 + textureLod(echo, uv + off * 0.026, 0.0).a * 0.36 + textureLod(echo, uv + off * 0.050, 0.0).a * 0.24;
	}
	aura = aura / 12.0 * (1.0 - twin.a) * echo_show * lit;
	float side = dot(p, across);
	vec3 halo = mix(left_dye, right_dye, smoothstep(-0.5, 0.5, side));
	water += halo * taut * 0.16 * exp(-r * 0.9);
	water += mix(left_dye, right_dye, smoothstep(-0.20, 0.20, side)) * aura * 1.25;
	water = water * (1.0 - twin.a) + twin.rgb * 1.42;
	water += mix(halo, vec3(1.0), 0.55) * clamp(lines, 0.0, 1.5) * 0.62;
	water += mix(vec3(1.0, 0.84, 0.62), halo, smoothstep(0.1, 1.6, r)) * glow * exp(-r * 0.75) * 0.9;
	// 水边一线亮。
	float rim = smoothstep(shore - 0.10, shore - 0.045, r) * (1.0 - smoothstep(shore - 0.045, shore - 0.005, r));
	water += vec3(0.85, 0.93, 0.95) * rim * 0.35;
	ALBEDO = water;
	ALPHA = inside * fade * 0.97;
}
