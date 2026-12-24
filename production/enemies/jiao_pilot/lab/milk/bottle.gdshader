shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec2 tilt;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
 vec3 n=normalize(NORMAL)*(FRONT_FACING?1.:-1.);
 float wall=abs(dot(n,VIEW));
 float level=.967+dot(p.xz,tilt);
 float milk=1.-smoothstep(-.009,.009,p.y-level);
 vec3 glass=mix(vec3(.48,.66,.67),vec3(.73,.84,.80),wall);
 vec3 cream=mix(vec3(.60,.74,.71),vec3(.99,.954,.824),smoothstep(.01,.75,wall));
 cream=mix(cream,vec3(.47,.68,.66), (1.-smoothstep(.117,.26,p.y))*.48);
 float line=1.-smoothstep(.002,.012,abs(p.y-level+.004));
 float glaze=pow(max(0.,dot(n,normalize(VIEW+mat3(VIEW_MATRIX)*vec3(-.55,.5,.35)))),18.);
 ALBEDO=mix(glass,cream,milk)+vec3(.21,.19,.14)*(line*.58+glaze*.5);
}
