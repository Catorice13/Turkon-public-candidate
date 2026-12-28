shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "../../morning_room/view/wet.gdshaderinc"
uniform float age = 0.0;
varying vec2 sheet;
varying float crest;

void vertex() {
	float a = UV.x*6.2831853;
	float h = UV.y;
	vec2 dir = vec2(cos(a),sin(a));
	float n = textureLod(cloud,0.55*dir,0.0).r;
	float tongue = 0.27+0.28*sin(9.0*a+1.2)+n+0.13*cos(17.0*a);
	float rise = clamp(age*2.9,0.0,1.0)*(1.0-smoothstep(0.30,0.98,age));
	float r = 0.27+age*1.23+h*h*age*1.03+h*0.38*n;
	VERTEX = vec3(r*dir.x,0.036+h*rise*(0.83+tongue),r*dir.y);
	crest = tongue;
	sheet = vec2(a,h);
}

void fragment() {
	vec2 q = vec2(cos(sheet.x),sin(sheet.x));
	float grain = mist(1.95*q+sheet.y*0.29+age*0.64);
	float spray = smoothstep(0.14,0.45,grain+crest*0.24-sheet.y*0.24);
	float lip = smoothstep(0.86,1.0,sheet.y);
	vec3 shine = min(reflected(SCREEN_UV,q*0.035*grain),vec3(1.1));
	vec3 water = mix(vec3(0.014,0.16,0.19),vec3(0.13,0.48,0.52),grain)+shine*0.24;
	ALBEDO = mix(water,vec3(0.79,1.0,0.96),lip+0.2*grain);
	ALPHA = spray*(0.69+0.28*lip)*smoothstep(0.0,0.12,age)*(1.0-smoothstep(0.52,1.0,age));
}
