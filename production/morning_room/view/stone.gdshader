shader_type spatial;
render_mode cull_back;
// 湿石板和栈道板。凹处积水，像镜子一样照出天上的城和旁边的人。
// 顶点色的透明度是铺法：1 石板，0.5 沿 x 走的木栈道，0.25 沿 z 走的木栈道，0.75 / 0.65 是石桥的横铺条石。
#include "wet.gdshaderinc"
uniform vec3 stone : source_color = vec3(0.44, 0.485, 0.50);
uniform vec3 moss : source_color = vec3(0.29, 0.35, 0.24);
uniform vec3 plank : source_color = vec3(0.40, 0.335, 0.27);
// 越大积水越多。
uniform float soak = 0.47;
// 石埠尽头那一汪特别的积水：x、z、半径、起涟漪的强弱。
uniform vec4 basin = vec4(0.0);
varying vec3 here;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }

// 宽窄不一的条石。返回：到石缝的距离、石头编号。
vec3 slabs(vec2 p, vec2 size) {
	float row = floor(p.y / size.y);
	float x = p.x / size.x + hash(vec2(row, 3.7)) * 7.0;
	float c = floor(x);
	float left = c + (hash(vec2(c, row)) - 0.5) * 0.5;
	if (x < left) { c -= 1.0; }
	else if (x > c + 1.0 + (hash(vec2(c + 1.0, row)) - 0.5) * 0.5) { c += 1.0; }
	left = c + (hash(vec2(c, row)) - 0.5) * 0.5;
	float right = c + 1.0 + (hash(vec2(c + 1.0, row)) - 0.5) * 0.5;
	float fy = fract(p.y / size.y);
	float edge = min(min(x - left, right - x) * size.x, min(fy, 1.0 - fy) * size.y);
	return vec3(edge, c, row);
}

void vertex() { here = VERTEX; }

void fragment() {
	vec2 p = here.xz;
	vec2 q = p + shift;
	float broad = mist(p * 0.045);
	float mid = mist(p * 0.19 + 0.37);
	float fine = mist(p * 1.15);
	vec3 cell;
	float wood = 0.0;
	if (COLOR.a > 0.9) { cell = slabs(p + (mid - 0.5) * 0.05, vec2(1.75, 0.98)); }
	else if (COLOR.a > 0.7) { cell = slabs(p.yx, vec2(4.2, 0.62)); }
	else if (COLOR.a > 0.6) { cell = slabs(p, vec2(4.2, 0.62)); }
	else if (COLOR.a > 0.4) { cell = slabs(p.yx, vec2(9.0, 0.30)); wood = 1.0; }
	else { cell = slabs(p, vec2(9.0, 0.30)); wood = 1.0; }
	float w = fwidth(cell.x) + 0.001;
	float seam = 1.0 - smoothstep(0.012, 0.030 + w, cell.x);
	float worn = 1.0 - smoothstep(0.02, 0.15, cell.x);
	float dice = hash(cell.yz);

	// 积水：大片洼地，石缝处先积。边缘清楚，外面一圈是湿痕。
	float low = broad * 0.70 + mid * 0.30 + (dice - 0.5) * 0.045 + seam * 0.03 - (fine - 0.5) * 0.03;
	float line = 1.0 - soak + wood * 0.09;
	float pool = smoothstep(line, line + 0.022, low);
	float damp = smoothstep(line - 0.16, line + 0.01, low);
	float called = 0.0;
	vec2 out_way = p - basin.xy;
	float far = length(out_way);
	if (basin.z > 0.0) {
		float shore = far + (mid - 0.5) * 0.7 + (fine - 0.5) * 0.12;
		called = 1.0 - smoothstep(basin.z - 0.04, basin.z, shore);
		pool = max(pool * smoothstep(basin.z, basin.z + 0.5, shore), called);
		damp = max(damp, 1.0 - smoothstep(basin.z, basin.z + 0.7, shore));
	}

	vec3 rock = stone * (0.80 + 0.36 * dice) * (0.80 + 0.40 * fine) * mix(0.86, 1.12, mid);
	rock = mix(rock, rock * vec3(1.10, 1.02, 0.90), hash(cell.zy + 9.0));
	rock *= 1.0 + worn * 0.16;
	float green = smoothstep(0.50, 0.72, mist(p * 0.11 + 0.71)) * smoothstep(0.35, 0.75, fine * 0.6 + worn * 0.6);
	rock = mix(rock, moss, green * 0.55);
	if (wood > 0.5) {
		vec2 along = COLOR.a > 0.4 ? p.yx : p;
		float grain = mist(along * vec2(0.10, 1.9) + dice * 7.0);
		rock = plank * (0.72 + 0.46 * dice) * (0.72 + 0.55 * grain);
	}
	vec3 body = mix(rock, rock * 0.22, seam * 0.88);
	body = mix(body, body * vec3(0.42, 0.48, 0.53), damp);
	body = mix(body, body * vec3(0.34, 0.42, 0.45), pool);
	ALBEDO = body * COLOR.rgb;

	// 涟漪。被踩的那一汪从中心一圈圈往外荡。
	vec2 push = slope(q * 2.6, TIME * 1.6, 0.35) * 0.036 * (1.0 - 0.6 * still);
	if (called > 0.0) {
		float ring = sin(far * 9.0 - TIME * 4.2) * exp(-far * 0.55) * basin.w;
		push += normalize(out_way + 0.0001) * ring * 0.09 * called;
	}
	vec2 rough = vec2(mist(p * 1.7) - 0.5, mist(p * 1.7 + 0.43) - 0.5);
	vec2 tilt = mix(rough * mix(0.55, 0.22, damp), push * 1.4, pool);
	// 只在露出水面的石边做约一厘米的磨圆起伏。水面的法线和反射采样不变。
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	float relief = smoothstep(0.008, 0.075, cell.x) * (0.008 + dice * 0.009);
	vec2 grad = vec2(dFdx(relief), dFdy(relief));
	float det = dx.x * dy.y - dx.y * dy.x;
	tilt -= vec2(dy.y * grad.x - dx.y * grad.y, dx.x * grad.y - dy.x * grad.x)
		* (1.0 - pool) * (1.0 - wood) * 1.4 / (sign(det) * max(abs(det), 0.000001) + 0.00000001);
	float dip = dot(NORMAL, VIEW);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt.x, 0.0, tilt.y, 0.0)).xyz * 0.6);
	ROUGHNESS = mix(mix(0.74, 0.36, damp), 0.05, pool);
	SPECULAR = mix(0.42, 0.55, damp);

	// 倾斜方向换到画面上：右和上。
	vec3 seen = (VIEW_MATRIX * vec4(push.x, 0.0, push.y, 0.0)).xyz;
	// 越是贴着水面看，照得越亮；战斗时俯角大，水色沉下来，浅色的敌人才分得出来。
	float graze = mix(0.90, 0.50, smoothstep(0.22, 0.53, dip));
	vec3 shine = reflected(SCREEN_UV, seen.xy * 0.16) * pool * graze;
	vec3 smear = reflected(SCREEN_UV, (VIEW_MATRIX * vec4(rough.x, 0.0, rough.y, 0.0)).xy * 0.030) * damp * (1.0 - pool) * (1.0 - seam) * 0.20;
	EMISSION = (shine + smear) * level;
}
