shader_type canvas_item;
render_mode unshaded;
uniform float split = 0.0;
uniform float opening = 1.0;
uniform float return_flow = 0.0;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;

// Broken beads thrown ahead of the advancing lip, distributed along its length.
float beads(vec2 p, float density) {
	float id = floor(p.x*density);
	float seed = fract(sin(id*17.73)*341.81);
	vec2 q = vec2(fract(p.x*density)-0.24-0.5*seed,
		(p.y+0.012+0.057*seed*seed)*density*0.38);
	return 1.0-smoothstep(0.06,0.12+0.11*seed,length(q));
}

void fragment() {
	vec2 uv = UV;
	float foam = texture(cloud,vec2(uv.x*1.92+TIME*0.035,TIME*0.053)).r;
	float wave = 0.002*sin(uv.x*22.0+TIME*2.9)+0.016*(foam-0.5);
	float line = 0.5*split + wave;
	float d = line-uv.y;
	float refraction = sin(uv.y*86.0+TIME*2.3+6.0*foam);
	vec2 sample_at = vec2(uv.x+0.0009*refraction,uv.y*2.0+1.0-split);
	sample_at.x += 0.015*exp(-abs(d)*49.0)*refraction;
	float push = smoothstep(0.075,0.44,opening)*(1.0-smoothstep(0.66,1.0,opening));
	float backwash = smoothstep(0.04,0.38,return_flow)*(1.0-smoothstep(0.71,1.0,return_flow));
	push += backwash;
	float flow_time = opening-return_flow*1.36;
	float swell = 0.0;
	float curl = 0.0;
	if (push > 0.0) {
		swell = textureLod(cloud,vec2(uv.x*2.7,0.31*flow_time),3.0).r-0.5;
		curl = sin(uv.x*17.0+flow_time*5.0+1.8*swell);
		d += push*(0.145+0.055*curl+0.065*swell+0.018*sin(uv.x*52.0+flow_time*8.0))-0.073*backwash;
		float lens = push*exp(-abs(d-0.15)*8.0);
		sample_at += vec2(0.028*swell+0.007*refraction,0.087*swell-0.036)*lens;
	}
	vec3 mirror = texture(TEXTURE,clamp(sample_at,vec2(0.001),vec2(0.999))).rgb*vec3(0.95,1.04,1.05);
	float ribbon = exp(-abs(d)*161.0);
	float glint = exp(-abs(d-0.01-0.006*foam)*430.0);
	vec3 tint = mix(vec3(0.49,0.86,0.81),vec3(1.0,0.97,0.76),foam);
	float cover = smoothstep(-0.007,0.004,d);
	if (push > 0.0 && d < 0.56) {
		// The overhanging part is water, never a stretched copy of the last viewport row.
		vec2 flow = vec2(uv.x+0.057*swell,uv.y-1.13*flow_time+0.08*curl);
		float pool = texture(cloud,flow*vec2(4.5,1.36)).r;
		float lace = texture(cloud,flow*vec2(9.2,5.4)+pool*0.17).r;
		float ripple = d+0.047*(lace-0.5)+0.072*(pool-0.5);
		float run = smoothstep(-0.012,0.05,ripple)*(1.0-smoothstep(0.045,0.31,ripple));
		vec3 water = mix(vec3(0.055,0.31,0.36),vec3(0.37,0.78,0.76),pool+0.3*run);
		float loop = 1.0-smoothstep(0.0,0.082,abs(lace+pool*0.39-0.72));
		float white = 1.0-smoothstep(0.004,0.047,abs(ripple-0.007));
		white += loop*(0.13+0.44*run)+0.65*exp(-abs(ripple-0.063)*162.0);
		water = mix(water,vec3(0.9,1.0,0.94),clamp(white,0.0,1.0));
		float veil = 1.0-smoothstep(0.17,0.49,ripple);
		mirror = mix(mirror,water,max(smoothstep(0.93,1.0,sample_at.y)*smoothstep(0.0,0.12,push),push*veil));
		float drift = 0.5*split+push*(0.16+0.05*sin(uv.x*17.0+flow_time*5.0))-uv.y-0.073*backwash;
		float spray = beads(vec2(uv.x,drift),36.0)+beads(vec2(uv.x+0.28,drift),78.0);
		spray *= push*(1.0-smoothstep(-0.016,0.0,d));
		cover = max(cover,min(spray,1.0));
		mirror = mix(mirror,vec3(0.78,0.97,0.94),min(spray,1.0));
	}
	COLOR = vec4(mix(mirror,tint,clamp(ribbon+glint*foam,0.0,1.0)),cover);
}
