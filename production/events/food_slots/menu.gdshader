shader_type spatial;
render_mode unshaded;
uniform float clock;
uniform float active;
uniform float update;
uniform int prize;
void fragment() {
	float y = UV.y*2.18;
	float stripe = sin(y*285.0)*0.5+0.5;
	float sweep = 1.0-smoothstep(0.0,0.22,abs(fract(clock*0.17)*3.0-y-0.4));
	vec3 teal = vec3(0.015,0.19,0.20);
	vec3 c = mix(vec3(0.004,0.019,0.035),teal,1.0-smoothstep(0.354,0.367,y));
	float line = (y-0.367)/0.439;
	if (line >= 0.0) {
		c += teal*(1.0-smoothstep(0.005,0.022,fract(line)))*0.8;
		if (int(floor(line)) == prize) c += vec3(0.07,0.24,0.165);
	}
	c += vec3(0.02,0.088,0.105)*(sweep+stripe*0.22);
	c += vec3(0.14,0.66,0.6)*(1.0-smoothstep(0.,0.2,abs(y-2.6*(1.0-update))));
	ALBEDO = c*(1.0-0.53*active);
}
