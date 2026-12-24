shader_type spatial;
render_mode depth_prepass_alpha;

uniform vec4 tint : source_color;
uniform vec3 nose;
uniform vec3 axis;
uniform float opaque_m;
uniform float fade_m;
uniform float body_alpha = 1.0;
varying float from_nose_m;

void vertex() {
	from_nose_m = dot(nose - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, axis);
}

void fragment() {
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.88;
	float distance_into_fade = max(0.0, from_nose_m - opaque_m) / max(fade_m, 0.001);
	ALPHA = body_alpha * (1.0 - 0.66 * smoothstep(0.0, 0.36, distance_into_fade) - 0.34 * smoothstep(0.0, 1.0, distance_into_fade));
}
