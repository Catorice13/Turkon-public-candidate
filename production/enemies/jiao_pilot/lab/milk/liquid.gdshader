shader_type spatial;
render_mode unshaded, cull_disabled;
uniform bool friendly;
uniform float clock_s;
uniform bool film;
uniform bool mixed_view = false;
void fragment(){
 vec3 n=normalize(NORMAL);
 if(!FRONT_FACING)n=-n;
 float facing=max(0.,dot(n,VIEW));
 float bend=sin(UV.x*15.0+UV.y*19.0)*.15;
 float fibre=.52*sin(UV.x*9.+UV.y*29.+bend-clock_s*28.)+.48*sin(UV.x*16.-UV.y*44.-clock_s*49.);
 float feather=1.-smoothstep(.05,.65,facing);
 vec3 body=friendly?vec3(1.,.98,.87):vec3(.98,.95,.86);
 vec3 border=friendly?vec3(.42,.66,.62):vec3(.48,.59,.69);
 vec3 color=mix(body,border,feather*(film?.45:.57)+max(fibre,0.)*.07);
 if(mixed_view){
    float lip = 1.-smoothstep(.24,.88,facing);
    float stripe = smoothstep(.58,.98,sin(UV.x*6.8-clock_s*12.+bend));
    vec3 glaze = friendly ? vec3(.15,.57,.51) : vec3(.63,.41,.24);
    float tint = friendly ? .13+.69*lip+.17*stripe : .68*(1.-smoothstep(.08,.47,facing));
    if(!friendly) color=mix(body,color,.4);
    if(film) tint = friendly ? .38 : .08;
    color=mix(color,glaze,tint);
 }
 float glint=pow(max(0.,dot(n,normalize(mat3(VIEW_MATRIX)*vec3(-.34,.8,.43)+VIEW))),20.);
 ALBEDO=color+glint*.18+(film?.025:.0);
}
