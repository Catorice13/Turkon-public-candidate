shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform float power;
uniform float clock_phase;
uniform float release_age = -1.;
uniform vec2 camera_x;
uniform vec2 camera_y;

void fragment(){
	vec2 p = (UV-.5)*2.;
	float r = length(p);
	float angle = atan(p.y,p.x);
	float front;
	float gain;
	if(release_age >= 0.){
		front = .09 + .86*(1.-pow(1.-release_age,1.45));
		gain = (1.-smoothstep(.64,1.,release_age))*(.48+.52*power);
	} else {
		front = mix(.83,.23,fract(clock_phase*.64));
		gain = power*(.6+.4*sin(clock_phase*3.1));
	}
	float d = r-front-.018*sin(3.*angle+clock_phase);
	float band = exp(-d*d/.0038);
	vec2 n = p/max(.001,r);
	vec2 offset = vec2(dot(camera_x,n),-dot(camera_y,n));
	bool releasing = release_age >= 0.;
	float displacement = releasing ? 16. : 7.;
	vec2 uv = clamp(SCREEN_UV+offset*(displacement*gain/VIEWPORT_SIZE)*band*clamp(d/.034,-1.,1.),vec2(.001),vec2(.999));
	vec3 paper = texture(scene_color,uv).rgb;
	// A wet leading lip and its shadow make displaced stone readable on pale paving.
	float broken = smoothstep(-.55,.75,sin(3.*angle+.8)+.35*sin(8.*angle));
	float lead = (d-.023)/.024;
	float trail = (d+.033)/.036;
	float lip = exp(-lead*lead);
	float shadow = exp(-trail*trail);
	if(releasing){
		paper *= 1.-.22*shadow*broken;
		paper = mix(paper,vec3(.96,.88,.72),.33*lip*broken);
	}
	ALBEDO = paper;
	ALPHA = gain*band*.98;
}
