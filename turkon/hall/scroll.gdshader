shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D face_a : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D face_b : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 dir;
uniform vec2 hover;
uniform float turn;
uniform float tips;
uniform float guide;
uniform float pulse;

float edge_mark(vec2 q, vec2 v){
    vec2 d=q-v*.462;
    float y=abs(dot(d,v.yx));
    float x=dot(d,v);
    float pen=abs(x+.64*y-.009);
    float width=.003+.002*cos(y*75.);
    return (1.-smoothstep(width,width+.002,pen))*(1.-smoothstep(.02,.044,y));
}

vec3 paint(sampler2D landscape, vec2 q){
    vec3 fibre=texture(grain,q).rgb-.5;
    vec3 ink=texture(landscape,q).rgb;
    float border=min(min(q.x,1.-q.x)*.75,min(q.y,1.-q.y));
    if(border<.028){
        ink=mix(vec3(.024,.068,.053),vec3(.87,.565,.18),
            1.-smoothstep(.001,.0025,min(abs(border-.006),abs(border-.023))));
        ink+=.008*cos(q.x*805.);
    }
    return ink+.029*fibre.g;
}

void fragment(){
    vec2 q=UV-.5;
    vec3 g=texture(grain,UV).rgb-.5;
    float lift=sin(turn*3.14159265);
    float bend=dot(q,dir.yx);
    float d=dot(q,dir)+.5-turn-lift*(.12*bend-.13*bend*bend);
    float w=(.082+.077*bend)*lift;
    vec2 bent=UV+dir*.021*lift*exp(-abs(d)*29.);
    vec3 c;
    if(d<0.){
        c=paint(face_b,bent)*(1.-.57*lift*exp(32.*d));
    }else if(w>.0001 && d<w){
        float a=d/w;
        vec3 back=paint(face_a,UV-dir*(2.*d+.024*lift));
        c=mix(back,vec3(.956,.825,.565),.69)*(.45+.62*sin(a*2.75))+.062*g.g;
    }else{
        c=paint(face_a,bent)*(1.-.48*lift*exp((w-d)*49.));
    }
    vec2 edge=.5-abs(q);
    float rim=min(edge.x*.75,edge.y);
    vec3 gold=vec3(1.,.807,.352);
    float hint=edge_mark(q,vec2(1.,0.))+edge_mark(q,vec2(-1.,0.))+edge_mark(q,vec2(0.,1.))+edge_mark(q,vec2(0.,-1.));
    float hot=step(.35,dot(hover,q));
    c=mix(c,mix(vec3(.55,.093,.023),gold,hot),hint*tips);
    c+=gold*exp(-abs(d)*354.)*.36*lift;
    c+=pulse*gold*.28*exp(-rim*16.);

    // A glint passes along the binding and catches the lifted corner.
    float time=fract(TIME/4.8);
    float sweep=exp(-pow(abs(UV.y+.24*UV.x-time*2.12+.17)*5.,2.));
    float flutter=smoothstep(.52,.66,time)*(1.-smoothstep(.67,.94,time));
    float line=exp(-abs(rim-.016)*180.)+.19*exp(-rim*43.);
    c+=guide*gold*line*(.23+1.9*sweep);
    float r=(.121+.061*flutter)*guide;
    float corner=(1.-UV.x)*.8+1.-UV.y;
    float seam=corner-r+.012*sin(16.*UV.x)*guide;
    if(guide>.001 && seam<.038){
        c*=1.-.61*exp(-abs(seam)*85.);
        if(seam<0.){
            float roll=clamp(-seam/max(.001,r),0.,1.);
            c=mix(vec3(.244,.117,.047),vec3(1.,.93,.653),smoothstep(.06,.29,roll));
            c=mix(c,vec3(.037,.082,.072),smoothstep(.515,.56,roll));
            c+=gold*exp(-abs(roll-.49)*44.)+.042*g.b;
        }
    }
    ALBEDO=max(c,vec3(0.));
}
