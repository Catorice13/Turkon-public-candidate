shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float drying;
uniform float seed_phase;
void fragment(){
	vec2 p=(UV-.5)*2.;
	float a=atan(p.y,p.x);
	float rim=.73+.09*sin(3.*a+seed_phase)+.06*sin(7.*a-seed_phase)+.024*sin(19.*a);
	float r=length(p);
	float spread=mix(.73,1.,smoothstep(0.,.12,drying));
	float coverage=1.-smoothstep(rim*spread-.045,rim*spread+.085,r);
	float pooling=smoothstep(.16,.67,r);
	ALBEDO=mix(vec3(.62,.28,.17),vec3(.32,.115,.093),pooling);
	ALPHA=coverage*(.43+.18*pooling)*(1.-smoothstep(.26,1.,drying));
}
