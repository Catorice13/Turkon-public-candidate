shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, skip_vertex_transform, shadows_disabled, ambient_light_disabled, fog_disabled;
// 水上的并蒂花：一枝两朵，各朝一边。长出来、开着、化掉都从开的那一刻算起。
// 每朵自带：位置在实例变换的位置上，朝哪、多大、什么时候开的、每朵不同的一个数写在变换的前两列里，颜色是它自己的。
// 花下面带一小段弯着的玻璃梗，接在水面同一点上，所以两朵看得出是同一枝。
#include "petal.gdshaderinc"
#include "glass.gdshaderinc"
#include "yield.gdshaderinc"
uniform float now = 0.0;
uniform float life = 3.6;
varying vec2 leaf;
varying flat vec3 dye;
varying flat float thin;
varying float melt;
varying vec2 spot;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float yaw = MODEL_MATRIX[0].x;
	float big = MODEL_MATRIX[0].y;
	float seed = MODEL_MATRIX[0].z;
	float age = now - MODEL_MATRIX[1].x;
	float last = life + seed * 1.1;
	// 先冒出水面，再一下绽开，稍微过头一点再收回来。
	float up = smoothstep(0.0, 0.30, age);
	float t = clamp((age - 0.10) / 0.55, 0.0, 1.0);
	float open = 1.0 - pow(1.0 - t, 3.0) * cos(t * 5.0);
	float gone = smoothstep(last - 0.85, last, age);
	thin = yielding(root.xz);
	bool alive = age > 0.0 && age < last && MODEL_MATRIX[1].x > 0.0;
	float size = alive ? big * up * mix(1.0, 0.45, thin) * (1.0 - 0.25 * gone) : 0.0;

	float sway = sin(now * 1.7 + seed * 40.0) * 0.07;
	vec3 out_way = vec3(cos(yaw), 0.0, sin(yaw));
	vec3 side_way = vec3(-out_way.z, 0.0, out_way.x);
	// 花心在梗的头上，往自己那一边歪着。
	vec3 heart = out_way * 0.78 + vec3(0.0, mix(0.36, 0.60, fract(seed * 7.0)), 0.0);
	float tip = mix(0.42, 0.26, fract(seed * 7.0)) + sway;
	vec3 axis = normalize(vec3(0.0, 1.0, 0.0) + out_way * tan(tip));
	vec3 flat_out = normalize(out_way - axis * dot(out_way, axis));
	vec3 flat_side = cross(flat_out, axis);

	float ring = UV2.y;
	float turn = UV2.x + seed * 6.0;
	vec3 dir = flat_out * cos(turn) + flat_side * sin(turn);
	vec3 over = cross(dir, axis);
	float lean = mix(1.42, ring < 0.5 ? 0.30 : 0.86, open);
	float curl = mix(0.35, ring < 0.5 ? 0.55 : 0.50, open);
	float far = ring < 0.5 ? 1.0 : 0.72;
	float side = COLOR.r * 2.0 - 1.0;
	vec3 p = petal(UV.x, UV.y, side, lean, curl, far, 0.34, 0.30, 0.10);
	vec3 n = petal_normal(UV.x, UV.y, side, lean, curl, far, 0.34, 0.30, 0.10);
	vec3 at = heart + dir * p.x + axis * p.y + over * p.z;
	vec3 face = dir * n.x + axis * n.y + over * n.z;
	VERTEX = (VIEW_MATRIX * vec4(root + at * size, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * face);
	leaf = UV;
	dye = INSTANCE_CUSTOM.rgb;
	melt = gone;
	spot = (root + at * size).xz * 9.0 + root.y;
}

void fragment() {
	float grain = speck(floor(spot * 3.0)) * 0.55 + speck(floor(spot * 7.0 + 3.0)) * 0.45;
	if (grain < melt * 1.05) {
		discard;
	}
	float edge = max(smoothstep(0.62, 0.95, abs(leaf.y)), smoothstep(0.86, 1.0, leaf.x));
	float vein = smoothstep(0.84, 0.97, abs(sin(leaf.y * 6.5)) ) * (1.0 - leaf.x) * 0.14;
	float body = (1.0 - abs(leaf.y)) * (1.0 - leaf.x * 0.6);
	// 根部颜色深，往尖上淡成近白。
	vec3 tint = mix(dye * dye, mix(dye, vec3(1.0), 0.06), smoothstep(0.0, 0.9, leaf.x));
	vec4 color = glass(SCREEN_UV, normalize(NORMAL), VIEW, tint, body, clamp(edge + vein, 0.0, 1.0));
	// 快化掉的边上亮一下。
	color.rgb += mix(dye, vec3(1.0), 0.6) * smoothstep(melt * 1.05 + 0.16, melt * 1.05, grain) * step(0.001, melt) * 1.1;
	ALBEDO = color.rgb;
	ALPHA = mix(min(color.a + 0.12, 1.0), 0.16, thin);
}
