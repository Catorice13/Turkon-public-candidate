shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
// 安可独奏的地面：聚光照出来的一摊暖光，和跟着护盾薄片走的一整圈光。两条亮边就是会打中人的内外沿，缺口那段整个空着。
// 每一拍整圈一起亮。只铺在走得到的地方，不爬上台桌。
uniform vec3 tint : source_color = vec3(1.0, 0.62, 0.10);
uniform float radius = 4.0;
uniform float band = 0.5;
uniform float half_size = 5.0;
// 刚打拍子是 1，慢慢落到 0；整个亮起来几成。
uniform float beat = 0.0;
uniform float strength = 1.0;
uniform float clock = 0.0;
// 缺口：第一个正中的方向（弧度），一共几个，每个一半多宽。
uniform float gap_turn = 0.0;
uniform float gaps = 2.0;
uniform float gap_half = 0.5;
// 场地：正中、半长半宽、圆角，全是世界坐标。
uniform vec2 field_at = vec2(0.0);
uniform vec2 field_half = vec2(100.0);
uniform float field_corner = 2.0;

varying vec2 at;
varying vec2 world;

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float r = length(at);
	float soft = max(fwidth(r), 0.008);
	float turn = atan(at.y, at.x) - gap_turn;
	float each = TAU / gaps;
	float off_gap = (abs(mod(turn + each * 0.5, each) - each * 0.5) - gap_half) * r;
	float open = smoothstep(0.0, 0.06, off_gap);
	float off = abs(r - radius);
	float half_band = band * 0.5;
	float body = (1.0 - smoothstep(half_band - soft, half_band + soft, off)) * open;
	float rim = body * max(smoothstep(half_band - 0.085, half_band - 0.045, off), 1.0 - smoothstep(0.05, 0.10, off_gap));
	// 圈里一条条往外射的光，跟着转。
	float ray = 0.5 + 0.5 * sin(turn * 24.0);
	float wash = open * smoothstep(radius, radius * 0.35, r) * step(r, radius) * (0.35 + 0.65 * ray * ray);
	float bloom = open * exp(-off * off / 0.35);
	float pool = pow(max(1.0 - r / 3.4, 0.0), 1.4);
	vec2 q = abs(world - field_at) - field_half + field_corner;
	float inside = -(length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - field_corner);
	float clip = smoothstep(0.0, 0.04, inside) * strength;
	vec3 light = tint * (body * (0.40 + 0.55 * beat) + rim * (1.25 + 0.9 * beat) + bloom * (0.13 + 0.42 * beat) + wash * 0.20 * beat) + vec3(1.0, 0.80, 0.50) * pool * 0.20;
	ALBEDO = light * clip;
	ALPHA = clamp(body * 0.32 + rim * 0.4, 0.0, 1.0) * clip;
	PREMUL_ALPHA_FACTOR = 1.0;
}
