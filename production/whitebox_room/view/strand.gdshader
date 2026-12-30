shader_type spatial;
render_mode cull_disabled;
// 糯米丝：单位长的圆柱沿 Z 摆开。松的时候往下垂，绷紧以后变直、变细、变红，微微颤。
uniform vec3 dough : source_color = vec3(0.66, 0.82, 0.42);
uniform vec3 hot : source_color = vec3(0.86, 0.20, 0.12);
uniform float reach = 1.0;
uniform float thick = 0.1;
uniform float sag = 0.0;
uniform float buzz = 0.0;
uniform float tight = 0.0;

void vertex() {
	float t = VERTEX.z + 0.5;
	float ends = pow(abs(2.0 * t - 1.0), 3.0);
	float bow = 4.0 * t * (1.0 - t);
	VERTEX.xy *= thick * mix(0.5, 1.5, ends);
	VERTEX.x += buzz * bow * sin(t * 9.0);
	VERTEX.y += buzz * bow - sag * bow;
	VERTEX.z = t * reach;
}

void fragment() {
	ALBEDO = mix(dough, hot, tight);
	ROUGHNESS = 0.18;
	EMISSION = hot * tight * 0.35;
}
