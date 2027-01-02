shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, skip_vertex_transform, shadows_disabled, ambient_light_disabled, fog_disabled;
// 抛出去的玻璃碎瓣。每一片自带的东西和 toss.gdshader 一样，只是一边飞一边飘着翻，落到水面或地上滑一小段再化掉。
// tone 0 是粉，1 是蓝。
#include "petal.gdshaderinc"
#include "glass.gdshaderinc"
uniform vec3 pale : source_color = vec3(1.0, 0.64, 0.77);
uniform vec3 dark : source_color = vec3(0.57, 0.78, 1.0);
uniform float now = 0.0;
uniform float cut = 0.0;
uniform float gravity = 4.0;
uniform float spin = 5.0;
varying vec2 leaf;
varying flat vec3 dye;
varying float melt;

vec3 turned(vec3 p, vec3 axis, float angle) {
	return p * cos(angle) + cross(axis, p) * sin(angle) + axis * dot(axis, p) * (1.0 - cos(angle));
}

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 speed = INSTANCE_CUSTOM.xyz;
	float big = MODEL_MATRIX[0].x;
	float turned_by = MODEL_MATRIX[0].y;
	float born = MODEL_MATRIX[1].x;
	float age = now - born;
	float life = COLOR.a;
	float ground = COLOR.g;
	bool alive = age >= 0.0 && age < life && born >= cut;
	float hit = (speed.y + sqrt(max(speed.y * speed.y + 2.0 * gravity * max(from.y - ground, 0.0), 0.0))) / gravity;
	float flying = min(age, hit);
	float after = max(age - hit, 0.0);
	// 越飞越慢，像在水里。
	float glide = (1.0 - exp(-flying * 1.1)) / 1.1 + (1.0 - exp(-after * 4.0)) * 0.08;
	vec3 at = from + vec3(speed.x, 0.0, speed.z) * glide;
	at.y = age < hit ? from.y + speed.y * age - 0.5 * gravity * age * age : ground + 0.02;
	at += vec3(sin(age * 3.1 + turned_by * 2.0), 0.0, cos(age * 2.7 + turned_by)) * 0.05 * min(flying, 1.0);
	melt = smoothstep(life * 0.62, life, age);
	float size = alive ? big * smoothstep(0.0, 0.08, age) * (1.0 - 0.4 * melt) : 0.0;
	vec3 axis = normalize(vec3(0.7 * cos(turned_by), 0.45, 0.7 * sin(turned_by)));
	float angle = turned_by * 1.7 + spin * glide;
	// 两面的材质一样，朝向从变换里的颜色通道分。
	float side = UV2.x > 0.5 ? 1.0 : -1.0;
	vec3 p = petal(UV.x, UV.y, side, 0.15, 0.55, 1.0, 0.34, 0.30, 0.12) - vec3(0.5, 0.15, 0.0);
	vec3 n = petal_normal(UV.x, UV.y, side, 0.15, 0.55, 1.0, 0.34, 0.30, 0.12);
	VERTEX = (VIEW_MATRIX * vec4(at + turned(p, axis, angle) * size, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * turned(n, axis, angle));
	leaf = UV;
	dye = mix(pale, dark, COLOR.r);
}

void fragment() {
	float edge = max(smoothstep(0.55, 0.95, abs(leaf.y)), smoothstep(0.82, 1.0, leaf.x));
	vec4 color = glass(SCREEN_UV, normalize(NORMAL), VIEW, mix(dye * dye, mix(dye, vec3(1.0), 0.35), leaf.x), 1.0 - abs(leaf.y), edge);
	ALBEDO = color.rgb;
	ALPHA = color.a * (1.0 - melt * melt);
}
