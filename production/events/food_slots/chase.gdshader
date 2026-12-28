shader_type spatial;
render_mode unshaded;
uniform float progress;
uniform float power;
uniform float pulse;
uniform float sleep;
uniform vec3 reward : source_color;
void fragment() {
	float lane = UV2.y;
	float wave = fract(lane-progress);
	float chase = 1.0-smoothstep(0.025,0.255,wave);
	float chase2 = 1.0-smoothstep(0.026,0.215,fract(wave+0.50));
	vec3 lamp = mix(vec3(1.,0.55,0.14),vec3(1.0,0.105,0.038),power)*0.85;
	lamp = mix(lamp,vec3(0.14,1.0,0.89),chase2);
	lamp = mix(lamp,vec3(1.0,0.85,0.39),chase);
	float strength = mix(1.7,0.09+4.4*chase+2.9*chase2,power);
	ALBEDO = (mix(lamp*strength,reward*3.9,pulse)+vec3(0.064,0.032,0.009))*(1.0-sleep*0.92);
}
