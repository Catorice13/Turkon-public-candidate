shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, skip_vertex_transform, fog_disabled;
// 水面下的影子：整只模型压平到水面上，随水晃，越近越清楚。先只写一遍远近，再上颜色，前后才不会透着叠在一起。
// 只照正交镜头算，游戏里都是正交镜头。
uniform bool only_depth = false;
uniform vec3 centre = vec3(0.0);
uniform vec3 water : source_color = vec3(0.24, 0.40, 0.42);
uniform vec3 shine : source_color = vec3(0.84, 0.92, 0.90);
uniform float clear_by = 0.5;
uniform float strength = 1.0;
uniform float radius = 1.5;
uniform float beat = 0.0;
// 画面上竖着压扁几成，看着才像躺在水里。
uniform float squeeze = 0.84;

varying vec2 spot;
varying float lit;

void vertex() {
	vec4 mid = VIEW_MATRIX * vec4(centre, 1.0);
	vec4 here = VIEW_MATRIX * (MODEL_MATRIX * vec4(VERTEX, 1.0));
	vec2 off = (here.xy - mid.xy) * vec2(1.0, squeeze);
	float calm = 1.0 - clear_by;
	off.x += (0.030 + 0.085 * calm) * sin(off.y * 7.0 + beat * 5.0) + 0.022 * sin(off.y * 17.0 - beat * 7.0);
	off.y += (0.012 + 0.030 * calm) * sin(off.x * 6.0 - beat * 4.0);
	// 顺着视线落到水面上。
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float deep = mid.z - dot(up.xy, off) / up.z;
	spot = (INV_VIEW_MATRIX * vec4(mid.xy + off, deep, 1.0)).xz - centre.xz;
	vec3 way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 eye = normalize(INV_VIEW_MATRIX[2].xyz);
	lit = 0.5 + 0.5 * dot(way, normalize(eye + vec3(0.0, 0.7, 0.0)));
	NORMAL = vec3(0.0, 0.0, 1.0);
	VERTEX = vec3(mid.xy + off, deep + 0.05 + 0.02 * (here.z - mid.z));
}

void fragment() {
	float r = length(spot);
	float fade = 1.0 - smoothstep(radius * 0.74, radius * 1.02, r + 0.05 * sin(atan(spot.y, spot.x) * 5.0 + beat * 2.0));
	vec3 color = COLOR.rgb * mix(0.34, 1.06, lit * lit);
	color = mix(color, color * vec3(0.72, 0.95, 0.98), 0.8);
	color = mix(water * mix(0.6, 1.1, lit), color, clear_by);
	// 水面上飘过的几道亮线压在影子上面。
	float glint = smoothstep(0.955, 1.0, sin(spot.y * 8.0 + spot.x * 2.0 + 1.3 * sin(spot.x * 3.1 + beat * 1.6) + beat * 2.2));
	ALBEDO = mix(color, shine, glint * 0.34);
	ALPHA = only_depth ? 0.0 : strength * fade * mix(0.80, 0.97, clear_by);
	if (only_depth && fade < 0.02) {
		discard;
	}
}
