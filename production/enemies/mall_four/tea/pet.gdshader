shader_type spatial;
render_mode cull_back, depth_draw_never;
uniform float base;
uniform float edge;
void fragment() {
    float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.6);
    ALBEDO = vec3(.63,.68,.71);
    ROUGHNESS = .06;
    SPECULAR = .85;
    ALPHA = mix(base*.63,edge,rim);
    vec3 ray = reflect(-VIEW,NORMAL);
    float strip = 1.-smoothstep(.09,.19,abs(ray.x+.83));
    float lamp = strip*smoothstep(.06,.27,ray.y)*(1.-smoothstep(.48,.59,ray.y));
    EMISSION = vec3(2.3)*lamp;
    ALPHA += .19*lamp;
}
