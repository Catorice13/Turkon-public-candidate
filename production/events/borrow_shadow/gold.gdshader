shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform float tick = 0.0;
uniform sampler2D cloud : repeat_enable, filter_linear;

void fragment() {
	vec2 p = (UV-0.5)*vec2(7.2,-7.2);
	float r = length(p);
	float burst = smoothstep(19.0,24.0,tick);
	float rise = smoothstep(19.0,34.0,tick);
	float tail = 1.0-smoothstep(31.0,83.0,tick);
	float flash = burst*(1.0-smoothstep(24.0,36.0,tick));
	float warm = smoothstep(1.0,18.0,tick)*(1.0-smoothstep(32.0,81.0,tick));
	float angle = atan(p.x,max(0.01,p.y+0.24));
	float grain = texture(cloud,vec2(angle*1.87+0.08*tick/60.0,r*0.12-tick*0.009)).r;
	float shaft = texture(cloud,vec2(angle*0.69+0.0019*tick,0.18+0.017*r)).r;
	float beams = smoothstep(0.42,0.72,shaft)*0.74+smoothstep(0.59,0.78,grain)*0.36;
	float tip = (0.18+rise*2.91)*(0.56+0.39*grain+0.17*shaft);
	float fan = smoothstep(-0.09,0.45,p.y)*(1.0-smoothstep(0.72,1.36,abs(angle)));
	fan *= (1.0-smoothstep(0.14*tip,tip,r))*burst*tail;
	float halo = exp(-2.4*length(p*vec2(1.15,0.92)))*(warm+2.5*flash);
	float split = exp(-abs(p.y+0.034)*25.0)*(1.0-smoothstep(0.08,0.65+1.35*flash,abs(p.x)));
	float pin = exp(-4.4*length(p*vec2(0.69,1.4)))*flash;
	vec3 gold = vec3(1.0,0.41,0.033);
	ALBEDO = gold*(halo*1.11+fan*(0.30+3.8*beams));
	ALBEDO += vec3(1.0,0.73,0.23)*(pin*4.2+split*(0.68*warm+2.9*flash));
	ALPHA = 1.0;
}
