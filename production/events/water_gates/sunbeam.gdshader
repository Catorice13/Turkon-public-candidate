shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float span;
uniform float clock;
uniform bool emerge;
uniform bool sink;
uniform float drift;
varying vec2 along;

void vertex() {
	float x = (VERTEX.x+0.5)*span;
	along = vec2(x,VERTEX.z);
	VERTEX.x *= span;
	float height = emerge ? smoothstep(0.0,0.85,x) : 1.0;
	if (sink) {
		float bend = smoothstep(0.0,1.05,span-x);
		height *= bend;
		VERTEX.z += drift*(1.0-bend);
	}
	VERTEX.y += 0.064+0.302*height;
}

void fragment() {
	float y = abs(along.y);
	float ripple = pow(0.5+0.5*sin(along.x*5.7-9.0*clock),10.0);
	float core = 1.0-smoothstep(0.018,0.051,y);
	float glint = exp(-18.0*y);
	ALBEDO = vec3(1.0,0.44,0.034)*(glint*1.8+exp(-8.0*y)*0.53)+vec3(1.0,0.94,0.51)*core*(1.0+2.8*ripple);
	ALPHA = 1.0-smoothstep(0.26,0.49,y);
}
