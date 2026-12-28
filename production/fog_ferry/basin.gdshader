shader_type spatial;
// A sheltered strip of water below the concourse. Reflect the local light well.
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
varying vec2 p;
void vertex() { p=VERTEX.xz; }
void fragment() {
	vec2 drift=vec2(.043,-.031)*TIME;
	float a=texture(cloud,p*vec2(.31,.9)+drift).r;
	float b=texture(cloud,p*vec2(.83,1.33)-drift+a*.21).r;
	float shade=smoothstep(.1,.92,abs(p.y));
	float hull=length((p+vec2(.22,0.))*vec2(.292,.99));
	float crest=sin(26.*hull-2.4*TIME+4.*b)*exp(-abs(hull-1.)*3.);
	ALBEDO=mix(vec3(.012,.069,.084),vec3(.093,.288,.306),a*.8+b*.23)*(1.-.48*shade)*smoothstep(.55,1.19,hull);
	NORMAL_MAP=vec3(.5+.14*(a-.5),.5+.22*(b-.5)+.043*crest,1.);
	SPECULAR=.79;
	ROUGHNESS=.09+.14*a;
	METALLIC=.48;
	EMISSION=vec3(.7,.89,1.)*(.08*max(0.,crest)+.42*smoothstep(.83,.98,b+.1*crest));
}
