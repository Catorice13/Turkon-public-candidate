shader_type canvas_item;
render_mode unshaded;
// 世界褪成水墨、再还回颜色。两圈都从他脚下往外走：前一圈带走颜色，后一圈从花心把颜色还回来。
// 圈是铺在地面上的，按镜头换算，所以画面里是扁的。倒影里的人和玻璃花不褪。界面在更上面一层，也不褪。
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D kept : repeat_disable, filter_linear, hint_default_transparent;
uniform sampler2D echo : repeat_disable, filter_linear, hint_default_transparent;
uniform float echo_show = 0.0;
uniform float mirror_zoom = 1.2;
// 镜头：画面正中落在地上哪一点，画面往右、往上一整幅在地上各走多远。
uniform vec2 centre = vec2(0.0);
uniform vec2 along_x = vec2(10.0, 0.0);
uniform vec2 along_y = vec2(0.0, -10.0);
// 每个人一朵：(x, z, 灰圈走到多远, 彩圈走到多远)。
uniform vec4 spots[4];
uniform int count = 0;
// 脚下那片水镜有多大，只有那里面才看得见倒影。
uniform float pool = 0.0;

float cell(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(cell(i), cell(i + vec2(1, 0)), f.x), mix(cell(i + vec2(0, 1)), cell(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 q = SCREEN_UV - 0.5;
	vec2 at = centre + along_x * q.x - along_y * q.y;
	float dull = 0.0;
	float back = 0.0;
	float line = 0.0;
	float wet = 0.0;
	vec2 bend = vec2(0.0);
	float wobble = (grain(at * 0.7) - 0.5) * 0.60 + (grain(at * 1.9) - 0.5) * 0.14;
	for (int i = 0; i < count; i++) {
		vec2 way = at - spots[i].xy;
		float d = length(way) + wobble;
		if (spots[i].z > 0.0) {
			dull = max(dull, 1.0 - smoothstep(spots[i].z - 1.2, spots[i].z, d));
			bend += normalize(way + 0.0001) * exp(-pow((d - spots[i].z + 0.4) / 0.45, 2.0)) * 0.5;
		}
		if (spots[i].w > 0.0) {
			back = max(back, 1.0 - smoothstep(spots[i].w - 0.8, spots[i].w, d));
			// 一线细亮，里侧跟着一片柔光。
			float off = d - spots[i].w + 0.3;
			float edge = exp(-pow(off / 0.07, 2.0)) * 0.6 + exp(-pow(min(off, 0.0) / 0.9, 2.0)) * smoothstep(0.10, -0.05, off) * 0.35;
			line = max(line, edge * smoothstep(2.0, 5.0, spots[i].w) * (1.0 - smoothstep(8.0, 18.0, spots[i].w)));
			bend += normalize(way + 0.0001) * exp(-pow((d - spots[i].w + 0.3) / 0.5, 2.0));
		}
		wet = max(wet, 1.0 - smoothstep(pool - 0.3, pool, length(way)));
	}
	vec2 uv = SCREEN_UV + vec2(dot(bend, normalize(along_x)), -dot(bend, normalize(along_y))) * 0.008;
	vec3 color = textureLod(screen, uv, 0.0).rgb;
	float keep = textureLod(kept, SCREEN_UV, 0.0).a;
	vec2 down = (vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) - 0.5) / mirror_zoom + 0.5;
	keep = max(keep, textureLod(echo, down, 0.0).a * echo_show * wet);
	// 倒影周身那圈粉蓝的光也留着颜色。
	if (echo_show > 0.0 && wet > 0.0) {
		float round_him = 0.0;
		float aspect = length(along_y) > 0.0 ? float(textureSize(echo, 0).y) / float(textureSize(echo, 0).x) : 1.0;
		for (int i = 0; i < 8; i++) {
			vec2 off = vec2(cos(float(i) * 0.7854) * aspect, sin(float(i) * 0.7854));
			round_him += textureLod(echo, down + off * 0.018, 0.0).a + textureLod(echo, down + off * 0.045, 0.0).a;
		}
		keep = max(keep, min(round_him / 16.0 * 1.9, 1.0) * echo_show * wet);
	}
	float grey = clamp(dull * (1.0 - back), 0.0, 1.0);
	float light = dot(color, vec3(0.30, 0.58, 0.12));
	// 褪成一张淡墨画：中间调压下去一点，偏一点点青，四周再暗一些。
	float ink = mix(light, light * light * (3.0 - 2.0 * light), 0.55) * 0.68 + 0.02;
	ink *= 1.0 - 0.42 * smoothstep(0.22, 0.78, length(q * vec2(1.1, 1.0)));
	vec3 washed = vec3(ink) * vec3(0.955, 0.995, 1.02);
	color = mix(color, washed, grey * (1.0 - clamp(keep, 0.0, 1.0)));
	// 还颜色的那一圈，前沿是一线粉蓝相接的光。
	color += mix(vec3(1.0, 0.74, 0.84), vec3(0.72, 0.87, 1.0), smoothstep(-0.25, 0.25, q.x)) * line * 0.42;
	COLOR = vec4(color, 1.0);
}
