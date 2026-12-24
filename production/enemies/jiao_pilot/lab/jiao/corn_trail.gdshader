shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform bool friendly = false;
uniform float opacity = 1.;
varying vec2 point;
void vertex() { point = VERTEX.xz; }
void fragment() {
    float t = clamp(.5 - point.y, 0., 1.);
    float brush = 1. - t;
    float x = (point.x*2. + .10*sin(t*6.)) / max(.035, brush);
    float wash = 1. - smoothstep(.18, 1., abs(x));
    float hair = 1. - smoothstep(.045, .32, abs(x+.3));
    vec3 ochre = friendly ? vec3(.14,.58,.48) : vec3(.89,.39,.08);
    vec3 tip = friendly ? vec3(.82,1.,.97) : vec3(1.,.95,.62);
    ALBEDO = mix(ochre,tip,hair);
    ALPHA = (.45*wash + .48*hair)*sqrt(brush)*opacity;
}
