shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D fibres : repeat_enable, filter_linear_mipmap;
uniform vec3 dye : source_color;
uniform vec3 skylight : source_color;
uniform float glaze;
uniform float kitchen;
varying vec3 p;
varying vec3 n;

void vertex() {
    p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
    n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
    vec3 norm = normalize(n);
    vec2 st = vec2(p.x + p.z * .47, p.y + p.z * .72);
    vec3 fibre = texture(fibres, st * vec2(.36,.45)).rgb-.5;
    float stroke = texture(fibres, st * vec2(.105,1.85) + .015*fibre.rr).g-.5;
    float facing = dot(norm,normalize(vec3(-.68,.95,.42)));
    float light = .71 + .13*facing + .105*smoothstep(.21,.36,facing) + .097*smoothstep(.58,.7,facing);
    float occlusion = smoothstep(-.02,.56,p.y + .12*max(0.,p.z-.3));
    vec3 base = dye * (light + .127*fibre.r + .125*stroke+.048*fibre.b);
    base = mix(base*skylight,base,clamp(.22+facing,.0,1.));
    base *= .76 + .24*occlusion;
    float bottom = smoothstep(.05,.76,p.z);
    float lane = (p.x - .77*p.z + 3.11 + fibre.r*.061);
    float sun = (1.-smoothstep(1.04,1.7,abs(lane))) * (.45+.55*smoothstep(.02,.087,abs(fract(lane*1.54)-.5)));
    sun *= .6+.4*smoothstep(.026,.115,abs(fract((p.z+.28*p.x)*.69)-.5));
    base += sun*vec3(.26,.225,.14)*bottom*kitchen;
    base += vec3(.23,.085,.018)*exp(-2.8*length(vec3(abs(p.x)-1.99,p.y-3.04,p.z-.69)));
    base += kitchen*vec3(.47,.144,.02)*exp(-2.74*distance(p,vec3(-3.06,.39,1.62)))*(.91+.09*sin(TIME*11.));
    ALBEDO = mix(base,dye*(1.+.035*fibre.r+.025*sin(2.8*TIME)),glaze);
}
