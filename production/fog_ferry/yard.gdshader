shader_type spatial;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform vec2 opening=vec2(0.);
varying vec2 p;
void vertex(){ p=VERTEX.xz-opening; }
void fragment(){
	if(dot(p,p)<.79*.79){discard;}
	float stone=texture(cloud,p*.63).r;
	float damp=texture(cloud,p*.21+stone*.06).r;
	float skirt=length(p)-1.12;
	float wet=1.-smoothstep(.03,1.12,skirt+stone*.31);
	float contact=1.-smoothstep(.0,.44,skirt);
	contact+=1.-smoothstep(.05,.68,length((p-vec2(1.7,.46))*vec2(.76,1.)));
	contact+=1.-smoothstep(.15,.78,length((p-vec2(-3.91,1.22))*vec2(.51,1.)));
	vec3 base=pow(COLOR.rgb,vec3(2.2));
	float stain=.72+.52*stone+.14*damp;
	base=mix(base,vec3(.065,.113,.108),.47*wet+.32*smoothstep(.4,.7,damp));
	ALBEDO=base*stain*(1.-.62*clamp(contact,0.,1.));
	ROUGHNESS=.76-.38*wet-.2*damp;
	SPECULAR=.34;
}
