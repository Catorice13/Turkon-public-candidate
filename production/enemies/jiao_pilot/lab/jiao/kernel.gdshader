shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform bool friendly = false;
uniform float dissolve = 0.;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
    vec3 n = normalize(NORMAL);
    vec3 sun = normalize(mat3(VIEW_MATRIX) * vec3(-.4, 1., .4));
    float light = smoothstep(-.5, .85, dot(n, sun));
    float vein = .018*sin(p.y*130.+p.x*39.) + .022*sin(p.z*58.+p.x*22.);
    float rim = 1. - smoothstep(.26, .65, abs(dot(n, VIEW)));
    vec3 gold = mix(vec3(.77,.28,.045), vec3(1.,.78,.16), light);
    vec3 jade = mix(vec3(.17,.57,.50), vec3(.76,.96,.71), light);
    vec3 glint = friendly ? vec3(.88,1.,.97) : vec3(1.,.98,.73);
    vec3 base = (friendly ? jade : gold) + vein;
    float sheen = smoothstep(.91,.99,dot(n, normalize(sun+VIEW)));
    ALBEDO = mix(base,glint,clamp(rim*.98+sheen*.65,0.,1.));
    ALPHA = 1. - dissolve;
}
