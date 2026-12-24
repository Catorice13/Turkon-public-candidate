shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D paper;
uniform int motif;
uniform float amount;
uniform bool shadow;

void fragment(){
    vec2 p=UV-.5;
    float wash=texture(paper,UV).r-.5;
    vec3 ink=vec3(.16,.106,.067);
    vec3 red=vec3(.75,.178,.086);
    vec3 amber=vec3(.97,.684,.242);
    vec3 c=amber;
    float m=0.;
    if(shadow){
        m=.49*(1.-smoothstep(.036,.485,length(p)));
        c=ink;
    }else if(motif==4){
        float d=length(p);
        float hole=max(abs(p.x),abs(p.y));
        m=step(d,.45)*step(.126,hole);
        c=hole<.164 || d>.407 ? ink : mix(amber,vec3(1.,.91,.55),.5+.5*sin(TIME*11.+p.x*6.));
        if(abs(d-.334)<.014) c=red;
    }else if(motif==2){
        float d=max(abs(p.x)*1.5,abs(p.y));
        m=step(d,.44);
        c=d>.41 ? ink : vec3(.99,.919,.742);
        if(abs(p.x)<.236 && abs(p.y)<.34) c=vec3(.536,.699,.644);
        if(length(p-vec2(.03,-.08))<.133) c=red;
    }else if(motif==3){
        float a=abs(p.y+.11*sin(7.*p.x+TIME*5.));
        m=step(a,.104)*step(abs(p.x),.475);
        c=a>.077?amber:red;
    }else{
        float x=p.x+.043*sin(p.y*5.);
        float stem=1.-smoothstep(.009,.017,abs(x));
        float ear=0.;
        for(int i=0;i<5;i++){
            float y=p.y+.325-.087*float(i);
            float s=mod(float(i),2.)*2.-1.;
            vec2 shape=vec2((x*s-.049)+y*.54,y);
            ear=max(ear,1.-smoothstep(.88,1.,length(shape/vec2(.046,.113))));
        }
        m=max(stem,ear)*(1.-smoothstep(.412,.485,abs(p.y)));
        c=mix(vec3(.534,.269,.082),motif==0?red:amber,ear);
    }
    ALBEDO=c+wash*.13;
    ALPHA=m*amount;
}
