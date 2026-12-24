shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float strength = 1.;
void fragment(){
 float tracks=1.-smoothstep(.035,.105,min(abs(UV.x-.19),abs(UV.x-.81)));
 float skip=smoothstep(.17,.43,sin(UV.y*11.+UV.x*11.)*.5+.5);
 ALBEDO=mix(vec3(.36,.42,.35),vec3(.81,.83,.69),smoothstep(.02,.11,min(abs(UV.x-.19),abs(UV.x-.81))));
 ALPHA=tracks*skip*sin(UV.y*3.14159)*strength*.60;
}
