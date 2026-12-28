shader_type spatial;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
varying vec3 point;
varying vec3 direction;

void vertex() {
	point=VERTEX;
	direction=NORMAL;
}

void fragment() {
	vec2 p=abs(direction.x)>.65 ? point.zy : point.xy;
	vec3 base=pow(COLOR.rgb,vec3(2.2));
	float grain=texture(cloud,p*vec2(2.4,8.6)).r-.5;
	if(COLOR.a>.9) {
		float bed=texture(cloud,p*vec2(.17,1.21)+grain*.016).r-.5;
		float pore=texture(cloud,p*13.).r-.5;
		ALBEDO=base*(1.+.28*grain+.18*bed+.34*pore)*mix(.51,1.,smoothstep(-.46,.78,p.y+bed*.31));
		NORMAL=normalize(NORMAL+vec3(.035*grain,.045*pore,0.));
		ROUGHNESS=.91;
		SPECULAR=.17;
	} else {
		ALBEDO=base*(1.+.095*grain);
		METALLIC=.47;
		ROUGHNESS=.36+.12*grain;
		if(COLOR.a<.3) { EMISSION=base*2.5; }
	}
}
