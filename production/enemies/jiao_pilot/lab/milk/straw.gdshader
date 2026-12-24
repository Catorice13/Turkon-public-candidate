shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
 vec3 n=normalize(NORMAL);
 float rim=pow(1.-abs(dot(n,VIEW)),2.3);
 float band=smoothstep(.90,.99,cos(UV.y*22.0-UV.x*6.283));
 ALBEDO=mix(vec3(.71,.87,.78),vec3(.43,.70,.68),rim);
 ALPHA=.20+.40*rim+.12*band;
}
