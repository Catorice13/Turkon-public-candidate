shader_type spatial;
render_mode cull_back;

uniform vec4 plane;
uniform vec3 flow;
uniform bool surface = false;
uniform sampler2D syrup : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 p;

void vertex() {
    p = VERTEX;
    if (surface) {
        // PlaneMesh spans both tangents about the projection of the cavity centre.
        vec3 up = plane.xyz;
        vec3 right = normalize(cross(up,vec3(0.,0.,1.)));
        vec3 mid = vec3(0.,.59,0.);
        p = mid + up*(plane.w-dot(up,mid)) + right*VERTEX.x + cross(right,up)*VERTEX.z;
        VERTEX = p;
        NORMAL = up;
    }
}

float radius(float y) {
    if (y < .793) return .216 + .22078*(y-.10);
    if (y < .836) return .369 + .2093*(y-.793);
    if (y < .88) return .378 + .008*(y-.836)/.044;
    float t = (y-.88)/.273;
    return .169 + .217*sqrt(max(0.,1.-t*t));
}

// Use one angular field on both sides of the meniscus. A reversing wave
// spreads pigment sideways and carries a little of it onto the free surface.
vec3 caramel(vec3 point, float level, float gap) {
    float a = atan(point.x,point.z+.00001);
    float front = cos(a);
    float swell = flow.x*front;
    float wash = flow.y*sin(a);
    float contact = exp(-max(level,0.)*5.-max(gap,0.)*6.);
    float push = min(1.,flow.z*2.)*contact;
    float curl = sin(3.*a+point.y*9.+flow.y*3.);
    vec2 q = vec2(.5+a/TAU,point.y/.88);
    q.x += .062*wash+.029*flow.x*curl+.034*push*sin(a*2.+point.y*13.);
    q.y -= .17*swell+.10*flow.y*front+.095*push*curl;
    // Godot samples the first image row at v=0, i.e. the rim, not the foot.
    q.y = 1.-clamp(q.y,.018,.975);
    vec2 delta = vec2(.036,.014*curl)*(.45*flow.z+.65*push);
    vec3 pigment = texture(syrup,q).rgb*.46 +
        (texture(syrup,q+delta).rgb+texture(syrup,q-delta).rgb)*.27;
    vec3 tea = vec3(.965,.485,.165);
    if (surface) {
        float stream = push*(.55+.45*sin(a*4.+gap*38.-swell*4.+curl));
        return mix(vec3(.91,.459,.157),pigment*vec3(.70,.46,.42),stream*.8);
    }
    float dye = (1.-smoothstep(.83,1.15,point.y))*(.91-.27*flow.z);
    float backwash = push*smoothstep(-.4,.85,curl);
    return mix(tea,pigment,dye)*vec3(1.05,.86,.65)*(1.-backwash*vec3(.12,.25,.30));
}

float bubble(vec2 uv) {
    vec2 tile = floor(uv);
    float n = fract(sin(dot(tile,vec2(41.17,31.67))) * 1378.511);
    vec2 d = fract(uv)-.5 + vec2(n-.5,fract(18.*n)-.5)*.43;
    return (1.-smoothstep(.07,.16,abs(length(d)-.22*n))) * smoothstep(.35,.7,n);
}

void fragment() {
    float level = plane.w-dot(plane.xyz,p);
    float gap = min(radius(p.y)-length(p.xz),1.153-p.y);
    if (surface) {
        if (gap < -.0005 || p.y < .026) discard;
    } else if (level < 0.) discard;
    vec3 milk = caramel(p,level,gap);
    float edge = 1.-smoothstep(.004,.042,surface ? gap : level);
    vec2 st = surface ? vec2(p.x,dot(p.yz,vec2(-plane.z,plane.y))) : vec2(UV.x*2.25,level);
    float froth = bubble(st*53.)*.65 + bubble(st*29.)*.5;
    ALBEDO = mix(milk,vec3(1.,.794,.459),edge*(.31+froth*.61));
    EMISSION = ALBEDO * (surface ? .01 : .22);
    ROUGHNESS = (surface ? .24 : .33) + edge*froth*.17;
    SPECULAR = .36;
}
