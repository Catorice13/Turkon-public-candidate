shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
#include "../morning_room/view/wet.gdshaderinc"

// xy: point on the paving, z: elapsed seconds, w: displacement.
uniform vec4 steps[8];
uniform float radius = 5.8;
varying vec2 local;

void vertex() {
	local = VERTEX.xz;
}

void fragment() {
	vec2 offset = vec2(0.0);
	float crest = 0.0;
	for (int k = 0; k < 8; k++) {
		vec4 step_at = steps[k];
		if (step_at.w == 0.0) { continue; }
		vec2 d = local - step_at.xy;
		float dist = length(d);
		float front = dist - (0.09 + 1.22 * step_at.z) * step_at.w;
		float strength = (1.0 - smoothstep(0.04, 0.96, step_at.z)) * step_at.w;
		float band = smoothstep(-0.33, -0.07, front) * (1.0 - smoothstep(0.0, 0.088, front));
		float weight = band * strength * smoothstep(0.02, 0.12, dist);
		offset += d / (dist + 0.0001) * weight * sin(front * 38.0);
		crest += weight * (0.5 + 0.5 * cos(front * 38.0));
	}
	float coverage = clamp(length(offset) + crest, 0.0, 1.0);
	vec2 seen = (VIEW_MATRIX * vec4(offset.x, 0.0, offset.y, 0.0)).xy;
	float graze = mix(0.90, 0.50, smoothstep(0.22, 0.53, dot(NORMAL, VIEW)));
	ALBEDO = reflected(SCREEN_UV, seen * 0.014) * graze + vec3(0.24, 0.32, 0.33) * crest;
	ALPHA = coverage * (1.0 - smoothstep(radius - 0.48, radius - 0.15, length(local))) * level;
}
