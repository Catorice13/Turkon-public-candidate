shader_type canvas_item;
render_mode unshaded;
#include "ink.gdshaderinc"
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength:hint_range(0.,1.)=1.;
uniform float desaturate:hint_range(0.,.3)=.055;
void fragment(){
	vec2 p=SCREEN_UV;
	vec2 d=SCREEN_PIXEL_SIZE;
	float fiber=granule(floor(FRAGCOORD.xy))-.5;
	float wet=pigment(FRAGCOORD.xy*.135);
	vec3 src=texture(scene,p).rgb;
	vec3 a=texture(scene,p+d*vec2(1.32,.43)).rgb;
	vec3 b=texture(scene,p-d*vec2(1.32,.43)).rgb;
	vec3 c=texture(scene,p+d*vec2(-.43,1.32)).rgb;
	vec3 e=texture(scene,p-d*vec2(-.43,1.32)).rgb;
	vec3 stain=(a+b+c+e)*.25;
	float border=smoothstep(.035,.25,abs(luma(a-b))+abs(luma(c-e)));
	float preserve=smoothstep(.11,.32,luma(src));
	vec3 wash=mix(src,stain,(.047+border*(.13+wet*.18))*preserve);
	wash=mix(wash,vec3(luma(wash)),desaturate);
	float seam=max(0.,luma(stain)-luma(src));
	wash-=seam*vec3(.14,.105,.085)*smoothstep(.35,.82,wet);
	float light=smoothstep(.28,.87,luma(wash));
	wash+=mix(vec3(-.01,.009,.016),vec3(.017,.008,-.01),light);
	float falloff=length((p-.5)*vec2(1.17,1.));
	wash+=fiber*.016+(.5-wet)*.006;
	wash*=1.-.068*smoothstep(.28,.68,falloff);
	COLOR=vec4(mix(src,wash,strength),1.);
}
