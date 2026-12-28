shader_type fog;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform vec2 focus;
uniform vec2 ahead;
uniform float harbor = 1.;
void fog() {
	vec3 p = WORLD_POSITION;
	float d = dot(p.xz-focus,ahead);
	float f = texture(cloud,p.xz*.052 + p.y*.041 + TIME*vec2(.004,.002)).r;
	float n = smoothstep(.24,.78,f);
	float vapor = exp(-max(0.,p.y+.43-.48*n)*2.1)*(.003+.043*n);
	float veil = smoothstep(2.,12.,d+.68*n)*(.064+.26*n);
	float lamp = smoothstep(.5,4.,-19.-p.x)*.22*(1.-smoothstep(.8,4.2,abs(p.z)));
	float sky = smoothstep(-.69,-.33,p.y)*(1.-smoothstep(5.,7.82,p.y));
	DENSITY = sky*(vapor + veil + lamp)*mix(.14,1.,harbor);
	ALBEDO = vec3(.83,.937,1.);
}
