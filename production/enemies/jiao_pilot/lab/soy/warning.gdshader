shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float readiness;
void fragment() {
    vec2 p = UV;
    float edge = min(min(p.x, 1.-p.x), min(p.y,1.-p.y)*3.2);
    float grain = sin(46.*p.x+12.*p.y)*sin(p.y*71.);
    float rim = 1.-smoothstep(.012,.059,edge + grain*.007);
    float crest = 1.-smoothstep(.0,.07,abs(p.y-(.92-.84*readiness)));
    float advance = smoothstep(.33,.98,readiness);
    ALBEDO = mix(vec3(.53,.173,.12),vec3(.83,.278,.17),advance);
    ALPHA = .095+.11*advance + rim*(.37+.44*advance) + crest*.14;
}
