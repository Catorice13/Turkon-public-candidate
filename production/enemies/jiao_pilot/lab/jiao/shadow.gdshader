shader_type spatial;
render_mode unshaded,blend_mix,cull_disabled,depth_draw_never;
void fragment(){
 vec2 p=(UV-vec2(.5))*2.;
 float r=length(vec2(p.x,p.y*1.47));
 float inner=1.-smoothstep(.20,.92,r);
 float contact=1.-smoothstep(.0,.36,r);
 float pooled=(1.-smoothstep(.70,1.03,r))*.075;
 float grain=.97+.03*sin(UV.x*37.)*sin(UV.y*31.);
 ALBEDO=vec3(.12,.16,.14);
 ALPHA=clamp((inner*.18+contact*.12+pooled)*grain,0.,.25);
}
