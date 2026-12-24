shader_type spatial;
render_mode unshaded;

// R09's Cycles graph remains in the master. Use its linear vertex paint
// with a single soft directional wash for the gameplay preview.
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float wash = 0.77 + 0.25 * smoothstep(-0.65, 0.8, dot(n, normalize(vec3(-0.42, 0.88, 0.24))));
	vec3 paint = max(COLOR.rgb * wash, vec3(0.0));
	ALBEDO = OUTPUT_IS_SRGB ? pow(paint, vec3(1.0 / 2.2)) : paint;
}
