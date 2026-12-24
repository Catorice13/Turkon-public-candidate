shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;
uniform bool friendly;
uniform float opacity = 1.;
void fragment(){
    vec3 n=normalize(NORMAL);
    float key=dot(n,normalize(vec3(-.45,.75,.60)));
    vec3 gold=friendly?vec3(.97,.57,.09):vec3(.60,.44,.20);
    vec3 edge=friendly?vec3(1.,.95,.54):vec3(.29,.22,.17);
    ALBEDO=mix(mix(gold,edge,1.-smoothstep(.04,.58,dot(n,VIEW))),vec3(1.,.97,.80),smoothstep(.67,.91,key));
    ALPHA=opacity;
}
