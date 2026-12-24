shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "ink.gdshaderinc"
uniform int family=0;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec3 raw=to_paper(COLOR.rgb);
	vec3 tone=pool(raw,.68,.31);
	float wood=smoothstep(.048,.15,raw.r-raw.b);
	float cloth=smoothstep(.048,.16,raw.g-raw.r);
	tone=mix(tone,pool(raw,.62,.32)*vec3(1.048,1.02,1.025),wood);
	tone=mix(tone,pool(raw,.64,.26)*vec3(1.02,1.04,1.06),cloth);
	// Small glints on mandarins, fried dough and lanterns stay warm under the canopy.
	float amber=smoothstep(.39,.55,raw.r-raw.b)*smoothstep(.61,.86,raw.r);
	tone=mix(tone,pool(raw,.78,.24)*vec3(1.069,1.05,1.),amber);
	vec2 q=p.xz+p.y*vec2(.63,.86);
	float dry=pigment(q*8.4);
	float flow=pigment(q*2.1);
	float key=smoothstep(.08,.58,dot(normalize(mat3(VIEW_MATRIX)*vec3(-.65,.78,-.32)),NORMAL));
	float edge=(1.-smoothstep(.03,.31,abs(dot(NORMAL,VIEW))))*smoothstep(.22,.77,dry);
	if(family==1){
		tone=mix(tone,vec3(.572,.64,.638),.27);
		tone+=vec3(.039,.028,.008)*smoothstep(.5,.84,luma(raw));
		float shore=smoothstep(0.,.7,abs(p.z))*(1.-smoothstep(-12.9,-11.9,p.x));
		tone-=vec3(.105,.063,.04)*smoothstep(.73,1.56,abs(p.z)+.44*(flow-.5))*shore;
		tone+=vec3(.10,.089,.06)*(pigment(q*.91)-.45);
	}else if(family==2){
		tone=mix(tone,vec3(.245,.332,.322),.51);
	}else if(family==3){
		tone=mix(tone,vec3(.38,.47,.474),.20);
	}
	tone+=.10*(flow-.51)+.064*(dry-.5)+.044*(pigment(q*35.)-.5);
	tone*=1.-edge*.138;
	tone=mix(tone,vec3(.275,.367,.394),.138*(1.-key));
	ALBEDO=tone*.75;
	EMISSION=tone*(vec3(.26,.288,.301)+wood*.036+amber*vec3(.074,.037,.0))+vec3(.01,.018,.014);
	ROUGHNESS=1.;
}
