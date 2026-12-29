shader_type spatial;
uniform bool free = false;
uniform bool in_flight = false;
varying vec2 heading;

void vertex() {
    // The pooled projectile faces local -Z. Keep the bright arc on its leading side.
    vec2 projected = -MODELVIEW_MATRIX[2].xy;
    heading = projected / max(length(projected), .001);
}

void fragment() {
    vec3 n = normalize(NORMAL);
    float rim = pow(1.-max(0.,dot(n,VIEW)),2.2);
    float shine = smoothstep(.964,.997,dot(n,normalize(vec3(-.34,.42,.87))));
    float fill = smoothstep(.4,.98,dot(n,normalize(vec3(.35,-.81,.41))));
    ALBEDO = vec3(.026,.011,.007) + vec3(.066,.023,.008)*fill;
    ROUGHNESS = .145;
    SPECULAR = .65;
    EMISSION = vec3(1.,.87,.71)*shine*(free ? 1.4 : .75)
        + vec3(.134,.044,.016)*fill + (free ? vec3(1.22,.81,.39)*rim : vec3(0.));
    if (in_flight) {
        // Inset the glaze so the dark silhouette survives on the reflective mall floor.
        float face = clamp(dot(n, VIEW), 0., 1.);
        float band = smoothstep(.36, .47, face) * (1. - smoothstep(.60, .72, face));
        float lead = smoothstep(-.45, .76, dot(n.xy, heading));
        vec3 glaze = mix(vec3(.58, .085, .018), vec3(3.4, 2.12, .72), lead);
        ALBEDO = mix(vec3(.012, .004, .009), ALBEDO, smoothstep(.37, .67, face));
        SPECULAR = .18;
        EMISSION = vec3(2.3, 1.98, 1.6) * shine
            + vec3(.105, .021, .007) * fill * face + glaze * band;
    }
}
