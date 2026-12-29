shader_type spatial;
varying vec2 iris;

void vertex() {
    iris = VERTEX.xy / vec2(.122,.125);
}

void fragment() {
    float lower = smoothstep(.06,.87,-iris.y) * (1.-smoothstep(.76,1.,length(iris)));
    float bounce = exp(-33.*dot(iris-vec2(.38,-.58),iris-vec2(.38,-.58)));
    ALBEDO = vec3(.014,.007,.005) + vec3(.19,.065,.021)*lower;
    EMISSION = vec3(.14,.048,.012)*lower + vec3(.32,.145,.05)*bounce;
    ROUGHNESS = .145;
    SPECULAR = .46;
}
