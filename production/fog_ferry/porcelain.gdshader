shader_type spatial;
#include "../morning_room/view/wet.gdshaderinc"
varying vec3 p;
void vertex(){
	p=VERTEX;
}
void fragment(){
	vec3 tint=pow(COLOR.rgb,vec3(2.2));
	float pool=exp(-abs(abs(p.x)-2.26)*3.-abs(p.z-1.)*.43);
	vec3 image=reflected(SCREEN_UV,vec2(0.))*.4;
	for(int i=1;i<=3;i++){
		vec2 dr=vec2(.0006,.0031)*float(i);
		image+=.1*(reflected(SCREEN_UV,dr)+reflected(SCREEN_UV,-dr));
	}
	float r=.29-.11*smoothstep(0.,3.5,p.z);
	ALBEDO=tint*mix(.55,.86,smoothstep(.02,1.35,abs(p.z)))*(1.-r);
	ROUGHNESS=.39;
	EMISSION=min(image,vec3(2.3))*r+vec3(.74,.88,1.)*.24*pool;
}
