// 石英台面：暖白的底，里面细细的灰色和暖褐色颗粒，加一点很淡的云纹；抛光，但不抢寿司的亮。实体和虚化两层共用。
// 花纹按世界坐标算，台面、立面、圆边连着走。颗粒小到不足一个像素时平均掉，不会闪。
uniform vec3 pale : source_color = vec3(0.86, 0.80, 0.755);
uniform vec3 grey : source_color = vec3(0.46, 0.43, 0.42);
uniform vec3 warm : source_color = vec3(0.70, 0.50, 0.40);
varying vec3 world;
varying vec3 facing;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float noise31(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x), mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x), mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
// 一层颗粒：size 是颗粒间距，many 是多少格里有一粒。
float grains(vec3 at, float size, float many, float px) {
	vec3 p = at / size;
	vec3 cell = floor(p);
	float h = hash31(cell + 17.0);
	vec3 off = vec3(hash31(cell + 3.1), hash31(cell + 5.7), hash31(cell + 9.3)) * 0.4 + 0.3;
	float far = length(p - cell - off);
	float wide = px / size;
	float one = step(1.0 - many, h) * (1.0 - smoothstep(0.24 - wide * 0.5, 0.40 + wide * 0.5, far));
	return mix(one, many * 0.13, smoothstep(0.5, 1.3, wide));
}
vec3 quartz(vec3 at, out float rough) {
	float px = max(length(fwidth(at)) * 0.7, 0.0002);
	float cloud = noise31(at * 2.1) * 0.6 + noise31(at * 5.3 + 4.0) * 0.4;
	vec3 tint = pale * mix(0.93, 1.04, cloud);
	tint = mix(tint, grey, 0.75 * grains(at, 0.030, 0.42, px));
	tint = mix(tint, warm, 0.70 * grains(at + 4.7, 0.042, 0.30, px));
	tint = mix(tint, vec3(0.98, 0.96, 0.93), 0.55 * grains(at + 9.1, 0.036, 0.35, px));
	rough = 0.13 + 0.05 * cloud;
	return tint;
}
