shader_type fog;
// 早雾：贴着水面翻、漫过石埠边缘，远处最厚。石埠上只留薄薄一层，人的腰以上是清的。
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform sampler2D ground : repeat_disable, filter_linear, hint_default_black;
uniform vec4 ground_box = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 ground_shift = vec2(0.0);
uniform vec2 shift = vec2(0.0);
uniform float drop = 0.55;
uniform float over_water = 0.20;
uniform float over_stone = 0.05;
uniform float far_bank = 0.075;
uniform float shoreline = 0.0;
uniform vec4 channel = vec4(0.0);
// 雾墙从镜头焦点前方多远开始、到多远最厚。最厚的地方就是水天线，再往后水上的雾收掉，天才是干净的。
uniform vec2 bank_from = vec2(3.0, 12.0);
// 翻转时云水翻涌。
uniform float surge = 0.0;
// 倒挂的地块：x、z、离地多高、周围的雾多浓。
uniform vec4 aloft = vec4(0.0, 0.0, 4.2, 0.0);
uniform vec2 focus = vec2(0.0);
uniform vec2 ahead = vec2(0.0, -1.0);
uniform vec3 tint : source_color = vec3(0.82, 0.92, 1.0);

void fog() {
	vec3 p = WORLD_POSITION;
	vec2 q = p.xz + shift;
	float land = texture(ground, (p.xz + ground_shift - ground_box.xy) / ground_box.zw).r;
	land = smoothstep(0.30, 0.62, land);
	float a = texture(cloud, q * 0.019 + vec2(TIME * 0.0045, TIME * 0.0021) + p.y * vec2(0.013, 0.021)).r;
	float b = texture(cloud, q * 0.063 - vec2(TIME * 0.0075, TIME * 0.0032) + p.y * vec2(0.051, -0.034)).r;
	float puff = smoothstep(0.40, 0.66, a * 0.62 + b * 0.38);
	float y = p.y + drop;
	// 水面以下没有雾，否则视线穿到底会全白。
	float above = smoothstep(-0.05, 0.10, y);
	float sea = over_water * exp(-max(y - 0.85 * puff, 0.0) * 2.1) * (0.05 + 1.9 * puff);
	// 低机位下，水道上有一层被风推过船头的潮气，向岸内消退。
	sea += shoreline * (0.28 + 0.92 * smoothstep(0.29, 0.69, b))
		* exp(-abs(y - 0.62 - 0.50 * a) * 1.52);
	float quay = over_stone * exp(-max(p.y, 0.0) * 2.6) * (0.08 + 1.6 * puff);
	float d = dot(p.xz - focus, ahead);
	float wall = far_bank * smoothstep(bank_from.x, bank_from.y, d) * exp(-max(y - 0.4 - 1.3 * puff, 0.0) * 1.1) * (0.45 + 0.9 * puff);
	float clear = 1.0 - smoothstep(bank_from.y, bank_from.y + 4.0, d);
	float whirl = surge * exp(-abs(p.y - 1.4) * 0.55) * (0.15 + 1.4 * puff);
	whirl += aloft.w * smoothstep(aloft.z + 0.4, aloft.z + 2.0, p.y) * (0.05 + 1.3 * puff) * (1.0 - smoothstep(6.0, 10.5, distance(p.xz, aloft.xy)));
	vec2 rim = smoothstep(vec2(0.0), vec2(0.06), UVW.xz) * smoothstep(vec2(0.0), vec2(0.06), 1.0 - UVW.xz);
	DENSITY = (mix((sea + wall) * clear, quay + wall * 0.35, land) + whirl) * above * rim.x * rim.y;
	if (channel.z > 0.0) {
		vec2 edge = abs(p.xz - channel.xy) - channel.zw;
		DENSITY *= mix(0.24, 1.0, smoothstep(-0.5, 1.5, max(edge.x, edge.y)));
	}
	ALBEDO = tint;
}
