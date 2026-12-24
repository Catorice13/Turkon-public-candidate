shader_type canvas_item;
render_mode unshaded;

uniform bool slot_sheen = false;
uniform float sweep : hint_range(0.0, 1.0) = 1.0;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float wash(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), f.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0)), f.x), f.y);
}

float rounded_edge(vec2 uv, vec2 ratio, float radius) {
	vec2 q = abs(uv - 0.5) * ratio - 0.5 * ratio + radius;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

void fragment() {
	vec2 uv = UV;
	float fade = smoothstep(0.0, 0.15, sweep) * (1.0 - smoothstep(0.60, 1.0, sweep));
	if (slot_sheen) {
		float distance_to_light = uv.x - mix(-0.25, 1.28, sweep) - (0.5 - uv.y) * 0.28;
		float sheen = exp(-abs(distance_to_light) * 13.0) + 0.22 * exp(-abs(distance_to_light) * 4.0);
		float mask = 1.0 - smoothstep(-0.014, 0.0, rounded_edge(uv, vec2(3.8, 1.0), 0.17));
		COLOR = vec4(1.0, 0.85, 0.49, sheen * fade * 0.67 * mask);
	} else {
		float paper_fibre = wash(uv * vec2(185.0, 71.0));
		float broad_wash = 0.68 * wash(uv * vec2(15.0, 8.0)) + 0.32 * wash(uv * vec2(36.0, 26.0));
		float corner = max(0.0, uv.x + uv.y * 0.67 - 1.02);
		float pool = smoothstep(0.12, 0.44, corner + (broad_wash - 0.5) * 0.29);
		vec3 paper = mix(vec3(0.97, 0.93, 0.82), vec3(0.87, 0.83, 0.70), broad_wash * 0.43);
		paper = mix(paper, vec3(0.44, 0.59, 0.50), pool * 0.34);
		paper += (paper_fibre - 0.5) * 0.029;
		float title_brush = 0.074 + 0.24 * pow(max(0.0, uv.x - 0.7), 1.2);
		float title_wash = exp(-abs(uv.y - title_brush + (broad_wash - 0.5) * 0.064) * 43.0);
		title_wash *= smoothstep(0.59, 0.91, uv.x) * (1.0 - smoothstep(0.89, 0.97, uv.x));
		paper = mix(paper, vec3(0.40, 0.55, 0.47), title_wash * 0.33);
		float x = uv.x - mix(-0.26, 1.19, sweep);
		float curve = x + 0.29 * (uv.y - 0.3) * (uv.y - 0.3) - 0.12 * uv.y;
		float wake = 0.23 * exp(-abs(curve + 0.040) * 23.0) * fade;
		paper = mix(paper, vec3(0.49, 0.64, 0.54), wake);
		float light = (0.72 * exp(-abs(curve) * 110.0) + 0.26 * exp(-abs(curve) * 18.0)) * fade;
		paper = mix(paper, vec3(1.0, 0.995, 0.93), light);
		float edge = rounded_edge(uv, vec2(1.34, 1.0), 0.028);
		float rim = exp(-abs(edge + 0.009) * 405.0) * 0.60;
		paper = mix(paper, vec3(0.46, 0.49, 0.35), rim);
		COLOR = vec4(paper, 1.0 - smoothstep(-0.004, 0.002, edge));
	}
}
