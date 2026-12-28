shader_type spatial;
render_mode cull_back;
uniform sampler2D stock : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D left_ink : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D right_ink : source_color,filter_linear_mipmap,repeat_disable;
uniform int tile;

void fragment() {
	vec3 base=texture(stock,UV).rgb;
	vec2 cell=vec2(float(tile%5),float(tile/5));
	// GLTF flips V; Ink.R and Ink.L are mirrored around the calibrated R3 pupils.
	vec2 l=clamp(UV2,vec2(.035),vec2(.965));
	vec2 r=clamp(vec2(-.099130435-UV2.x,UV2.y),vec2(.035),vec2(.965));
	vec4 a=texture(left_ink,(cell+l)*.2);
	vec4 b=texture(right_ink,(cell+r)*.2);
	ALBEDO=mix(mix(base,a.rgb,a.a),b.rgb,b.a);
	ROUGHNESS=.88;
	SPECULAR=.09;
	EMISSION=ALBEDO*.13;
}
