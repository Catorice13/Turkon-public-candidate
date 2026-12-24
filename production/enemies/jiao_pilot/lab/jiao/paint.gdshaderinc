uniform float flash = 0.0;
uniform float finish = 0.0;
uniform bool dark = false;
varying vec3 local;
void vertex(){local=VERTEX;}
float hash(vec3 p){p=fract(p*.1031);p+=dot(p,p.yzx+33.33);return fract((p.x+p.y)*p.z);}
float wash(vec3 p){vec3 i=floor(p),a=fract(p);a=a*a*(3.-2.*a);vec3 x=vec3(1,0,0),y=x.zxy,z=x.yzx;return mix(mix(mix(hash(i),hash(i+x),a.x),mix(hash(i+y),hash(i+x+y),a.x),a.y),mix(mix(hash(i+z),hash(i+x+z),a.x),mix(hash(i+y+z),hash(i+x+y+z),a.x),a.y),a.z);}
#ifdef FRIED_STICK
uniform float charred = 0.;
uniform float heated = 0.;
#endif
void fragment(){
 vec3 n=normalize(NORMAL);if(!FRONT_FACING)n=-n;
 vec3 light=normalize(mat3(VIEW_MATRIX)*vec3(-.42,1.,.48));
 vec3 col=mix(12.92*COLOR.rgb,1.055*pow(max(COLOR.rgb,vec3(.00001)),vec3(1./2.4))-.055,step(vec3(.0031308),COLOR.rgb));
 float pigment=(wash(local*24.)-.5)*.056+(wash(local*65.)-.5)*.035;
 if(finish<-.5) pigment=(wash(local*15.)-.5)*.03;
 float diffuse=dot(n,light);
 float fill=.717+.15*smoothstep(-.54,.2,diffuse)+.13*smoothstep(.03,.73,diffuse)+.06*smoothstep(.52,.87,diffuse);
 float edge=1.-smoothstep(.025,.28,dot(n,VIEW));
 vec3 paint=col*(fill+pigment)*mix(vec3(1.04,.93,.84),vec3(1.),smoothstep(-.48,.47,diffuse));
 if(finish>1.5&&finish<2.5){paint=mix(paint,vec3(.50,.70,.7),.60*pow(1.-max(0.,dot(n,VIEW)),2.));}
 if(finish>.5&&finish<2.5){float s=dot(n,normalize(light+VIEW));paint+=vec3(.12,.12,.10)*smoothstep(.968,.99,s);}
 if(finish>2.5){paint=col*(.94+pigment);}
 #ifdef FRIED_STICK
 if(finish<2.){
    float mottled = wash(local*6.5) * .73 + wash(local*17.) * .27;
    float scorch = smoothstep(.06,1.02, charred * .90 + .74*(mottled-.50));
    float seam = smoothstep(.47,.68,paint.b);
    scorch *= (1.-.62*seam)*smoothstep(.0,.24,charred);
    float grain = dot(paint,vec3(.30,.55,.15));
    vec3 ash = vec3(.58,.565,.55)*grain + vec3(.095,.075,.065) + pigment;
    paint = mix(paint,ash,scorch*.90);
    paint += vec3(.20,.12,.045)*heated*smoothstep(.42,.77,mottled);
 }
 #endif
 paint*=1.-edge*.23;
 #ifdef DOUGH_FILM
 ALPHA=dark?1.:mix(COLOR.a,1.,smoothstep(.12,.80,1.-max(0.,dot(n,VIEW))));
 #endif
 ALBEDO=dark?vec3(.06):mix(paint,vec3(1.,.91,.70),flash*.55);
}

