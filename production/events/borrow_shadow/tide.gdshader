shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform vec2 bodies[4];
uniform int count = 1;
uniform vec2 extent;
varying vec2 p;

void vertex() {
	p = VERTEX.xz;
}

void fragment() {
	float t = TIME*0.052;
	vec2 uv = p*vec2(0.088,0.21);
	float a = texture(cloud,uv+vec2(t,0.0)).r;
	float b = texture(cloud,uv.yx*0.73-vec2(t,0.2*t)).r;
	float vein = abs(a+b-1.04);
	float line = 1.0-smoothstep(0.006,0.064,vein);
	vec3 deep = mix(vec3(0.013,0.054,0.066),vec3(0.051,0.27,0.27),a);
	vec3 shallows = mix(vec3(0.11,0.33,0.37),vec3(0.35,0.64,0.59),b);
	float r = length(p-bodies[0]);
	for (int i=1; i<count; i++) {
		r = min(r,length(p-bodies[i]));
	}
	float rings = exp(-r*1.7)*sin(22.0*r-6.1*TIME);
	float bank = max(abs(p.x)-extent.x,abs(p.y)-extent.y);
	vec3 ink = mix(shallows,deep,smoothstep(-0.02,0.20,bank));
	ink += 0.16*line*a + vec3(0.42,0.69,0.63)*rings*0.47;
	ink += vec3(0.23,0.37,0.32)*exp(-abs(bank-0.16+0.24*(a-b))*13.0);
	ALBEDO = ink*(0.96-0.37*exp(-r*r*8.0));
}
