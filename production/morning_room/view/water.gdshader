shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
// 石埠四周的云水。整片水面是一块跟着镜头走的平板，倒影来自镜像镜头。
#include "wet.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
// 石埠的脚印，模糊过一遍，1 是陆地。
uniform sampler2D ground : repeat_disable, filter_linear, hint_default_black;
uniform vec4 ground_box = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 ground_shift = vec2(0.0);
uniform vec2 base = vec2(0.0);
// 水面比地面低，同一张镜像图往上挪这么多就能用。单位是画面高度。
uniform float lift = 0.0;
// 镜头俯角的正弦。
uniform float dip = 0.22;
// 水天相接处在画面多高，0 是底边。再往上水面就化进雾里。
uniform float horizon = 0.7;
// 翻转到一半时水面侧成一条线，先化进雾里再换成另一边的水。
uniform float thin = 0.0;
// Optional interior channel: center and half extents. The harbour is unchanged.
uniform vec4 channel = vec4(0.0);
// An escalator can rise through the quay. The entire stairwell stays dry.
uniform vec4 stairwell = vec4(0.0);
uniform vec3 deep : source_color = vec3(0.07, 0.19, 0.22);
uniform vec3 haze : source_color = vec3(0.87, 0.90, 0.89);
varying vec2 flat_at;

void vertex() { flat_at = VERTEX.xz + base; }

void fragment() {
	if (stairwell.z>0. && all(lessThan(abs(flat_at-stairwell.xy),stairwell.zw))) discard;
	vec2 q = flat_at + shift;
	vec2 wave = slope(q, TIME, 0.30);
	// 微风吹皱的几道，倒影在这里变糊。
	float breeze = smoothstep(0.52, 0.72, mist(q * vec2(0.012, 0.030) + vec2(TIME * 0.0018, 0.0)));
	vec2 chop = slope(q * 4.3, TIME * 2.2, 0.35) * (0.35 + 1.5 * breeze);
	vec2 tilt = (wave * 0.55 + chop * 0.10) * (1.0 - 0.80 * still);
	vec2 seen = (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xy;
	vec2 at = SCREEN_UV - vec2(0.0, lift);
	vec3 sky = reflected(at, seen * vec2(0.10, 0.16));
	vec3 soft = (reflected(at, seen * 0.1 + vec2(0.0, 0.014)) + reflected(at, seen * 0.1 - vec2(0.0, 0.014)) + reflected(at, vec2(0.008, 0.026)) + reflected(at, vec2(-0.008, -0.026))) * 0.25;
	sky = mix(sky, soft, (0.25 + 0.65 * breeze) * (1.0 - 0.7 * still));
	float glint = clamp(dot(tilt, vec2(0.7, -0.5)) * 2.2, -0.25, 0.35);
	// 离得越近看得越陡，水色越沉。
	float near = smoothstep(horizon - 0.05, horizon - 0.75, 1.0 - SCREEN_UV.y);
	// 翻转途中没有倒影可照，水面是一片蒙蒙的青灰，不能沉成黑的。
	vec3 color = mix(mix(vec3(0.46, 0.58, 0.60), deep, level), sky, mix(0.88, 0.66, near) * level + 0.05) * (1.0 + glint * 0.5);
	color = mix(color, haze * 1.4, 0.03 + 0.10 * breeze);

	// 岸壁伸进水里的那一截，看起来就是岸壁的倒影。
	vec2 bent = SCREEN_UV + seen * vec2(0.05, 0.035);
	float z = texture(depth, bent).r;
	vec4 there = INV_PROJECTION_MATRIX * vec4(bent * 2.0 - 1.0, z, 1.0);
	float gap = VERTEX.z - there.z / there.w;
	if (gap < 0.0) {
		bent = SCREEN_UV;
		z = texture(depth, bent).r;
		there = INV_PROJECTION_MATRIX * vec4(bent * 2.0 - 1.0, z, 1.0);
		gap = VERTEX.z - there.z / there.w;
	}
	float sunk = gap * dip;
	float bank = (1.0 - smoothstep(0.25, 1.0, sunk)) * step(0.0, gap) * level;
	color = mix(color, texture(screen, bent).rgb * vec3(0.62, 0.72, 0.74), bank * 0.72);

	// 水边一线亮。
	float shore = texture(ground, (flat_at + ground_shift - ground_box.xy) / ground_box.zw).r;
	float lap = smoothstep(0.40, 0.46, shore + (mist(q * 0.5 + TIME * 0.02) - 0.5) * 0.10) * (1.0 - smoothstep(0.46, 0.56, shore));
	color += lap * 0.05;

	float up = 1.0 - SCREEN_UV.y;
	float melt = smoothstep(horizon - 0.17, horizon, up);
	color = mix(color, haze * 1.45, melt * 0.6);
	float flow = 0.0;
	if (channel.z > 0.0) {
		vec2 offset = flat_at - channel.xy;
		vec2 p = channel.z < channel.w ? offset : offset.yx;
		float reach = max(channel.z, channel.w);
		float width = min(channel.z, channel.w);
		flow = (1.0 - smoothstep(reach - 2.8, reach + 1.6, abs(p.y)))
			* (1.0 - smoothstep(width, width + 0.08, abs(p.x)));
		// A sheltered jade channel catches the sky in broken bands, not a second puddle.
		float runs = mist(vec2(p.x * 0.34, (p.y - TIME * 0.38) * 0.067) + wave * 0.08);
		float broken = mist(vec2(p.x * 0.53, p.y * 1.48 - TIME * 0.32) + wave * 0.29);
		float glimmer = smoothstep(0.69, 0.83, broken) * smoothstep(0.45, 0.73, runs);
		vec3 current = vec3(0.017, 0.125, 0.125) * (0.52 + runs)
			+ color * vec3(0.14, 0.31, 0.32) + glimmer * vec3(0.24, 0.29, 0.24);
		current *= 0.68 + 0.32 * smoothstep(1.95, 3.45, abs(p.y));
		color = mix(color, current, flow);
	}
	ALBEDO = color;
	ALPHA = max(flow, 1.0 - smoothstep(horizon - 0.07, horizon + 0.015, up)) * (1.0 - thin);
}
