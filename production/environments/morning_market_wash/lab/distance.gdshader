shader_type spatial;
render_mode unshaded,cull_disabled,depth_prepass_alpha;
#include "ink.gdshaderinc"
uniform int layer=0;
uniform sampler2D cliff_ink : source_color,filter_linear_mipmap;
varying vec3 pos;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec3 n=normalize(NORMAL);
	if(!FRONT_FACING)n=-n;
	float wash=.88+.135*dot(n,normalize(vec3(-.67,.88,.08)));
	vec3 raw=to_paper(COLOR.rgb);
	vec3 tone=pool(raw,.59,.22);
	float t=pos.x*.75+pos.z*.67;
	vec2 coords=vec2(t,pos.y);
	float broken=pigment(coords*1.34)-.5+.5*(pigment(coords*5.)-.5);
	float depth=-pos.y+broken*.72;
	float fog=.27+.46*smoothstep(.25,4.7,depth)+.12*smoothstep(19.,25.,abs(pos.x));
	float alpha=1.-smoothstep(2.9,5.48,depth);
	if(layer==1){
		fog=.20+.47*smoothstep(0.,2.3,depth);
		float ground=(1.-smoothstep(.03,.18,abs(pos.y)))*step(.38,n.z);
		float shade=smoothstep(.05,.52,pigment(pos.xz*1.22)*.6+pigment(pos.xz*3.15)*.44);
		tone=mix(tone,vec3(.44,.523,.52)+vec3(.276,.177,.125)*shade,ground*.81);
		float leaves=step(.042,raw.g-raw.r)*step(.74,pos.y)*step(.27,raw.r);
		float mottled=pigment(coords*6.)*.72+pigment(coords*17.)*.28;
		tone+=leaves*(smoothstep(.18,.82,mottled)-.38)*vec3(.232,.207,.114);
		tone=mix(tone,texture(cliff_ink,vec2(t*.107,.28-pos.y*.28)).rgb,.42*smoothstep(.03,.58,-pos.y));
		fog+=.16*(1.-smoothstep(.0,.74,pos.y))*smoothstep(13.,14.,-pos.z);
		alpha=1.-smoothstep(1.15,3.8,depth);
	}else if(layer==2){
		vec3 mineral=texture(cliff_ink,vec2(t*.061+broken*.005,clamp(.225-pos.y*.208,.03,.94))).rgb;
		tone=mix(tone,mineral,smoothstep(.18,.66,-pos.y)*.66);
		fog=.085+.61*smoothstep(.29,3.46,depth);
		alpha=1.-smoothstep(1.44,4.01,depth);
	}
	ALBEDO=mix(tone*(wash+broken*.143),vec3(.817,.854,.819),fog);
	ALPHA=alpha;
}
