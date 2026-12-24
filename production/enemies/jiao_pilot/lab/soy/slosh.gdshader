shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec2 tilt;
uniform vec2 ripple;
varying vec2 disc;
varying vec3 liquid_position;
void vertex() {
    vec2 square = VERTEX.xz * 2.0;
    disc = square * sqrt(vec2(1.0) - 0.5 * square.yx * square.yx);
    float r = length(disc);
    float wave = dot(tilt, disc) + dot(ripple, disc) * (1.0 - 2.4*r*r);
    float rim = smoothstep(.88, 1.0, r);
    VERTEX.y = clamp(.737 + wave + .013*rim, .657, .807);
    float wall = min(.589, .562 + (VERTEX.y - .660)*.31);
    VERTEX.xz = disc * vec2(wall, wall*.941);
    liquid_position = VERTEX;
}
void fragment() {
    vec3 n = normalize(cross(dFdy(liquid_position),dFdx(liquid_position)));
    if(n.y < 0.0) n = -n;
    float edge = length(disc);
    float key = dot(n, normalize(vec3(-.31,.82,.31)));
    vec2 travel = tilt + ripple*.4;
    vec2 axis = normalize(travel + vec2(.001,.003));
    float energy = smoothstep(.012,.081,length(travel));
    float side = dot(disc,axis);
    float curved_crest = side + .25*pow(dot(disc,vec2(-axis.y,axis.x)),2.0);
    float wave_line = 1.0 - smoothstep(.028,.14,abs(curved_crest-.60));
    float wave_shadow = 1.0 - smoothstep(.045,.26,abs(curved_crest-.40));
    float reflection = exp(-pow((disc.x*.37 + disc.y*.86 + n.z*2.0 + .05)*3.4, 2.0));
    float cream = sin(disc.x*6.+disc.y*9.+7.*n.x)*.016;
    vec3 amber = vec3(.80,.593,.330);
    vec3 milk = vec3(.985,.858,.610);
    vec3 color = mix(amber,milk,smoothstep(.34,.86,key)*(1.-.62*smoothstep(.68,1.,edge)));
    color -= vec3(.114,.119,.097) * energy * wave_shadow;
    color = mix(color,vec3(1.,.958,.775),reflection*.44*(.94-.5*edge) + energy * wave_line*.54);
    float foam = smoothstep(.62,.93,sin(54.*atan(disc.y,disc.x) + sin(edge*31.)*.7));
    color = mix(color,vec3(1.,.916,.734),smoothstep(.954,.990,edge)*(.24 + foam*.24 + .30*energy*smoothstep(.28,.84,side)));
    ALBEDO = color + cream;
}
