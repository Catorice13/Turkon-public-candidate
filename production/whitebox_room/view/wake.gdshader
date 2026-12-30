shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 长条转起来拖在后面的扫痕：米白和青绿两色的水墨笔触。沿着长条两头刚走过的地方画，转得越快拖得越长。
// 只画走过的地方，不超过长条现在够得到的远近，也不用红色。
// COUNT 与 qingtuan_marks.gd 的 WAKE 一致。
const int COUNT = 11;
uniform vec3 rice : source_color = vec3(0.925, 0.935, 0.850);
uniform vec3 jade : source_color = vec3(0.250, 0.430, 0.330);
uniform vec3 ink : source_color = vec3(0.080, 0.170, 0.160);
uniform float strength = 1.0;
// 从现在往前每一步：[朝向角, 右头伸多远, 左头伸多远]，和那时身子的中心（按现在的中心算）。
uniform vec3 past[COUNT];
uniform vec2 middle[COUNT];
// 现在最远够得到多远；扫痕贴在多高。
uniform float reach = 3.4;
uniform float high = 0.34;

varying float r;

// 一排笔毛，每根伸出去多少不一样。
float hair(float x) {
	float i = floor(x);
	float f = smoothstep(0.0, 1.0, x - i);
	return mix(fract(sin(i * 91.7 + 3.1) * 4375.85), fract(sin((i + 1.0) * 91.7 + 3.1) * 4375.85), f);
}

// 网格是两张：UV.x 从现在往以前走，UV.y 从里到外；VERTEX.y 是 0 或 1，分左右两头。
void vertex() {
	float at = UV.x * float(COUNT - 1);
	int i = min(int(at), COUNT - 2);
	vec3 was = mix(past[i], past[i + 1], at - float(i));
	vec2 from = mix(middle[i], middle[i + 1], at - float(i));
	float side = VERTEX.y < 0.5 ? 1.0 : -1.0;
	r = mix(0.35, 1.0, UV.y) * (side > 0.0 ? was.y : was.z) * 0.985;
	vec2 p = from + vec2(cos(was.x), sin(was.x)) * side * r;
	float far = length(p);
	p *= min(far, reach) / max(far, 0.001);
	// 靠着长条的一头在它的腰上，越往后越落到地面。
	VERTEX = vec3(p.x, mix(high, 0.06, smoothstep(0.0, 0.7, UV.x)), p.y);
}

void fragment() {
	float old = UV.x;
	float v = UV.y;
	// 笔毛断在不同的地方；粗毛里夹着细毛。
	float bristle = smoothstep(0.12, 0.88, hair(r * 5.0) * 0.6 + hair(r * 12.0 + 17.0) * 0.4);
	float ends = mix(0.30, 1.0, bristle);
	float dry = 1.0 - smoothstep(ends - 0.22, ends, old);
	// 外面一笔米白，里面一大笔青绿，中间再夹一笔细的米白。
	// 米白那笔里也有几道没沾到墨的空隙，越往后越多。
	float gap = 1.0 - smoothstep(0.55, 0.80, hair(r * 9.0 + 5.0)) * smoothstep(0.05, 0.50, old);
	float outer = smoothstep(0.76, 0.82, v) * (1.0 - smoothstep(0.965, 1.0, v)) * gap;
	float wash = smoothstep(0.10, 0.42, v) * (1.0 - smoothstep(0.76, 0.86, v));
	float thin = smoothstep(0.50, 0.53, v) * (1.0 - smoothstep(0.58, 0.62, v)) * (1.0 - smoothstep(0.35, 0.75, old));
	// 青绿那笔靠外的边上积一道深色。
	float off = (v - 0.755) / 0.022;
	float pool = exp(-off * off);
	float white = max(outer, thin * 0.8);
	ALBEDO = mix(mix(jade, ink, 0.55 * pool), rice, white);
	float fade = 1.0 - smoothstep(0.35, 1.0, old);
	ALPHA = strength * dry * mix(1.0, fade, 0.6) * max(outer * 0.92, max(wash * 0.74, max(thin * 0.75, pool * 0.75)));
}
