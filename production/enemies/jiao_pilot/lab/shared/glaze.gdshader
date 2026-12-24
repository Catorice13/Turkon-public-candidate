shader_type spatial;
render_mode blend_mix, depth_draw_never;
uniform float band;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	float streak=sin(local.z*39.+local.x*53.)*.012+sin(local.z*77.+local.y*41.)*.009;
	float edge=(local.y+local.x*.40+streak);
	float wash=smoothstep(-.014,.023,edge)*(1.-smoothstep(.12,.27,abs(local.z-band)));
	ALBEDO=mix(vec3(.32,.072,.043),vec3(.66,.16,.07),smoothstep(-.01,.05,edge));
	ROUGHNESS=.34;
	ALPHA=wash*.84;
}
