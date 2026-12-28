shader_type spatial;
render_mode unshaded, depth_prepass_alpha;

uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float amount = 0.0;
uniform float presence = 1.0;
uniform vec3 pigment : source_color = vec3(0.035,0.17,0.20);
varying vec3 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	float wick = max(0.0,1.0-p.y);
	VERTEX.x += 0.012*sin(18.0*p.y+TIME*5.4)*wick;
}

void fragment() {
	vec2 q = vec2(dot(p.xz,vec2(0.743,-0.669)),p.y);
	float ink = texture(cloud,q*vec2(1.35,0.36)+vec2(0.05,-TIME*0.083)).r;
	float grain = texture(cloud,q*vec2(3.8,1.9)).r;
	float tide = amount*2.85-p.y-0.42*ink-0.21*grain;
	float edge = 1.0-clamp(dot(NORMAL,VIEW),0.0,1.0);
	float wash = 0.15+0.75*ink+0.10*grain;
	vec3 jade = vec3(0.075,0.36,0.34);
	vec3 tint = mix(pigment,jade,0.53*edge*edge+0.48*wash*wash*wash);
	tint += vec3(0.33,0.57,0.48)*(1.0-smoothstep(0.0,0.16,tide));
	ALBEDO = tint;
	ALPHA = smoothstep(0.0,0.085,tide)*presence*mix(0.67,0.93,wash);
}
