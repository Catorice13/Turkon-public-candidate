shader_type spatial;
render_mode cull_disabled;
#include "../../morning_room/view/wet.gdshaderinc"

uniform sampler2D dusk : filter_linear, repeat_disable;
uniform bool twin;
uniform bool local_echo;
uniform float contact;
uniform bool chase;
uniform float linked;
uniform vec2 wells[8];
uniform vec2 wake[33];
uniform float widening;
uniform vec4 rings[10];
uniform vec2 swimmers[4];
uniform float clock;
uniform vec2 extent;
varying vec2 pos;

void vertex() {
	pos = VERTEX.xz;
}

float trail_distance(vec2 at, int offset) {
	vec2 a = at-wake[offset];
	vec2 b = at-wake[offset+1];
	vec2 c = at-wake[offset+2];
	return sqrt(min(min(dot(a,a),dot(b,b)),dot(c,c)));
}

void fragment() {
	vec2 p = pos;
	float fine = mist(p*0.94+vec2(0.32,0.8));
	float broad = mist(p*0.18);
	vec2 wave = slope(p*2.4,clock*1.21,0.35)*0.003;
	float froth = 0.0;
	for (int i=0;i<10;i++) {
		vec4 ring = rings[i];
		if (ring.w>0.001) {
			vec2 d = p-ring.xy;
			float r = length(d);
			float f = r-ring.z;
			float impact = exp(-5.4*abs(f))*ring.w;
			wave += normalize(d+0.001)*sin(f*19.0)*impact*0.059;
			froth += impact*(0.46+0.43*cos(19.0*f));
		}
	}
	vec2 q = abs(p);
	float edge = min(extent.x-q.x,extent.y-q.y);
	if (twin) {
		edge = min(edge,max(q.x-0.59,1.43-q.y));
	}
	float border = 1.0-smoothstep(0.025,0.42,edge+0.1*(broad-0.48));
	float pond = 0.0;
	float lip = 0.0;
	if (chase) {
		float closest = 20.0;
		for (int i=0;i<8;i++) {
			vec2 delta = p-wells[i];
			vec2 warp = vec2(1.0+0.08*sin(float(i)*9.0),0.93+0.09*cos(float(i)*5.0));
			float radius = i==7 ? 1.35+0.88*widening : 1.22+0.09*sin(7.0*float(i));
			float dist = length(delta*warp)-radius+0.24*(fine-0.5)+0.16*(broad-0.5);
			closest = min(closest,dist);
		}
		pond = 1.0-smoothstep(-0.08,0.17,closest);
		lip = exp(-25.0*abs(closest))*(0.39+fine);
	} else if (!twin) {
		vec2 near = vec2(min(abs(q.x-1.92),abs(q.x-5.77)),q.y-2.47);
		float dist = length(near)+0.088*(broad-0.5)+0.021*(fine-0.5);
		pond = 1.0-smoothstep(1.055,1.18,dist);
		lip = exp(-39.0*abs(dist-1.125));
		wave += normalize(near+0.001)*sin(15.0*dist-3.2*clock)*pond*0.0016;
	}
	vec2 tile = (p+fine*0.024)/vec2(1.86,0.96);
	tile.x += floor(tile.y)*0.47;
	float joint = max(abs(fract(tile.x)-0.5),abs(fract(tile.y)-0.5));
	float seam = smoothstep(0.469,0.503,joint);
	vec3 slab = vec3(0.194,0.255,0.237)*(0.42+0.44*fine+0.3*broad)*(1.0-0.55*seam);
	vec2 uv = SCREEN_UV;
	vec3 sky = reflected(uv,wave);
	vec3 color = mix(vec3(0.015,0.076,0.082),slab,border*0.84+0.13);
	vec3 light = sky*vec3(0.37,0.49,0.52)*(1.0-0.84*border);
	vec2 bend = vec2(0.00065*sin(6.0*p.y+3.2*clock+3.0*fine),0.00032*cos(7.0*p.x+2.7*clock));
	vec2 sample_at = SCREEN_UV+wave*0.062+bend;
	vec4 evening = twin ? vec4(0.0) : textureLod(dusk,sample_at,0.0);
	float coverage = clamp(evening.a,0.0,1.0);
	if (!twin) {
		color = mix(slab*0.76,vec3(0.012,0.042,0.052),pond);
		light = sky*mix(vec3(0.12,0.14,0.16),vec3(0.47,0.39,0.25),pond);
		light += vec3(0.46,0.81,0.78)*lip*(0.51+fine);
	}
	if (chase) {
		float path = 1.0-smoothstep(0.53,1.37,trail_distance(p-vec2(0.0,0.21),0));
		float tail = 0.0;
		for (int i=0;i<10;i++) {
			float k = float(i)*0.1;
			float d = trail_distance(p,3*(i+1))+0.07*(fine-0.5);
			tail = max(tail,(1.0-k)*(1.0-smoothstep(0.16,0.92,d)));
		}
		float weight = max(pond,0.86*path);
		float slip = max(tail,path);
		color *= (1.0-0.85*slip)*(1.0-0.87*coverage);
		light *= 1.0-0.63*path;
		light += vec3(0.018,0.13,0.18)*slip+vec3(0.22,0.48,0.46)*tail*(1.0-tail)*(0.76+fine);
		vec3 cargo = evening.rgb*vec3(0.72,0.93,1.06)+vec3(0.008,0.043,0.062);
		light = mix(light,cargo,coverage*(0.58+0.40*weight));
	} else if (twin) {
		light *= 0.68;
		if (local_echo) {
			// Read from below the water, then let real actors occlude the whole reflection.
			vec2 uv_under = vec2(SCREEN_UV.x,1.0-SCREEN_UV.y)+0.075*wave+bend;
			vec4 shadow = textureLod(dusk,uv_under,0.0);
			float mask = shadow.a*linked*0.65;
			color *= 1.0-mask;
			light = mix(light,shadow.rgb*vec3(0.18,0.5,0.66)+vec3(0.003,0.048,0.096),mask);
		} else {
			// The pearl is the exact test point. The thin water lip marks beam contact.
			float distance_to_foot = length(p-swimmers[0]);
			float pool = 1.0-smoothstep(0.33,0.72,distance_to_foot);
			float edge_glint = 1.0-smoothstep(0.016,0.052,abs(distance_to_foot-contact));
			float point = 1.0-smoothstep(0.075,0.125,distance_to_foot);
			color *= 1.0-0.8*pool*linked;
			light = mix(light,vec3(0.003,0.054,0.18),pool*linked);
			light += linked*(edge_glint*vec3(0.09,0.89,1.6)+point*vec3(2.2,3.1,3.6));
		}
	} else {
		float depth = 0.0;
		for (int i=0;i<4;i++) {
			float range = length(p-swimmers[i]-vec2(0.0,0.74));
			depth = max(depth,1.0-smoothstep(0.46,2.32,range));
		}
		float stria = 0.5+0.5*sin(29.0*p.y+4.0*clock+6.1*fine);
		color = mix(color,vec3(0.008,0.041,0.078),depth*0.87);
		light = light*(1.0-0.61*depth)+vec3(0.003,0.084,0.17)*depth;
		color *= 1.0-coverage*0.89;
		vec3 under = min(evening.rgb,vec3(3.0))*vec3(0.35,0.72,0.89);
		vec3 ice = vec3(0.012,0.11,0.21)*(0.61+0.24*stria);
		light = mix(light,under+ice*(0.25+depth),coverage*0.93);
		if (depth>0.005) {
			vec2 px = 1.7/vec2(textureSize(dusk,0));
			float rim = max(textureLod(dusk,sample_at+vec2(px.x,0.0),0.0).a,textureLod(dusk,sample_at-vec2(px.x,0.0),0.0).a);
			rim = max(rim,textureLod(dusk,sample_at+vec2(0.0,px.y),0.0).a);
			light += max(0.0,rim-coverage)*vec3(0.21,1.17,1.72)*depth;
		}
	}
	ALBEDO = color;
	ROUGHNESS = 0.15+0.32*border;
	SPECULAR = 0.22;
	EMISSION = light+vec3(0.38,0.83,0.88)*froth;
}
