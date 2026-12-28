shader_type canvas_item;
render_mode unshaded;
uniform sampler2D source : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 center;
uniform vec2 guest;
uniform float unit;
uniform float clock;
uniform float dim;
uniform float spark;
uniform float special;
uniform float gold;

float beam(vec2 p, float origin, float width, float slope) {
	float t = clamp((p.y+4.7)/6.7,0.0,1.0);
	float u = (p.x-origin-slope*p.y)/(0.055+width*t);
	float edge = 1.0-smoothstep(0.72,1.0,abs(u));
	float dust = 0.82 + 0.08*sin(u*30.0+clock) + 0.035*cos(u*78.0+clock*2.);
	return edge*dust*(1.0-smoothstep(-1.9,2.1,p.y));
}

float hash(vec2 q) {
	return fract(sin(dot(q,vec2(41.7,199.4)))*2731.5);
}

void fragment() {
	vec2 p = (FRAGCOORD.xy-center)/unit;
	vec2 q = (FRAGCOORD.xy-guest)/unit;
	float sweep = 0.54 + 0.15*sin(clock*3.4);
	float fan = beam(p,-1.31,1.46,sweep)+beam(p,1.31,1.46,-sweep);
	float cone = beam(p,0.0,2.76,0.0);
	vec3 col = vec3(1.0,0.82,0.50)*cone*0.069 + vec3(0.44,0.83,1.0)*fan*0.163;
	col *= 1.0-special*0.75;
	col += (gold*0.16+spark*0.073)*fan*vec3(1.,0.68,0.19);
	if (special > 0.0) {
		float follow = beam(q,0.0,1.52,-0.34)+beam(q,0.0,1.29,0.51);
		float ray = pow(abs(cos(atan(q.y,q.x)*8.0+clock*0.75)),5.0);
		float halo = smoothstep(0.36,0.66,length(q))*(1.0-smoothstep(0.7,2.68,length(q)));
		col += special*(vec3(0.53,0.98,1.0)*follow*0.193+vec3(1.0,0.79,0.32)*halo*(0.074+0.21*ray));
	}
	vec2 grid = (p+vec2(0.08,0.46)*clock)*3.7;
	vec2 cell = floor(grid);
	vec2 d = fract(grid)-vec2(0.22+0.56*hash(cell),0.21+0.58*hash(cell+2.3));
	float mote = 1.0-smoothstep(0.0,0.061+special*0.044,length(d));
	col += vec3(1.,0.89,0.57)*mote*(fan+cone+special)*pow(hash(cell+7.7),3.0);
	vec3 base = texture(source, SCREEN_UV).rgb;
	float surround = smoothstep(1.62,3.72,length(p*vec2(1.,0.77)));
	float shade = max(surround,0.72*special*smoothstep(0.68,2.6,length(q)));
	shade *= mix(1.,smoothstep(0.83,1.88,length(q)),special);
	vec3 stage = base * mix(vec3(0.96),vec3(0.37,0.43,0.58),shade);
	col *= 1.0-smoothstep(0.34,0.89,max(base.r,max(base.g,base.b)));
	COLOR = vec4(mix(base,stage+col,dim),1.0);
}
