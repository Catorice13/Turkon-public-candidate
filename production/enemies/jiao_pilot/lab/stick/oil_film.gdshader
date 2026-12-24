shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float front;
uniform float fade;
uniform float phase;
uniform bool friendly;
float line(float d,float b){return 1.-smoothstep(b*.24,b+fwidth(d)*.65,abs(d));}
void fragment(){
    vec2 p=(UV-.5)*2.;
    float r=length(p);
    float a=atan(p.y,p.x)+phase;
    float folds=.47*sin(a*7.+.75*sin(a*3.))+.33*sin(a*13.-.9)+.2*sin(23.*a);
    float tooth=.35*sin(a*32.+p.x*24.)+.65*sin(a*16.+p.y*13.);
    float d=front-r-front*(.027*(1.+folds)+.006*tooth);
    float broken=smoothstep(-.42,.18,folds+tooth*.45+.36-fade*1.6);
    float dry=sin(17.*a+6.*sin(3.*a)+r*18.);
    float ink=line(d-.021,.015+.006*tooth);
    float gloss=line(d-.058-.013*folds,.018+.009*tooth);
    float film=smoothstep(.015,.07,d)*(1.-smoothstep(.12,.38,d));
    float slit=line(d-.14-.052*folds,.009)*smoothstep(.05,.62,dry);
    float shine=line(d-.205-.066*tooth,.017)*smoothstep(.05,.53,folds);
    float pearl=smoothstep(.59,.95,sin(3.*a+r*7.+.3*tooth)) * film;
    gloss=clamp(gloss+.43*pearl+.71*shine,0.,1.);
    float pool=smoothstep(0.,.12,d)*(.20+.23*exp(-r*r*7.))*(1.-fade);
    vec3 edge=friendly?vec3(.98,.52,.085):vec3(.24,.215,.17);
    vec3 glint=friendly?vec3(1.,1.,.82):vec3(1.,.906,.62);
    vec3 body=friendly?vec3(1.,.65,.13):vec3(.68,.595,.425);
    vec3 c=mix(body*.72,body,film);
    c=mix(c,edge,max(ink,slit));
    c=mix(c,glint,gloss);
    c+=.14*max(folds,0.)*film;
    ALBEDO=c;
    ALPHA=clamp(pool+(.48*film+.76*ink+.94*gloss+.50*slit)*mix(.12,1.,broken),0.,1.)*(1.-fade)*smoothstep(-.015,.008,d);
}
