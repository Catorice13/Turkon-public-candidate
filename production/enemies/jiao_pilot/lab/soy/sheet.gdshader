shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 p;
uniform float age;
uniform bool friendly;
void vertex(){
    p=VERTEX;
    float r=clamp(abs((p.x+.205)*4.1),0.,1.);
    VERTEX.y+=sin(p.z*13.-age*21.+p.x*7.)*(.014+.045*r);
}
void fragment(){
    vec3 n=normalize(NORMAL);
    if(!FRONT_FACING)n=-n;
    float lit=clamp(.43+abs(dot(n,normalize(vec3(.32,.8,.42))))*.68,0.,1.);
    float fold=sin(48.*p.x+6.*sin(p.z*13.))*.5+.5;
    vec3 base=friendly?vec3(.72,.82,.65):vec3(.75,.405,.124);
    vec3 paper=friendly?vec3(.97,1.,.86):vec3(1.,.875,.505);
    float facing = abs(dot(n,VIEW));
    float crease = pow(fold,2.4)*.23;
    float rim = 1.-smoothstep(.06,.33,facing);
    vec3 skin = mix(base,paper,lit*.59+crease);
    skin = mix(skin,base*.78,rim*.67);
    vec3 reflected = friendly?vec3(1.,1.,.92):vec3(1.,.966,.735);
    ALBEDO = mix(skin,reflected,pow(max(0.,lit),8.)*.21);
}
