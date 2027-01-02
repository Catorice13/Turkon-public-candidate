shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, skip_vertex_transform, shadows_disabled, ambient_light_disabled, fog_disabled;
// 并蒂花共用的那一枝：水面上一圈托着它的细光，加两根弯向两边的细玻璃梗。跟着两朵里先开的那朵长出来。
#include "glass.gdshaderinc"
#include "yield.gdshaderinc"
uniform float now = 0.0;
uniform float life = 3.6;
varying vec2 part;
varying flat vec3 under;
varying flat vec2 when;
varying flat float thin;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float yaw = MODEL_MATRIX[0].x;
	float big = MODEL_MATRIX[0].y;
	float seed = MODEL_MATRIX[0].z;
	float age = now - MODEL_MATRIX[1].x;
	float last = life + seed * 1.1;
	bool alive = age > 0.0 && age < last + 0.3 && MODEL_MATRIX[1].x > 0.0;
	thin = yielding(root.xz);
	float size = alive ? big * smoothstep(0.0, 0.26, age) * mix(1.0, 0.45, thin) * (1.0 - smoothstep(last - 0.3, last + 0.3, age)) : 0.0;
	vec3 at;
	if (UV2.y < 0.5) {
		// 贴着水面的一小片。
		at = vec3((UV.x - 0.5) * 3.6, 0.03, UV.y * 1.8);
	} else {
		// 梗：UV.x 从根到头，UV2.x 是往哪一边。
		float u = UV.x;
		vec3 way = vec3(cos(yaw), 0.0, sin(yaw)) * UV2.x;
		float high = mix(0.36, 0.60, fract(seed * 7.0));
		vec3 middle = way * (0.78 * u * u) + vec3(0.0, high * (1.0 - pow(1.0 - u, 1.7)), 0.0);
		vec3 across = normalize(cross(way, normalize(INV_VIEW_MATRIX[2].xyz)) + vec3(0.0, 0.001, 0.0));
		across = normalize(mix(vec3(-way.z, 0.0, way.x), across, 0.5));
		at = middle + across * UV.y * mix(0.085, 0.05, u);
	}
	VERTEX = (VIEW_MATRIX * vec4(root + at * size, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0));
	part = vec2(UV2.y, UV.y);
	when = vec2(age, seed);
	under = INSTANCE_CUSTOM.rgb;
	if (UV2.y < 0.5) {
		part = vec2((UV.x - 0.5) * 2.0, UV.y);
		when.y = -1.0;
	}
}

void fragment() {
	if (when.y < 0.0) {
		// 托底：一团淡影，外面一圈圈很细的光往外走。
		float r = length(part);
		float ring = 0.5 + 0.5 * cos((r * 3.2 - when.x * 0.9) * TAU);
		float line = smoothstep(0.90, 1.0, ring) * (1.0 - smoothstep(0.55, 1.0, r)) * exp(-when.x * 0.7);
		float shade = (1.0 - smoothstep(0.05, 0.62, r)) * 0.42;
		ALBEDO = mix(under * 0.6, vec3(0.93, 0.96, 1.0), clamp(line * 1.6 / (line + shade + 0.05), 0.0, 1.0));
		ALPHA = clamp(shade + line * 0.55, 0.0, 1.0) * (1.0 - thin * 0.85);
	} else {
		vec4 color = glass(SCREEN_UV, normalize(NORMAL + vec3(part.y * 0.8, 0.0, 0.0)), VIEW, mix(under, vec3(0.82, 0.90, 0.92), 0.72), 0.3, smoothstep(0.45, 0.9, abs(part.y)) * 0.7);
		ALBEDO = color.rgb;
		ALPHA = color.a * (1.0 - thin * 0.85);
	}
}
