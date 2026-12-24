shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform float wash_strength = 1.0;

varying vec3 object_point;
varying vec3 world_normal;

float hash(vec3 p) {
    p = fract(p * .31831 + vec3(.19,.11,.27));
    p *= 17.0;
    return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float stain(vec3 p) {
    vec3 a = floor(p), f = fract(p);
    f = f*f*(3.0 - 2.0*f);
    float near_z = mix(mix(hash(a),hash(a+vec3(1,0,0)),f.x), mix(hash(a+vec3(0,1,0)),hash(a+vec3(1,1,0)),f.x),f.y);
    float far_z = mix(mix(hash(a+vec3(0,0,1)),hash(a+vec3(1,0,1)),f.x), mix(hash(a+vec3(0,1,1)),hash(a+vec3(1,1,1)),f.x),f.y);
    return mix(near_z,far_z,f.z);
}

void vertex() {
    object_point = VERTEX;
    world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
    vec3 p = object_point;
    vec3 n = normalize(world_normal);
    float light = smoothstep(-.37,.88,dot(n,normalize(vec3(-.36,.83,.48))));
    float pooled = stain(p * vec3(29.0,14.0,23.0));
    float broken = smoothstep(.38,.68,stain(p*vec3(16.0,8.0,13.0)+vec3(pooled*1.7)));
    float grain = stain(p*156.0) - .5;
    float crisp = 1.0 - smoothstep(.003,.018,max(length(dFdx(p)),length(dFdy(p))));
    vec3 paint = pow(max(COLOR.rgb,vec3(.002)),vec3(.455));
    paint = mix(paint * vec3(.85,.83,.87), mix(paint,vec3(1.,.967,.865),.13), light);
    paint *= .98 + wash_strength * (.084 * (broken - .5) + .063 * (pooled - .5) + .062 * grain * crisp);
    ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
}

