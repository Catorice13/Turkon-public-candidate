shader_type spatial;
render_mode cull_back;
varying float height;

void vertex() {
	height = (MODEL_MATRIX*vec4(VERTEX,1.0)).y;
}

void fragment() {
	// Companion to the part above water. Cut the same animated mesh in world space.
	if (height>0.0) discard;
	vec3 wood = pow(max(COLOR.rgb,vec3(0.0)),vec3(2.2));
	ALBEDO = wood*vec3(0.83,0.94,1.0);
	EMISSION = 0.26*wood + vec3(0.005,0.115,0.175)*(1.0-smoothstep(-1.4,0.0,height));
	ROUGHNESS = 0.41;
}
