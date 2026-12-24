shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool friendly;
uniform bool airborne;
uniform bool mixed_view = false;
uniform float opacity = 1.;
uniform float age;
void fragment(){
    vec2 p=UV;
    float width = airborne ? mix(.36,.93,p.y) : .93;
    float bend = sin(p.y*23.+sin(p.y*42.)*.48+age*float(airborne)*16.)*(airborne?.09:.105);
    float dist=abs(p.x*2.-1.+bend);
    float grain = .5+.5*sin(42.*p.y + sin(13.*p.x)*1.9);
    float film=(1.-smoothstep(width-.18,width,dist+.045*grain));
    float lip=smoothstep(width-.27,width-.076,dist)*film;
    float strip=pow(max(0.,sin(15.*p.x+sin(p.y*17.)*.88)),8.);
    float satin=strip*(.57 + .43*grain)*film;
    float islands=sin(37.*p.y+5.*p.x)*cos(p.x*39.-p.y*11.);
    float splatter=smoothstep(.55,.94,islands)*(1.-smoothstep(.69,1.,dist));
    float ends=smoothstep(.0,airborne?.41:.13,p.y)*(1.-smoothstep(airborne?.96:.88,1.,p.y));
    vec3 cream=friendly?vec3(.88,.96,.81):vec3(.986,.898,.671);
    vec3 tea=friendly?vec3(.59,.70,.59):vec3(.68,.48,.22);
    ALBEDO=mix(cream,tea,lip*.69); ALBEDO=mix(ALBEDO,vec3(1.,.98,.80),satin*.7);
    ALPHA=ends*opacity*(film*(airborne?.78:.65)+.24*satin+.24*lip+.26*splatter)*(.84+.16*grain);
    if(mixed_view && !airborne){
        float ink=lip*smoothstep(.13,.46,grain+.29*strip);
        vec3 edge=friendly?vec3(.18,.52,.44):vec3(.56,.30,.10);
        ALBEDO=mix(ALBEDO,edge,.86*ink);
        ALPHA=clamp(ALPHA*.81+.61*ink*ends*opacity,0.,.88);
    }
}
