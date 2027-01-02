shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 燃烧和中毒的雾，一次画完：0 往上飘的热雾，1 绕着身子流的毒雾，2 脚边摊开的一层，3 雾里鼓一下的软团。
// 每张朝哪、多大、拖在后面多远由 layer.gd 每步摆好。没有描边，浓淡全由流动的花纹推出来。
// 每张自带：哪一种、编号、几成、散开几成（软团是鼓到哪了）。
// 颜色那四个数是这一张有身子的几倍宽、几倍高，离身子中心多远：同一个身子的几张共用一片花纹，连起来才像一整团。
uniform float now = 0.0;
// 三张互不相干的云纹，首尾相接。
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D behind : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 fire_pale : source_color = vec3(0.985, 0.850, 0.590);
uniform vec3 fire_amber : source_color = vec3(0.870, 0.500, 0.215);
uniform vec3 fire_smoke : source_color = vec3(0.400, 0.340, 0.300);
uniform vec3 fume_deep : source_color = vec3(0.140, 0.300, 0.275);
uniform vec3 fume_body : source_color = vec3(0.345, 0.565, 0.490);
uniform vec3 fume_light : source_color = vec3(0.690, 0.810, 0.690);

varying flat vec4 mine;
varying flat vec4 lie;
// 碰到身子和地面时，用多厚一层慢慢化开，米。
varying flat float thick;

void vertex() {
	mine = INSTANCE_CUSTOM;
	lie = COLOR;
	// 毒雾本来就贴着身子，化得太厚就看不见了。
	thick = length(MODEL_MATRIX[0].xyz) * (INSTANCE_CUSTOM.x > 0.5 ? 0.15 : 0.24);
}

// p 是这一张里的位置，左下 (-1, 0) 到右上 (1, 1)；q 是身子周围的位置，以身子为尺。
vec4 fire(vec2 p, vec2 q, float seed, float loose) {
	float up = p.y;
	// 先把地方扭弯，越往上扭得越厉害，一股股往上卷就是这么来的。
	vec2 bend = texture(grain, q * vec2(0.17, 0.12) + vec2(seed, seed * 0.6 - now * 0.15)).rg - 0.5;
	vec2 r = q + bend * mix(0.45, 1.70, up);
	vec2 drift = vec2(0.0, -now * 0.27);
	float slow = texture(grain, r * vec2(0.25, 0.145) + drift).b;
	float quick = texture(grain, r * vec2(0.50, 0.28) + vec2(seed, -now * 0.46)).r;
	float flow = slow * 0.70 + quick * 0.30;
	float off = abs(p.x - bend.x * 1.3 * up);
	float body = 1.0 - smoothstep(0.0, mix(0.95, 0.70, up) + 0.25 * loose, off);
	body *= 1.0 - smoothstep(0.22, 1.0, up);
	float thickness = smoothstep(0.0, 0.90, body * 1.45 + (flow - 0.5) * mix(0.8, 1.75, up) - 0.12 - loose * 0.55);
	thickness *= smoothstep(0.0, 0.24, up) * (1.0 - smoothstep(0.72, 1.0, abs(p.x))) * (1.0 - smoothstep(0.80, 1.0, up));
	thickness = pow(thickness, 1.25);
	// 贴身最亮，往外是琥珀，到头只剩一缕灰褐的烟。
	float heat = thickness * (1.0 - 0.80 * up) + (flow - 0.5) * 0.55 - loose * 0.35;
	vec3 color = mix(fire_smoke, fire_amber, smoothstep(0.10, 0.40, heat));
	color = mix(color, fire_pale, smoothstep(0.46, 1.02, heat));
	// 朝左上的一面亮一点，雾才有厚薄。
	float beyond = texture(grain, (r + vec2(-0.20, 0.30)) * vec2(0.25, 0.145) + drift).b;
	color *= 1.0 + clamp((slow - beyond) * 2.0, -0.30, 0.16);
	return vec4(color, thickness * mix(0.62, 0.38, smoothstep(0.15, 0.85, up)));
}

// p 左下 (-1, -1) 到右上 (1, 1)。
vec4 fume(vec2 p, vec2 q, float seed, float loose) {
	vec2 bend = texture(grain, q * vec2(0.13, 0.19) + vec2(seed - now * 0.045, now * 0.05)).rg - 0.5;
	vec2 r = q + bend * vec2(1.3, 0.8);
	// 横着拉长的一道道，往旁边流，也慢慢往下沉。
	vec2 drift = vec2(seed * 0.7 - now * 0.06, now * 0.045);
	float slow = texture(grain, r * vec2(0.115, 0.24) + drift).b;
	float quick = texture(grain, r * vec2(0.23, 0.44) + vec2(-now * 0.11, now * 0.07 + seed)).g;
	float flow = slow * 0.70 + quick * 0.30;
	float body = 1.0 - smoothstep(0.05, 1.0, length(p + bend * vec2(0.5, 0.35)));
	float thickness = smoothstep(0.0, 0.95, body * 1.45 + (flow - 0.5) * 1.35 - 0.06 - 0.16 * p.y - loose * 0.55);
	thickness *= (1.0 - smoothstep(0.70, 1.0, abs(p.x))) * (1.0 - smoothstep(0.66, 1.0, abs(p.y)));
	thickness = pow(thickness, 1.4);
	vec3 color = mix(fume_deep, fume_body, smoothstep(0.22, 0.62, flow + 0.14 * p.y));
	float beyond = texture(grain, (r + vec2(-0.30, 0.34)) * vec2(0.115, 0.24) + drift).b;
	color = mix(color, fume_light, clamp((slow - beyond) * 1.5 + 0.20 + 0.22 * p.y, 0.0, 0.60));
	return vec4(color, thickness * 0.86);
}

vec4 pool(vec2 p, float seed, float loose) {
	float r = length(p);
	float turn = atan(p.y, p.x) / TAU;
	// 一边转一边往外摊。绕一圈正好接上。
	float one = textureLod(grain, vec2(turn + r * 0.30 - now * 0.055, r * 0.24 - now * 0.050 + seed), 0.0).b;
	float two = textureLod(grain, vec2(turn * 2.0 + r * 0.50 - now * 0.085, r * 0.42 - now * 0.085 + seed), 0.0).r;
	float flow = one * 0.68 + two * 0.32;
	float body = smoothstep(0.10, 0.48, r) * (1.0 - smoothstep(0.42, 1.0, r));
	float thickness = smoothstep(0.0, 0.95, body * 1.15 + (flow - 0.5) * 1.25 - 0.06 - loose * 0.50) * (1.0 - smoothstep(0.78, 1.0, r));
	thickness = pow(thickness, 1.3);
	vec3 color = mix(fume_deep, fume_body, smoothstep(0.25, 0.60, flow));
	return vec4(mix(color, fume_light, smoothstep(0.55, 0.85, flow) * 0.5), thickness * 0.56);
}

vec4 puff(vec2 p, float seed, float along) {
	vec2 bend = texture(grain, p * 0.16 + vec2(seed, seed * 3.0 - now * 0.07)).rg - 0.5;
	float flow = texture(grain, p * 0.15 + bend * 0.3 + vec2(seed * 5.0, -now * 0.10)).b;
	float r = length(p + bend * mix(0.35, 1.2, along)) / mix(0.62, 0.95, along);
	// 先鼓成一团，再从里到外化成雾。
	float gone = smoothstep(0.34, 1.0, along);
	float thickness = smoothstep(0.0, 0.80, (1.0 - smoothstep(0.10, 1.0, r)) * 1.5 + (flow - 0.5) * mix(0.4, 1.3, gone) - gone * 1.15);
	thickness *= smoothstep(0.0, 0.14, along) * (1.0 - smoothstep(0.80, 1.0, max(abs(p.x), abs(p.y))));
	float lit = smoothstep(-0.55, 0.75, dot(p, vec2(-0.45, 0.75)) + (flow - 0.5) * 0.8);
	vec3 color = mix(mix(fume_deep, fume_body, 0.55), fume_light, lit * 0.55);
	return vec4(color, thickness * 0.66);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	vec2 q = lie.zw + p * 0.5 * lie.xy;
	vec4 mist;
	float soft = 1.0;
	if (mine.x < 0.5) {
		mist = fire(vec2(p.x, 1.0 - UV.y), q, mine.y, mine.w);
	} else if (mine.x < 1.5) {
		mist = fume(p, q, mine.y, mine.w);
	} else if (mine.x < 2.5) {
		mist = pool(p, mine.y, mine.w);
		soft = 0.0;
	} else {
		mist = puff(p, mine.y, mine.w);
	}
	// 后面的东西离得越近越薄，碰到身子和地面不切出直线，盖在身上的那部分也就看得透。
	vec4 far = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(behind, SCREEN_UV).r, 1.0);
	float room = smoothstep(0.0, thick, VERTEX.z - far.z / far.w);
	ALBEDO = mist.rgb;
	ALPHA = mist.a * mine.z * mix(1.0, room, soft);
}
