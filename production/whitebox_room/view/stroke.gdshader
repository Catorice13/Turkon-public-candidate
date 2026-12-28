shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "brush.gdshaderinc"

// Each instance is one adjacent pair of samples, not one entire attack.
uniform vec4 spans[144]; // 24 pairs * 6 vectors, see trail_view.gd
uniform vec3 pivot;

vec3 around(vec3 a, vec3 b, float turn, float u) {
	vec2 start = a.xz - pivot.xz;
	vec2 finish = b.xz - pivot.xz;
	float r = length(start);
	float end_r = length(finish);
	if (min(r, end_r) < 0.05) {
		return mix(a, b, u);
	}
	float c = cos(turn * u);
	float s = sin(turn * u);
	vec2 p = pivot.xz + mat2(vec2(c, -s), vec2(s, c)) * (start / r) * mix(r, end_r, u);
	return vec3(p.x, mix(a.y, b.y, u), p.y);
}

// 竖着抡：绕身体中心在空间里转过去。
vec3 over(vec3 a, vec3 b, vec3 center, float u) {
	float r = length(a - center);
	float end_r = length(b - center);
	if (min(r, end_r) < 0.05) {
		return mix(a, b, u);
	}
	vec3 start = (a - center) / r;
	vec3 finish = (b - center) / end_r;
	float along = dot(start, finish);
	if (along < -0.95 || along > 0.9999) {
		return mix(a, b, u);
	}
	float turn = acos(along);
	vec3 way = (start * sin((1.0 - u) * turn) + finish * sin(u * turn)) / sin(turn);
	return center + way * mix(r, end_r, u);
}

float splash(float x) {
	return 0.56 + 0.26 * sin(x * 2.9) + 0.18 * sin(x * 5.3 + 1.0);
}

void vertex() {
	int base = INSTANCE_ID * 6;
	float u = VERTEX.x;
	int row = int(VERTEX.y);
	vec4 root_a = spans[base];
	vec4 root_b = spans[base + 1];
	vec4 tip_a = spans[base + 2];
	vec4 tip_b = spans[base + 3];
	vec4 tint = spans[base + 4];
	vec4 state = spans[base + 5];
	float old = clamp(mix(state.x, state.y, u), 0.0, 1.0);
	float x = mix(root_b.w, tip_b.w, u);
	float crest = state.z;
	// See _pack(): an upright swing keeps its center in the unused w slots.
	bool upright = state.w != 0.0;
	vec3 center = vec3(root_a.w, state.w, tip_a.w);
	vec3 tip = upright ? over(tip_a.xyz, tip_b.xyz, center, u) : around(tip_a.xyz, tip_b.xyz, tip_a.w, u);
	UV2 = vec2(tint.a, old);
	UV = vec2(x, 1.0);
	COLOR = vec4(tint.rgb, 1.0);
	VERTEX = tip;
	if (row <= 2) {
		float edge = row == 0 ? 0.0 : (row == 1 ? 0.84 : 1.0);
		vec3 root = upright ? over(root_a.xyz, root_b.xyz, center, u) : around(root_a.xyz, root_b.xyz, root_a.w, u);
		VERTEX = mix(root, tip, edge);
		UV.y = edge;
		COLOR.a = 0.9 * pow(1.0 - old, 1.4) * (row == 0 ? 0.0 : (row == 1 ? 0.32 : 1.0));
	} else if (crest > 0.0) {
		// The raised and hanging edges have separate colours at the same tip.
		vec2 outward = tip.xz - pivot.xz;
		outward /= max(length(outward), 0.00001);
		if (row >= 5) { COLOR.rgb *= 0.7; }
		if (row == 4) {
			VERTEX.xz += outward * 0.55 * crest;
			VERTEX.y += crest * splash(x);
			UV.y = 0.12;
		} else if (row == 6) {
			VERTEX.xz -= outward * 0.10;
			VERTEX.y -= 0.42 * crest * splash(x + 1.7);
			UV.y = 0.10;
		}
	}
}
