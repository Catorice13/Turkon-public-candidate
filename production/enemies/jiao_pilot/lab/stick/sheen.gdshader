shader_type spatial;
render_mode unshaded,cull_back,depth_draw_never,shadows_disabled;
uniform float strength;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
    float patch=sin(p.x*49.+sin(p.z*39.))+sin(p.y*42.+p.z*27.)+.54*cos(78.*p.z-p.x*34.);
    float streak=smoothstep(1.18,1.92,patch);
    float sheen=dot(normalize(NORMAL),normalize(vec3(-.31,.66,.67)));
    float glow=smoothstep(.33,.81,sheen);
    ALBEDO=mix(vec3(.69,.41,.12),vec3(1.,.96,.62),glow);
    ALPHA=strength*streak*(.30+.68*glow);
}
