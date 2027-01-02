shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, skip_vertex_transform, shadows_disabled, ambient_light_disabled, fog_disabled;
// 浪尖上一路碎出来的玻璃花瓣。每片守着自己的方位，跟着浪走，一会儿冒出来、往外翻、又缩回去。圈越大露出来的片数越多。
#include "petal.gdshaderinc"
#include "glass.gdshaderinc"
uniform vec3 dye : source_color = vec3(1.0, 0.64, 0.77);
uniform float radius = 1.0;
uniform float band = 1.5;
uniform float tall = 0.45;
uniform float clock = 0.0;
uniform float gone = 0.0;
uniform float count = 300.0;
varying vec2 leaf;

void vertex() {
	float id = float(INSTANCE_ID);
	float odd = speck(vec2(id, 3.1));
	float other = speck(vec2(id, 8.7));
	float turn = (id + odd * 0.8) / count * TAU;
	// 每隔四十来厘米一片，挤不下的先不出来。
	float want = clamp(TAU * radius / 0.40 / count, 0.0, 1.0);
	float shown = smoothstep(want + 0.02, want - 0.06, fract(id * 0.61803));
	float beat = 0.5 + 0.5 * sin(clock * mix(3.0, 5.5, other) + odd * 31.0);
	float size = mix(0.20, 0.44, odd * odd) * mix(0.55, 1.0, beat) * shown * (1.0 - gone) * smoothstep(0.0, 0.18, clock);
	vec3 out_way = vec3(cos(turn), 0.0, sin(turn));
	float yaw = (other - 0.5) * 1.5;
	vec3 dir = normalize(out_way * cos(yaw) + vec3(-out_way.z, 0.0, out_way.x) * sin(yaw));
	vec3 over = vec3(-dir.z, 0.0, dir.x);
	float lean = mix(1.15, 0.45, beat) + 0.3 * (odd - 0.5);
	float side = COLOR.r * 2.0 - 1.0;
	vec3 p = petal(UV.x, UV.y, side, lean, -0.35 - 0.5 * beat, 1.0, 0.30, 0.25, 0.10);
	vec3 n = petal_normal(UV.x, UV.y, side, lean, -0.35 - 0.5 * beat, 1.0, 0.30, 0.25, 0.10);
	float r = radius + band * 0.5 * mix(0.15, 0.62, other);
	vec3 at = out_way * r + vec3(0.0, tall * mix(0.62, 0.92, odd), 0.0) + (dir * p.x + vec3(0.0, p.y, 0.0) + over * p.z) * size;
	vec3 centre = MODEL_MATRIX[3].xyz;
	VERTEX = (VIEW_MATRIX * vec4(centre + at, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * (dir * n.x + vec3(0.0, n.y, 0.0) + over * n.z));
	leaf = UV;
}

void fragment() {
	float edge = max(smoothstep(0.60, 0.95, abs(leaf.y)), smoothstep(0.86, 1.0, leaf.x));
	vec3 tint = mix(dye * dye, mix(dye, vec3(1.0), 0.35), leaf.x);
	vec4 color = glass(SCREEN_UV, normalize(NORMAL), VIEW, tint, 1.0 - abs(leaf.y), edge);
	ALBEDO = color.rgb;
	ALPHA = min(color.a + 0.05, 1.0);
}
