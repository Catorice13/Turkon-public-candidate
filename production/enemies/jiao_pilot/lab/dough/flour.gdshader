shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float progress = 0.0;
uniform float strength = 1.0;
uniform float phase = 0.0;
uniform bool falling = true;
uniform bool puff = false;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float rr = length(p);
	float a = atan(p.y, p.x + 0.00001) + phase;
	float lobes = 0.53 * sin(a * 5.0 + 0.7 * sin(a * 3.0)) + 0.30 * sin(a * 11.0) + 0.17 * sin(a * 19.0);
	float paper = sin(p.x * 61.0 + p.y * 17.0) * sin(p.y * 51.0 - p.x * 11.0);
	float alpha;
	vec3 color;
	if (puff) {
		float cloud = max(1.0 - smoothstep(0.04, 0.83, length(p + vec2(0.23, 0.03))),
			0.72 * (1.0 - smoothstep(0.01, 0.61, length(p - vec2(0.36, 0.23)))));
		float contour = rr + 0.12 * lobes + 0.053 * paper;
		alpha = cloud * (1.0 - smoothstep(0.57, 1.0, contour)) * (0.81 + 0.19 * paper);
		color = mix(vec3(0.80, 0.81, 0.74), vec3(1.0, 0.99, 0.93), cloud);
	} else if (falling) {
		float gather = 1.0 - smoothstep(0.17, 0.69 - progress * 0.24, rr + lobes * 0.026);
		float fleck = 1.0 - smoothstep(0.014, 0.038, abs(rr - 0.44 + progress * 0.22 + lobes * 0.043));
		alpha = 0.28 * gather + 0.33 * fleck * smoothstep(-0.45, 0.64, lobes + paper * 0.2);
		color = mix(vec3(0.33, 0.43, 0.38), vec3(0.99, 0.98, 0.88), fleck);
	} else {
		float front = mix(0.21, 1.0, progress);
		float depth = front - rr - front * 0.069 * (1.0 + lobes);
		float stroke = sin(a * 29.0 + rr * 9.0 + 1.3 * lobes) * 0.53 + lobes * 0.47;
		float dry = smoothstep(-0.55, 0.31, stroke + paper * 0.22);
		float edge = 1.0 - smoothstep(0.022, 0.12 + fwidth(depth), abs(depth - 0.06 - 0.044 * lobes));
		float brush = smoothstep(-0.018, 0.125, depth) * (1.0 - smoothstep(0.10, 0.40 + 0.10 * stroke, depth));
		float wash = smoothstep(0.02, 0.15, depth) * (1.0 - smoothstep(0.15, 0.90, rr + 0.10 * lobes));
		float grains = smoothstep(0.28, 0.82, paper - 0.18 * sin(a * 31.0)) * (0.34 * brush + 0.22 * wash);
		float under = (1.0 - smoothstep(0.025, 0.10, abs(depth - 0.09))) * dry;
		alpha = (edge * 0.43 + brush * 0.62) * mix(0.19, 1.0, dry) + 0.27 * wash + grains + under * 0.22;
		alpha *= 1.0 - smoothstep(0.975, 1.0, rr);
		color = mix(vec3(0.49, 0.61, 0.55), vec3(1.0, 0.985, 0.91), clamp(edge + brush * 0.73 + wash * 0.47 + grains, 0.0, 1.0));
	}
	ALBEDO = color;
	ALPHA = clamp(alpha, 0.0, 1.0) * strength;
}
