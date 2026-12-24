shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back, depth_draw_never;
uniform float density = 0.25;
uniform float age = 0.0;
uniform float seed = 0.0;
varying vec3 position_in_stamp;
void vertex() { position_in_stamp = VERTEX; }
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7))) * 43758.5453);}
float noise(vec2 p){
    vec2 cell=floor(p),f=fract(p); f=f*f*(3.-2.*f);
    return mix(mix(hash(cell),hash(cell+vec2(1.,0.)),f.x),mix(hash(cell+vec2(0.,1.)),hash(cell+vec2(1.)),f.x),f.y);
}
void fragment(){
    vec3 p=position_in_stamp;
    vec2 fibre=vec2((p.x+p.z*.62)*82.+p.y*6.,p.y*15.+seed);
    float streak=noise(fibre)*.67+noise(fibre*.38+seed)*.33;
    float bristle=smoothstep(.10+age*.48,.38+age*.49,streak);
    float edge=1.-smoothstep(.12,.74,abs(dot(normalize(NORMAL),normalize(VIEW))));
    ALBEDO=OUTPUT_IS_SRGB ? vec3(.095,.128,.124) : vec3(.009,.015,.014);
    ALPHA=density*(1.-age)*(1.-age)*bristle*(.70+.30*edge);
}
