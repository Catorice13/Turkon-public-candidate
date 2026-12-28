shader_type spatial;
render_mode cull_back;
uniform vec2 hit_from;
uniform float dent;
uniform float twist;
uniform float flash;
uniform float frozen;

void vertex() {
	float crown = smoothstep(0.49, 0.87, VERTEX.y);
	float angle = twist * crown * crown;
	mat2 spin = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	VERTEX.xz = spin * VERTEX.xz;
	NORMAL.xz = spin * NORMAL.xz;
	float depth = dot(VERTEX.xz, hit_from);
	float mark = exp(-32.0 * pow(abs(VERTEX.y - 0.30), 2.0)) * smoothstep(0.31, 0.61, depth);
	VERTEX.xz -= hit_from * dent * (0.106 * mark + 0.034 * smoothstep(0.21, 0.63, -depth));
}

void fragment() {
	ALBEDO = mix(COLOR.rgb,vec3(0.09,0.49,0.86),frozen*0.72);
	EMISSION = vec3(0.54,0.42,0.31)*flash;
	ROUGHNESS = 0.57;
	SPECULAR = 0.26;
}
