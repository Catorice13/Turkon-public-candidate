shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled, ambient_light_disabled, fog_disabled;
// 花化掉时升起来的光点，和花用同一份实例数据，每朵带七粒。
#include "yield.gdshaderinc"
uniform float now = 0.0;
uniform float life = 3.6;
varying vec2 disc;
varying flat vec3 dye;
varying flat float bright;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float yaw = MODEL_MATRIX[0].x;
	float big = MODEL_MATRIX[0].y;
	float seed = MODEL_MATRIX[0].z;
	float which = UV2.x;
	float odd = fract(sin(which * 91.7 + seed * 57.3) * 43758.5);
	float last = life + seed * 1.1;
	float age = now - MODEL_MATRIX[1].x - (last - 0.95) - odd * 0.45;
	float t = clamp(age / 1.15, 0.0, 1.0);
	bool alive = age > 0.0 && t < 1.0 && MODEL_MATRIX[1].x > 0.0;
	float turn = which * 2.4 + seed * 9.0;
	vec3 heart = root + vec3(cos(yaw), 0.9, sin(yaw)) * big * 0.75;
	vec3 at = heart + vec3(cos(turn), 0.0, sin(turn)) * big * (0.35 + 0.9 * t) + vec3(sin(age * 3.0 + turn) * 0.05, t * (0.35 + 0.35 * odd), 0.0);
	float size = alive ? (0.020 + 0.018 * odd) * (1.0 - t * 0.6) : 0.0;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(UV * size, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	disc = UV;
	dye = INSTANCE_CUSTOM.rgb;
	bright = sin(PI * sqrt(t)) * (1.0 - yielding(root.xz) * 0.8);
}

void fragment() {
	float r = length(disc);
	float core = exp(-r * r * 9.0) * 1.3 + exp(-r * r * 2.6) * 0.35;
	ALBEDO = mix(dye, vec3(1.0), exp(-r * r * 9.0) * 0.8) * core * bright * (1.0 - smoothstep(0.8, 1.0, r));
}
