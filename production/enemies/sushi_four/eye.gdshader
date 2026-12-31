shader_type spatial;
// 眼睛：一颗圆鼓鼓的黑扣子，下沿透一点棕色。设计者定：平时和战斗时要认真，只留一个亮点，比针尖大一圈，太小显得凶；两大颗高光只给掉料发懵那张脸。
// UV 是眼睛自己的坐标，圆心 0.5，半径 0.4。UV2.x 款式：0 平常 1 狂暴 2 晕（米白底，螺旋另有网格）3 呆。
#include "common.gdshaderinc"
// 看向哪里，-1 到 1。
instance uniform vec2 gaze = vec2(0.0);

float dot_at(vec2 p, vec2 at, vec2 size) {
	float d = length((p - at) / size) - 1.0;
	float w = fwidth(d) + 0.02;
	return 1.0 - smoothstep(-w, w, d);
}

void fragment() {
	vec2 p = (UV - 0.5) / 0.4;
	int style = int(UV2.x * 8.0);
	vec2 q = p - gaze * 0.14;
	float r = length(q);
	vec3 paint = vec3(0.0045, 0.0028, 0.0024);
	vec3 light = vec3(0.0);
	float bowl = smoothstep(0.45, 0.98, r) * smoothstep(0.15, -0.75, q.y);
	bowl *= style == 3 ? 1.0 : 0.42;
	paint = mix(paint, vec3(0.20, 0.062, 0.018), bowl);
	light += vec3(0.30, 0.085, 0.02) * bowl * 0.35;
	if (style == 1) {
		float ring = smoothstep(0.40, 0.56, r) * (1.0 - smoothstep(0.80, 0.98, r));
		paint = mix(paint, vec3(0.95, 0.12, 0.01), ring);
		light += mix(vec3(1.0, 0.10, 0.005), vec3(1.0, 0.30, 0.02), smoothstep(0.4, -0.8, q.y)) * ring * (0.62 + 0.18 * sin(TIME * 9.0));
	}
	float spark = 0.0;
	if (style == 3) {
		spark = max(dot_at(p, vec2(-0.26, 0.34) + gaze * 0.1, vec2(0.34)), dot_at(p, vec2(0.34, -0.30), vec2(0.16)));
	} else if (style != 2) {
		spark = 0.92 * dot_at(p, vec2(-0.26, 0.15) + gaze * 0.1, vec2(0.185, 0.165));
	}
	if (style == 2) {
		paint = vec3(0.93, 0.86, 0.76);
		light = vec3(0.03, 0.022, 0.016);
	}
	ALBEDO = mix(paint, vec3(1.0), spark);
	EMISSION = mix(light, vec3(0.95), spark) + vec3(1.0, 0.9, 0.75) * flash * 0.6;
	// 顶灯的反光也会变成一点点亮斑，认真的脸上把它压哑。
	ROUGHNESS = style == 3 ? 0.07 : 0.30;
	SPECULAR = style == 3 ? 0.5 : 0.28;
}
