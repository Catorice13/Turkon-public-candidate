shader_type spatial;
render_mode cull_disabled;
uniform sampler2D crust : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 contact_local;
uniform vec3 impulse_local;
uniform float compression = 0.0;
uniform float flash = 0.0;
uniform float warmth = 0.0;
uniform float flour_hint = 0.0;
uniform bool rectangular_seal = false;
uniform vec3 hint_center;
uniform vec2 hint_side;
varying vec3 surface_world;
varying float footprint;
void vertex(){
    surface_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    vec3 delta=VERTEX-contact_local;
    footprint=1.0-smoothstep(0.025,0.34,length(delta*vec3(1.0,1.4,1.0)));
    VERTEX+=impulse_local*compression*footprint;
}
void fragment(){
    vec3 pigment=texture(crust,UV).rgb;
    float stain=clamp(compression*4.0,0.,0.60)*footprint;
    ALBEDO=mix(pigment,pigment*vec3(.38,.32,.27),stain);
    if(flour_hint>0.0){
        vec3 d=surface_world-hint_center;
        float along=dot(d.xz,hint_side);
        float height=d.y-.022+.65*along*along+.004*sin(85.*along);
        float brush=(1.-smoothstep(.012,.032,abs(height)))*
                    (1.-smoothstep(.10,.195,abs(along)))*
                    (1.-smoothstep(.18,.27,length(d.xz)));
        brush*=.79+.21*sin(along*138.+height*93.);
        if(rectangular_seal){
            float vertical=d.y-.010+.04*along;
            vec2 edge=abs(vec2(along,vertical))-vec2(.125,.020);
            float box=1.-smoothstep(-.003,.005,max(edge.x,edge.y));
            float dry=.84+.16*sin(145.*along+38.*vertical);
            brush=box*dry*(1.-smoothstep(.14,.25,length(d.xz)));
        }
        ALBEDO=mix(ALBEDO,vec3(1.,.90,.66),brush*flour_hint*.88);
    }
    ALBEDO=mix(ALBEDO,vec3(1.,.94,.82),flash*(.26+.74*footprint));
    EMISSION=vec3(.78,.59,.33)*warmth*(.10+.90*footprint);
    ROUGHNESS=.98; SPECULAR=.12;
}
