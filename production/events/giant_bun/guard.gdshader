shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back, depth_draw_never;

uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform float close : hint_range(0.0,1.0);
uniform float pulse : hint_range(0.0,1.0);
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float y = local.y + 0.40;
	float angle = atan(local.z,local.x);
	float edge = 1.0 - clamp(dot(normalize(NORMAL), VIEW),0.0,1.0);
	float fog = texture(cloud,UV * vec2(2.0,0.63) - vec2(TIME*0.03,0.0)).r;
	float line = close*1.54 - y + 0.042*(fog-0.5);
	float front = exp(-abs(line)*35.0);
	float border = 1.0-smoothstep(0.007,0.014,abs(y-0.192));
	float lower = 1.0-smoothstep(0.003,0.008,abs(y-0.115));
	float scallop = abs(y-0.16-0.027*cos(16.0*angle));
	float braid = 1.0-smoothstep(0.002,0.006,scallop);
	float trim = max(border,max(lower,braid*0.72));
	float gleam = pow(max(0.0,cos(angle*3.0+y*2.1-0.28)),18.0)*smoothstep(0.35,0.92,y);
	vec3 jade = mix(vec3(0.018,0.21,0.23),vec3(0.31,0.79,0.70),edge*edge+0.23*fog);
	ALBEDO = mix(jade,vec3(0.95,0.68,0.29),trim) + vec3(0.38,0.58,0.54)*(front+gleam*0.62+pulse*0.65);
	float contour = smoothstep(0.61,0.91,edge);
	ALBEDO = mix(ALBEDO,vec3(0.014,0.22,0.25),contour*0.88);
	float wall = 0.20 + 0.79*pow(edge,1.7) + 0.34*gleam + 0.28*pulse;
	ALPHA = min(0.94,wall+trim*0.72+front*0.65) * smoothstep(-0.04,0.022,line) * smoothstep(-0.015,0.018,y);
}
